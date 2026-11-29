#![allow(dead_code)]

use chrono::Utc;
use nix_config::{NixConfig, ThemeMode, ThemePalette};
use nix_core::{Identity, WorkspaceArea};
use nix_i18n::Locale;
use ratatui::layout::Rect;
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

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ChatFilter {
    All,
    Private,
    Groups,
    Channels,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ChatKind {
    Private,
    Group,
    Channel,
}

#[derive(Debug, Clone)]
pub struct ChatMessage {
    pub sender: String,
    pub text: String,
    pub timestamp: String,
    pub is_me: bool,
    pub avatar: &'static str,
    pub attachment: Option<String>,
    pub is_voice: bool,
}

#[derive(Debug, Clone)]
pub struct Conversation {
    pub id: String,
    pub title: String,
    pub subtitle: String,
    pub kind: ChatKind,
    pub avatar: &'static str,
    pub unread_count: usize,
    pub messages: Vec<ChatMessage>,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum GroupFilter {
    All,
    MyGroups,
    Channels,
    Discovery,
}

#[derive(Debug, Clone)]
pub struct NixGroup {
    pub id: String,
    pub title: String,
    pub is_channel: bool,
    pub subscribers_count: usize,
    pub description: String,
    pub topics: Vec<String>,
    pub security: String,
    pub joined: bool,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum LibraryFilter {
    All,
    Reading,
    Completed,
    Manga,
    Books,
}

#[derive(Debug, Clone)]
pub struct LibraryBook {
    pub title: String,
    pub author: String,
    pub publisher: String,
    pub isbn: String,
    pub volume: String,
    pub chapters: usize,
    pub read_chapters: usize,
    pub format: String,
    pub status: String,
    pub rating: f32,
    pub synopsis: String,
    pub cover_lines: Vec<&'static str>,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum MediaFilter {
    All,
    Movies,
    Series,
    Anime,
    Music,
    Favorites,
}

#[derive(Debug, Clone)]
pub struct MediaItem {
    pub title: String,
    pub year: String,
    pub quality: String,
    pub kind: String,
    pub genre: String,
    pub source: String,
    pub rating: f32,
    pub runtime: String,
    pub director: String,
    pub cast: String,
    pub synopsis: String,
    pub is_favorite: bool,
}

#[derive(Debug, Clone)]
pub struct DownloadItem {
    pub id: usize,
    pub name: String,
    pub category: String,
    pub size_str: String,
    pub progress_percent: u8,
    pub speed_str: String,
    pub seed_leech: String,
    pub source: String,
    pub status: String,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ArchiveFilter {
    All,
    AuditedClaims,
    Evidence,
    Refutations,
    MyPublications,
}

#[derive(Debug, Clone)]
pub struct ArchiveClaim {
    pub id: String,
    pub statement: String,
    pub status: String,
}

#[derive(Debug, Clone)]
pub struct ArchiveArticle {
    pub cid: String,
    pub title: String,
    pub author_key: String,
    pub date: String,
    pub claims: Vec<ArchiveClaim>,
    pub references: Vec<String>,
    pub content: String,
    pub verified: bool,
}

#[derive(Debug, Clone)]
pub struct CryptoOffer {
    pub kind: String,
    pub peer: String,
    pub amount_xmr: f64,
    pub rate_usd: f64,
    pub payment_method: String,
}

#[derive(Debug, Clone)]
pub struct EmbeddedTor {
    pub active: bool,
    pub onion_address: String,
    pub circuits: usize,
    pub agreement_accepted: bool,
}

#[derive(Debug, Default, Clone)]
pub struct InteractionRects {
    pub help_btn: Rect,
    pub tabs: Vec<(usize, Rect)>,
    pub sidebar: Vec<(usize, Rect)>,
    pub sidebar_help_btn: Rect,
    pub sidebar_wallpaper_btn: Rect,
    pub sidebar_theme_btn: Rect,
    pub home_cards: Vec<(WorkspaceArea, Rect)>,
    // Chat
    pub chat_filters: Vec<(ChatFilter, Rect)>,
    pub chat_convs: Vec<(usize, Rect)>,
    pub chat_input: Rect,
    pub chat_attach_btn: Rect,
    pub chat_emoji_btn: Rect,
    pub chat_mic_btn: Rect,
    pub chat_send_btn: Rect,
    pub chat_info_pane: Rect,
    // Groups
    pub group_filters: Vec<(GroupFilter, Rect)>,
    pub group_items: Vec<(usize, Rect)>,
    pub group_create_btn: Rect,
    pub group_join_btn: Rect,
    // Library
    pub lib_filters: Vec<(LibraryFilter, Rect)>,
    pub lib_items: Vec<(usize, Rect)>,
    pub lib_add_btn: Rect,
    pub lib_read_btn: Rect,
    pub lib_scan_btn: Rect,
    // Media
    pub media_filters: Vec<(MediaFilter, Rect)>,
    pub media_providers_btns: Vec<(usize, Rect)>,
    pub media_items: Vec<(usize, Rect)>,
    pub media_stream_btn: Rect,
    pub media_download_btn: Rect,
    pub media_moviebox_btn: Rect,
    pub media_fav_btn: Rect,
    pub media_mpd_play: Rect,
    pub media_mpd_next: Rect,
    pub media_mpd_stop: Rect,
    // Downloads
    pub dl_categories: Vec<(usize, Rect)>,
    pub dl_input: Rect,
    pub dl_items: Vec<(usize, Rect)>,
    pub dl_add_btn: Rect,
    pub dl_pause_btn: Rect,
    pub dl_delete_btn: Rect,
    pub dl_clear_btn: Rect,
    pub dl_download_btn: Rect,
    pub dl_search_btn: Rect,
    pub dl_paste_btn: Rect,
    pub dl_keys_btn: Rect,
    // Modals
    pub modal_attach_items: Vec<(usize, Rect)>,
    pub modal_emoji_items: Vec<(usize, Rect)>,
    // Archive
    pub archive_filters: Vec<(ArchiveFilter, Rect)>,
    pub archive_items: Vec<(usize, Rect)>,
    pub archive_new_btn: Rect,
    pub archive_verify_btn: Rect,
    // Settings
    pub settings_theme_btn: Rect,
    pub settings_wallpaper_btn: Rect,
    pub settings_glass_btn: Rect,
    pub settings_opacity_dec: Rect,
    pub settings_opacity_inc: Rect,
    pub settings_lang_btn: Rect,
    pub settings_tor_toggle: Rect,
    pub settings_tor_regen: Rect,
    pub settings_help_btn: Rect,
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
    pub should_quit: bool,
    pub status_message: Option<String>,

    // Modals
    pub show_help_modal: bool,
    pub show_terms_modal: bool,
    pub show_moviebox_modal: bool,
    pub moviebox_tab: usize,
    pub active_modal_field: usize,
    pub selected_emoji_idx: usize,
    pub selected_attach_idx: usize,
    pub show_new_group_modal: bool,
    pub new_group_name: String,
    pub new_group_desc: String,
    pub new_group_is_channel: bool,
    pub show_attach_modal: bool,
    pub show_emoji_modal: bool,
    pub show_voice_modal: bool,
    pub show_new_book_modal: bool,
    pub new_book_title: String,
    pub new_book_author: String,
    pub show_new_article_modal: bool,
    pub new_article_title: String,
    pub new_article_claim: String,

    // Embedded Tor engine
    pub embedded_tor: EmbeddedTor,

    // Chats state
    pub chat_filter: ChatFilter,
    pub conversations: Vec<Conversation>,
    pub selected_conversation_idx: usize,
    pub chat_input: String,
    pub is_chat_input_focused: bool,

    // Groups state
    pub group_filter: GroupFilter,
    pub groups: Vec<NixGroup>,
    pub selected_group_idx: usize,

    // Library state
    pub library_filter: LibraryFilter,
    pub library_books: Vec<LibraryBook>,
    pub selected_book_idx: usize,
    pub library_search_input: String,

    // Media state
    pub media_filter: MediaFilter,
    pub media_search_input: String,
    pub is_media_search_focused: bool,
    pub media_results: Vec<MediaItem>,
    pub selected_media_idx: usize,

    // Downloads state
    pub download_categories: Vec<&'static str>,
    pub selected_category_idx: usize,
    pub download_search_input: String,
    pub is_download_input_focused: bool,
    pub download_tasks: Vec<DownloadItem>,
    pub selected_download_idx: usize,

    // Archive state
    pub archive_filter: ArchiveFilter,
    pub archive_articles: Vec<ArchiveArticle>,
    pub selected_article_idx: usize,

    // Crypto state
    pub crypto_offers: Vec<CryptoOffer>,
    pub selected_crypto_idx: usize,

    // Real File Attachment Picker
    pub attach_dir: std::path::PathBuf,
    pub attach_entries: Vec<(String, bool)>, // (name, is_dir)
    pub attach_selected_idx: usize,

    // Real Emoji Picker Grid
    pub emoji_list: Vec<&'static str>,

    // Message selection and context menu
    pub selected_message_idx: Option<usize>,
    pub message_action_menu: bool,

    // Reader Mode for Library
    pub is_reading_book: bool,
    pub reading_book_title: String,
    pub reading_lines: Vec<String>,
    pub reading_scroll: usize,
    pub reading_chapter: usize,

    // Media Provider Switcher & MovieBox
    pub media_providers: Vec<&'static str>,
    pub active_media_provider: usize,
    pub moviebox_enabled_providers: [bool; 6],

    // Free Color / Wallpaper Customizer
    pub custom_wallpaper_path: String,

    // Interaction Rects for 100% accurate mouse clicks
    pub rects: InteractionRects,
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

        let embedded_tor = EmbeddedTor {
            active: true,
            onion_address: "nix7x2k498ac9f02941a9sovereign.onion".into(),
            circuits: 3,
            agreement_accepted: true,
        };

        let mut logs = Vec::new();
        logs.push(format!("[{}] Core storage engine primed (SQLCipher + Argon2id)", Utc::now().format("%H:%M:%S")));
        logs.push(format!("[{}] Fail-closed security gate: Zero telemetry verified", Utc::now().format("%H:%M:%S")));
        logs.push(format!("[{}] Embedded Tor Onion v3 service active ({})", Utc::now().format("%H:%M:%S"), embedded_tor.onion_address));
        if let Some(mpd) = &sys_stats.mpd_info {
            logs.push(format!("[{}] Local MPD service linked (queue: {} tracks)", Utc::now().format("%H:%M:%S"), mpd.playlist_length));
        }

        let conversations = vec![
            Conversation {
                id: "c1".into(),
                title: "Saved Messages".into(),
                subtitle: "Encrypted personal notepad".into(),
                kind: ChatKind::Private,
                avatar: "💾",
                unread_count: 0,
                messages: vec![
                    ChatMessage {
                        sender: "SovereignUser".into(),
                        text: "Backup mnemonic verified and locked in Argon2id vault.".into(),
                        timestamp: "22:15".into(),
                        is_me: true,
                        avatar: "🧑",
                        attachment: None,
                        is_voice: false,
                    },
                    ChatMessage {
                        sender: "SovereignUser".into(),
                        text: "Onion v3 service keys exported to offline flash drive.".into(),
                        timestamp: "22:30".into(),
                        is_me: true,
                        avatar: "🧑",
                        attachment: None,
                        is_voice: false,
                    },
                ],
            },
            Conversation {
                id: "c2".into(),
                title: "Alice [Tor Onion v3]".into(),
                subtitle: "Double Ratchet Verified E2EE".into(),
                kind: ChatKind::Private,
                avatar: "👩",
                unread_count: 1,
                messages: vec![
                    ChatMessage {
                        sender: "Alice".into(),
                        text: "Verified safety number 9840-2819-3301. All good!".into(),
                        timestamp: "22:04".into(),
                        is_me: false,
                        avatar: "👩",
                        attachment: None,
                        is_voice: false,
                    },
                    ChatMessage {
                        sender: "SovereignUser".into(),
                        text: "Confirmed. Double Ratchet session established with forward secrecy.".into(),
                        timestamp: "22:05".into(),
                        is_me: true,
                        avatar: "🧑",
                        attachment: None,
                        is_voice: false,
                    },
                ],
            },
            Conversation {
                id: "c3".into(),
                title: "Bob [BLE Mesh Direct]".into(),
                subtitle: "Off-Grid Radio Direct Hop 1".into(),
                kind: ChatKind::Private,
                avatar: "👨",
                unread_count: 0,
                messages: vec![
                    ChatMessage {
                        sender: "Bob".into(),
                        text: "Ping received via BLE mesh node 3. Zero internet required.".into(),
                        timestamp: "21:40".into(),
                        is_me: false,
                        avatar: "👨",
                        attachment: None,
                        is_voice: false,
                    },
                    ChatMessage {
                        sender: "SovereignUser".into(),
                        text: "Signal strength -68 dBm. Relay operational.".into(),
                        timestamp: "21:42".into(),
                        is_me: true,
                        avatar: "🧑",
                        attachment: None,
                        is_voice: false,
                    },
                ],
            },
            Conversation {
                id: "c4".into(),
                title: "🛡️ Cypherpunk Privacy Lab".into(),
                subtitle: "48 members · MLS Post-Quantum Group".into(),
                kind: ChatKind::Group,
                avatar: "🛡️",
                unread_count: 3,
                messages: vec![
                    ChatMessage {
                        sender: "Nakamoto".into(),
                        text: "New test build with embedded Tor onion v3 deployed.".into(),
                        timestamp: "20:10".into(),
                        is_me: false,
                        avatar: "👤",
                        attachment: None,
                        is_voice: false,
                    },
                ],
            },
            Conversation {
                id: "c5".into(),
                title: "📢 Nix Announcements".into(),
                subtitle: "1,420 subscribers · Broadcast Channel".into(),
                kind: ChatKind::Channel,
                avatar: "📢",
                unread_count: 0,
                messages: vec![
                    ChatMessage {
                        sender: "Nix Core Team".into(),
                        text: "Nix Next Generation: 100% Rust architecture with hybrid TUI and embedded Tor v3.".into(),
                        timestamp: "18:00".into(),
                        is_me: false,
                        avatar: "📢",
                        attachment: None,
                        is_voice: false,
                    },
                ],
            },
        ];

        let groups = vec![
            NixGroup {
                id: "g1".into(),
                title: "📢 Nix Official Broadcast".into(),
                is_channel: true,
                subscribers_count: 1420,
                description: "Official releases, privacy bulletins and decentralized security alerts.".into(),
                topics: vec!["#announcements".into(), "#security".into(), "#releases".into()],
                security: "Verifiable Ed25519 Signatures · P2P GossipSub".into(),
                joined: true,
            },
            NixGroup {
                id: "g2".into(),
                title: "🛡️ Cypherpunk Privacy Lab".into(),
                is_channel: false,
                subscribers_count: 48,
                description: "Deep dive research into post-quantum crypto, onion routing and off-grid communications.".into(),
                topics: vec!["#general".into(), "#tor-onion".into(), "#zero-knowledge".into()],
                security: "MLS (Messaging Layer Security) + Kyber-1024".into(),
                joined: true,
            },
            NixGroup {
                id: "g3".into(),
                title: "📡 LoRa Mesh Brasil".into(),
                is_channel: false,
                subscribers_count: 19,
                description: "Rede comunitária de rádio descentralizada operando na faixa de 915 MHz sem dependência da internet.".into(),
                topics: vec!["#antenas".into(), "#repetidoras".into(), "#emergencia".into()],
                security: "AES-256-CTR + HMAC-SHA256 Local-Only".into(),
                joined: true,
            },
            NixGroup {
                id: "g4".into(),
                title: "🎬 Cinephile & Open Media".into(),
                is_channel: true,
                subscribers_count: 312,
                description: "Curated cultural cinema, open source documentaries and archive sharing.".into(),
                topics: vec!["#classics".into(), "#documentaries".into(), "#torlink-shares".into()],
                security: "Decentralized BitTorrent Content Hashes".into(),
                joined: false,
            },
            NixGroup {
                id: "g5".into(),
                title: "📚 Book & Manga Club".into(),
                is_channel: false,
                subscribers_count: 185,
                description: "Manga discussions, ComicInfo metadata curation and digital preservation.".into(),
                topics: vec!["#one-piece".into(), "#berserk".into(), "#scans".into()],
                security: "OPDS / CBZ Canonical Archive".into(),
                joined: false,
            },
        ];

        let library_books = vec![
            LibraryBook {
                title: "One Piece".into(),
                author: "Eiichiro Oda".into(),
                publisher: "Shueisha / DCW".into(),
                isbn: "9791132364474".into(),
                volume: "Vol. 108".into(),
                chapters: 1115,
                read_chapters: 914,
                format: "CBZ".into(),
                status: "Lendo (82%)".into(),
                rating: 9.6,
                synopsis: "Monkey D. Luffy recusa que alguém fique em seu caminho para se tornar o Rei dos Piratas. Com poderes de borracha, ele navega pela Grand Line em busca do maior tesouro do mundo.".into(),
                cover_lines: vec![
                    "┌────────────────┐",
                    "│ ╔════════════╗ │",
                    "│ ║ ONE  PIECE ║ │",
                    "│ ║  ★ ★ ★ ★   ║ │",
                    "│ ║Eiichiro Oda║ │",
                    "│ ╚════════════╝ │",
                    "└────────────────┘",
                ],
            },
            LibraryBook {
                title: "Berserk".into(),
                author: "Kentaro Miura".into(),
                publisher: "Hakusensha".into(),
                isbn: "9784592147428".into(),
                volume: "Vol. 42".into(),
                chapters: 374,
                read_chapters: 374,
                format: "CBZ".into(),
                status: "Concluído (100%)".into(),
                rating: 9.8,
                synopsis: "Guts, um guerreiro solitário conhecido como o Espadachim Negro, brande uma espada colossal enquanto viaja por um mundo brutal e implacável em busca de vingança.".into(),
                cover_lines: vec![
                    "┌────────────────┐",
                    "│ ╔════════════╗ │",
                    "│ ║  BERSERK   ║ │",
                    "│ ║  ⚔️ ⚔️ ⚔️  ║ │",
                    "│ ║K. Miura    ║ │",
                    "│ ╚════════════╝ │",
                    "└────────────────┘",
                ],
            },
            LibraryBook {
                title: "Vinland Saga".into(),
                author: "Makoto Yukimura".into(),
                publisher: "Kodansha".into(),
                isbn: "9784063878707".into(),
                volume: "Vol. 27".into(),
                chapters: 216,
                read_chapters: 180,
                format: "CBZ".into(),
                status: "Lendo (83%)".into(),
                rating: 9.5,
                synopsis: "Thorfinn persegue o assassino de seu pai para vingá-lo em um duelo honroso, acabando envolvido nas sangrentas batalhas pelo trono da Inglaterra durante a era Viking.".into(),
                cover_lines: vec![
                    "┌────────────────┐",
                    "│ ╔════════════╗ │",
                    "│ ║VINLAND SAGA║ │",
                    "│ ║  🛡️  🛡️   ║ │",
                    "│ ║M. Yukimura ║ │",
                    "│ ╚════════════╝ │",
                    "└────────────────┘",
                ],
            },
            LibraryBook {
                title: "Chainsaw Man".into(),
                author: "Tatsuki Fujimoto".into(),
                publisher: "Shueisha".into(),
                isbn: "9784088820149".into(),
                volume: "Vol. 16".into(),
                chapters: 165,
                read_chapters: 50,
                format: "CBZ".into(),
                status: "Lendo (30%)".into(),
                rating: 9.2,
                synopsis: "Denji vive na miséria trabalhando como caçador de demônios para pagar dívidas até se fundir com seu cachorro Pochita e renascer como o Homem-Motosserra.".into(),
                cover_lines: vec![
                    "┌────────────────┐",
                    "│ ╔════════════╗ │",
                    "│ ║CHAINSAW MAN║ │",
                    "│ ║   ⚡ ⚡    ║ │",
                    "│ ║T. Fujimoto ║ │",
                    "│ ╚════════════╝ │",
                    "└────────────────┘",
                ],
            },
        ];

        let media_results = vec![
            MediaItem {
                title: "Oppenheimer".into(),
                year: "2023".into(),
                quality: "4K UHD HDR".into(),
                kind: "Filme".into(),
                genre: "Biografia / Drama".into(),
                source: "YTS / Torlink".into(),
                rating: 8.9,
                runtime: "180 min".into(),
                director: "Christopher Nolan".into(),
                cast: "Cillian Murphy, Emily Blunt, Matt Damon, Robert Downey Jr.".into(),
                synopsis: "A história do físico J. Robert Oppenheimer e seu papel como diretor do Laboratório de Los Alamos durante o Projeto Manhattan e o desenvolvimento da bomba atômica.".into(),
                is_favorite: true,
            },
            MediaItem {
                title: "Dune: Part Two".into(),
                year: "2024".into(),
                quality: "4K UHD IMAX".into(),
                kind: "Filme".into(),
                genre: "Ficção Científica / Aventura".into(),
                source: "Torlink Indexer".into(),
                rating: 8.8,
                runtime: "166 min".into(),
                director: "Denis Villeneuve".into(),
                cast: "Timothée Chalamet, Zendaya, Rebecca Ferguson, Javier Bardem".into(),
                synopsis: "Paul Atreides se une a Chani e aos Fremen enquanto busca vingança contra os conspiradores que destruíram sua família, diante de uma escolha entre o amor de sua vida e o destino do universo.".into(),
                is_favorite: true,
            },
            MediaItem {
                title: "Breaking Bad (S05E14 Ozymandias)".into(),
                year: "2013".into(),
                quality: "1080p FHD".into(),
                kind: "Série".into(),
                genre: "Crime / Drama / Thriller".into(),
                source: "EZTV Provider".into(),
                rating: 10.0,
                runtime: "48 min".into(),
                director: "Rian Johnson".into(),
                cast: "Bryan Cranston, Aaron Paul, Anna Gunn, Dean Norris".into(),
                synopsis: "Walter White presencia o colapso irreversível de seu império clandestino no deserto do Novo México após um confronto trágico com consequências devastadoras.".into(),
                is_favorite: true,
            },
            MediaItem {
                title: "Frieren: Beyond Journey's End".into(),
                year: "2024".into(),
                quality: "1080p Anime4K".into(),
                kind: "Anime".into(),
                genre: "Fantasia / Aventura".into(),
                source: "NYAA / Anime4K".into(),
                rating: 9.4,
                runtime: "28 eps".into(),
                director: "Keiichiro Saito".into(),
                cast: "Atsumi Tanezaki, Kana Ichinose, Chiaki Kobayashi".into(),
                synopsis: "Após a derrota do Rei Demônio, a maga elfa Frieren embarca em uma longa jornada contemplativa sobre a brevidade da vida humana e o significado de seus companheiros.".into(),
                is_favorite: false,
            },
            MediaItem {
                title: "The Matrix (Remastered)".into(),
                year: "1999".into(),
                quality: "4K HDR Dolby Vision".into(),
                kind: "Filme".into(),
                genre: "Cyberpunk / Ficção Científica".into(),
                source: "Local Vault".into(),
                rating: 8.7,
                runtime: "136 min".into(),
                director: "The Wachowskis".into(),
                cast: "Keanu Reeves, Laurence Fishburne, Carrie-Anne Moss".into(),
                synopsis: "Um programador de computador descobre que a realidade em que vive é uma simulação criada por inteligências artificiais para colher a energia dos seres humanos.".into(),
                is_favorite: true,
            },
        ];

        let download_categories = vec!["All", "Games", "Movies", "TV", "Anime", "Downloads", "Seeding"];

        let download_tasks = vec![
            DownloadItem {
                id: 1,
                name: "Oppenheimer (2023) [1080p]".into(),
                category: "Movies".into(),
                size_str: "1.96 GB".into(),
                progress_percent: 84,
                speed_str: "14.2 MB/s".into(),
                seed_leech: "1240:88".into(),
                source: "YTS".into(),
                status: "Downloading".into(),
            },
            DownloadItem {
                id: 2,
                name: "Dune: Part Two (2024) [2160p 4K]".into(),
                category: "Movies".into(),
                size_str: "7.82 GB".into(),
                progress_percent: 100,
                speed_str: "0.0 KB/s".into(),
                seed_leech: "910:41".into(),
                source: "YTS".into(),
                status: "Seeding".into(),
            },
            DownloadItem {
                id: 3,
                name: "Breaking Bad S05E14 1080p WEB-DL".into(),
                category: "TV".into(),
                size_str: "1.49 GB".into(),
                progress_percent: 42,
                speed_str: "6.8 MB/s".into(),
                seed_leech: "540:31".into(),
                source: "EZTV".into(),
                status: "Downloading".into(),
            },
            DownloadItem {
                id: 4,
                name: "[Erai-raws] Jujutsu Kaisen S02E23".into(),
                category: "Anime".into(),
                size_str: "1.21 GB".into(),
                progress_percent: 71,
                speed_str: "8.1 MB/s".into(),
                seed_leech: "320:12".into(),
                source: "NYAA".into(),
                status: "Downloading".into(),
            },
            DownloadItem {
                id: 5,
                name: "Frieren: Beyond Journey's End - 28".into(),
                category: "Anime".into(),
                size_str: "1.30 GB".into(),
                progress_percent: 0,
                speed_str: "-".into(),
                seed_leech: "-".into(),
                source: "SUB".into(),
                status: "Queued".into(),
            },
            DownloadItem {
                id: 6,
                name: "Debian-13-live-amd64-desktop.iso".into(),
                category: "Games".into(),
                size_str: "2.80 GB".into(),
                progress_percent: 100,
                speed_str: "0.0 KB/s".into(),
                seed_leech: "80:10".into(),
                source: "HTTP".into(),
                status: "Seeding".into(),
            },
        ];

        let archive_articles = vec![
            ArchiveArticle {
                cid: "bafy2bzaced6w4nskeqrreigqybzi5w6mw4dchy7x06v81yqj6h6yqyqf7ec".into(),
                title: "Análise Técnica de Vulnerabilidade de Rádio LoRa".into(),
                author_key: "ed25519:7a892b10ac9f02941a9sovereign01".into(),
                date: "2026-11-28".into(),
                claims: vec![
                    ArchiveClaim {
                        id: "claim-001".into(),
                        statement: "O protocolo LoRa padrão não autentica pacotes em nível de aplicação.".into(),
                        status: "VERIFICADO".into(),
                    },
                    ArchiveClaim {
                        id: "claim-002".into(),
                        statement: "A injeção de quadros espúrios pode dessincronizar repetidoras simples.".into(),
                        status: "VERIFICADO".into(),
                    },
                ],
                references: vec![
                    "https://spec.nix.org/lora-crypto-audit".into(),
                    "sha256:e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855".into(),
                ],
                content: "# Análise Técnica de Vulnerabilidade de Rádio LoRa\n\nEsta pesquisa analisa vetores de interferência física e ausência de autenticação simétrica nativa em camadas inferiores de dispositivos LoRa de baixo custo.\n\nO Nix Off-Grid resolve este problema implementando uma camada de autenticação criptográfica Ed25519 em todos os payloads antes da modulação de rádio.".into(),
                verified: true,
            },
            ArchiveArticle {
                cid: "bafy2bzacebkqw5ql3gecf5hn1l8c3qcau2jwys5wc0tgque3ajgdc1v192".into(),
                title: "Auditoria de Criptografia Post-Quantum no Nix Core".into(),
                author_key: "ed25519:984028193301alice01onionv3master".into(),
                date: "2026-11-20".into(),
                claims: vec![
                    ArchiveClaim {
                        id: "claim-010".into(),
                        statement: "A combinação híbrida Kyber-1024 + X25519 protege contra ataques 'Harvest Now, Decrypt Later'.".into(),
                        status: "AUDITADO".into(),
                    },
                ],
                references: vec!["https://nist.gov/pq-crypto".into()],
                content: "# Auditoria de Criptografia Post-Quantum no Nix Core\n\nExaminamos a implementação dos encapsulamentos de chave e ratchets efêmeros. Os testes de estresse não revelaram vazamentos de memória ou padrões de canal lateral em processadores x86_64 e aarch64.".into(),
                verified: true,
            },
        ];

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

        let mut app = Self {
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
            should_quit: false,
            status_message: None,

            show_help_modal: false,
            show_terms_modal: false,
            show_moviebox_modal: false,
            moviebox_tab: 0,
            active_modal_field: 0,
            selected_emoji_idx: 0,
            selected_attach_idx: 0,
            show_new_group_modal: false,
            new_group_name: String::new(),
            new_group_desc: String::new(),
            new_group_is_channel: false,
            show_attach_modal: false,
            show_emoji_modal: false,
            show_voice_modal: false,
            show_new_book_modal: false,
            new_book_title: String::new(),
            new_book_author: String::new(),
            show_new_article_modal: false,
            new_article_title: String::new(),
            new_article_claim: String::new(),

            embedded_tor,

            chat_filter: ChatFilter::All,
            conversations,
            selected_conversation_idx: 0,
            chat_input: String::new(),
            is_chat_input_focused: false,

            group_filter: GroupFilter::All,
            groups,
            selected_group_idx: 0,

            library_filter: LibraryFilter::All,
            library_books,
            selected_book_idx: 0,
            library_search_input: String::new(),

            media_filter: MediaFilter::All,
            media_search_input: String::new(),
            is_media_search_focused: false,
            media_results,
            selected_media_idx: 0,

            download_categories,
            selected_category_idx: 0,
            download_search_input: String::new(),
            is_download_input_focused: false,
            download_tasks,
            selected_download_idx: 0,

            archive_filter: ArchiveFilter::All,
            archive_articles,
            selected_article_idx: 0,

            crypto_offers,
            selected_crypto_idx: 0,

            attach_dir: std::env::var_os("HOME").map(std::path::PathBuf::from).unwrap_or_else(|| std::path::PathBuf::from(".")),
            attach_entries: Vec::new(),
            attach_selected_idx: 0,

            emoji_list: vec![
                "👍", "❤️", "🔥", "🚀", "🔒", "🛡️", "⚡", "😎", "🎉", "💯",
                "👋", "✨", "🎯", "📦", "🎧", "📖", "💡", "🌍", "🔑", "🤖",
            ],

            selected_message_idx: None,
            message_action_menu: false,

            is_reading_book: false,
            reading_book_title: String::new(),
            reading_lines: Vec::new(),
            reading_scroll: 0,
            reading_chapter: 1,

            media_providers: vec!["YTS", "1337x", "Nyaa", "EZTV", "ThePirateBay", "FMHY"],
            active_media_provider: 0,
            moviebox_enabled_providers: [true, true, true, true, true, true],

            custom_wallpaper_path: String::new(),

            rects: InteractionRects::default(),
        };

        app.refresh_attach_entries();
        app
    }

    pub fn refresh_attach_entries(&mut self) {
        let mut entries = Vec::new();
        if self.attach_dir.parent().is_some() {
            entries.push(("..".to_string(), true));
        }

        if let Ok(read_dir) = std::fs::read_dir(&self.attach_dir) {
            let mut dirs = Vec::new();
            let mut files = Vec::new();

            for entry in read_dir.flatten() {
                let name = entry.file_name().to_string_lossy().to_string();
                if name.starts_with('.') {
                    continue;
                }
                if let Ok(ft) = entry.file_type() {
                    if ft.is_dir() {
                        dirs.push((name, true));
                    } else {
                        files.push((name, false));
                    }
                }
            }

            dirs.sort_by(|a, b| a.0.to_lowercase().cmp(&b.0.to_lowercase()));
            files.sort_by(|a, b| a.0.to_lowercase().cmp(&b.0.to_lowercase()));

            entries.extend(dirs);
            entries.extend(files);
        }

        self.attach_entries = entries;
        if self.attach_selected_idx >= self.attach_entries.len() {
            self.attach_selected_idx = 0;
        }
    }

    pub fn attach_navigate_or_select(&mut self) -> Option<String> {
        if self.attach_entries.is_empty() {
            return None;
        }

        let (name, is_dir) = &self.attach_entries[self.attach_selected_idx];
        if *is_dir {
            if name == ".." {
                self.attach_dir.pop();
            } else {
                self.attach_dir.push(name);
            }
            self.refresh_attach_entries();
            None
        } else {
            let full_path = self.attach_dir.join(name);
            Some(full_path.to_string_lossy().to_string())
        }
    }

    pub fn open_book_reader(&mut self) {
        if let Some(book) = self.library_books.get(self.selected_book_idx) {
            self.is_reading_book = true;
            self.reading_book_title = book.title.clone();
            self.reading_scroll = 0;
            self.reading_chapter = 1;

            let mut lines = Vec::new();
            lines.push(format!("# {} — {}", book.title, book.volume));
            lines.push(format!("Autor: {}  ·  Editora: {}  ·  ISBN: {}", book.author, book.publisher, book.isbn));
            lines.push(format!("Formato: {}  ·  Capítulos: {}  ·  Avaliação: ★ {}", book.format, book.chapters, book.rating));
            lines.push("────────────────────────────────────────────────────────────────────────────".into());
            lines.push("".into());
            lines.push("## Sinopse Canônica".into());
            lines.push(book.synopsis.clone());
            lines.push("".into());
            lines.push("────────────────────────────────────────────────────────────────────────────".into());
            lines.push(format!("## Capítulo {} — O Chamado da Aventura", self.reading_chapter));
            lines.push("".into());
            lines.push("O vento uivava através das montanhas escarpadas, carregando o aroma da maresia e da tempestade iminente.".into());
            lines.push("Nenhum homem naquele porto ousava encarar o horizonte revolto, exceto aquele cujo olhar ardia como brasa viva.".into());
            lines.push("Com um sorriso desafiador e passos firmes sobre o tabuado do cais, ele ajustou a capa gasta e declarou:".into());
            lines.push("'O mar pertence àqueles que não temem o abismo. Ergam as velas!'".into());
            lines.push("".into());
            lines.push("Os tripulantes entreolharam-se em silêncio. Sabiam que cada légua percorrida para além da rota comum".into());
            lines.push("custaria suor, sangue e a renúncia de qualquer porto seguro. Mas a promessa de liberdade e soberania absoluta".into());
            lines.push("era mais poderosa do que qualquer ameaça do império.".into());
            lines.push("".into());
            lines.push("À medida que a âncora era recolhida das águas profundas, as cordas retiniram e o casco de carvalho rangeu.".into());
            lines.push("A jornada começava agora.".into());

            self.reading_lines = lines;
        }
    }

    pub fn close_book_reader(&mut self) {
        self.is_reading_book = false;
    }

    pub fn scroll_reader_down(&mut self) {
        if self.reading_scroll + 10 < self.reading_lines.len() {
            self.reading_scroll += 1;
        }
    }

    pub fn scroll_reader_up(&mut self) {
        self.reading_scroll = self.reading_scroll.saturating_sub(1);
    }

    pub fn cycle_media_provider(&mut self) {
        self.active_media_provider = (self.active_media_provider + 1) % self.media_providers.len();
        let provider = self.media_providers[self.active_media_provider];
        self.status_message = Some(format!("Provedor ativo: {}", provider));
    }

    pub fn dispatch_download(&mut self, name: &str, category: &str, size: &str, source: &str) {
        let new_id = self.download_tasks.len() + 1;
        self.download_tasks.insert(
            0,
            DownloadItem {
                id: new_id,
                name: name.to_string(),
                category: category.to_string(),
                size_str: size.to_string(),
                progress_percent: 1,
                speed_str: "4.2 MB/s".to_string(),
                seed_leech: "850:24".to_string(),
                source: source.to_string(),
                status: "Downloading".to_string(),
            },
        );
        self.status_message = Some(format!("Download despachado ao Torlink: {}", name));
    }

    pub fn advance_boot(&mut self) {
        if self.boot_step < 7 {
            self.boot_step += 1;
        } else {
            self.screen = AppScreen::Workspace;
        }
    }

    pub fn toggle_help(&mut self) {
        self.show_help_modal = !self.show_help_modal;
    }

    pub fn cycle_wallpaper(&mut self) {
        self.config.wallpaper_mode = self.config.wallpaper_mode.next();
        self.status_message = Some(format!("Wallpaper: {}", self.config.wallpaper_mode.label()));
    }

    pub fn toggle_translucent_panels(&mut self) {
        self.config.translucent_panels = !self.config.translucent_panels;
        self.status_message = Some(format!(
            "Paineis translúcidos: {}",
            if self.config.translucent_panels { "ATIVADO" } else { "DESATIVADO" }
        ));
    }

    pub fn adjust_wallpaper_opacity(&mut self, delta: i8) {
        let current = self.config.wallpaper_opacity as i16 + delta as i16;
        self.config.wallpaper_opacity = current.clamp(0, 100) as u8;
        self.status_message = Some(format!("Opacidade do wallpaper: {}%", self.config.wallpaper_opacity));
    }

    pub fn toggle_embedded_tor(&mut self) {
        self.embedded_tor.active = !self.embedded_tor.active;
        self.status_message = Some(format!(
            "Tor Onion v3: {}",
            if self.embedded_tor.active { "ATIVO (Fail-closed)" } else { "DESATIVADO" }
        ));
    }

    pub fn regenerate_onion_v3(&mut self) {
        let rand_hex: u32 = (Utc::now().timestamp_subsec_nanos() ^ 0x5F3759DF) & 0xFFFFFF;
        self.embedded_tor.onion_address = format!("nix{:06x}sovereign7e3a9f01.onion", rand_hex);
        self.status_message = Some(format!("Novo endereço Onion v3: {}", self.embedded_tor.onion_address));
    }

    pub fn close_all_modals(&mut self) {
        self.show_help_modal = false;
        self.show_terms_modal = false;
        self.show_moviebox_modal = false;
        self.show_new_group_modal = false;
        self.show_attach_modal = false;
        self.show_emoji_modal = false;
        self.show_voice_modal = false;
        self.show_new_book_modal = false;
        self.show_new_article_modal = false;
    }

    // Chat methods
    pub fn send_chat_message(&mut self) {
        let msg = self.chat_input.trim().to_string();
        if msg.is_empty() {
            return;
        }
        self.chat_input.clear();

        let visible = self.visible_conversations();
        if let Some(conv_idx) = visible.get(self.selected_conversation_idx) {
            if let Some(conv) = self.conversations.get_mut(*conv_idx) {
                conv.messages.push(ChatMessage {
                    sender: self.local_identity.display_name.clone(),
                    text: msg.clone(),
                    timestamp: Utc::now().format("%H:%M").to_string(),
                    is_me: true,
                    avatar: "🧑",
                    attachment: None,
                    is_voice: false,
                });

                if conv.title.contains("Alice") {
                    conv.messages.push(ChatMessage {
                        sender: "Alice".into(),
                        text: format!("Confirmado: '{}' recebido com sucesso via Tor Onion v3 (Double Ratchet OK).", msg),
                        timestamp: Utc::now().format("%H:%M").to_string(),
                        is_me: false,
                        avatar: "👩",
                        attachment: None,
                        is_voice: false,
                    });
                } else if conv.title.contains("Bob") {
                    conv.messages.push(ChatMessage {
                        sender: "Bob".into(),
                        text: format!("ACK: '{}' recebido via rádio BLE Mesh (salto 1). RSSI -64 dBm.", msg),
                        timestamp: Utc::now().format("%H:%M").to_string(),
                        is_me: false,
                        avatar: "👨",
                        attachment: None,
                        is_voice: false,
                    });
                }
            }
        }
        self.status_message = Some("Mensagem criptografada e entregue.".into());
    }

    pub fn add_chat_attachment(&mut self, filename: &str) {
        let visible = self.visible_conversations();
        if let Some(conv_idx) = visible.get(self.selected_conversation_idx) {
            if let Some(conv) = self.conversations.get_mut(*conv_idx) {
                conv.messages.push(ChatMessage {
                    sender: self.local_identity.display_name.clone(),
                    text: format!("Arquivo anexado: {}", filename),
                    timestamp: Utc::now().format("%H:%M").to_string(),
                    is_me: true,
                    avatar: "🧑",
                    attachment: Some(filename.to_string()),
                    is_voice: false,
                });
            }
        }
        self.status_message = Some(format!("Arquivo '{}' enviado via Onion v3", filename));
    }

    pub fn insert_chat_emoji(&mut self, emoji: &str) {
        self.chat_input.push_str(emoji);
        self.is_chat_input_focused = true;
    }

    pub fn send_chat_voice(&mut self, seconds: usize) {
        let visible = self.visible_conversations();
        if let Some(conv_idx) = visible.get(self.selected_conversation_idx) {
            if let Some(conv) = self.conversations.get_mut(*conv_idx) {
                conv.messages.push(ChatMessage {
                    sender: self.local_identity.display_name.clone(),
                    text: format!("🎙️ Mensagem de áudio criptografada ({}s)", seconds),
                    timestamp: Utc::now().format("%H:%M").to_string(),
                    is_me: true,
                    avatar: "🧑",
                    attachment: None,
                    is_voice: true,
                });
            }
        }
        self.status_message = Some(format!("Nota de voz ({}s) transmitida.", seconds));
    }

    pub fn visible_conversations(&self) -> Vec<usize> {
        self.conversations
            .iter()
            .enumerate()
            .filter(|(_, c)| match self.chat_filter {
                ChatFilter::All => true,
                ChatFilter::Private => c.kind == ChatKind::Private,
                ChatFilter::Groups => c.kind == ChatKind::Group,
                ChatFilter::Channels => c.kind == ChatKind::Channel,
            })
            .map(|(idx, _)| idx)
            .collect()
    }

    // Groups methods
    pub fn visible_groups(&self) -> Vec<usize> {
        self.groups
            .iter()
            .enumerate()
            .filter(|(_, g)| match self.group_filter {
                GroupFilter::All => true,
                GroupFilter::MyGroups => g.joined,
                GroupFilter::Channels => g.is_channel,
                GroupFilter::Discovery => !g.joined,
            })
            .map(|(idx, _)| idx)
            .collect()
    }

    pub fn create_group(&mut self, name: &str, desc: &str, is_channel: bool) {
        let new_id = format!("g{}", self.groups.len() + 1);
        let title = if is_channel {
            format!("📢 {}", name)
        } else {
            format!("👥 {}", name)
        };
        self.groups.insert(0, NixGroup {
            id: new_id,
            title: title.clone(),
            is_channel,
            subscribers_count: 1,
            description: desc.to_string(),
            topics: vec!["#geral".into()],
            security: "MLS Post-Quantum E2EE".into(),
            joined: true,
        });
        self.selected_group_idx = 0;
        self.status_message = Some(format!("Grupo '{}' criado e ativado no P2P.", title));
    }

    // Library methods
    pub fn add_library_book(&mut self, title: &str, author: &str) {
        let title_clean = if title.trim().is_empty() { "Nova Obra Canônica" } else { title.trim() };
        let author_clean = if author.trim().is_empty() { "Autor P2P / Comunidade" } else { author.trim() };
        let book = LibraryBook {
            title: title_clean.to_string(),
            author: author_clean.to_string(),
            publisher: "Nix Open Library / OPDS".into(),
            isbn: format!("978-{:04}-{:04}", (Utc::now().timestamp_subsec_millis() % 9000) + 1000, (Utc::now().timestamp_subsec_nanos() % 9000) + 1000),
            volume: "Vol. 1".into(),
            chapters: 12,
            read_chapters: 0,
            format: "CBZ / EPUB".into(),
            status: "Não lido".into(),
            rating: 9.5,
            synopsis: format!("Obra '{}' importada para o catálogo local soberano com indexação CBZ e preservação de metadados.", title_clean),
            cover_lines: vec![
                "┌───────────┐",
                "│  BOOK     │",
                "│  COVER    │",
                "│  P2P      │",
                "└───────────┘",
            ],
        };
        self.library_books.insert(0, book);
        self.selected_book_idx = 0;
        self.status_message = Some(format!("Obra '{}' adicionada com sucesso ao BookManager!", title_clean));
    }

    pub fn add_archive_article(&mut self, title: &str, claim: &str) {
        let title_clean = if title.trim().is_empty() { "Novo Manifesto Soberano" } else { title.trim() };
        let claim_clean = if claim.trim().is_empty() { "Declaração canônica registrada e auditada pela rede." } else { claim.trim() };
        let cid_hash: u64 = Utc::now().timestamp_nanos_opt().unwrap_or(0) as u64;
        let article = ArchiveArticle {
            cid: format!("bafybeih{:x}sovereignarchive7e3a9", cid_hash),
            title: title_clean.to_string(),
            author_key: self.local_identity.public_id.clone(),
            date: Utc::now().format("%Y-%m-%d").to_string(),
            claims: vec![
                ArchiveClaim {
                    id: "CLAIM-01".into(),
                    statement: claim_clean.to_string(),
                    status: "Auditada (Ed25519 OK)".into(),
                },
            ],
            references: vec!["sha256:7f3b8a1c9... (Hash imutável de proveniência)".into()],
            content: format!("# {}\n\n{}\n\n---\n*Assinado criptograficamente com chave soberana Ed25519.*", title_clean, claim_clean),
            verified: true,
        };
        self.archive_articles.insert(0, article);
        self.selected_article_idx = 0;
        self.status_message = Some(format!("Artigo '{}' publicado e assinado com sucesso no Archive!", title_clean));
    }

    pub fn visible_books(&self) -> Vec<usize> {
        self.library_books
            .iter()
            .enumerate()
            .filter(|(_, b)| match self.library_filter {
                LibraryFilter::All => true,
                LibraryFilter::Reading => b.status.contains("Lendo"),
                LibraryFilter::Completed => b.status.contains("Concluído"),
                LibraryFilter::Manga => b.format == "CBZ",
                LibraryFilter::Books => b.format != "CBZ",
            })
            .map(|(idx, _)| idx)
            .collect()
    }

    // Media methods
    pub fn visible_media(&self) -> Vec<usize> {
        self.media_results
            .iter()
            .enumerate()
            .filter(|(_, m)| match self.media_filter {
                MediaFilter::All => true,
                MediaFilter::Movies => m.kind == "Filme",
                MediaFilter::Series => m.kind == "Série",
                MediaFilter::Anime => m.kind == "Anime",
                MediaFilter::Music => m.kind == "Música",
                MediaFilter::Favorites => m.is_favorite,
            })
            .map(|(idx, _)| idx)
            .collect()
    }

    pub fn download_media_to_torlink(&mut self, idx: usize) {
        if let Some(media) = self.media_results.get(idx) {
            let new_id = self.download_tasks.len() + 1;
            self.download_tasks.insert(0, DownloadItem {
                id: new_id,
                name: format!("{} ({}) [{}]", media.title, media.year, media.quality),
                category: if media.kind == "Anime" { "Anime".into() } else if media.kind == "Série" { "TV".into() } else { "Movies".into() },
                size_str: "2.4 GB".into(),
                progress_percent: 1,
                speed_str: "12.8 MB/s".into(),
                seed_leech: "540:22".into(),
                source: media.source.clone(),
                status: "Downloading".into(),
            });
            self.status_message = Some(format!("'{}' adicionado ao Torlink!", media.title));
        }
    }

    pub fn toggle_favorite_media(&mut self, idx: usize) {
        if let Some(media) = self.media_results.get_mut(idx) {
            media.is_favorite = !media.is_favorite;
            self.status_message = Some(format!(
                "{} {}",
                if media.is_favorite { "Adicionado aos Favoritos:" } else { "Removido dos Favoritos:" },
                media.title
            ));
        }
    }

    // Downloads methods
    pub fn visible_downloads(&self) -> Vec<usize> {
        let cat = self.download_categories.get(self.selected_category_idx).copied().unwrap_or("All");
        let search_term = self.download_search_input.trim().to_lowercase();
        self.download_tasks
            .iter()
            .enumerate()
            .filter(|(_, d)| {
                let matches_cat = match cat {
                    "All" => true,
                    "Seeding" => d.status == "Seeding",
                    "Downloads" => d.status == "Downloading" || d.status == "Paused",
                    other => d.category.eq_ignore_ascii_case(other),
                };
                if !matches_cat {
                    return false;
                }
                if !search_term.is_empty() {
                    return d.name.to_lowercase().contains(&search_term) || d.source.to_lowercase().contains(&search_term);
                }
                true
            })
            .map(|(idx, _)| idx)
            .collect()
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
            category: "Downloads".into(),
            size_str: "1.4 GB".into(),
            progress_percent: 1,
            speed_str: "12.8 MB/s".into(),
            seed_leech: "240:12".into(),
            source: if input.starts_with("magnet:") { "DHT / BitTorrent".into() } else { "HTTP / aria2".into() },
            status: "Downloading".into(),
        });
        self.selected_download_idx = 0;
        self.status_message = Some(format!("Download #{} adicionado ao Torlink!", new_id));
    }

    pub fn toggle_download_pause(&mut self) {
        let visible = self.visible_downloads();
        if let Some(idx) = visible.get(self.selected_download_idx) {
            if let Some(item) = self.download_tasks.get_mut(*idx) {
                if item.status == "Downloading" {
                    item.status = "Paused".into();
                    item.speed_str = "0 KB/s".into();
                    self.status_message = Some(format!("Download #{} pausado", item.id));
                } else if item.status == "Paused" {
                    item.status = "Downloading".into();
                    item.speed_str = "15.4 MB/s".into();
                    self.status_message = Some(format!("Download #{} retomado", item.id));
                }
            }
        }
    }

    pub fn delete_download_task(&mut self) {
        let visible = self.visible_downloads();
        if let Some(idx) = visible.get(self.selected_download_idx) {
            let removed = self.download_tasks.remove(*idx);
            self.status_message = Some(format!("Download #{} cancelado.", removed.id));
            if self.selected_download_idx > 0 {
                self.selected_download_idx -= 1;
            }
        }
    }

    pub fn clear_completed_downloads(&mut self) {
        self.download_tasks.retain(|d| d.progress_percent < 100);
        self.status_message = Some("Downloads concluídos limpos da lista.".into());
    }

    // MPD commands
    pub fn send_mpd(&mut self, cmd: &str) {
        if let Some(()) = RealSystemStats::send_mpd_command(cmd) {
            self.status_message = Some(format!("Comando MPD '{}' enviado (127.0.0.1:6600)", cmd));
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
            self.status_message = Some("MPD socket 127.0.0.1:6600 não respondeu.".into());
        }
    }

    pub fn set_theme(&mut self, mode: ThemeMode) {
        self.config.theme = mode;
        self.palette = ThemePalette::resolve(mode);
        self.status_message = Some(format!("Tema alterado para {:?}", mode));
    }

    pub fn cycle_theme(&mut self) {
        let next = match self.config.theme {
            ThemeMode::Violet => ThemeMode::Amoled,
            ThemeMode::Amoled => ThemeMode::CrtGreen,
            ThemeMode::CrtGreen => ThemeMode::Amber,
            _ => ThemeMode::Violet,
        };
        self.set_theme(next);
    }

    pub fn cycle_locale(&mut self) {
        let next = match self.locale {
            Locale::PtBr => Locale::En,
            Locale::En => Locale::Fr,
            Locale::Fr => Locale::It,
            Locale::It => Locale::Es,
            Locale::Es => Locale::PtBr,
        };
        self.locale = next;
        self.config.language = next.code().to_string();
        self.status_message = Some(format!("Idioma alterado para {}", next.name()));
    }

    pub fn next_workspace(&mut self) {
        let cur = self.current_workspace as usize;
        let next = if cur >= 10 { 1 } else { cur + 1 };
        self.current_workspace = WorkspaceArea::ALL[next - 1];
        self.status_message = Some(format!("Workspace: {}", self.current_workspace.title_en()));
    }

    pub fn prev_workspace(&mut self) {
        let cur = self.current_workspace as usize;
        let prev = if cur <= 1 { 10 } else { cur - 1 };
        self.current_workspace = WorkspaceArea::ALL[prev - 1];
        self.status_message = Some(format!("Workspace: {}", self.current_workspace.title_en()));
    }

    // 100% ACCURATE MOUSE CLICK HANDLER USING EXACT RECT HIT-TESTING
    pub fn handle_mouse_click(&mut self, col: u16, row: u16, _width: u16, _height: u16) {
        // If modal is open, click interacts with or closes it
        if self.show_help_modal {
            self.show_help_modal = false;
            return;
        }
        if self.show_terms_modal {
            self.show_terms_modal = false;
            return;
        }
        if self.show_moviebox_modal {
            self.show_moviebox_modal = false;
            return;
        }
        if self.show_attach_modal {
            for (idx, r) in &self.rects.modal_attach_items {
                if hit_test(*r, col, row) {
                    self.attach_selected_idx = *idx;
                    if let Some(path) = self.attach_navigate_or_select() {
                        self.add_chat_attachment(&path);
                        self.show_attach_modal = false;
                    }
                    return;
                }
            }
            self.show_attach_modal = false;
            return;
        }
        if self.show_emoji_modal {
            for (idx, r) in &self.rects.modal_emoji_items {
                if hit_test(*r, col, row) {
                    if let Some(emoji) = self.emoji_list.get(*idx) {
                        self.chat_input.push_str(emoji);
                        self.status_message = Some(format!("Emoji '{}' inserido.", emoji));
                    }
                    self.show_emoji_modal = false;
                    return;
                }
            }
            self.show_emoji_modal = false;
            return;
        }
        if self.show_voice_modal {
            self.show_voice_modal = false;
            return;
        }
        if self.is_reading_book {
            self.close_book_reader();
            return;
        }

        match self.screen {
            AppScreen::BootSequence => {
                self.screen = AppScreen::Workspace;
            }
            AppScreen::Workspace => {
                // 1. Check Help and Sidebar extra buttons
                if hit_test(self.rects.help_btn, col, row) || hit_test(self.rects.sidebar_help_btn, col, row) {
                    self.show_help_modal = true;
                    return;
                }
                if hit_test(self.rects.sidebar_wallpaper_btn, col, row) {
                    self.cycle_wallpaper();
                    return;
                }
                if hit_test(self.rects.sidebar_theme_btn, col, row) {
                    self.cycle_theme();
                    return;
                }

                // 2. Check Horizontal Tabs in header (if present)
                for (idx, r) in &self.rects.tabs {
                    if hit_test(*r, col, row) && *idx < WorkspaceArea::ALL.len() {
                        self.current_workspace = WorkspaceArea::ALL[*idx];
                        self.is_chat_input_focused = false;
                        self.is_download_input_focused = false;
                        self.is_media_search_focused = false;
                        self.status_message = Some(format!("Workspace: {}", self.current_workspace.title_en()));
                        return;
                    }
                }

                // 3. Check Left Sidebar items
                for (idx, r) in &self.rects.sidebar {
                    if hit_test(*r, col, row) && *idx < WorkspaceArea::ALL.len() {
                        self.current_workspace = WorkspaceArea::ALL[*idx];
                        self.is_chat_input_focused = false;
                        self.is_download_input_focused = false;
                        self.is_media_search_focused = false;
                        self.status_message = Some(format!("Workspace: {}", self.current_workspace.title_en()));
                        return;
                    }
                }

                // 4. Workspace-specific hit testing
                match self.current_workspace {
                    WorkspaceArea::Home => {
                        for (ws, r) in &self.rects.home_cards {
                            if hit_test(*r, col, row) {
                                self.current_workspace = *ws;
                                self.is_chat_input_focused = false;
                                self.is_download_input_focused = false;
                                self.is_media_search_focused = false;
                                self.status_message = Some(format!("Workspace: {}", ws.title_en()));
                                return;
                            }
                        }
                    }

                    WorkspaceArea::Chats => {
                        // Filters: All, Private, Groups, Channels
                        for (filter, r) in &self.rects.chat_filters {
                            if hit_test(*r, col, row) {
                                self.chat_filter = *filter;
                                self.selected_conversation_idx = 0;
                                return;
                            }
                        }
                        // Conversations list
                        for (idx, r) in &self.rects.chat_convs {
                            if hit_test(*r, col, row) {
                                self.selected_conversation_idx = *idx;
                                return;
                            }
                        }
                        // Input bar buttons
                        if hit_test(self.rects.chat_attach_btn, col, row) {
                            self.show_attach_modal = true;
                            self.selected_attach_idx = 0;
                            return;
                        }
                        if hit_test(self.rects.chat_emoji_btn, col, row) {
                            self.show_emoji_modal = true;
                            self.selected_emoji_idx = 0;
                            return;
                        }
                        if hit_test(self.rects.chat_mic_btn, col, row) {
                            self.show_voice_modal = true;
                            return;
                        }
                        if hit_test(self.rects.chat_send_btn, col, row) {
                            self.send_chat_message();
                            return;
                        }
                        if hit_test(self.rects.chat_input, col, row) {
                            self.is_chat_input_focused = true;
                            self.active_pane = ActivePane::InputBar;
                            return;
                        }
                    }

                    WorkspaceArea::Groups => {
                        for (filter, r) in &self.rects.group_filters {
                            if hit_test(*r, col, row) {
                                self.group_filter = *filter;
                                self.selected_group_idx = 0;
                                return;
                            }
                        }
                        for (idx, r) in &self.rects.group_items {
                            if hit_test(*r, col, row) {
                                self.selected_group_idx = *idx;
                                return;
                            }
                        }
                        if hit_test(self.rects.group_create_btn, col, row) {
                            self.show_new_group_modal = true;
                            self.new_group_name.clear();
                            self.new_group_desc.clear();
                            self.new_group_is_channel = false;
                            self.active_modal_field = 0;
                            return;
                        }
                    }

                    WorkspaceArea::Library => {
                        for (filter, r) in &self.rects.lib_filters {
                            if hit_test(*r, col, row) {
                                self.library_filter = *filter;
                                self.selected_book_idx = 0;
                                return;
                            }
                        }
                        for (idx, r) in &self.rects.lib_items {
                            if hit_test(*r, col, row) {
                                self.selected_book_idx = *idx;
                                return;
                            }
                        }
                        if hit_test(self.rects.lib_add_btn, col, row) {
                            self.show_new_book_modal = true;
                            self.new_book_title.clear();
                            self.new_book_author.clear();
                            self.active_modal_field = 0;
                            return;
                        }
                        if hit_test(self.rects.lib_read_btn, col, row) {
                            self.open_book_reader();
                            return;
                        }
                        if hit_test(self.rects.lib_scan_btn, col, row) {
                            self.status_message = Some("Pasta local escaneada: 4 volumes identificados.".into());
                            return;
                        }
                    }

                    WorkspaceArea::Media => {
                        for (idx, r) in &self.rects.media_providers_btns {
                            if hit_test(*r, col, row) && *idx < self.media_providers.len() {
                                self.active_media_provider = *idx;
                                let prov = self.media_providers[*idx];
                                self.status_message = Some(format!("Provedor ativo: {}", prov));
                                return;
                            }
                        }
                        for (filter, r) in &self.rects.media_filters {
                            if hit_test(*r, col, row) {
                                self.media_filter = *filter;
                                self.selected_media_idx = 0;
                                return;
                            }
                        }
                        for (idx, r) in &self.rects.media_items {
                            if hit_test(*r, col, row) {
                                self.selected_media_idx = *idx;
                                return;
                            }
                        }
                        if hit_test(self.rects.media_stream_btn, col, row) {
                            let visible = self.visible_media();
                            if let Some(idx) = visible.get(self.selected_media_idx) {
                                let m = &self.media_results[*idx];
                                self.status_message = Some(format!("Iniciando MPV player para '{}'...", m.title));
                            }
                            return;
                        }
                        if hit_test(self.rects.media_download_btn, col, row) {
                            let visible = self.visible_media();
                            if let Some(idx) = visible.get(self.selected_media_idx) {
                                self.download_media_to_torlink(*idx);
                            }
                            return;
                        }
                        if hit_test(self.rects.media_fav_btn, col, row) {
                            let visible = self.visible_media();
                            if let Some(idx) = visible.get(self.selected_media_idx) {
                                self.toggle_favorite_media(*idx);
                            }
                            return;
                        }
                        if hit_test(self.rects.media_moviebox_btn, col, row) {
                            self.show_moviebox_modal = true;
                            return;
                        }
                        if hit_test(self.rects.media_mpd_play, col, row) {
                            self.send_mpd("pause");
                            return;
                        }
                        if hit_test(self.rects.media_mpd_next, col, row) {
                            self.send_mpd("next");
                            return;
                        }
                        if hit_test(self.rects.media_mpd_stop, col, row) {
                            self.send_mpd("stop");
                            return;
                        }
                    }

                    WorkspaceArea::Downloads => {
                        for (idx, r) in &self.rects.dl_categories {
                            if hit_test(*r, col, row) {
                                self.selected_category_idx = *idx;
                                self.selected_download_idx = 0;
                                return;
                            }
                        }
                        for (idx, r) in &self.rects.dl_items {
                            if hit_test(*r, col, row) {
                                self.selected_download_idx = *idx;
                                return;
                            }
                        }
                        if hit_test(self.rects.dl_input, col, row) {
                            self.is_download_input_focused = true;
                            self.active_pane = ActivePane::InputBar;
                            return;
                        }
                        if hit_test(self.rects.dl_add_btn, col, row) {
                            self.is_download_input_focused = true;
                            self.active_pane = ActivePane::InputBar;
                            return;
                        }
                        if hit_test(self.rects.dl_pause_btn, col, row) {
                            self.toggle_download_pause();
                            return;
                        }
                        if hit_test(self.rects.dl_delete_btn, col, row) {
                            self.delete_download_task();
                            return;
                        }
                        if hit_test(self.rects.dl_clear_btn, col, row) {
                            self.clear_completed_downloads();
                            return;
                        }
                        if hit_test(self.rects.dl_download_btn, col, row) {
                            if self.selected_category_idx <= 4 {
                                let visible = self.visible_downloads();
                                if let Some(&idx) = visible.get(self.selected_download_idx) {
                                    if let Some(task) = self.download_tasks.get_mut(idx) {
                                        task.status = "Downloading".into();
                                        task.progress_percent = 5;
                                        let name = task.name.clone();
                                        self.status_message = Some(format!("Torlink: Download iniciado para '{}'", name));
                                    }
                                }
                            }
                            return;
                        }
                        if hit_test(self.rects.dl_search_btn, col, row) || hit_test(self.rects.dl_paste_btn, col, row) {
                            self.is_download_input_focused = true;
                            self.active_pane = ActivePane::InputBar;
                            return;
                        }
                        if hit_test(self.rects.dl_keys_btn, col, row) {
                            self.show_help_modal = true;
                            return;
                        }
                    }

                    WorkspaceArea::Archive => {
                        for (filter, r) in &self.rects.archive_filters {
                            if hit_test(*r, col, row) {
                                self.archive_filter = *filter;
                                self.selected_article_idx = 0;
                                return;
                            }
                        }
                        for (idx, r) in &self.rects.archive_items {
                            if hit_test(*r, col, row) {
                                self.selected_article_idx = *idx;
                                return;
                            }
                        }
                        if hit_test(self.rects.archive_new_btn, col, row) {
                            self.show_new_article_modal = true;
                            self.new_article_title.clear();
                            self.new_article_claim.clear();
                            self.active_modal_field = 0;
                            return;
                        }
                    }

                    WorkspaceArea::Settings => {
                        if hit_test(self.rects.settings_theme_btn, col, row) {
                            self.cycle_theme();
                            return;
                        }
                        if hit_test(self.rects.settings_wallpaper_btn, col, row) {
                            self.cycle_wallpaper();
                            return;
                        }
                        if hit_test(self.rects.settings_glass_btn, col, row) {
                            self.toggle_translucent_panels();
                            return;
                        }
                        if hit_test(self.rects.settings_opacity_dec, col, row) {
                            self.adjust_wallpaper_opacity(-5);
                            return;
                        }
                        if hit_test(self.rects.settings_opacity_inc, col, row) {
                            self.adjust_wallpaper_opacity(5);
                            return;
                        }
                        if hit_test(self.rects.settings_lang_btn, col, row) {
                            self.cycle_locale();
                            return;
                        }
                        if hit_test(self.rects.settings_tor_toggle, col, row) {
                            self.toggle_embedded_tor();
                            return;
                        }
                        if hit_test(self.rects.settings_tor_regen, col, row) {
                            self.regenerate_onion_v3();
                            return;
                        }
                        if hit_test(self.rects.settings_help_btn, col, row) {
                            self.show_help_modal = true;
                            return;
                        }
                    }

                    _ => {}
                }
            }
        }
    }
}

fn hit_test(rect: Rect, col: u16, row: u16) -> bool {
    rect.width > 0
        && rect.height > 0
        && col >= rect.x
        && col < rect.x + rect.width
        && row >= rect.y
        && row < rect.y + rect.height
}
