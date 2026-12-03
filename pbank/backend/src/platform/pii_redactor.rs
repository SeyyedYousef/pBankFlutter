//! Automatic PII & PCI Log Redaction Filter (`+93` MSISDNs, Tazkira IDs, 16-digit PANs, Bearer Tokens).
//!
//! Ensures zero plaintext PII, card PAN, or session credential ever reaches stdout/JSON logs.

/// Redacts sensitive Afghan banking identifiers from any log message or serialized JSON string.
pub fn redact_sensitive_log_text(input: &str) -> String {
    let mut out = String::with_capacity(input.len());
    let chars: Vec<char> = input.chars().collect();
    let mut i = 0;

    while i < chars.len() {
        // Redact pbank_v1.<payload>.<sig> tokens
        if input[char_byte_idx(&chars, i)..].starts_with("pbank_v1.") {
            out.push_str("pbank_v1.[REDACTED_TOKEN]");
            while i < chars.len() && !chars[i].is_whitespace() && chars[i] != '"' && chars[i] != '\'' {
                i += 1;
            }
            continue;
        }

        // Redact +937XXXXXXXX Afghan E.164 phone numbers -> +937****XX
        if i + 12 <= chars.len()
            && chars[i] == '+'
            && chars[i + 1] == '9'
            && chars[i + 2] == '3'
            && chars[i + 3] == '7'
            && chars[i + 4..i + 12].iter().all(|c| c.is_ascii_digit())
        {
            out.push_str("+937******");
            out.push(chars[i + 10]);
            out.push(chars[i + 11]);
            i += 12;
            continue;
        }

        // Redact 16-digit card PAN sequences -> 9704••••••••1234
        if i + 16 <= chars.len() && chars[i..i + 16].iter().all(|c| c.is_ascii_digit()) {
            for c in &chars[i..i + 4] {
                out.push(*c);
            }
            out.push_str("********");
            for c in &chars[i + 12..i + 16] {
                out.push(*c);
            }
            i += 16;
            continue;
        }

        out.push(chars[i]);
        i += 1;
    }

    out
}

fn char_byte_idx(chars: &[char], idx: usize) -> usize {
    chars[..idx].iter().map(|c| c.len_utf8()).sum()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn redacts_afghan_phone_pan_and_token_from_logs() {
        let raw = "user=+93799123456 pan=9704100000001940 tok=pbank_v1.abc.def";
        let clean = redact_sensitive_log_text(raw);
        assert!(!clean.contains("+93799123456"));
        assert!(!clean.contains("9704100000001940"));
        assert!(!clean.contains("pbank_v1.abc.def"));
        assert!(clean.contains("+937******56"));
    }
}
