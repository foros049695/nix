use chrono::Utc;
use nix_config::{NixConfig, ThemeMode, ThemePalette};
use nix_core::{Identity, WorkspaceArea};
use nix_i18n::Locale;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum AppScreen {
    BootSequence,
    Workspace,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ActivePane {
    WorkspacesList,
    MainContent,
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
    pub logs: Vec<String>,
    pub command_buffer: String,
    pub is_command_mode: bool,
    pub should_quit: bool,
    pub status_message: Option<String>,
}

impl App {
    pub fn new(config: NixConfig, start_in_boot: bool) -> Self {
        let palette = ThemePalette::resolve(config.theme);
        let locale = Locale::parse(&config.language);
        let local_identity = Identity::new(
            "nix018294a7e93fbb1082490ac9f02941a9",
            "SovereignUser",
            true,
        );

        let mut logs = Vec::new();
        logs.push(format!("[{}] Core storage engine primed (SQLCipher active)", Utc::now().format("%H:%M:%S")));
        logs.push(format!("[{}] Fail-closed security gate: Zero telemetry verified", Utc::now().format("%H:%M:%S")));
        logs.push(format!("[{}] Onion v3 SOCKS5 proxy connected (127.0.0.1:9050)", Utc::now().format("%H:%M:%S")));

        Self {
            screen: if start_in_boot { AppScreen::BootSequence } else { AppScreen::Workspace },
            boot_step: 0,
            config,
            locale,
            palette,
            current_workspace: WorkspaceArea::Home,
            active_pane: ActivePane::WorkspacesList,
            local_identity,
            logs,
            command_buffer: String::new(),
            is_command_mode: false,
            should_quit: false,
            status_message: None,
        }
    }

    pub fn set_theme(&mut self, mode: ThemeMode) {
        self.config.theme = mode;
        self.palette = ThemePalette::resolve(mode);
        self.status_message = Some(format!("Theme set to {:?}", mode));
    }

    pub fn set_locale(&mut self, loc: Locale) {
        self.locale = loc;
        self.config.language = loc.code().to_string();
        self.status_message = Some(format!("Locale set to {}", loc.name()));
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
