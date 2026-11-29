use serde::{Deserialize, Serialize};

/// Section 8: Core Workspaces in the Nix Next Generation Architecture
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum WorkspaceArea {
    /// 01 Home: Dashboard, system status, cryptographic identity, announcements
    Home = 1,
    /// 02 Chats: E2EE direct conversations & saved notes
    Chats = 2,
    /// 03 Groups: Private community spaces, forums & channels
    Groups = 3,
    /// 04 Library: BookManager, manga tracking, ComicInfo.xml metadata
    Library = 4,
    /// 05 Media: Cultural index, STRM/MovieBox-TUI search, MPD music
    Media = 5,
    /// 06 Downloads: aria2c, spotdl, yt-dlp & torrent index
    Downloads = 6,
    /// 07 Archive: Sovereign encrypted file and document vault
    Archive = 7,
    /// 08 Crypto: Non-custodial Monero P2P marketplace & atomic exchange
    Crypto = 8,
    /// 09 Off-Grid: BLE mesh & LoRa radio communications
    OffGrid = 9,
    /// 10 Settings: Configuration, theme switcher & cryptographic keyrings
    Settings = 10,
}

impl WorkspaceArea {
    pub const ALL: [WorkspaceArea; 10] = [
        WorkspaceArea::Home,
        WorkspaceArea::Chats,
        WorkspaceArea::Groups,
        WorkspaceArea::Library,
        WorkspaceArea::Media,
        WorkspaceArea::Downloads,
        WorkspaceArea::Archive,
        WorkspaceArea::Crypto,
        WorkspaceArea::OffGrid,
        WorkspaceArea::Settings,
    ];

    pub fn code(&self) -> &'static str {
        match self {
            WorkspaceArea::Home => "01",
            WorkspaceArea::Chats => "02",
            WorkspaceArea::Groups => "03",
            WorkspaceArea::Library => "04",
            WorkspaceArea::Media => "05",
            WorkspaceArea::Downloads => "06",
            WorkspaceArea::Archive => "07",
            WorkspaceArea::Crypto => "08",
            WorkspaceArea::OffGrid => "09",
            WorkspaceArea::Settings => "10",
        }
    }

    pub fn title_en(&self) -> &'static str {
        match self {
            WorkspaceArea::Home => "Home",
            WorkspaceArea::Chats => "Chats",
            WorkspaceArea::Groups => "Groups",
            WorkspaceArea::Library => "Library",
            WorkspaceArea::Media => "Media",
            WorkspaceArea::Downloads => "Downloads",
            WorkspaceArea::Archive => "Archive",
            WorkspaceArea::Crypto => "Crypto",
            WorkspaceArea::OffGrid => "Off-grid",
            WorkspaceArea::Settings => "Settings",
        }
    }

    pub fn description_en(&self) -> &'static str {
        match self {
            WorkspaceArea::Home => "Sovereign dashboard, fingerprint & activity journal",
            WorkspaceArea::Chats => "End-to-end encrypted direct messaging and saved notes",
            WorkspaceArea::Groups => "Private spaces, encrypted channels and forum threads",
            WorkspaceArea::Library => "BookManager manga, books and ComicInfo.xml tracking",
            WorkspaceArea::Media => "Cultural index, streaming search and MPD audio playback",
            WorkspaceArea::Downloads => "Accelerated download engine with aria2c, spotdl and yt-dlp",
            WorkspaceArea::Archive => "Permanent encrypted personal document vault",
            WorkspaceArea::Crypto => "Non-custodial Monero P2P marketplace and wallet",
            WorkspaceArea::OffGrid => "Autonomous Bluetooth BLE mesh and LoRa radio mesh",
            WorkspaceArea::Settings => "System configuration, themes, fonts and cryptographic keys",
        }
    }
}
