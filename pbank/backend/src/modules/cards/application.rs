//! White Card Application Service: AfPay 9704 Linking, Instant Freeze/Unfreeze & DAB Limit Guardrails.

use serde::{Deserialize, Serialize};
use uuid::Uuid;

use crate::modules::cards::domain::{
    WhiteCardColor, WhiteCardError, WhiteCardStatus, validate_and_detect_white_card,
    validate_card_pin,
};

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct WhiteCardProfile {
    pub card_id: Uuid,
    pub masked_pan: String,
    pub factory_color: WhiteCardColor,
    pub status: WhiteCardStatus,
    pub daily_pos_limit_afn: u64,
    pub daily_atm_limit_afn: u64,
    pub online_ecom_enabled: bool,
}

pub struct WhiteCardApplicationService;

impl WhiteCardApplicationService {
    pub fn link_white_card(pan_raw: &str, pin: &str) -> Result<WhiteCardProfile, WhiteCardError> {
        let (last4, color) = validate_and_detect_white_card(pan_raw)?;
        validate_card_pin(pin)?;
        Ok(WhiteCardProfile {
            card_id: Uuid::now_v7(),
            masked_pan: format!("9704 •••• •••• {last4}"),
            factory_color: color,
            status: WhiteCardStatus::Active,
            daily_pos_limit_afn: 100_000,
            daily_atm_limit_afn: 50_000,
            online_ecom_enabled: true,
        })
    }

    pub fn set_freeze_state(
        card: &mut WhiteCardProfile,
        freeze: bool,
    ) -> Result<WhiteCardStatus, WhiteCardError> {
        if card.status == WhiteCardStatus::BlockedPermanent {
            return Err(WhiteCardError::CardPermanentlyBlocked);
        }
        card.status = if freeze {
            WhiteCardStatus::Frozen
        } else {
            WhiteCardStatus::Active
        };
        Ok(card.status)
    }
}
