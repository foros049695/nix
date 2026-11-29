use nix_core::Result;
use nix_providers::{MediaProvider, MediaSearchResult};
use std::sync::Arc;

pub struct MediaService {
    providers: Vec<Arc<dyn MediaProvider>>,
}

impl Default for MediaService {
    fn default() -> Self {
        Self::new()
    }
}

impl MediaService {
    pub fn new() -> Self {
        Self {
            providers: Vec::new(),
        }
    }

    pub fn register_provider(&mut self, provider: Arc<dyn MediaProvider>) {
        self.providers.push(provider);
    }

    pub async fn search_all(&self, query: &str) -> Result<Vec<MediaSearchResult>> {
        let mut results = Vec::new();
        for p in &self.providers {
            if let Ok(res) = p.search(query).await {
                results.extend(res);
            }
        }
        Ok(results)
    }
}
