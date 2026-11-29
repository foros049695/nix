#![allow(dead_code)]

use std::fs;
use std::io::{BufRead, BufReader, Write};
use std::net::{SocketAddr, TcpStream};
use std::path::Path;
use std::time::Duration;

#[derive(Debug, Clone)]
pub struct RealSystemStats {
    pub total_ram_mb: u64,
    pub avail_ram_mb: u64,
    pub kernel_release: String,
    pub tor_active: bool,
    pub mpd_info: Option<RealMpdInfo>,
    pub aria2_active: bool,
    pub library_item_count: usize,
    pub download_file_count: usize,
}

#[derive(Debug, Clone)]
pub struct RealMpdInfo {
    pub state: String,
    pub title: Option<String>,
    pub artist: Option<String>,
    pub playlist_length: usize,
}

impl RealSystemStats {
    pub fn probe(data_dir: &Path) -> Self {
        let (total_ram_mb, avail_ram_mb) = Self::read_meminfo();
        let kernel_release = Self::read_kernel();
        let tor_active = Self::check_tcp("127.0.0.1:9050", Duration::from_millis(50))
            || Self::check_tcp("127.0.0.1:9150", Duration::from_millis(50));
        let mpd_info = Self::query_mpd();
        let aria2_active = Self::check_tcp("127.0.0.1:6800", Duration::from_millis(50));
        let library_item_count = Self::count_files(&data_dir.join("library"));
        let download_file_count = Self::count_files(&data_dir.join("downloads"));

        Self {
            total_ram_mb,
            avail_ram_mb,
            kernel_release,
            tor_active,
            mpd_info,
            aria2_active,
            library_item_count,
            download_file_count,
        }
    }

    fn read_meminfo() -> (u64, u64) {
        if let Ok(file) = fs::File::open("/proc/meminfo") {
            let reader = BufReader::new(file);
            let mut total = 0;
            let mut avail = 0;
            for line in reader.lines().flatten() {
                if line.starts_with("MemTotal:") {
                    let parts: Vec<&str> = line.split_whitespace().collect();
                    if parts.len() >= 2 {
                        total = parts[1].parse::<u64>().unwrap_or(0) / 1024;
                    }
                } else if line.starts_with("MemAvailable:") {
                    let parts: Vec<&str> = line.split_whitespace().collect();
                    if parts.len() >= 2 {
                        avail = parts[1].parse::<u64>().unwrap_or(0) / 1024;
                    }
                }
            }
            if total > 0 {
                return (total, avail);
            }
        }
        (0, 0)
    }

    fn read_kernel() -> String {
        fs::read_to_string("/proc/sys/kernel/osrelease")
            .unwrap_or_else(|_| "Linux".into())
            .trim()
            .to_string()
    }

    fn check_tcp(addr_str: &str, timeout: Duration) -> bool {
        if let Ok(addr) = addr_str.parse::<SocketAddr>() {
            TcpStream::connect_timeout(&addr, timeout).is_ok()
        } else {
            false
        }
    }

    fn query_mpd() -> Option<RealMpdInfo> {
        let addr: SocketAddr = "127.0.0.1:6600".parse().ok()?;
        let mut stream = TcpStream::connect_timeout(&addr, Duration::from_millis(60)).ok()?;
        stream.set_read_timeout(Some(Duration::from_millis(100))).ok()?;
        stream.set_write_timeout(Some(Duration::from_millis(100))).ok()?;

        let mut reader = BufReader::new(stream.try_clone().ok()?);
        let mut line = String::new();
        // Read greeting line "OK MPD x.y.z"
        reader.read_line(&mut line).ok()?;
        if !line.starts_with("OK MPD") {
            return None;
        }

        // Query status
        let _ = stream.write_all(b"status\n");
        let mut state = "stop".to_string();
        let mut playlist_length = 0;
        loop {
            line.clear();
            if reader.read_line(&mut line).is_err() || line.is_empty() {
                break;
            }
            let trimmed = line.trim();
            if trimmed == "OK" || trimmed.starts_with("ACK") {
                break;
            }
            if let Some(s) = trimmed.strip_prefix("state: ") {
                state = s.to_string();
            } else if let Some(pl) = trimmed.strip_prefix("playlistlength: ") {
                playlist_length = pl.parse().unwrap_or(0);
            }
        }

        // Query currentsong
        let _ = stream.write_all(b"currentsong\n");
        let mut title = None;
        let mut artist = None;
        loop {
            line.clear();
            if reader.read_line(&mut line).is_err() || line.is_empty() {
                break;
            }
            let trimmed = line.trim();
            if trimmed == "OK" || trimmed.starts_with("ACK") {
                break;
            }
            if let Some(t) = trimmed.strip_prefix("Title: ") {
                title = Some(t.to_string());
            } else if let Some(a) = trimmed.strip_prefix("Artist: ") {
                artist = Some(a.to_string());
            }
        }

        let _ = stream.write_all(b"close\n");

        Some(RealMpdInfo {
            state,
            title,
            artist,
            playlist_length,
        })
    }

    pub fn send_mpd_command(cmd: &str) -> Option<()> {
        let addr: SocketAddr = "127.0.0.1:6600".parse().ok()?;
        let mut stream = TcpStream::connect_timeout(&addr, Duration::from_millis(80)).ok()?;
        stream.set_read_timeout(Some(Duration::from_millis(150))).ok()?;
        stream.set_write_timeout(Some(Duration::from_millis(150))).ok()?;

        let mut reader = BufReader::new(stream.try_clone().ok()?);
        let mut greeting = String::new();
        reader.read_line(&mut greeting).ok()?;
        if !greeting.starts_with("OK MPD") {
            return None;
        }

        let cmd_bytes = format!("{}\nclose\n", cmd);
        let _ = stream.write_all(cmd_bytes.as_bytes());
        Some(())
    }

    fn count_files(dir: &Path) -> usize {
        if !dir.exists() {
            return 0;
        }
        fs::read_dir(dir)
            .map(|entries| entries.flatten().count())
            .unwrap_or(0)
    }
}
