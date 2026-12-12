//! Layer 2: FAPI 2.0 (RFC 9449 DPoP Proof-of-Possession), OIDC Claims & Back-Office RBAC Engine.
//!
//! Provides bank-grade identity and access security modeled after Ory / Keycloak FAPI 2.0:
//! - RFC 7638 canonical JWK SHA-256 thumbprint (`jkt`) computation for EC P-256 keys.
//! - RFC 9449 DPoP (`Demonstration of Proof-of-Possession`) compact JWS (`ES256`) verification
//!   binding every access token (`ath`) to the caller's hardware private key, HTTP method (`htm`),
//!   canonical URI (`htu`), freshness window (`iat`), and single-use `jti` anti-replay cache.
//! - Strict Role-Based Access Control (`PBankRole`) + MFA-verified Back-Office Admin Authorizer
//!   (`pbank_adm_v1.<claims_b64url>.<hmac_sha256_hex>`) with constant-time signature checks.

use std::collections::HashMap;
use std::sync::Arc;

use axum::http::{HeaderMap, StatusCode};
use base64::Engine;
use base64::engine::general_purpose::URL_SAFE_NO_PAD;
use chrono::Utc;
use hmac::{Hmac, Mac};
use p256::ecdsa::signature::Verifier;
use p256::ecdsa::{Signature, VerifyingKey};
use serde::{Deserialize, Serialize};
use sha2::{Digest, Sha256};
use subtle::ConstantTimeEq;
use thiserror::Error;
use tokio::sync::RwLock;
use uuid::Uuid;

type HmacSha256 = Hmac<Sha256>;

/// Maximum allowed clock skew for RFC 9449 DPoP proof timestamps (±60 seconds).
pub const DPOP_MAX_SKEW_SECS: i64 = 60;

/// Strict RBAC roles separating customer mobile sessions from Back-Office operations.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum PBankRole {
    Customer,
    SupportAgent,
    ComplianceOfficer,
    OpsAdmin,
    SuperAdmin,
}

impl PBankRole {
    pub fn can_review_kyc(self) -> bool {
        matches!(self, Self::ComplianceOfficer | Self::SuperAdmin)
    }

    pub fn can_freeze_account(self) -> bool {
        matches!(
            self,
            Self::ComplianceOfficer | Self::OpsAdmin | Self::SuperAdmin
        )
    }

    pub fn can_edit_decision_tables(self) -> bool {
        matches!(self, Self::OpsAdmin | Self::SuperAdmin)
    }

    pub fn can_view_operations(self) -> bool {
        matches!(
            self,
            Self::SupportAgent | Self::ComplianceOfficer | Self::OpsAdmin | Self::SuperAdmin
        )
    }

    pub fn can_manage_support_tickets(self) -> bool {
        matches!(
            self,
            Self::SupportAgent | Self::OpsAdmin | Self::SuperAdmin
        )
    }
}

#[derive(Debug, Error, PartialEq, Eq)]
pub enum FapiIamError {
    #[error("قالب اثبات DPoP (RFC 9449) معتبر نیست")]
    MalformedDpopProof,
    #[error("الگوریتم امضای DPoP باید ES256 و نوع آن dpop+jwt باشد")]
    UnsupportedDpopAlgorithm,
    #[error("کلید عمومی EC P-256 درون DPoP نامعتبر است")]
    InvalidEcJwk,
    #[error("امضای رمزنگاری DPoP با کلید عمومی مطابقت ندارد")]
    InvalidDpopSignature,
    #[error("متد یا آدرس درخواست با DPoP مطابقت ندارد")]
    MethodOrUriMismatch,
    #[error("زمان صدور DPoP خارج از پنجره مجاز است")]
    StaleDpopTimestamp,
    #[error("هش توکن دسترسی (ath) با DPoP مطابقت ندارد")]
    AccessTokenHashMismatch,
    #[error("اثر انگشت کلید DPoP (jkt) با نشست متصل مطابقت ندارد")]
    ThumbprintBindingMismatch,
    #[error("شناسه یکتای DPoP (jti) قبلاً استفاده شده است — حمله بازپخش رد شد")]
    ReplayedDpopJti,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct EcP256Jwk {
    pub kty: String,
    pub crv: String,
    pub x: String,
    pub y: String,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct DpopHeader {
    pub typ: String,
    pub alg: String,
    pub jwk: EcP256Jwk,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct DpopClaims {
    pub jti: String,
    pub htm: String,
    pub htu: String,
    pub iat: i64,
    #[serde(default)]
    pub ath: Option<String>,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct VerifiedDpopProof {
    pub jkt_thumbprint: String,
    pub jti: String,
    pub iat: i64,
}

/// Computes the RFC 7638 canonical JWK SHA-256 thumbprint (`jkt`) for an EC P-256 key.
pub fn compute_ec_jwk_thumbprint(jwk: &EcP256Jwk) -> Result<String, FapiIamError> {
    if jwk.kty != "EC" || jwk.crv != "P-256" || jwk.x.is_empty() || jwk.y.is_empty() {
        return Err(FapiIamError::InvalidEcJwk);
    }
    // RFC 7638 Section 3.2: members strictly ordered lexicographically with no whitespace.
    let canonical = format!(
        r#"{{"crv":"{}","kty":"{}","x":"{}","y":"{}"}}"#,
        jwk.crv, jwk.kty, jwk.x, jwk.y
    );
    let digest = Sha256::digest(canonical.as_bytes());
    Ok(URL_SAFE_NO_PAD.encode(digest))
}

/// Computes RFC 9449 `ath` (base64url-encoded SHA-256 of the ASCII access token).
pub fn compute_access_token_ath(access_token: &str) -> String {
    let digest = Sha256::digest(access_token.as_bytes());
    URL_SAFE_NO_PAD.encode(digest)
}

/// Strips query strings and fragments from a URI to produce RFC 9449 canonical `htu`.
pub fn normalize_htu(uri: &str) -> &str {
    let without_fragment = uri.split('#').next().unwrap_or(uri);
    without_fragment.split('?').next().unwrap_or(without_fragment)
}

/// Anti-replay store for FAPI 2.0 DPoP `jti` values.
#[derive(Clone, Default)]
pub struct FapiDpopVerifier {
    seen_jti: Arc<RwLock<HashMap<String, i64>>>,
}

impl FapiDpopVerifier {
    pub fn new() -> Self {
        Self::default()
    }

    /// Mathematically verifies an RFC 9449 DPoP proof (`ES256` over EC P-256) and binds it
    /// to HTTP method, URI, access token hash (`ath`), optional expected `cnf.jkt`, and `jti` uniqueness.
    pub async fn verify_proof(
        &self,
        dpop_jwt: &str,
        expected_method: &str,
        expected_uri: &str,
        access_token: Option<&str>,
        expected_jkt: Option<&str>,
        now_unix: i64,
    ) -> Result<VerifiedDpopProof, FapiIamError> {
        let parts: Vec<&str> = dpop_jwt.trim().split('.').collect();
        if parts.len() != 3 {
            return Err(FapiIamError::MalformedDpopProof);
        }

        let header_bytes = URL_SAFE_NO_PAD
            .decode(parts[0])
            .map_err(|_| FapiIamError::MalformedDpopProof)?;
        let header: DpopHeader =
            serde_json::from_slice(&header_bytes).map_err(|_| FapiIamError::MalformedDpopProof)?;

        if !header.typ.eq_ignore_ascii_case("dpop+jwt") || header.alg != "ES256" {
            return Err(FapiIamError::UnsupportedDpopAlgorithm);
        }

        let x_bytes = URL_SAFE_NO_PAD
            .decode(&header.jwk.x)
            .map_err(|_| FapiIamError::InvalidEcJwk)?;
        let y_bytes = URL_SAFE_NO_PAD
            .decode(&header.jwk.y)
            .map_err(|_| FapiIamError::InvalidEcJwk)?;
        if x_bytes.len() != 32 || y_bytes.len() != 32 {
            return Err(FapiIamError::InvalidEcJwk);
        }

        let mut sec1 = Vec::with_capacity(65);
        sec1.push(0x04);
        sec1.extend_from_slice(&x_bytes);
        sec1.extend_from_slice(&y_bytes);
        let verifying_key =
            VerifyingKey::from_sec1_bytes(&sec1).map_err(|_| FapiIamError::InvalidEcJwk)?;

        let sig_bytes = URL_SAFE_NO_PAD
            .decode(parts[2])
            .map_err(|_| FapiIamError::InvalidDpopSignature)?;
        if sig_bytes.len() != 64 {
            return Err(FapiIamError::InvalidDpopSignature);
        }
        let raw_sig =
            Signature::from_slice(&sig_bytes).map_err(|_| FapiIamError::InvalidDpopSignature)?;
        let normalized_sig = raw_sig.normalize_s().unwrap_or(raw_sig);

        let signing_input = format!("{}.{}", parts[0], parts[1]);
        verifying_key
            .verify(signing_input.as_bytes(), &normalized_sig)
            .map_err(|_| FapiIamError::InvalidDpopSignature)?;

        let claims_bytes = URL_SAFE_NO_PAD
            .decode(parts[1])
            .map_err(|_| FapiIamError::MalformedDpopProof)?;
        let claims: DpopClaims =
            serde_json::from_slice(&claims_bytes).map_err(|_| FapiIamError::MalformedDpopProof)?;

        if claims.jti.trim().is_empty() || claims.jti.len() > 128 {
            return Err(FapiIamError::MalformedDpopProof);
        }
        if !claims.htm.eq_ignore_ascii_case(expected_method)
            || normalize_htu(&claims.htu) != normalize_htu(expected_uri)
        {
            return Err(FapiIamError::MethodOrUriMismatch);
        }
        if (now_unix - claims.iat).abs() > DPOP_MAX_SKEW_SECS {
            return Err(FapiIamError::StaleDpopTimestamp);
        }

        if let Some(tok) = access_token {
            let expected_ath = compute_access_token_ath(tok);
            let provided_ath = claims.ath.as_deref().unwrap_or("");
            if provided_ath.as_bytes().ct_eq(expected_ath.as_bytes()).unwrap_u8() != 1 {
                return Err(FapiIamError::AccessTokenHashMismatch);
            }
        }

        let jkt = compute_ec_jwk_thumbprint(&header.jwk)?;
        if let Some(bound_jkt) = expected_jkt {
            if jkt.as_bytes().ct_eq(bound_jkt.as_bytes()).unwrap_u8() != 1 {
                return Err(FapiIamError::ThumbprintBindingMismatch);
            }
        }

        // Atomic single-use jti replay guard
        let mut cache = self.seen_jti.write().await;
        if cache.len() > 16_384 {
            cache.retain(|_, exp| *exp > now_unix);
        }
        if let Some(&exp) = cache.get(&claims.jti) {
            if exp > now_unix {
                return Err(FapiIamError::ReplayedDpopJti);
            }
        }
        cache.insert(claims.jti.clone(), now_unix + DPOP_MAX_SKEW_SECS * 2);

        Ok(VerifiedDpopProof {
            jkt_thumbprint: jkt,
            jti: claims.jti,
            iat: claims.iat,
        })
    }
}

/// Authenticated Back-Office administrator principal extracted from signed admin token.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct AdminPrincipal {
    pub admin_id: Uuid,
    pub email: String,
    pub role: PBankRole,
    pub mfa_verified: bool,
    pub exp_unix: i64,
}

/// Server-side Back-Office RBAC & MFA token signer/verifier (`PBANK_ADMIN_API_SECRET`).
#[derive(Clone)]
pub struct AdminAuthorizer {
    secret: Arc<Vec<u8>>,
}

impl AdminAuthorizer {
    pub fn new(secret: Vec<u8>) -> Self {
        Self {
            secret: Arc::new(secret),
        }
    }

    pub fn from_env() -> Self {
        let app_env = std::env::var("APP_ENV").unwrap_or_else(|_| "development".into());
        let raw = match std::env::var("PBANK_ADMIN_API_SECRET") {
            Ok(v) if v.trim().len() >= 32 => v,
            _ if app_env.eq_ignore_ascii_case("production") => {
                panic!(
                    "FATAL: PBANK_ADMIN_API_SECRET must be explicitly configured with >= 32 bytes in production"
                );
            }
            _ => "pbank-kabul-dev-backoffice-admin-hmac-secret-32b".into(),
        };
        Self::new(raw.into_bytes())
    }

    pub fn issue_admin_token(&self, principal: &AdminPrincipal) -> String {
        let json_bytes = serde_json::to_vec(principal).expect("admin claims serialize");
        let payload_b64 = URL_SAFE_NO_PAD.encode(&json_bytes);
        let mut mac = HmacSha256::new_from_slice(&self.secret).expect("valid HMAC key");
        mac.update(b"pbank_adm_v1.");
        mac.update(payload_b64.as_bytes());
        let sig_hex = hex::encode(mac.finalize().into_bytes());
        format!("pbank_adm_v1.{payload_b64}.{sig_hex}")
    }

    pub fn verify_admin_token(&self, token: &str) -> Result<AdminPrincipal, &'static str> {
        let parts: Vec<&str> = token.trim().split('.').collect();
        if parts.len() != 3 || parts[0] != "pbank_adm_v1" {
            return Err("ساختار توکن مدیریت پی‌بانک معتبر نیست");
        }
        let sig_bytes = hex::decode(parts[2]).map_err(|_| "امضای توکن مدیریت نامعتبر است")?;
        let mut mac = HmacSha256::new_from_slice(&self.secret).expect("valid HMAC key");
        mac.update(b"pbank_adm_v1.");
        mac.update(parts[1].as_bytes());
        mac.verify_slice(&sig_bytes)
            .map_err(|_| "امضای توکن مدیریت نامعتبر یا دست‌کاری شده است")?;

        let json_bytes = URL_SAFE_NO_PAD
            .decode(parts[1])
            .map_err(|_| "محتوای توکن مدیریت قابل خواندن نیست")?;
        let principal: AdminPrincipal =
            serde_json::from_slice(&json_bytes).map_err(|_| "اطلاعات توکن مدیریت نامعتبر است")?;

        if Utc::now().timestamp() > principal.exp_unix {
            return Err("توکن مدیریت منقضی شده است");
        }
        if !principal.mfa_verified {
            return Err("تایید دو مرحله‌ای سخت‌افزاری (MFA) برای عملیات مدیریت الزامی است");
        }
        if principal.role == PBankRole::Customer {
            return Err("حساب مشتری اجازه دسترسی به بخش مدیریت بانک را ندارد");
        }
        Ok(principal)
    }

    pub fn authorize_headers(
        &self,
        headers: &HeaderMap,
        predicate: fn(PBankRole) -> bool,
    ) -> Result<AdminPrincipal, (StatusCode, &'static str)> {
        let raw = headers
            .get("X-PBank-Admin-Token")
            .or_else(|| headers.get(axum::http::header::AUTHORIZATION))
            .and_then(|v| v.to_str().ok())
            .ok_or((
                StatusCode::UNAUTHORIZED,
                "توکن احراز هویت بخش مدیریت ارسال نشده است",
            ))?;
        let token = raw
            .strip_prefix("Bearer ")
            .or_else(|| raw.strip_prefix("bearer "))
            .unwrap_or(raw);
        let principal = self
            .verify_admin_token(token)
            .map_err(|msg| (StatusCode::UNAUTHORIZED, msg))?;
        if !predicate(principal.role) {
            return Err((
                StatusCode::FORBIDDEN,
                "نقش سازمانی شما مجوز انجام این عملیات بانکی را ندارد",
            ));
        }
        Ok(principal)
    }
}

#[cfg(test)]
mod tests {
    use p256::ecdsa::SigningKey;
    use p256::ecdsa::signature::Signer;

    use super::*;

    fn build_signed_dpop(
        signing_key: &SigningKey,
        jti: &str,
        htm: &str,
        htu: &str,
        iat: i64,
        access_token: Option<&str>,
    ) -> (String, String) {
        let encoded = signing_key.verifying_key().to_encoded_point(false);
        let x = URL_SAFE_NO_PAD.encode(encoded.x().expect("x"));
        let y = URL_SAFE_NO_PAD.encode(encoded.y().expect("y"));
        let jwk = EcP256Jwk {
            kty: "EC".into(),
            crv: "P-256".into(),
            x,
            y,
        };
        let jkt = compute_ec_jwk_thumbprint(&jwk).unwrap();
        let header = DpopHeader {
            typ: "dpop+jwt".into(),
            alg: "ES256".into(),
            jwk,
        };
        let claims = DpopClaims {
            jti: jti.into(),
            htm: htm.into(),
            htu: htu.into(),
            iat,
            ath: access_token.map(compute_access_token_ath),
        };
        let h_b64 = URL_SAFE_NO_PAD.encode(serde_json::to_vec(&header).unwrap());
        let c_b64 = URL_SAFE_NO_PAD.encode(serde_json::to_vec(&claims).unwrap());
        let input = format!("{h_b64}.{c_b64}");
        let sig: Signature = signing_key.sign(input.as_bytes());
        let s_b64 = URL_SAFE_NO_PAD.encode(sig.to_bytes());
        (format!("{input}.{s_b64}"), jkt)
    }

    #[tokio::test]
    async fn verifies_fapi2_dpop_proof_and_blocks_replay_and_token_swap() {
        let verifier = FapiDpopVerifier::new();
        let key = SigningKey::from_bytes((&[0x33u8; 32]).into()).unwrap();
        let now = 1_796_900_000_i64;
        let token = "pbank_v1.payload.signature";

        let (proof, jkt) = build_signed_dpop(
            &key,
            "jti-fapi-001",
            "POST",
            "https://api.pbank.af/v1/transfers",
            now,
            Some(token),
        );

        let verified = verifier
            .verify_proof(
                &proof,
                "POST",
                "https://api.pbank.af/v1/transfers?mode=fast",
                Some(token),
                Some(&jkt),
                now,
            )
            .await
            .unwrap();
        assert_eq!(verified.jkt_thumbprint, jkt);

        // Replaying the exact same DPoP jti must fail unconditionally
        assert_eq!(
            verifier
                .verify_proof(
                    &proof,
                    "POST",
                    "https://api.pbank.af/v1/transfers",
                    Some(token),
                    Some(&jkt),
                    now,
                )
                .await,
            Err(FapiIamError::ReplayedDpopJti)
        );

        // Swapping the access token must fail ath binding
        let (proof2, _) = build_signed_dpop(
            &key,
            "jti-fapi-002",
            "POST",
            "https://api.pbank.af/v1/transfers",
            now,
            Some(token),
        );
        assert_eq!(
            verifier
                .verify_proof(
                    &proof2,
                    "POST",
                    "https://api.pbank.af/v1/transfers",
                    Some("pbank_v1.stolen.other"),
                    Some(&jkt),
                    now,
                )
                .await,
            Err(FapiIamError::AccessTokenHashMismatch)
        );
    }

    #[test]
    fn enforces_backoffice_rbac_and_mfa_requirement() {
        let auth = AdminAuthorizer::new(b"test-admin-secret-at-least-32-bytes-long".to_vec());
        let compliance = AdminPrincipal {
            admin_id: Uuid::now_v7(),
            email: "mlro@pbank.af".into(),
            role: PBankRole::ComplianceOfficer,
            mfa_verified: true,
            exp_unix: Utc::now().timestamp() + 600,
        };
        let token = auth.issue_admin_token(&compliance);
        let parsed = auth.verify_admin_token(&token).unwrap();
        assert!(parsed.role.can_review_kyc());
        assert!(!parsed.role.can_edit_decision_tables());

        // Without MFA, admin token must be rejected
        let no_mfa = AdminPrincipal {
            mfa_verified: false,
            ..compliance
        };
        let no_mfa_token = auth.issue_admin_token(&no_mfa);
        assert!(auth.verify_admin_token(&no_mfa_token).is_err());
    }
}
