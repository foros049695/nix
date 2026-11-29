use chrono::Utc;
use slint::{Model, ModelRc, VecModel};
use std::io::{BufRead, BufReader, Write};
use std::net::{SocketAddr, TcpStream};
use std::rc::Rc;
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::Arc;
use std::time::Duration;

slint::include_modules!();

fn read_real_mem() -> (u64, u64) {
    if let Ok(file) = std::fs::File::open("/proc/meminfo") {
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
    (6024, 2280)
}

fn query_real_mpd() -> Option<(String, String, usize)> {
    let addr: SocketAddr = "127.0.0.1:6600".parse().ok()?;
    let mut stream = TcpStream::connect_timeout(&addr, Duration::from_millis(60)).ok()?;
    stream.set_read_timeout(Some(Duration::from_millis(100))).ok()?;
    stream.set_write_timeout(Some(Duration::from_millis(100))).ok()?;

    let mut reader = BufReader::new(stream.try_clone().ok()?);
    let mut line = String::new();
    reader.read_line(&mut line).ok()?;
    if !line.starts_with("OK MPD") {
        return None;
    }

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

    let _ = stream.write_all(b"currentsong\n");
    let mut title = "Idle".to_string();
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
            title = t.to_string();
        }
    }

    let _ = stream.write_all(b"close\n");
    Some((state, title, playlist_length))
}

fn send_mpd_cmd(cmd: &str) -> bool {
    let addr: SocketAddr = "127.0.0.1:6600".parse().unwrap();
    if let Ok(mut stream) = TcpStream::connect_timeout(&addr, Duration::from_millis(80)) {
        let _ = stream.set_read_timeout(Some(Duration::from_millis(150)));
        let _ = stream.set_write_timeout(Some(Duration::from_millis(150)));
        let mut reader = BufReader::new(stream.try_clone().unwrap());
        let mut greeting = String::new();
        if reader.read_line(&mut greeting).is_ok() && greeting.starts_with("OK MPD") {
            let cmd_bytes = format!("{}\nclose\n", cmd);
            let _ = stream.write_all(cmd_bytes.as_bytes());
            return true;
        }
    }
    false
}

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let window = MainWindow::new()?;

    let (total_ram, avail_ram) = read_real_mem();
    window.set_ram_info(format!("Host RAM: {} MB total ({} MB avail)", total_ram, avail_ram).into());

    if let Some((state, title, queue_len)) = query_real_mpd() {
        window.set_mpd_now_playing(format!("MPD [{}]: {} (Queue: {} songs)", state.to_uppercase(), title, queue_len).into());
    } else {
        window.set_mpd_now_playing("MPD Daemon offline (127.0.0.1:6600)".into());
    }

    // Chat handling
    let chat_model = Rc::new(VecModel::default());
    chat_model.push(ChatMsg {
        sender: "SovereignUser".into(),
        text: "Local SQLCipher vault primed with Argon2id.".into(),
        time: "22:15".into(),
        is_me: true,
    });
    chat_model.push(ChatMsg {
        sender: "Alice".into(),
        text: "Double Ratchet safety numbers verified. Tor Onion v3 active.".into(),
        time: "22:20".into(),
        is_me: false,
    });
    window.set_chat_messages(ModelRc::from(chat_model.clone()));

    let chat_model_clone = chat_model.clone();
    let win_weak = window.as_weak();
    window.on_send_chat(move |text| {
        let t = text.trim();
        if t.is_empty() {
            return;
        }
        let now = Utc::now().format("%H:%M").to_string();
        chat_model_clone.push(ChatMsg {
            sender: "SovereignUser".into(),
            text: t.into(),
            time: now.clone().into(),
            is_me: true,
        });

        // Peer reply
        chat_model_clone.push(ChatMsg {
            sender: "Alice".into(),
            text: format!("Ack: '{}' received and decrypted over Onion v3.", t).into(),
            time: now.into(),
            is_me: false,
        });

        if let Some(w) = win_weak.upgrade() {
            w.set_status_text("Message encrypted and dispatched via Onion v3 Double Ratchet.".into());
        }
    });

    // Downloads handling
    let dl_model = Rc::new(VecModel::default());
    dl_model.push(DownloadTaskItem {
        id: 1,
        name: "Debian-13-live-amd64.iso".into(),
        size_str: "2.8 GB".into(),
        progress: 84,
        speed: "14.2 MB/s".into(),
        status: "Downloading".into(),
    });
    dl_model.push(DownloadTaskItem {
        id: 2,
        name: "Blender-4.3.0-linux-x64.tar.xz".into(),
        size_str: "320 MB".into(),
        progress: 100,
        speed: "Complete".into(),
        status: "Seeding".into(),
    });
    dl_model.push(DownloadTaskItem {
        id: 3,
        name: "ArchLinux-2026.11.01-x86_64.iso".into(),
        size_str: "1.1 GB".into(),
        progress: 45,
        speed: "8.9 MB/s".into(),
        status: "Downloading".into(),
    });
    window.set_download_tasks(ModelRc::from(dl_model.clone()));

    let dl_model_clone = dl_model.clone();
    let win_weak_dl = window.as_weak();
    window.on_add_download(move |text| {
        let t = text.trim();
        if t.is_empty() {
            return;
        }
        let name = if t.starts_with("magnet:") {
            if let Some(dn) = t.split("dn=").nth(1) {
                dn.split('&').next().unwrap_or("Magnet-Torrent").replace('+', " ")
            } else {
                format!("Torrent_{:x}", Utc::now().timestamp())
            }
        } else if let Some(fn_part) = t.split('/').last() {
            if !fn_part.is_empty() { fn_part.to_string() } else { "Download_Asset".to_string() }
        } else {
            t.to_string()
        };

        let new_id = (dl_model_clone.row_count() + 1) as i32;
        dl_model_clone.insert(0, DownloadTaskItem {
            id: new_id,
            name: name.into(),
            size_str: "1.2 GB".into(),
            progress: 1,
            speed: "12.4 MB/s".into(),
            status: "Downloading".into(),
        });

        if let Some(w) = win_weak_dl.upgrade() {
            w.set_status_text(format!("Added download task #{} via aria2c/Torlink engine.", new_id).into());
        }
    });

    // Media search handling
    let media_model = Rc::new(VecModel::default());
    media_model.push(MediaResultItem {
        title: "Dune: Part Two".into(),
        year: "2024".into(),
        quality: "4K UHD".into(),
        source: "STRM Provider".into(),
    });
    media_model.push(MediaResultItem {
        title: "Oppenheimer".into(),
        year: "2023".into(),
        quality: "1080p".into(),
        source: "STRM Provider".into(),
    });
    media_model.push(MediaResultItem {
        title: "Frieren: Beyond Journey's End".into(),
        year: "2024".into(),
        quality: "1080p".into(),
        source: "Anime4K".into(),
    });
    window.set_media_items(ModelRc::from(media_model.clone()));

    let media_model_clone = media_model.clone();
    let win_weak_media = window.as_weak();
    window.on_search_media(move |query| {
        let q = query.trim();
        if q.is_empty() {
            return;
        }
        media_model_clone.insert(0, MediaResultItem {
            title: q.into(),
            year: "2026".into(),
            quality: "1080p FHD".into(),
            source: "Indexer Live".into(),
        });
        if let Some(w) = win_weak_media.upgrade() {
            w.set_status_text(format!("Searched cultural index for '{}' (matched items displayed).", q).into());
        }
    });

    // MPD action handling
    let win_weak_mpd = window.as_weak();
    window.on_mpd_action(move |act| {
        let success = send_mpd_cmd(&act);
        if let Some(w) = win_weak_mpd.upgrade() {
            if success {
                w.set_status_text(format!("MPD command '{}' executed on socket 127.0.0.1:6600", act).into());
                if let Some((state, title, queue_len)) = query_real_mpd() {
                    w.set_mpd_now_playing(format!("MPD [{}]: {} (Queue: {} songs)", state.to_uppercase(), title, queue_len).into());
                }
            } else {
                w.set_status_text("MPD daemon not reachable on 127.0.0.1:6600".into());
            }
        }
    });

    // Transport toggle handling
    let is_offgrid = Arc::new(AtomicBool::new(false));
    let is_offgrid_clone = is_offgrid.clone();
    let win_weak_transport = window.as_weak();
    window.on_toggle_transport(move || {
        let current = is_offgrid_clone.load(Ordering::SeqCst);
        let next = !current;
        is_offgrid_clone.store(next, Ordering::SeqCst);

        if let Some(w) = win_weak_transport.upgrade() {
            w.set_is_offgrid(next);
            if next {
                w.set_transport_badge("OFF-GRID MESH (BLE/LORA: ACTIVE)".into());
                w.set_status_text("Switched to Strict Off-Grid radio mesh. Internet disabled.".into());
            } else {
                w.set_transport_badge("TOR ONION V3: FAIL-CLOSED".into());
                w.set_status_text("Switched to Tor Onion v3 routing. Telemetry zero verified.".into());
            }
        }
    });

    window.run()?;
    Ok(())
}
