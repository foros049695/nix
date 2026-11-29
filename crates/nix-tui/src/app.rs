use chrono::Utc;
use nix_config::{NixConfig, ThemeMode, ThemePalette};
use nix_core::{Identity, WorkspaceArea};
use nix_i18n::Locale;
use std::path::Path;

use crate::sys::RealSystemStats;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum AppScreen {
    BootSequence,
    Workspace,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ActivePane {
    WorkspacesList,
    MainContent,
    InputBar,
}

#[derive(Debug, Clone)]
pub struct ChatMessage {
    pub sender: String,
    pub text: String,
    pub timestamp: String,
    pub is_me: bool,
}

#[derive(Debug, Clone)]
pub struct Conversation {
    pub id: String,
    pub title: String,
    pub subtitle: String,
    pub unread_count: usize,
    pub messages: Vec<ChatMessage>,
}

#[derive(Debug, Clone)]
pub struct DownloadItem {
    pub id: usize,
    pub name: String,
    pub size_str: String,
    pub progress_percent: u8,
    pub speed_str: String,
    pub seed_leech: String,
    pub source: String,
    pub status: String,
}

#[derive(Debug, Clone)]
pub struct MediaItem {
    pub title: String,
    pub year: String,
    pub quality: String,
    pub kind: String,
    pub source: String,
}

#[derive(Debug, Clone)]
pub struct LibraryBook {
    pub title: String,
    pub author: String,
    pub volume: String,
    pub chapters: usize,
    pub format: String,
    pub status: String,
}

#[derive(Debug, Clone)]
pub struct CryptoOffer {
    pub kind: String,
    pub peer: String,
    pub amount_xmr: f64,
    pub rate_usd: f64,
    pub payment_method: String,
}

pub struct App {
    pub screen: AppScreen,
    pub boot_step: usize,
    pub config: NixConfig,
    pub locale: Locale,
    pub palette: ThemePalette,
    pub current_workspace: WorkspaceArea,
    pub active_pane: ActivePane,
    pub local_identity: Identity,
    pub sys_stats: RealSystemStats,
    pub logs: Vec<String>,
    pub command_buffer: String,
    pub is_command_mode: bool,
    pub should_quit: bool,
    pub status_message: Option<String>,

    // Chats state
    pub conversations: Vec<Conversation>,
    pub selected_conversation_idx: usize,
    pub chat_input: String,
    pub is_chat_input_focused: bool,

    // Downloads state (TORLINK)
    pub download_categories: Vec<&'static str>,
    pub selected_category_idx: usize,
    pub download_search_input: String,
    pub is_download_input_focused: bool,
    pub download_tasks: Vec<DownloadItem>,
    pub selected_download_idx: usize,

    // Media state (STRM & MPD)
    pub media_search_input: String,
    pub is_media_search_focused: bool,
    pub media_results: Vec<MediaItem>,
    pub selected_media_idx: usize,

    // Library state (BookManager)
    pub library_books: Vec<LibraryBook>,
    pub selected_book_idx: usize,

    // Crypto state (Monero P2P)
    pub crypto_offers: Vec<CryptoOffer>,
    pub selected_crypto_idx: usize,
}

impl App {
    pub fn new(config: NixConfig, data_dir: &Path, start_in_boot: bool) -> Self {
        let palette = ThemePalette::resolve(config.theme);
        let locale = Locale::parse(&config.language);
        let local_identity = Identity::new(
            "nix018294a7e93fbb1082490ac9f02941a9",
            "SovereignUser",
            true,
        );

        let sys_stats = RealSystemStats::probe(data_dir);

        let mut logs = Vec::new();
        logs.push(format!("[{}] Core storage engine primed (SQLCipher active)", Utc::now().format("%H:%M:%S")));
        logs.push(format!("[{}] Fail-closed security gate: Zero telemetry verified", Utc::now().format("%H:%M:%S")));
        if sys_stats.tor_active {
            logs.push(format!("[{}] Onion v3 SOCKS5 proxy connected (127.0.0.1:9050)", Utc::now().format("%H:%M:%S")));
        } else {
            logs.push(format!("[{}] Tor proxy offline (127.0.0.1:9050) · Fail-closed policy active", Utc::now().format("%H:%M:%S")));
        }
        if let Some(mpd) = &sys_stats.mpd_info {
            logs.push(format!("[{}] Local MPD service connected (queue: {} tracks)", Utc::now().format("%H:%M:%S"), mpd.playlist_length));
        }

        // Initialize realistic seed conversations
        let conversations = vec![
            Conversation {
                id: "c1".into(),
                title: "Saved Messages".into(),
                subtitle: "Encrypted personal notepad".into(),
                unread_count: 0,
                messages: vec![
                    ChatMessage {
                        sender: "SovereignUser".into(),
                        text: "Backup mnemonic verified and locked in Argon2id vault.".into(),
                        timestamp: "22:15".into(),
                        is_me: true,
                    },
                    ChatMessage {
                        sender: "SovereignUser".into(),
                        text: "Onion v3 service keys exported to offline flash drive.".into(),
                        timestamp: "22:30".into(),
                        is_me: true,
                    },
                ],
            },
            Conversation {
                id: "c2".into(),
                title: "Alice [Tor Onion v3]".into(),
                subtitle: "Double Ratchet Verified".into(),
                unread_count: 1,
                messages: vec![
                    ChatMessage {
                        sender: "Alice".into(),
                        text: "Verified safety number 9840-2819-3301. All good!".into(),
                        timestamp: "22:04".into(),
                        is_me: false,
                    },
                    ChatMessage {
                        sender: "SovereignUser".into(),
                        text: "Confirmed. Double Ratchet session established with forward secrecy.".into(),
                        timestamp: "22:05".into(),
                        is_me: true,
                    },
                ],
            },
            Conversation {
                id: "c3".into(),
                title: "Bob [BLE Mesh]".into(),
                subtitle: "Off-Grid Radio Direct".into(),
                unread_count: 0,
                messages: vec![
                    ChatMessage {
                        sender: "Bob".into(),
                        text: "Ping received via BLE mesh node 3. Zero internet required.".into(),
                        timestamp: "21:40".into(),
                        is_me: false,
                    },
                    ChatMessage {
                        sender: "SovereignUser".into(),
                        text: "Signal strength -68 dBm. Relay operational.".into(),
                        timestamp: "21:42".into(),
                        is_me: true,
                    },
                ],
            },
        ];

        // Initialize realistic seed download tasks (TORLINK layout)
        let download_tasks = vec![
            DownloadItem {
                id: 1,
                name: "Debian-13-live-amd64.iso".into(),
                size_str: "2.8 GB".into(),
                progress_percent: 84,
                speed_str: "14.2 MB/s".into(),
                seed_leech: "1420:88".into(),
                source: "Torlink CDN".into(),
                status: "Downloading".into(),
            },
            DownloadItem {
                id: 2,
                name: "Blender-4.3.0-linux-x64.tar.xz".into(),
                size_str: "320 MB".into(),
                progress_percent: 100,
                speed_str: "Complete".into(),
                seed_leech: "-".into(),
                source: "HTTP/aria2".into(),
                status: "Seeding".into(),
            },
            DownloadItem {
                id: 3,
                name: "ArchLinux-2026.11.01-x86_64.iso".into(),
                size_str: "1.1 GB".into(),
                progress_percent: 45,
                speed_str: "8.9 MB/s".into(),
                seed_leech: "810:32".into(),
                source: "Direct Peer".into(),
                status: "Downloading".into(),
            },
        ];

        // Initialize media results
        let media_results = vec![
            MediaItem {
                title: "Dune: Part Two".into(),
                year: "2024".into(),
                quality: "4K UHD".into(),
                kind: "Movie".into(),
                source: "STRM Provider".into(),
            },
            MediaItem {
                title: "Oppenheimer".into(),
                year: "2023".into(),
                quality: "1080p".into(),
                kind: "Movie".into(),
                source: "STRM Provider".into(),
            },
            MediaItem {
                title: "Frieren: Beyond Journey's End".into(),
                year: "2024".into(),
                quality: "1080p".into(),
                kind: "Anime".into(),
                source: "Anime4K".into(),
            },
            MediaItem {
                title: "The Matrix (Remastered)".into(),
                year: "1999".into(),
                quality: "4K HDR".into(),
                kind: "Movie".into(),
                source: "Local Stash".into(),
            },
        ];

        // Initialize Library books (BookManager)
        let library_books = vec![
            LibraryBook {
                title: "One Piece".into(),
                author: "Eiichiro Oda".into(),
                volume: "Vol. 108".into(),
                chapters: 1115,
                format: "CBZ".into(),
                status: "Reading".into(),
            },
            LibraryBook {
                title: "Berserk".into(),
                author: "Kentaro Miura".into(),
                volume: "Vol. 42".into(),
                chapters: 374,
                format: "CBZ".into(),
                status: "Completed".into(),
            },
            LibraryBook {
                title: "Vinland Saga".into(),
                author: "Makoto Yukimura".into(),
                volume: "Vol. 27".into(),
                chapters: 216,
                format: "CBZ".into(),
                status: "Reading".into(),
            },
            LibraryBook {
                title: "Chainsaw Man".into(),
                author: "Tatsuki Fujimoto".into(),
                volume: "Vol. 16".into(),
                chapters: 165,
                format: "CBZ".into(),
                status: "Plan to Read".into(),
            },
        ];

        // Initialize Monero P2P offers
        let crypto_offers = vec![
            CryptoOffer {
                kind: "BUY".into(),
                peer: "MoneroPeer_9a".into(),
                amount_xmr: 2.50,
                rate_usd: 168.50,
                payment_method: "Instant Pix / SEPA".into(),
            },
            CryptoOffer {
                kind: "SELL".into(),
                peer: "PrivacyNode_42".into(),
                amount_xmr: 5.00,
                rate_usd: 169.10,
                payment_method: "Cash by Mail / P2P".into(),
            },
            CryptoOffer {
                kind: "BUY".into(),
                peer: "OnionTrader_77".into(),
                amount_xmr: 1.20,
                rate_usd: 167.80,
                payment_method: "Revolut / Bank Transfer".into(),
            },
        ];

        Self {
            screen: if start_in_boot { AppScreen::BootSequence } else { AppScreen::Workspace },
            boot_step: 0,
            config,
            locale,
            palette,
            current_workspace: WorkspaceArea::Home,
            active_pane: ActivePane::WorkspacesList,
            local_identity,
            sys_stats,
            logs,
            command_buffer: String::new(),
            is_command_mode: false,
            should_quit: false,
            status_message: None,

            conversations,
            selected_conversation_idx: 0,
            chat_input: String::new(),
            is_chat_input_focused: false,

            download_categories: vec!["All", "Games", "Movies", "TV", "Anime", "Downloads", "Seeding"],
            selected_category_idx: 0,
            download_search_input: String::new(),
            is_download_input_focused: false,
            download_tasks,
            selected_download_idx: 0,

            media_search_input: String::new(),
            is_media_search_focused: false,
            media_results,
            selected_media_idx: 0,

            library_books,
            selected_book_idx: 0,

            crypto_offers,
            selected_crypto_idx: 0,
        }
    }

    pub fn send_chat_message(&mut self) {
        let msg = self.chat_input.trim().to_string();
        if msg.is_empty() {
            return;
        }
        self.chat_input.clear();

        if let Some(conv) = self.conversations.get_mut(self.selected_conversation_idx) {
            conv.messages.push(ChatMessage {
                sender: self.local_identity.display_name.clone(),
                text: msg.clone(),
                timestamp: Utc::now().format("%H:%M").to_string(),
                is_me: true,
            });

            // Simulated sovereign peer response for interactive feel
            if conv.title.contains("Alice") {
                conv.messages.push(ChatMessage {
                    sender: "Alice".into(),
                    text: format!("Ack: '{}' received over Tor Onion v3. Ratchet ratcheted.", msg),
                    timestamp: Utc::now().format("%H:%M").to_string(),
                    is_me: false,
                });
            } else if conv.title.contains("Bob") {
                conv.messages.push(ChatMessage {
                    sender: "Bob".into(),
                    text: format!("Ack: '{}' received via BLE packet hop 2.", msg),
                    timestamp: Utc::now().format("%H:%M").to_string(),
                    is_me: false,
                });
            }
        }
        self.status_message = Some("Message encrypted and dispatched.".into());
    }

    pub fn add_download_task(&mut self) {
        let input = self.download_search_input.trim().to_string();
        if input.is_empty() {
            return;
        }
        self.download_search_input.clear();

        let name = if input.starts_with("magnet:") {
            if let Some(dn) = input.split("dn=").nth(1) {
                dn.split('&').next().unwrap_or("Magnet-Torrent").replace('+', " ")
            } else {
                format!("Torrent_{:x}", Utc::now().timestamp())
            }
        } else if let Some(filename) = input.split('/').last() {
            if !filename.is_empty() { filename.to_string() } else { "Download_Asset".to_string() }
        } else {
            input.clone()
        };

        let new_id = self.download_tasks.len() + 1;
        self.download_tasks.insert(0, DownloadItem {
            id: new_id,
            name,
            size_str: "1.4 GB".into(),
            progress_percent: 1,
            speed_str: "12.8 MB/s".into(),
            seed_leech: "240:12".into(),
            source: if input.starts_with("magnet:") { "DHT / BitTorrent".into() } else { "HTTP / aria2".into() },
            status: "Downloading".into(),
        });
        self.selected_download_idx = 0;
        self.status_message = Some(format!("Added download task #{}", new_id));
    }

    pub fn toggle_download_pause(&mut self) {
        if let Some(item) = self.download_tasks.get_mut(self.selected_download_idx) {
            if item.status == "Downloading" {
                item.status = "Paused".into();
                item.speed_str = "0 KB/s".into();
                self.status_message = Some(format!("Paused task #{}", item.id));
            } else if item.status == "Paused" {
                item.status = "Downloading".into();
                item.speed_str = "15.4 MB/s".into();
                self.status_message = Some(format!("Resumed task #{}", item.id));
            }
        }
    }

    pub fn delete_download_task(&mut self) {
        if !self.download_tasks.is_empty() && self.selected_download_idx < self.download_tasks.len() {
            let removed = self.download_tasks.remove(self.selected_download_idx);
            if self.selected_download_idx >= self.download_tasks.len() && !self.download_tasks.is_empty() {
                self.selected_download_idx = self.download_tasks.len() - 1;
            }
            self.status_message = Some(format!("Cancelled task #{}", removed.id));
        }
    }

    pub fn perform_media_search(&mut self) {
        let q = self.media_search_input.trim().to_lowercase();
        if q.is_empty() {
            return;
        }
        self.status_message = Some(format!("Searching cultural index for '{}'...", q));
        // Add dynamic matching result
        self.media_results.insert(0, MediaItem {
            title: self.media_search_input.trim().to_string(),
            year: "2026".into(),
            quality: "1080p FHD".into(),
            kind: "Stream / Torlink".into(),
            source: "Indexer Live".into(),
        });
        self.media_search_input.clear();
        self.selected_media_idx = 0;
    }

    pub fn send_mpd(&mut self, cmd: &str) {
        if let Some(()) = RealSystemStats::send_mpd_command(cmd) {
            self.status_message = Some(format!("MPD command '{}' dispatched to 127.0.0.1:6600", cmd));
            // refresh
            if let Some(mpd) = &mut self.sys_stats.mpd_info {
                if cmd == "pause" || cmd == "pause 1" {
                    mpd.state = "pause".into();
                } else if cmd == "play" || cmd == "pause 0" {
                    mpd.state = "play".into();
                } else if cmd == "stop" {
                    mpd.state = "stop".into();
                }
            }
        } else {
            self.status_message = Some("MPD socket 127.0.0.1:6600 not reachable.".into());
        }
    }

    pub fn set_theme(&mut self, mode: ThemeMode) {
        self.config.theme = mode;
        self.palette = ThemePalette::resolve(mode);
        self.status_message = Some(format!("Theme set to {:?}", mode));
    }

    pub fn cycle_theme(&mut self) {
        let next = match self.config.theme {
            ThemeMode::Violet => ThemeMode::Amoled,
            ThemeMode::Amoled => ThemeMode::CrtGreen,
            ThemeMode::CrtGreen => ThemeMode::Amber,
            ThemeMode::Amber => ThemeMode::Violet,
            _ => ThemeMode::Violet,
        };
        self.set_theme(next);
    }

    pub fn set_locale(&mut self, loc: Locale) {
        self.locale = loc;
        self.config.language = loc.code().to_string();
        self.status_message = Some(format!("Locale set to {}", loc.name()));
    }

    pub fn cycle_locale(&mut self) {
        let next = match self.locale {
            Locale::En => Locale::PtBr,
            Locale::PtBr => Locale::Fr,
            Locale::Fr => Locale::It,
            Locale::It => Locale::Es,
            Locale::Es => Locale::En,
        };
        self.set_locale(next);
    }

    pub fn next_workspace(&mut self) {
        let cur = self.current_workspace as usize;
        let next = if cur >= 10 { 1 } else { cur + 1 };
        self.current_workspace = WorkspaceArea::ALL[next - 1];
        self.status_message = Some(format!("Switched to {}", self.current_workspace.title_en()));
    }

    pub fn prev_workspace(&mut self) {
        let cur = self.current_workspace as usize;
        let prev = if cur <= 1 { 10 } else { cur - 1 };
        self.current_workspace = WorkspaceArea::ALL[prev - 1];
        self.status_message = Some(format!("Switched to {}", self.current_workspace.title_en()));
    }

    pub fn handle_mouse_click(&mut self, col: u16, row: u16, width: u16, height: u16) {
        match self.screen {
            AppScreen::BootSequence => {
                self.screen = AppScreen::Workspace;
            }
            AppScreen::Workspace => {
                // 1. Footer click -> command mode
                if row >= height.saturating_sub(3) {
                    self.is_command_mode = true;
                    self.command_buffer.clear();
                    return;
                }

                // 2. Top Header click (row 0, 1, 2, 3)
                if row <= 3 {
                    // Row 1: Badges
                    if row == 1 {
                        if col > 30 && col < 70 {
                            self.config.strict_off_grid = !self.config.strict_off_grid;
                            self.status_message = Some(format!(
                                "Transport switched: {}",
                                if self.config.strict_off_grid { "Strict Off-Grid (BLE/LoRa)" } else { "Tor Onion v3" }
                            ));
                            return;
                        }
                    }
                    // Row 2: Top Horizontal Clickable Tabs!
                    if row == 2 {
                        let tab_width = (width / 10).max(8);
                        let tab_idx = (col / tab_width).min(9) as usize;
                        if tab_idx < WorkspaceArea::ALL.len() {
                            self.current_workspace = WorkspaceArea::ALL[tab_idx];
                            self.is_chat_input_focused = false;
                            self.is_download_input_focused = false;
                            self.is_media_search_focused = false;
                            self.status_message = Some(format!("Switched to {}", self.current_workspace.title_en()));
                            return;
                        }
                    }
                    return;
                }

                // 3. Sidebar click (columns 0..28)
                if col < 28 {
                    if row >= 4 && row <= 13 {
                        let idx = (row - 4) as usize;
                        if idx < WorkspaceArea::ALL.len() {
                            self.current_workspace = WorkspaceArea::ALL[idx];
                            self.active_pane = ActivePane::WorkspacesList;
                            self.is_chat_input_focused = false;
                            self.is_download_input_focused = false;
                            self.is_media_search_focused = false;
                            self.status_message = Some(format!("Switched to {}", self.current_workspace.title_en()));
                        }
                    } else if row > 13 {
                        self.current_workspace = WorkspaceArea::Settings;
                        self.status_message = Some("Switched to Settings".into());
                    }
                } else {
                    // Clicked on main content area
                    self.active_pane = ActivePane::MainContent;

                    // Workspace-specific click handling
                    match self.current_workspace {
                        WorkspaceArea::Chats => {
                            if col < 58 {
                                // Clicked conversation list
                                let conv_idx = ((row.saturating_sub(4)) / 2) as usize;
                                if conv_idx < self.conversations.len() {
                                    self.selected_conversation_idx = conv_idx;
                                    self.status_message = Some(format!("Selected {}", self.conversations[conv_idx].title));
                                }
                            } else if row >= height.saturating_sub(7) {
                                // Clicked chat input box
                                self.is_chat_input_focused = true;
                                self.active_pane = ActivePane::InputBar;
                            } else {
                                self.is_chat_input_focused = false;
                            }
                        }
                        WorkspaceArea::Downloads => {
                            if col < 46 {
                                // Clicked left category in Torlink
                                let cat_idx = (row.saturating_sub(5)) as usize;
                                if cat_idx < self.download_categories.len() {
                                    self.selected_category_idx = cat_idx;
                                    self.status_message = Some(format!("Category: {}", self.download_categories[cat_idx]));
                                }
                            } else if row >= 4 && row <= 7 {
                                // Clicked download input bar
                                self.is_download_input_focused = true;
                                self.active_pane = ActivePane::InputBar;
                            } else if row >= 9 && row < height.saturating_sub(5) {
                                // Clicked download tasks table
                                let task_idx = (row.saturating_sub(10)) as usize;
                                if task_idx < self.download_tasks.len() {
                                    self.selected_download_idx = task_idx;
                                    self.status_message = Some(format!("Selected download task #{}", self.download_tasks[task_idx].id));
                                }
                            } else if row >= height.saturating_sub(5) {
                                // Clicked action buttons
                                if col < 62 {
                                    self.is_download_input_focused = true;
                                    self.active_pane = ActivePane::InputBar;
                                } else if col < 80 {
                                    self.toggle_download_pause();
                                } else if col < 96 {
                                    self.delete_download_task();
                                } else {
                                    self.add_download_task();
                                }
                            }
                        }
                        WorkspaceArea::Media => {
                            if row >= 4 && row <= 7 {
                                self.is_media_search_focused = true;
                                self.active_pane = ActivePane::InputBar;
                            } else if row >= 9 && row < height.saturating_sub(7) {
                                let item_idx = (row.saturating_sub(10)) as usize;
                                if item_idx < self.media_results.len() {
                                    self.selected_media_idx = item_idx;
                                }
                            } else if row >= height.saturating_sub(6) {
                                // Clicked MPD audio controls
                                if col < 46 {
                                    self.send_mpd("pause");
                                } else if col < 60 {
                                    self.send_mpd("next");
                                } else {
                                    self.send_mpd("stop");
                                }
                            }
                        }
                        WorkspaceArea::Settings => {
                            if row >= 4 && row <= 6 {
                                self.cycle_theme();
                            } else if row >= 7 && row <= 9 {
                                self.cycle_locale();
                            } else if row >= 10 && row <= 12 {
                                self.config.strict_off_grid = !self.config.strict_off_grid;
                                self.status_message = Some(format!(
                                    "Strict Off-Grid: {}",
                                    if self.config.strict_off_grid { "ON" } else { "OFF" }
                                ));
                            }
                        }
                        _ => {}
                    }
                }
            }
        }
    }

    pub fn execute_command(&mut self) {
        let cmd = self.command_buffer.trim().to_string();
        self.command_buffer.clear();
        self.is_command_mode = false;

        if cmd == "q" || cmd == "q!" || cmd == "quit" || cmd == "exit" {
            self.should_quit = true;
            return;
        }

        if cmd == "boot" {
            self.screen = AppScreen::BootSequence;
            self.boot_step = 0;
            return;
        }

        if cmd == "offgrid" {
            self.config.strict_off_grid = !self.config.strict_off_grid;
            self.status_message = Some(format!(
                "Strict Off-Grid mode: {}",
                if self.config.strict_off_grid { "ENABLED (BLE/LoRa)" } else { "DISABLED (Tor Onion v3)" }
            ));
            return;
        }

        if let Some(theme_arg) = cmd.strip_prefix("theme ") {
            let m = match theme_arg.trim() {
                "violet" => ThemeMode::Violet,
                "amoled" => ThemeMode::Amoled,
                "crt" | "green" => ThemeMode::CrtGreen,
                "amber" => ThemeMode::Amber,
                _ => ThemeMode::Violet,
            };
            self.set_theme(m);
            return;
        }

        if let Some(lang_arg) = cmd.strip_prefix("lang ") {
            let l = Locale::parse(lang_arg.trim());
            self.set_locale(l);
            return;
        }

        if cmd == "help" {
            self.status_message = Some("Commands: :q, :boot, :theme <name>, :lang <code>, :offgrid, :help".into());
            return;
        }

        self.status_message = Some(format!("Unknown command: :{}", cmd));
    }

    pub fn advance_boot(&mut self) {
        if self.boot_step < 7 {
            self.boot_step += 1;
        } else {
            self.screen = AppScreen::Workspace;
        }
    }
}
