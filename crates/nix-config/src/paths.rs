use directories::ProjectDirs;
use std::path::{Path, PathBuf};

#[derive(Debug, Clone)]
pub struct NixPaths {
    pub config_dir: PathBuf,
    pub data_dir: PathBuf,
    pub cache_dir: PathBuf,
    pub is_portable: bool,
}

impl NixPaths {
    pub fn resolve(custom_data_dir: Option<&Path>, force_portable: bool) -> Self {
        // 1. Check explicit custom data directory
        if let Some(dir) = custom_data_dir {
            return Self {
                config_dir: dir.join("config"),
                data_dir: dir.join("data"),
                cache_dir: dir.join("cache"),
                is_portable: true,
            };
        }

        // 2. Check portable execution marker
        let local_data = PathBuf::from("./portable_data");
        if force_portable || local_data.exists() {
            return Self {
                config_dir: local_data.join("config"),
                data_dir: local_data.join("data"),
                cache_dir: local_data.join("cache"),
                is_portable: true,
            };
        }

        // 3. Fallback to standard XDG directories on Linux/Unix
        if let Some(proj_dirs) = ProjectDirs::from("org", "nix", "nix") {
            Self {
                config_dir: proj_dirs.config_dir().to_path_buf(),
                data_dir: proj_dirs.data_dir().to_path_buf(),
                cache_dir: proj_dirs.cache_dir().to_path_buf(),
                is_portable: false,
            }
        } else {
            // Absolute fallback to home or local directory
            let home = std::env::var("HOME").unwrap_or_else(|_| ".".into());
            let base = PathBuf::from(home).join(".nix");
            Self {
                config_dir: base.join("config"),
                data_dir: base.join("data"),
                cache_dir: base.join("cache"),
                is_portable: false,
            }
        }
    }

    pub fn ensure_directories(&self) -> std::io::Result<()> {
        std::fs::create_dir_all(&self.config_dir)?;
        std::fs::create_dir_all(&self.data_dir)?;
        std::fs::create_dir_all(&self.cache_dir)?;
        Ok(())
    }
}
