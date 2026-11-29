use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};

/// ComicInfo.xml metadata standard specification
#[derive(Debug, Clone, Serialize, Deserialize, Default)]
pub struct ComicInfo {
    pub title: Option<String>,
    pub series: Option<String>,
    pub number: Option<String>,
    pub volume: Option<u32>,
    pub summary: Option<String>,
    pub writer: Option<String>,
    pub penciller: Option<String>,
    pub year: Option<u32>,
    pub page_count: Option<u32>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct BookSeries {
    pub id: String,
    pub title: String,
    pub author: Option<String>,
    pub description: Option<String>,
    pub cover_path: Option<String>,
    pub total_volumes: u32,
    pub read_volumes: u32,
    pub created_at: DateTime<Utc>,
}

impl BookSeries {
    pub fn new(id: impl Into<String>, title: impl Into<String>, total_volumes: u32) -> Self {
        Self {
            id: id.into(),
            title: title.into(),
            author: None,
            description: None,
            cover_path: None,
            total_volumes,
            read_volumes: 0,
            created_at: Utc::now(),
        }
    }

    pub fn progress_percentage(&self) -> f32 {
        if self.total_volumes == 0 {
            0.0
        } else {
            (self.read_volumes as f32 / self.total_volumes as f32) * 100.0
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_series_progress() {
        let mut series = BookSeries::new("op", "One Piece", 108);
        series.read_volumes = 54;
        assert_eq!(series.progress_percentage(), 50.0);
    }
}
