use crossterm::{
    event::{self, DisableMouseCapture, EnableMouseCapture, Event, KeyCode, KeyModifiers, MouseButton, MouseEventKind},
    execute,
    terminal::{disable_raw_mode, enable_raw_mode, EnterAlternateScreen, LeaveAlternateScreen},
};
use ratatui::{backend::CrosstermBackend, Terminal};
use std::{env, io, path::PathBuf, time::Duration};

mod app;
mod sys;
mod ui;

use app::{ActivePane, App, AppScreen};
use nix_config::{NixConfig, NixPaths, ThemeMode};
use nix_core::WorkspaceArea;
use nix_i18n::Locale;

#[tokio::main]
async fn main() -> Result<(), Box<dyn std::error::Error>> {
    let args: Vec<String> = env::args().collect();
    let mut force_boot = false;
    let mut force_portable = false;
    let mut custom_dir: Option<PathBuf> = None;
    let mut cli_theme: Option<ThemeMode> = None;
    let mut cli_lang: Option<Locale> = None;

    let mut i = 1;
    while i < args.len() {
        match args[i].as_str() {
            "--boot" => force_boot = true,
            "--portable" => force_portable = true,
            "--data-dir" if i + 1 < args.len() => {
                custom_dir = Some(PathBuf::from(&args[i + 1]));
                i += 1;
            }
            "--theme" if i + 1 < args.len() => {
                cli_theme = match args[i + 1].as_str() {
                    "violet" => Some(ThemeMode::Violet),
                    "amoled" => Some(ThemeMode::Amoled),
                    "crt" | "green" => Some(ThemeMode::CrtGreen),
                    "amber" => Some(ThemeMode::Amber),
                    _ => None,
                };
                i += 1;
            }
            "--lang" if i + 1 < args.len() => {
                cli_lang = Some(Locale::parse(&args[i + 1]));
                i += 1;
            }
            _ => {}
        }
        i += 1;
    }

    let paths = NixPaths::resolve(custom_dir.as_deref(), force_portable);
    paths.ensure_directories()?;

    let config_file = paths.config_dir.join("config.json");
    let mut config = NixConfig::load_or_default(&config_file);

    if let Some(t) = cli_theme {
        config.theme = t;
    }
    if let Some(l) = cli_lang {
        config.language = l.code().to_string();
    }

    // Setup terminal
    enable_raw_mode()?;
    let mut stdout = io::stdout();
    execute!(stdout, EnterAlternateScreen, EnableMouseCapture)?;
    let backend = CrosstermBackend::new(stdout);
    let mut terminal = Terminal::new(backend)?;

    let mut app = App::new(config, &paths.data_dir, force_boot);

    let res = run_app(&mut terminal, &mut app).await;

    // Restore terminal
    disable_raw_mode()?;
    execute!(
        terminal.backend_mut(),
        LeaveAlternateScreen,
        DisableMouseCapture
    )?;
    terminal.show_cursor()?;

    if let Err(err) = res {
        eprintln!("Error running TUI: {:#?}", err);
    }

    Ok(())
}

async fn run_app<B: ratatui::backend::Backend>(
    terminal: &mut Terminal<B>,
    app: &mut App,
) -> io::Result<()> {
    loop {
        terminal.draw(|f| ui::render(app, f))?;

        if app.should_quit {
            return Ok(());
        }

        if event::poll(Duration::from_millis(50))? {
            match event::read()? {
                Event::Mouse(mouse) => {
                    match mouse.kind {
                        MouseEventKind::Down(MouseButton::Left) => {
                            let size = terminal.size()?;
                            app.handle_mouse_click(mouse.column, mouse.row, size.width, size.height);
                        }
                        MouseEventKind::ScrollDown => {
                            app.next_workspace();
                        }
                        MouseEventKind::ScrollUp => {
                            app.prev_workspace();
                        }
                        _ => {}
                    }
                }

                Event::Key(key) => {
                    match app.screen {
                        AppScreen::BootSequence => {
                            match key.code {
                                KeyCode::Enter | KeyCode::Char(' ') | KeyCode::Right => {
                                    app.advance_boot();
                                }
                                KeyCode::Esc => {
                                    app.screen = AppScreen::Workspace;
                                }
                                KeyCode::Char('q') => {
                                    app.should_quit = true;
                                    return Ok(());
                                }
                                _ => {}
                            }
                        }

                        AppScreen::Workspace => {
                            if app.is_command_mode {
                                match key.code {
                                    KeyCode::Enter => {
                                        app.execute_command();
                                    }
                                    KeyCode::Esc => {
                                        app.is_command_mode = false;
                                        app.command_buffer.clear();
                                    }
                                    KeyCode::Backspace => {
                                        app.command_buffer.pop();
                                    }
                                    KeyCode::Char(c) => {
                                        app.command_buffer.push(c);
                                    }
                                    _ => {}
                                }
                            } else {
                                // Normal workspace keyboard navigation
                                match key.code {
                                    KeyCode::Char('q') => {
                                        app.should_quit = true;
                                        return Ok(());
                                    }
                                    KeyCode::Char(':') => {
                                        app.is_command_mode = true;
                                        app.command_buffer.clear();
                                    }
                                    KeyCode::Char('1') => app.current_workspace = WorkspaceArea::Home,
                                    KeyCode::Char('2') => app.current_workspace = WorkspaceArea::Chats,
                                    KeyCode::Char('3') => app.current_workspace = WorkspaceArea::Groups,
                                    KeyCode::Char('4') => app.current_workspace = WorkspaceArea::Library,
                                    KeyCode::Char('5') => app.current_workspace = WorkspaceArea::Media,
                                    KeyCode::Char('6') => app.current_workspace = WorkspaceArea::Downloads,
                                    KeyCode::Char('7') => app.current_workspace = WorkspaceArea::Archive,
                                    KeyCode::Char('8') => app.current_workspace = WorkspaceArea::Crypto,
                                    KeyCode::Char('9') => app.current_workspace = WorkspaceArea::OffGrid,
                                    KeyCode::Char('0') => app.current_workspace = WorkspaceArea::Settings,

                                    KeyCode::Char('k') if key.modifiers.contains(KeyModifiers::CONTROL) => {
                                        app.is_command_mode = true;
                                        app.command_buffer.clear();
                                    }
                                    KeyCode::Char('j') | KeyCode::Down => {
                                        app.next_workspace();
                                    }
                                    KeyCode::Char('k') | KeyCode::Up => {
                                        app.prev_workspace();
                                    }
                                    KeyCode::Tab => {
                                        app.active_pane = match app.active_pane {
                                            ActivePane::WorkspacesList => ActivePane::MainContent,
                                            ActivePane::MainContent => ActivePane::WorkspacesList,
                                        };
                                    }
                                    KeyCode::Char('b') => {
                                        app.screen = AppScreen::BootSequence;
                                        app.boot_step = 0;
                                    }
                                    _ => {}
                                }
                            }
                        }
                    }
                }

                _ => {}
            }
        }
    }
}
