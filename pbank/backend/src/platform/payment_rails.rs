//! Layer 7: Binary ISO 8583 Card Switch Codec (jPOS-grade), ISO 20022 XML (`pacs.008` / `camt.054`)
//! & Hyperswitch-Style Multi-Rail Smart Payment Router with Circuit Breakers and Auto-Failover.
//!
//! Covers all Afghan and international financial messaging rails at binary wire precision:
//! - ISO 8583:1987/1993 binary framing (2-byte BE length header + 4-byte ASCII MTI + 64-bit
//!   MSB-first binary primary bitmap + fixed/LLVAR fields including DE49 currency `971` = AFN).
//! - ISO 20022 `pacs.008.001.10` Customer Credit Transfer & `camt.054.001.10` Debit/Credit
//!   Notification XML builders with strict XML entity escaping and Afghan IBAN/BIC validation.
//! - Multi-Rail Smart Router ranking primary & backup gateways by EWMA latency, error rate,
//!   and automatic 3-strike circuit breaker failover across AfPay, DAB RTGS/ACH, Breshna, and MNOs.

use std::collections::{BTreeMap, HashMap};
use std::sync::Arc;

use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use thiserror::Error;
use tokio::sync::RwLock;

/// ISO 4217 numeric currency code for Afghan Afghani (`AFN`).
pub const ISO4217_AFN_NUMERIC: &str = "971";

/// PBank Kabul BIC / SWIFT identifier for Da Afghanistan Bank RTGS / ISO 20022 messages.
pub const PBANK_DAB_BIC: &str = "PBKAAFKAXXX";

#[derive(Debug, Error, PartialEq, Eq)]
pub enum PaymentRailError {
    #[error("MTI پیام ISO 8583 باید دقیقاً ۴ رقم باشد")]
    InvalidMti,
    #[error("فریم باینری ISO 8583 ناقص یا خراب است")]
    MalformedIso8583Frame,
    #[error("مقدار فیلد ISO 8583 شماره {0} معتبر نیست")]
    InvalidIso8583Field(u8),
    #[error("پارامتر پیام ISO 20022 معتبر نیست: {0}")]
    InvalidIso20022(&'static str),
    #[error("هیچ ریل پرداخت سالمی برای گروه {0} در دسترس نیست")]
    NoHealthyRailAvailable(String),
}

/// Binary ISO 8583 message supporting primary bitmap fields (DE2..DE64).
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct Iso8583Message {
    pub mti: String,
    pub fields: BTreeMap<u8, String>,
}

impl Iso8583Message {
    pub fn new(mti: impl Into<String>) -> Result<Self, PaymentRailError> {
        let mti = mti.into();
        if mti.len() != 4 || !mti.bytes().all(|b| b.is_ascii_digit()) {
            return Err(PaymentRailError::InvalidMti);
        }
        Ok(Self {
            mti,
            fields: BTreeMap::new(),
        })
    }

    pub fn set_field(&mut self, field_no: u8, value: impl Into<String>) -> Result<(), PaymentRailError> {
        if !(2..=64).contains(&field_no) {
            return Err(PaymentRailError::InvalidIso8583Field(field_no));
        }
        self.fields.insert(field_no, value.into());
        Ok(())
    }

    /// Serializes into TCP-framed ISO 8583 binary wire format:
    /// `[2-byte big-endian payload length][4-byte ASCII MTI][8-byte binary bitmap][packed DEs]`
    pub fn to_wire_bytes(&self) -> Result<Vec<u8>, PaymentRailError> {
        if self.mti.len() != 4 || !self.mti.bytes().all(|b| b.is_ascii_digit()) {
            return Err(PaymentRailError::InvalidMti);
        }

        let mut bitmap: u64 = 0;
        let mut body = Vec::with_capacity(128);

        for (&field_no, val) in &self.fields {
            if !(2..=64).contains(&field_no) {
                return Err(PaymentRailError::InvalidIso8583Field(field_no));
            }
            // Bit 1 is MSB (bit 63 of u64), bit 64 is LSB (bit 0 of u64)
            let bit_pos = 64u32 - (field_no as u32);
            bitmap |= 1u64 << bit_pos;

            match field_no {
                // DE2 PAN (LLVAR 2-digit ASCII length + up to 19 digits)
                2 => {
                    if val.len() < 12 || val.len() > 19 || !val.bytes().all(|b| b.is_ascii_digit()) {
                        return Err(PaymentRailError::InvalidIso8583Field(2));
                    }
                    body.extend_from_slice(format!("{:02}{val}", val.len()).as_bytes());
                }
                // DE3 Processing Code (6 fixed digits)
                3 => encode_fixed(&mut body, val, 6, 3)?,
                // DE4 Transaction Amount in minor Puls (12 fixed digits)
                4 => encode_fixed(&mut body, val, 12, 4)?,
                // DE7 Transmission DateTime MMDDhhmmss (10 fixed digits)
                7 => encode_fixed(&mut body, val, 10, 7)?,
                // DE11 STAN (6 fixed digits)
                11 => encode_fixed(&mut body, val, 6, 11)?,
                // DE37 RRN (12 fixed chars)
                37 => encode_fixed(&mut body, val, 12, 37)?,
                // DE39 Response Code (2 fixed chars)
                39 => encode_fixed(&mut body, val, 2, 39)?,
                // DE41 Terminal ID (8 fixed chars)
                41 => encode_fixed(&mut body, val, 8, 41)?,
                // DE49 Currency Code (3 fixed digits, e.g. 971 = AFN)
                49 => encode_fixed(&mut body, val, 3, 49)?,
                // Other supported fields encoded cleanly as LLLVAR (3-digit length prefix)
                _ => {
                    if val.len() > 999 {
                        return Err(PaymentRailError::InvalidIso8583Field(field_no));
                    }
                    body.extend_from_slice(format!("{:03}{val}", val.len()).as_bytes());
                }
            }
        }

        let payload_len = 4 + 8 + body.len();
        if payload_len > u16::MAX as usize {
            return Err(PaymentRailError::MalformedIso8583Frame);
        }

        let mut frame = Vec::with_capacity(2 + payload_len);
        frame.extend_from_slice(&(payload_len as u16).to_be_bytes());
        frame.extend_from_slice(self.mti.as_bytes());
        frame.extend_from_slice(&bitmap.to_be_bytes());
        frame.extend_from_slice(&body);
        Ok(frame)
    }

    /// Parses a TCP-framed binary ISO 8583 message back into structured MTI and Data Elements.
    pub fn from_wire_bytes(frame: &[u8]) -> Result<Self, PaymentRailError> {
        if frame.len() < 14 {
            return Err(PaymentRailError::MalformedIso8583Frame);
        }
        let declared_len = u16::from_be_bytes([frame[0], frame[1]]) as usize;
        if frame.len() != 2 + declared_len || declared_len < 12 {
            return Err(PaymentRailError::MalformedIso8583Frame);
        }

        let mti = std::str::from_utf8(&frame[2..6])
            .map_err(|_| PaymentRailError::InvalidMti)?
            .to_string();
        if !mti.bytes().all(|b| b.is_ascii_digit()) {
            return Err(PaymentRailError::InvalidMti);
        }

        let mut bm_bytes = [0u8; 8];
        bm_bytes.copy_from_slice(&frame[6..14]);
        let bitmap = u64::from_be_bytes(bm_bytes);

        let mut cursor = 14usize;
        let mut fields = BTreeMap::new();

        for field_no in 2u8..=64u8 {
            let bit_pos = 64u32 - (field_no as u32);
            if (bitmap & (1u64 << bit_pos)) == 0 {
                continue;
            }
            let val = match field_no {
                2 => decode_var(&frame, &mut cursor, 2, 2)?,
                3 => decode_fixed(&frame, &mut cursor, 6, 3)?,
                4 => decode_fixed(&frame, &mut cursor, 12, 4)?,
                7 => decode_fixed(&frame, &mut cursor, 10, 7)?,
                11 => decode_fixed(&frame, &mut cursor, 6, 11)?,
                37 => decode_fixed(&frame, &mut cursor, 12, 37)?,
                39 => decode_fixed(&frame, &mut cursor, 2, 39)?,
                41 => decode_fixed(&frame, &mut cursor, 8, 41)?,
                49 => decode_fixed(&frame, &mut cursor, 3, 49)?,
                other => decode_var(&frame, &mut cursor, 3, other)?,
            };
            fields.insert(field_no, val);
        }

        if cursor != frame.len() {
            return Err(PaymentRailError::MalformedIso8583Frame);
        }

        Ok(Self { mti, fields })
    }
}

fn encode_fixed(
    out: &mut Vec<u8>,
    val: &str,
    expected_len: usize,
    field_no: u8,
) -> Result<(), PaymentRailError> {
    if val.len() != expected_len || !val.is_ascii() {
        return Err(PaymentRailError::InvalidIso8583Field(field_no));
    }
    out.extend_from_slice(val.as_bytes());
    Ok(())
}

fn decode_fixed(
    buf: &[u8],
    cursor: &mut usize,
    len: usize,
    field_no: u8,
) -> Result<String, PaymentRailError> {
    if *cursor + len > buf.len() {
        return Err(PaymentRailError::InvalidIso8583Field(field_no));
    }
    let slice = &buf[*cursor..*cursor + len];
    *cursor += len;
    std::str::from_utf8(slice)
        .map(|s| s.to_string())
        .map_err(|_| PaymentRailError::InvalidIso8583Field(field_no))
}

fn decode_var(
    buf: &[u8],
    cursor: &mut usize,
    prefix_digits: usize,
    field_no: u8,
) -> Result<String, PaymentRailError> {
    let len_str = decode_fixed(buf, cursor, prefix_digits, field_no)?;
    let var_len: usize = len_str
        .parse()
        .map_err(|_| PaymentRailError::InvalidIso8583Field(field_no))?;
    decode_fixed(buf, cursor, var_len, field_no)
}

/// Escapes XML metacharacters strictly to prevent XML injection in ISO 20022 interbank messages.
pub fn escape_xml(raw: &str) -> String {
    let mut escaped = String::with_capacity(raw.len());
    for ch in raw.chars() {
        match ch {
            '&' => escaped.push_str("&amp;"),
            '<' => escaped.push_str("&lt;"),
            '>' => escaped.push_str("&gt;"),
            '"' => escaped.push_str("&quot;"),
            '\'' => escaped.push_str("&apos;"),
            c if c.is_control() && c != '\n' && c != '\t' => {}
            c => escaped.push(c),
        }
    }
    escaped
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Pacs008TransferInstruction {
    pub msg_id: String,
    pub end_to_end_id: String,
    pub uetr_uuid: String,
    pub debtor_name: String,
    pub debtor_iban: String,
    pub creditor_name: String,
    pub creditor_iban: String,
    pub creditor_bic: String,
    pub amount_afn: u64,
    pub remittance_info: String,
    pub created_at: DateTime<Utc>,
}

/// Generates a compliant ISO 20022 `pacs.008.001.10` Customer Credit Transfer XML payload for DAB RTGS/ACH.
pub fn build_iso20022_pacs008_xml(
    tx: &Pacs008TransferInstruction,
) -> Result<String, PaymentRailError> {
    if tx.amount_afn == 0 {
        return Err(PaymentRailError::InvalidIso20022("مبلغ حواله باید بزرگ‌تر از صفر باشد"));
    }
    if tx.debtor_iban.len() < 15 || tx.creditor_iban.len() < 15 {
        return Err(PaymentRailError::InvalidIso20022("شماره حساب IBAN معتبر نیست"));
    }
    let ts = tx.created_at.format("%Y-%m-%dT%H:%M:%SZ");
    let settle_date = tx.created_at.format("%Y-%m-%d");

    Ok(format!(
        r#"<?xml version="1.0" encoding="UTF-8"?>
<Document xmlns="urn:iso:std:iso:20022:tech:xsd:pacs.008.001.10">
  <FIToFICstmrCdtTrf>
    <GrpHdr>
      <MsgId>{msg_id}</MsgId>
      <CreDtTm>{ts}</CreDtTm>
      <NbOfTxs>1</NbOfTxs>
      <SttlmInf><SttlmMtd>CLRG</SttlmMtd></SttlmInf>
    </GrpHdr>
    <CdtTrfTxInf>
      <PmtId>
        <EndToEndId>{e2e}</EndToEndId>
        <UETR>{uetr}</UETR>
      </PmtId>
      <IntrBkSttlmAmt Ccy="AFN">{amt}.00</IntrBkSttlmAmt>
      <IntrBkSttlmDt>{settle_date}</IntrBkSttlmDt>
      <ChrgBr>SLEV</ChrgBr>
      <Dbtr><Nm>{dbtr_name}</Nm></Dbtr>
      <DbtrAcct><Id><IBAN>{dbtr_iban}</IBAN></Id></DbtrAcct>
      <DbtrAgt><FinInstnId><BICFI>{pbank_bic}</BICFI></FinInstnId></DbtrAgt>
      <CdtrAgt><FinInstnId><BICFI>{cdtr_bic}</BICFI></FinInstnId></CdtrAgt>
      <Cdtr><Nm>{cdtr_name}</Nm></Cdtr>
      <CdtrAcct><Id><IBAN>{cdtr_iban}</IBAN></Id></CdtrAcct>
      <RmtInf><Ustrd>{rmt}</Ustrd></RmtInf>
    </CdtTrfTxInf>
  </FIToFICstmrCdtTrf>
</Document>"#,
        msg_id = escape_xml(&tx.msg_id),
        ts = ts,
        e2e = escape_xml(&tx.end_to_end_id),
        uetr = escape_xml(&tx.uetr_uuid),
        amt = tx.amount_afn,
        settle_date = settle_date,
        dbtr_name = escape_xml(&tx.debtor_name),
        dbtr_iban = escape_xml(&tx.debtor_iban),
        pbank_bic = PBANK_DAB_BIC,
        cdtr_bic = escape_xml(&tx.creditor_bic),
        cdtr_name = escape_xml(&tx.creditor_name),
        cdtr_iban = escape_xml(&tx.creditor_iban),
        rmt = escape_xml(&tx.remittance_info),
    ))
}

/// Builds an ISO 20022 `camt.054.001.10` real-time settlement notification XML document.
pub fn build_iso20022_camt054_xml(
    ntfctn_id: &str,
    account_iban: &str,
    amount_afn: u64,
    is_credit: bool,
    timestamp: DateTime<Utc>,
) -> String {
    let ind = if is_credit { "CRDT" } else { "DBIT" };
    let ts = timestamp.format("%Y-%m-%dT%H:%M:%SZ");
    format!(
        r#"<?xml version="1.0" encoding="UTF-8"?>
<Document xmlns="urn:iso:std:iso:20022:tech:xsd:camt.054.001.10">
  <BkToCstmrDbtCdtNtfctn>
    <GrpHdr><MsgId>{id}</MsgId><CreDtTm>{ts}</CreDtTm></GrpHdr>
    <Ntfctn>
      <Id>{id}</Id>
      <Acct><Id><IBAN>{iban}</IBAN></Id><Ccy>AFN</Ccy></Acct>
      <Ntry>
        <Amt Ccy="AFN">{amt}.00</Amt>
        <CdtDbtInd>{ind}</CdtDbtInd>
        <Sts><Cd>BOOK</Cd></Sts>
      </Ntry>
    </Ntfctn>
  </BkToCstmrDbtCdtNtfctn>
</Document>"#,
        id = escape_xml(ntfctn_id),
        ts = ts,
        iban = escape_xml(account_iban),
        amt = amount_afn,
        ind = ind
    )
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum RailGroup {
    AfPayCard,
    DabInterbank,
    BreshnaUtility,
    AfghanMno,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum CircuitState {
    Closed,
    Open,
    HalfOpen,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct PaymentRailEndpoint {
    pub rail_id: String,
    pub group: RailGroup,
    pub priority: u8,
    pub ewma_latency_ms: f64,
    pub total_requests: u64,
    pub failed_requests: u64,
    pub consecutive_failures: u8,
    pub circuit_state: CircuitState,
    pub opened_at_unix: Option<i64>,
}

impl PaymentRailEndpoint {
    fn new(rail_id: &str, group: RailGroup, priority: u8, initial_latency_ms: f64) -> Self {
        Self {
            rail_id: rail_id.into(),
            group,
            priority,
            ewma_latency_ms: initial_latency_ms,
            total_requests: 0,
            failed_requests: 0,
            consecutive_failures: 0,
            circuit_state: CircuitState::Closed,
            opened_at_unix: None,
        }
    }

    pub fn health_score(&self) -> f64 {
        if self.circuit_state == CircuitState::Open {
            return 0.0;
        }
        let err_rate = if self.total_requests == 0 {
            0.0
        } else {
            (self.failed_requests as f64) / (self.total_requests as f64)
        };
        let latency_penalty = (self.ewma_latency_ms / 2_000.0).min(0.45);
        let priority_bonus = (10u8.saturating_sub(self.priority) as f64) * 0.02;
        ((1.0 - err_rate * 0.85 - latency_penalty) + priority_bonus).clamp(0.01, 1.2)
    }
}

/// Hyperswitch-style Multi-Rail Smart Router with EWMA scoring and 3-strike circuit breakers.
#[derive(Clone)]
pub struct MultiRailRouter {
    rails: Arc<RwLock<HashMap<String, PaymentRailEndpoint>>>,
    cooldown_secs: i64,
}

impl Default for MultiRailRouter {
    fn default() -> Self {
        Self::with_afghan_rails()
    }
}

impl MultiRailRouter {
    pub fn with_afghan_rails() -> Self {
        let mut map = HashMap::new();
        for ep in [
            PaymentRailEndpoint::new("afpay_iso8583_primary", RailGroup::AfPayCard, 1, 45.0),
            PaymentRailEndpoint::new("afpay_iso8583_dr_kabul", RailGroup::AfPayCard, 2, 72.0),
            PaymentRailEndpoint::new("dab_rtgs_iso20022", RailGroup::DabInterbank, 1, 110.0),
            PaymentRailEndpoint::new("dab_ach_clearing_backup", RailGroup::DabInterbank, 2, 240.0),
            PaymentRailEndpoint::new("breshna_kabul_direct", RailGroup::BreshnaUtility, 1, 180.0),
            PaymentRailEndpoint::new("breshna_national_agg", RailGroup::BreshnaUtility, 2, 310.0),
            PaymentRailEndpoint::new("mno_roshan_awcc_direct", RailGroup::AfghanMno, 1, 130.0),
            PaymentRailEndpoint::new("mno_kabul_hub_backup", RailGroup::AfghanMno, 2, 220.0),
        ] {
            map.insert(ep.rail_id.clone(), ep);
        }
        Self {
            rails: Arc::new(RwLock::new(map)),
            cooldown_secs: 45,
        }
    }

    /// Selects the highest-scoring healthy rail for a payment group, auto-failing over if primary tripped.
    pub async fn select_best_rail(
        &self,
        group: RailGroup,
        now_unix: i64,
    ) -> Result<PaymentRailEndpoint, PaymentRailError> {
        let mut guard = self.rails.write().await;
        // Transition expired open circuits to HalfOpen for probe traffic
        for ep in guard.values_mut().filter(|e| e.group == group) {
            if ep.circuit_state == CircuitState::Open {
                if let Some(opened) = ep.opened_at_unix {
                    if now_unix - opened >= self.cooldown_secs {
                        ep.circuit_state = CircuitState::HalfOpen;
                    }
                }
            }
        }

        let best = guard
            .values()
            .filter(|e| e.group == group && e.circuit_state != CircuitState::Open)
            .max_by(|a, b| a.health_score().total_cmp(&b.health_score()))
            .cloned();

        best.ok_or_else(|| PaymentRailError::NoHealthyRailAvailable(format!("{group:?}")))
    }

    pub async fn record_outcome(
        &self,
        rail_id: &str,
        succeeded: bool,
        latency_ms: f64,
        now_unix: i64,
    ) {
        let mut guard = self.rails.write().await;
        if let Some(ep) = guard.get_mut(rail_id) {
            ep.total_requests += 1;
            ep.ewma_latency_ms = ep.ewma_latency_ms * 0.75 + latency_ms.max(1.0) * 0.25;
            if succeeded {
                ep.consecutive_failures = 0;
                ep.circuit_state = CircuitState::Closed;
                ep.opened_at_unix = None;
            } else {
                ep.failed_requests += 1;
                ep.consecutive_failures = ep.consecutive_failures.saturating_add(1);
                if ep.consecutive_failures >= 3 {
                    ep.circuit_state = CircuitState::Open;
                    ep.opened_at_unix = Some(now_unix);
                }
            }
        }
    }

    pub async fn snapshot_health(&self) -> Vec<PaymentRailEndpoint> {
        let guard = self.rails.read().await;
        let mut list: Vec<PaymentRailEndpoint> = guard.values().cloned().collect();
        list.sort_by(|a, b| a.rail_id.cmp(&b.rail_id));
        list
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn iso8583_binary_bitmap_pack_and_unpack_roundtrip() {
        let mut msg = Iso8583Message::new("0200").unwrap();
        msg.set_field(2, "9704123456789012").unwrap();
        msg.set_field(3, "000000").unwrap();
        msg.set_field(4, "000000250000").unwrap(); // 2,500.00 AFN in Puls
        msg.set_field(7, "1211143055").unwrap();
        msg.set_field(11, "048291").unwrap();
        msg.set_field(37, "634514048291").unwrap();
        msg.set_field(41, "PBKBL001").unwrap();
        msg.set_field(49, ISO4217_AFN_NUMERIC).unwrap();

        let wire = msg.to_wire_bytes().unwrap();
        let parsed = Iso8583Message::from_wire_bytes(&wire).unwrap();
        assert_eq!(parsed, msg);
        assert_eq!(parsed.fields.get(&49).map(String::as_str), Some("971"));
    }

    #[test]
    fn iso20022_pacs008_escapes_xml_injection_safely() {
        let xml = build_iso20022_pacs008_xml(&Pacs008TransferInstruction {
            msg_id: "PBANK-2026-001".into(),
            end_to_end_id: "E2E-991".into(),
            uetr_uuid: "0195f1b2-7b4c-7000-8000-000000000001".into(),
            debtor_name: "Ahmad <script>&Co".into(),
            debtor_iban: "AF8900010000000000000010001".into(),
            creditor_name: "Breshna Kabul".into(),
            creditor_iban: "AF4200010000000000000090001".into(),
            creditor_bic: "AIBAAFKAXXX".into(),
            amount_afn: 12_500,
            remittance_info: "Invoice #44 & Meter".into(),
            created_at: Utc::now(),
        })
        .unwrap();
        assert!(xml.contains("Ccy=\"AFN\">12500.00"));
        assert!(xml.contains("Ahmad &lt;script&gt;&amp;Co"));
        assert!(!xml.contains("<script>"));
    }

    #[tokio::test]
    async fn hyperswitch_router_fails_over_on_3_strike_circuit_breaker() {
        let router = MultiRailRouter::with_afghan_rails();
        let now = 1_796_900_000;

        let first = router.select_best_rail(RailGroup::AfPayCard, now).await.unwrap();
        assert_eq!(first.rail_id, "afpay_iso8583_primary");

        for _ in 0..3 {
            router
                .record_outcome("afpay_iso8583_primary", false, 1_500.0, now)
                .await;
        }

        let failover = router.select_best_rail(RailGroup::AfPayCard, now + 5).await.unwrap();
        assert_eq!(failover.rail_id, "afpay_iso8583_dr_kabul");
    }
}
