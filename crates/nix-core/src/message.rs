use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum DeliveryStatus {
    Queued,
    Sent,
    Delivered,
    Read,
    Failed,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct Message {
    pub id: String,
    pub thread_id: String,
    pub sender_id: String,
    pub recipient_id: String,
    pub body: String,
    pub status: DeliveryStatus,
    pub timestamp: DateTime<Utc>,
    pub is_encrypted: bool,
}

impl Message {
    pub fn new(
        id: impl Into<String>,
        thread_id: impl Into<String>,
        sender_id: impl Into<String>,
        recipient_id: impl Into<String>,
        body: impl Into<String>,
    ) -> Self {
        Self {
            id: id.into(),
            thread_id: thread_id.into(),
            sender_id: sender_id.into(),
            recipient_id: recipient_id.into(),
            body: body.into(),
            status: DeliveryStatus::Queued,
            timestamp: Utc::now(),
            is_encrypted: true,
        }
    }
}
