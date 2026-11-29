use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum DownloadEngine {
    Aria2c,
    YtDlp,
    Spotdl,
    DirectHttp,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum TaskStatus {
    Queued,
    Downloading,
    Paused,
    Completed,
    Failed,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct DownloadTask {
    pub id: String,
    pub name: String,
    pub source_url: String,
    pub destination_path: String,
    pub engine: DownloadEngine,
    pub status: TaskStatus,
    pub total_bytes: u64,
    pub downloaded_bytes: u64,
    pub speed_bytes_per_sec: u64,
    pub created_at: DateTime<Utc>,
}

impl DownloadTask {
    pub fn new(
        id: impl Into<String>,
        name: impl Into<String>,
        source_url: impl Into<String>,
        destination_path: impl Into<String>,
        engine: DownloadEngine,
    ) -> Self {
        Self {
            id: id.into(),
            name: name.into(),
            source_url: source_url.into(),
            destination_path: destination_path.into(),
            engine,
            status: TaskStatus::Queued,
            total_bytes: 0,
            downloaded_bytes: 0,
            speed_bytes_per_sec: 0,
            created_at: Utc::now(),
        }
    }

    pub fn progress_percentage(&self) -> f32 {
        if self.total_bytes == 0 {
            0.0
        } else {
            (self.downloaded_bytes as f32 / self.total_bytes as f32) * 100.0
        }
    }

    pub fn eta_seconds(&self) -> Option<u64> {
        if self.speed_bytes_per_sec == 0 || self.downloaded_bytes >= self.total_bytes {
            None
        } else {
            let remaining = self.total_bytes - self.downloaded_bytes;
            Some(remaining / self.speed_bytes_per_sec)
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_task_eta() {
        let mut task = DownloadTask::new("1", "test.iso", "http://example.com/test.iso", "/tmp/test.iso", DownloadEngine::Aria2c);
        task.total_bytes = 100_000_000;
        task.downloaded_bytes = 50_000_000;
        task.speed_bytes_per_sec = 10_000_000;
        assert_eq!(task.eta_seconds(), Some(5));
        assert_eq!(task.progress_percentage(), 50.0);
    }
}
