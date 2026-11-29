use crossterm::{
    event::{self, DisableMouseCapture, EnableMouseCapture, Event, KeyCode, MouseButton, MouseEventKind},
    execute,
    terminal::{disable_raw_mode, enable_raw_mode, EnterAlternateScreen, LeaveAlternateScreen},
};
use ratatui::{backend::CrosstermBackend, Terminal};
use std::{env, io, path::PathBuf, time::Duration};

mod app;
mod sys;
mod ui;

use app::{App, AppScreen, ChatFilter, GroupFilter, LibraryFilter, MediaFilter, ArchiveFilter};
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
                            // If Help Modal is open
                            if app.show_help_modal {
                                match key.code {
                                    KeyCode::Esc | KeyCode::Char('?') | KeyCode::Char('q') => {
                                        app.show_help_modal = false;
                                    }
                                    _ => {}
                                }
                                continue;
                            }

                            // If Moviebox modal is open
                            if app.show_moviebox_modal {
                                match key.code {
                                    KeyCode::Esc | KeyCode::Char('o') => {
                                        app.show_moviebox_modal = false;
                                    }
                                    KeyCode::Tab => {
                                        app.moviebox_tab = (app.moviebox_tab + 1) % 5;
                                    }
                                    _ => {}
                                }
                                continue;
                            }

                            // Global shortcuts
                            if key.code == KeyCode::Char('?') {
                                app.toggle_help();
                                continue;
                            }

                            // Active text input handling
                            if app.is_chat_input_focused {
                                match key.code {
                                    KeyCode::Enter => {
                                        app.send_chat_message();
                                    }
                                    KeyCode::Esc => {
                                        app.is_chat_input_focused = false;
                                    }
                                    KeyCode::Backspace => {
                                        app.chat_input.pop();
                                    }
                                    KeyCode::Char(c) => {
                                        app.chat_input.push(c);
                                    }
                                    _ => {}
                                }
                            } else if app.is_download_input_focused {
                                match key.code {
                                    KeyCode::Enter => {
                                        app.add_download_task();
                                        app.is_download_input_focused = false;
                                    }
                                    KeyCode::Esc => {
                                        app.is_download_input_focused = false;
                                    }
                                    KeyCode::Backspace => {
                                        app.download_search_input.pop();
                                    }
                                    KeyCode::Char(c) => {
                                        app.download_search_input.push(c);
                                    }
                                    _ => {}
                                }
                            } else if app.is_media_search_focused {
                                match key.code {
                                    KeyCode::Enter => {
                                        app.is_media_search_focused = false;
                                    }
                                    KeyCode::Esc => {
                                        app.is_media_search_focused = false;
                                    }
                                    KeyCode::Backspace => {
                                        app.media_search_input.pop();
                                    }
                                    KeyCode::Char(c) => {
                                        app.media_search_input.push(c);
                                    }
                                    _ => {}
                                }
                            } else {
                                // Workspace keyboard navigation
                                match key.code {
                                    KeyCode::Char('q') => {
                                        app.should_quit = true;
                                        return Ok(());
                                    }

                                    // Workspace switching with numbers 1-9, 0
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

                                    // Arrow navigation
                                    KeyCode::Left => app.prev_workspace(),
                                    KeyCode::Right => app.next_workspace(),

                                    // Theme / Language / Wallpaper
                                    KeyCode::Char('t') => app.cycle_theme(),
                                    KeyCode::Char('l') => app.cycle_locale(),
                                    KeyCode::Char('w') => app.cycle_wallpaper(),
                                    KeyCode::Char('g') => app.toggle_translucent_panels(),
                                    KeyCode::Char('+') | KeyCode::Char('=') => app.adjust_wallpaper_opacity(5),
                                    KeyCode::Char('-') | KeyCode::Char('_') => app.adjust_wallpaper_opacity(-5),

                                    // Workspace-specific keys
                                    _ => {
                                        match app.current_workspace {
                                            WorkspaceArea::Chats => {
                                                match key.code {
                                                    KeyCode::Char('i') | KeyCode::Enter => {
                                                        app.is_chat_input_focused = true;
                                                    }
                                                    KeyCode::Tab => {
                                                        app.chat_filter = match app.chat_filter {
                                                            ChatFilter::All => ChatFilter::Private,
                                                            ChatFilter::Private => ChatFilter::Groups,
                                                            ChatFilter::Groups => ChatFilter::Channels,
                                                            ChatFilter::Channels => ChatFilter::All,
                                                        };
                                                        app.selected_conversation_idx = 0;
                                                    }
                                                    KeyCode::Char('c') => {
                                                        app.add_chat_attachment("documento_assinado.pdf");
                                                    }
                                                    KeyCode::Char('e') => {
                                                        app.insert_chat_emoji(" 🔒 ");
                                                    }
                                                    KeyCode::Char('v') => {
                                                        app.send_chat_voice(5);
                                                    }
                                                    KeyCode::Down | KeyCode::Char('j') => {
                                                        let visible = app.visible_conversations();
                                                        if app.selected_conversation_idx + 1 < visible.len() {
                                                            app.selected_conversation_idx += 1;
                                                        }
                                                    }
                                                    KeyCode::Up | KeyCode::Char('k') => {
                                                        if app.selected_conversation_idx > 0 {
                                                            app.selected_conversation_idx -= 1;
                                                        }
                                                    }
                                                    _ => {}
                                                }
                                            }

                                            WorkspaceArea::Groups => {
                                                match key.code {
                                                    KeyCode::Tab => {
                                                        app.group_filter = match app.group_filter {
                                                            GroupFilter::All => GroupFilter::MyGroups,
                                                            GroupFilter::MyGroups => GroupFilter::Channels,
                                                            GroupFilter::Channels => GroupFilter::Discovery,
                                                            GroupFilter::Discovery => GroupFilter::All,
                                                        };
                                                        app.selected_group_idx = 0;
                                                    }
                                                    KeyCode::Char('n') | KeyCode::Char('+') => {
                                                        app.create_group("Novo Grupo P2P", "Canal de conversação criptografada", false);
                                                    }
                                                    KeyCode::Down | KeyCode::Char('j') => {
                                                        let visible = app.visible_groups();
                                                        if app.selected_group_idx + 1 < visible.len() {
                                                            app.selected_group_idx += 1;
                                                        }
                                                    }
                                                    KeyCode::Up | KeyCode::Char('k') => {
                                                        if app.selected_group_idx > 0 {
                                                            app.selected_group_idx -= 1;
                                                        }
                                                    }
                                                    _ => {}
                                                }
                                            }

                                            WorkspaceArea::Library => {
                                                match key.code {
                                                    KeyCode::Tab => {
                                                        app.library_filter = match app.library_filter {
                                                            LibraryFilter::All => LibraryFilter::Reading,
                                                            LibraryFilter::Reading => LibraryFilter::Completed,
                                                            LibraryFilter::Completed => LibraryFilter::Manga,
                                                            LibraryFilter::Manga => LibraryFilter::Books,
                                                            LibraryFilter::Books => LibraryFilter::All,
                                                        };
                                                        app.selected_book_idx = 0;
                                                    }
                                                    KeyCode::Char('a') | KeyCode::Char('+') => {
                                                        app.status_message = Some("Selecione um arquivo .CBZ/.EPUB para importar.".into());
                                                    }
                                                    KeyCode::Char('o') | KeyCode::Enter => {
                                                        let visible = app.visible_books();
                                                        if let Some(idx) = visible.get(app.selected_book_idx) {
                                                            let b = &app.library_books[*idx];
                                                            app.status_message = Some(format!("Abrindo leitor para '{}'...", b.title));
                                                        }
                                                    }
                                                    KeyCode::Down | KeyCode::Char('j') => {
                                                        let visible = app.visible_books();
                                                        if app.selected_book_idx + 1 < visible.len() {
                                                            app.selected_book_idx += 1;
                                                        }
                                                    }
                                                    KeyCode::Up | KeyCode::Char('k') => {
                                                        if app.selected_book_idx > 0 {
                                                            app.selected_book_idx -= 1;
                                                        }
                                                    }
                                                    _ => {}
                                                }
                                            }

                                            WorkspaceArea::Media => {
                                                match key.code {
                                                    KeyCode::Tab => {
                                                        app.media_filter = match app.media_filter {
                                                            MediaFilter::All => MediaFilter::Movies,
                                                            MediaFilter::Movies => MediaFilter::Series,
                                                            MediaFilter::Series => MediaFilter::Anime,
                                                            MediaFilter::Anime => MediaFilter::Music,
                                                            MediaFilter::Music => MediaFilter::Favorites,
                                                            MediaFilter::Favorites => MediaFilter::All,
                                                        };
                                                        app.selected_media_idx = 0;
                                                    }
                                                    KeyCode::Char('/') | KeyCode::Char('i') => {
                                                        app.is_media_search_focused = true;
                                                    }
                                                    KeyCode::Enter | KeyCode::Char('m') => {
                                                        let visible = app.visible_media();
                                                        if let Some(idx) = visible.get(app.selected_media_idx) {
                                                            let m = &app.media_results[*idx];
                                                            app.status_message = Some(format!("Iniciando MPV player para '{}'...", m.title));
                                                        }
                                                    }
                                                    KeyCode::Char('d') => {
                                                        let visible = app.visible_media();
                                                        if let Some(idx) = visible.get(app.selected_media_idx) {
                                                            app.download_media_to_torlink(*idx);
                                                        }
                                                    }
                                                    KeyCode::Char('f') => {
                                                        let visible = app.visible_media();
                                                        if let Some(idx) = visible.get(app.selected_media_idx) {
                                                            app.toggle_favorite_media(*idx);
                                                        }
                                                    }
                                                    KeyCode::Char('o') => {
                                                        app.show_moviebox_modal = true;
                                                    }
                                                    KeyCode::Char('p') => {
                                                        app.send_mpd("pause");
                                                    }
                                                    KeyCode::Char('n') => {
                                                        app.send_mpd("next");
                                                    }
                                                    KeyCode::Char('s') => {
                                                        app.send_mpd("stop");
                                                    }
                                                    KeyCode::Down | KeyCode::Char('j') => {
                                                        let visible = app.visible_media();
                                                        if app.selected_media_idx + 1 < visible.len() {
                                                            app.selected_media_idx += 1;
                                                        }
                                                    }
                                                    KeyCode::Up | KeyCode::Char('k') => {
                                                        if app.selected_media_idx > 0 {
                                                            app.selected_media_idx -= 1;
                                                        }
                                                    }
                                                    _ => {}
                                                }
                                            }

                                            WorkspaceArea::Downloads => {
                                                match key.code {
                                                    KeyCode::Tab => {
                                                        app.selected_category_idx = (app.selected_category_idx + 1) % app.download_categories.len();
                                                        app.selected_download_idx = 0;
                                                    }
                                                    KeyCode::Char('a') | KeyCode::Char('i') | KeyCode::Enter => {
                                                        app.is_download_input_focused = true;
                                                    }
                                                    KeyCode::Char('p') => {
                                                        app.toggle_download_pause();
                                                    }
                                                    KeyCode::Char('d') => {
                                                        app.delete_download_task();
                                                    }
                                                    KeyCode::Char('c') => {
                                                        app.clear_completed_downloads();
                                                    }
                                                    KeyCode::Down | KeyCode::Char('j') => {
                                                        let visible = app.visible_downloads();
                                                        if app.selected_download_idx + 1 < visible.len() {
                                                            app.selected_download_idx += 1;
                                                        }
                                                    }
                                                    KeyCode::Up | KeyCode::Char('k') => {
                                                        if app.selected_download_idx > 0 {
                                                            app.selected_download_idx -= 1;
                                                        }
                                                    }
                                                    _ => {}
                                                }
                                            }

                                            WorkspaceArea::Archive => {
                                                match key.code {
                                                    KeyCode::Tab => {
                                                        app.archive_filter = match app.archive_filter {
                                                            ArchiveFilter::All => ArchiveFilter::AuditedClaims,
                                                            ArchiveFilter::AuditedClaims => ArchiveFilter::Evidence,
                                                            ArchiveFilter::Evidence => ArchiveFilter::Refutations,
                                                            ArchiveFilter::Refutations => ArchiveFilter::MyPublications,
                                                            ArchiveFilter::MyPublications => ArchiveFilter::All,
                                                        };
                                                        app.selected_article_idx = 0;
                                                    }
                                                    KeyCode::Down | KeyCode::Char('j') => {
                                                        if app.selected_article_idx + 1 < app.archive_articles.len() {
                                                            app.selected_article_idx += 1;
                                                        }
                                                    }
                                                    KeyCode::Up | KeyCode::Char('k') => {
                                                        if app.selected_article_idx > 0 {
                                                            app.selected_article_idx -= 1;
                                                        }
                                                    }
                                                    _ => {}
                                                }
                                            }

                                            WorkspaceArea::Settings => {
                                                match key.code {
                                                    KeyCode::Char('o') => {
                                                        app.toggle_embedded_tor();
                                                    }
                                                    KeyCode::Char('r') => {
                                                        app.regenerate_onion_v3();
                                                    }
                                                    KeyCode::Char('w') => {
                                                        app.cycle_wallpaper();
                                                    }
                                                    KeyCode::Char('g') => {
                                                        app.toggle_translucent_panels();
                                                    }
                                                    KeyCode::Char('+') | KeyCode::Char('=') => {
                                                        app.adjust_wallpaper_opacity(5);
                                                    }
                                                    KeyCode::Char('-') | KeyCode::Char('_') => {
                                                        app.adjust_wallpaper_opacity(-5);
                                                    }
                                                    _ => {}
                                                }
                                            }

                                            _ => {}
                                        }
                                    }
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
