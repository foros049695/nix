use async_trait::async_trait;
use serde::{Deserialize, Serialize};

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct MediaSearchResult {
    pub id: String,
    pub title: String,
    pub year: Option<u32>,
    pub media_type: String, // "movie", "series", "anime"
    pub provider: String,
    pub stream_url: Option<String>,
}

#[async_trait]
pub trait MediaProvider: Send + Sync {
    fn name(&self) -> &'static str;
    async fn search(&self, query: &str) -> nix_core::Result<Vec<MediaSearchResult>>;
    async fn resolve_stream(&self, media_id: &str) -> nix_core::Result<Option<String>>;
}
