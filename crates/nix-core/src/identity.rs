use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};

/// Sovereign Trust Level (3-Tier Security Model)
#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Serialize, Deserialize, Hash)]
#[serde(rename_all = "snake_case")]
pub enum TrustLevel {
    /// Level 1: Red - Unknown / Unverified Contact
    Unverified = 1,
    /// Level 2: Yellow - Contact request / Indirect peer
    Contact = 2,
    /// Level 3: Green - Cryptographically verified peer with verified fingerprint
    Verified = 3,
}

impl Default for TrustLevel {
    fn default() -> Self {
        TrustLevel::Unverified
    }
}

/// Sovereign Cryptographic Identity
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct Identity {
    pub public_id: String,
    pub display_name: String,
    pub trust_level: TrustLevel,
    pub bio: Option<String>,
    pub created_at: DateTime<Utc>,
    pub is_local_user: bool,
}

impl Identity {
    pub fn new(public_id: impl Into<String>, display_name: impl Into<String>, is_local_user: bool) -> Self {
        Self {
            public_id: public_id.into(),
            display_name: display_name.into(),
            trust_level: if is_local_user { TrustLevel::Verified } else { TrustLevel::Unverified },
            bio: None,
            created_at: Utc::now(),
            is_local_user,
        }
    }

    /// Returns a short human-readable fingerprint (e.g. `nix1a2b...c3d4`)
    pub fn short_fingerprint(&self) -> String {
        if self.public_id.len() <= 16 {
            self.public_id.clone()
        } else {
            format!(
                "{}...{}",
                &self.public_id[..8],
                &self.public_id[self.public_id.len() - 8..]
            )
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_identity_short_fingerprint() {
        let id = Identity::new(
            "nix0123456789abcdef0123456789abcdef",
            "SovereignUser",
            true,
        );
        assert_eq!(id.short_fingerprint(), "nix01234...89abcdef");
        assert_eq!(id.trust_level, TrustLevel::Verified);
    }
}
