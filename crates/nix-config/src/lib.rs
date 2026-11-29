pub mod paths;
pub mod theme;

use nix_core::TransportMode;
use serde::{Deserialize, Serialize};
use std::path::Path;

pub use paths::NixPaths;
pub use theme::{ColorRgb, ThemeMode, ThemePalette, WallpaperMode};

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct NixConfig {
    pub language: String,
    pub theme: ThemeMode,
    pub wallpaper_mode: WallpaperMode,
    pub wallpaper_opacity: u8,
    pub translucent_panels: bool,
    pub custom_wallpaper_path: Option<String>,
    pub crt_scanlines: bool,
    pub vim_navigation: bool,
    pub mpd_address: String,
    pub tor_socks_address: String,
    pub default_transport: TransportMode,
    pub strict_off_grid: bool,
    pub zero_telemetry: bool,
}

impl Default for NixConfig {
    fn default() -> Self {
        Self {
            language: "en".into(),
            theme: ThemeMode::Violet,
            wallpaper_mode: WallpaperMode::CyberGrid,
            wallpaper_opacity: 24,
            translucent_panels: true,
            custom_wallpaper_path: None,
            crt_scanlines: false,
            vim_navigation: true,
            mpd_address: "127.0.0.1:6600".into(),
            tor_socks_address: "127.0.0.1:9050".into(),
            default_transport: TransportMode::TorOnionV3,
            strict_off_grid: false,
            zero_telemetry: true,
        }
    }
}

impl NixConfig {
    pub fn load_or_default(config_path: &Path) -> Self {
        if config_path.exists() {
            if let Ok(content) = std::fs::read_to_string(config_path) {
                if let Ok(cfg) = serde_json::from_str(&content) {
                    return cfg;
                }
            }
        }
        Self::default()
    }

    pub fn save(&self, config_path: &Path) -> std::io::Result<()> {
        if let Some(parent) = config_path.parent() {
            std::fs::create_dir_all(parent)?;
        }
        let json = serde_json::to_string_pretty(self)?;
        std::fs::write(config_path, json)?;
        Ok(())
    }
}
