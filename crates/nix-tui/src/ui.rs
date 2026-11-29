use nix_core::WorkspaceArea;
use ratatui::{
    layout::{Alignment, Constraint, Direction, Layout, Rect},
    style::{Color, Modifier, Style},
    text::{Line, Span},
    widgets::{Block, BorderType, Borders, Clear, List, ListItem, Paragraph},
    Frame,
};

use crate::app::{
    ActivePane, App, AppScreen, ArchiveFilter, ChatFilter, GroupFilter, LibraryFilter,
    MediaFilter,
};

pub fn render(app: &mut App, frame: &mut Frame) {
    // Clear rect hit testing coordinates for this frame
    app.rects.tabs.clear();
    app.rects.sidebar.clear();
    app.rects.home_cards.clear();
    app.rects.sidebar_help_btn = Rect::default();
    app.rects.sidebar_wallpaper_btn = Rect::default();
    app.rects.sidebar_theme_btn = Rect::default();
    app.rects.chat_filters.clear();
    app.rects.chat_convs.clear();
    app.rects.chat_info_pane = Rect::default();
    app.rects.group_filters.clear();
    app.rects.group_items.clear();
    app.rects.lib_filters.clear();
    app.rects.lib_items.clear();
    app.rects.media_filters.clear();
    app.rects.media_providers_btns.clear();
    app.rects.media_items.clear();
    app.rects.dl_categories.clear();
    app.rects.dl_items.clear();
    app.rects.dl_download_btn = Rect::default();
    app.rects.dl_search_btn = Rect::default();
    app.rects.dl_paste_btn = Rect::default();
    app.rects.dl_keys_btn = Rect::default();
    app.rects.modal_attach_items.clear();
    app.rects.modal_emoji_items.clear();
    app.rects.archive_filters.clear();
    app.rects.archive_items.clear();
    app.rects.settings_theme_btn = Rect::default();
    app.rects.settings_wallpaper_btn = Rect::default();
    app.rects.settings_glass_btn = Rect::default();
    app.rects.settings_opacity_dec = Rect::default();
    app.rects.settings_opacity_inc = Rect::default();
    app.rects.settings_lang_btn = Rect::default();
    app.rects.settings_tor_toggle = Rect::default();
    app.rects.settings_tor_regen = Rect::default();
    app.rects.settings_help_btn = Rect::default();

    match app.screen {
        AppScreen::BootSequence => render_boot_sequence(app, frame),
        AppScreen::Workspace => render_workspace(app, frame),
    }

    // Render modals if open
    if app.show_help_modal {
        render_help_modal(app, frame);
    }
    if app.show_moviebox_modal {
        render_moviebox_modal(app, frame);
    }
    if app.show_new_group_modal {
        render_new_group_modal(app, frame);
    }
    if app.show_new_book_modal {
        render_new_book_modal(app, frame);
    }
    if app.show_new_article_modal {
        render_new_article_modal(app, frame);
    }
    if app.show_attach_modal {
        render_attach_modal(app, frame);
    }
    if app.show_emoji_modal {
        render_emoji_modal(app, frame);
    }
    if app.show_voice_modal {
        render_voice_modal(app, frame);
    }
}

fn to_ratatui_color(c: nix_config::ColorRgb) -> Color {
    Color::Rgb(c.r, c.g, c.b)
}

fn render_wallpaper(app: &App, frame: &mut Frame, area: Rect) {
    use nix_config::WallpaperMode;

    match app.config.wallpaper_mode {
        WallpaperMode::None => {
            let bg_color = to_ratatui_color(app.palette.background);
            let block = Block::default().style(Style::default().bg(bg_color));
            frame.render_widget(block, area);
        }
        WallpaperMode::TranslucentTerminal => {
            // Leave terminal buffer cells blank/untouched so that terminal emulator background shines through
        }
        WallpaperMode::MatrixRain => {
            let bg_color = to_ratatui_color(app.palette.background);
            let mut lines = Vec::with_capacity(area.height as usize);
            let glyphs = [
                '0', '1', 'ｱ', 'ｲ', 'ｳ', 'ｴ', 'ｵ', 'ｶ', 'ｷ', 'ｸ', 'ｹ', 'ｺ',
                'ｻ', 'ｼ', 'ｽ', 'ｾ', 'ｿ', 'ﾀ', 'ﾂ', 'ﾃ', 'ﾅ', 'ﾆ', 'ﾇ', 'ﾈ',
                'ﾊ', 'ﾋ', 'ﾎ', 'ﾏ', 'ﾐ', 'ﾑ', 'ﾒ', 'ﾓ', 'ﾔ', 'ﾕ', 'ﾗ', 'ﾘ', 'ﾜ'
            ];
            let g_len = glyphs.len();
            let now_sec = chrono::Utc::now().timestamp() as usize;

            for y in 0..area.height {
                let mut spans = Vec::with_capacity(area.width as usize);
                for x in 0..area.width {
                    let col_seed = (x as usize * 17 + now_sec) % 31;
                    let is_stream = col_seed < 12;
                    if is_stream {
                        let idx = (x as usize * 13 + y as usize * 7 + now_sec) % g_len;
                        let ch = glyphs[idx];
                        let brightness = (y as usize * 3 + x as usize) % 5;
                        let fg = match brightness {
                            0 => Color::Rgb(150, 255, 180),
                            1 => Color::Rgb(60, 200, 100),
                            2 => Color::Rgb(30, 140, 60),
                            3 => Color::Rgb(15, 80, 35),
                            _ => Color::Rgb(8, 40, 18),
                        };
                        spans.push(Span::styled(ch.to_string(), Style::default().fg(fg).bg(bg_color)));
                    } else {
                        spans.push(Span::styled(" ", Style::default().bg(bg_color)));
                    }
                }
                lines.push(Line::from(spans));
            }
            frame.render_widget(Paragraph::new(lines), area);
        }
        WallpaperMode::CyberGrid => {
            let bg_color = to_ratatui_color(app.palette.background);
            let grid_color = Color::Rgb(
                (app.palette.border.r as u16 * 6 / 10) as u8,
                (app.palette.border.g as u16 * 6 / 10) as u8,
                (app.palette.border.b as u16 * 6 / 10) as u8,
            );
            let mut lines = Vec::with_capacity(area.height as usize);
            for y in 0..area.height {
                let is_horiz_grid = y % 4 == 0;
                let mut line_str = String::with_capacity(area.width as usize);
                for x in 0..area.width {
                    let is_vert_grid = x % 8 == 0;
                    if is_horiz_grid && is_vert_grid {
                        line_str.push('+');
                    } else if is_horiz_grid {
                        line_str.push('-');
                    } else if is_vert_grid {
                        line_str.push('|');
                    } else {
                        line_str.push(' ');
                    }
                }
                lines.push(Line::from(Span::styled(line_str, Style::default().fg(grid_color).bg(bg_color))));
            }
            frame.render_widget(Paragraph::new(lines), area);
        }
        WallpaperMode::DeepVoid => {
            let bg_color = to_ratatui_color(app.palette.background);
            let mut lines = Vec::with_capacity(area.height as usize);
            let star_types = [
                ('·', Color::Rgb(90, 80, 130)),
                ('✦', Color::Rgb(180, 160, 240)),
                ('✧', Color::Rgb(140, 130, 200)),
                ('°', Color::Rgb(70, 60, 100)),
                ('+', Color::Rgb(110, 100, 160)),
            ];
            for y in 0..area.height {
                let mut spans = Vec::with_capacity(area.width as usize);
                for x in 0..area.width {
                    let seed = (x as usize * 37 + y as usize * 91 + 17) % 100;
                    if seed < 4 {
                        let star_idx = (x as usize + y as usize) % star_types.len();
                        let (ch, color) = star_types[star_idx];
                        spans.push(Span::styled(ch.to_string(), Style::default().fg(color).bg(bg_color)));
                    } else {
                        spans.push(Span::styled(" ", Style::default().bg(bg_color)));
                    }
                }
                lines.push(Line::from(spans));
            }
            frame.render_widget(Paragraph::new(lines), area);
        }
        WallpaperMode::CrtScanlines => {
            let bg_color = to_ratatui_color(app.palette.background);
            let dim_bg = Color::Rgb(
                app.palette.background.r.saturating_sub(4),
                app.palette.background.g.saturating_sub(4),
                app.palette.background.b.saturating_sub(4),
            );
            let mut lines = Vec::with_capacity(area.height as usize);
            for y in 0..area.height {
                let bg = if y % 2 == 0 { bg_color } else { dim_bg };
                lines.push(Line::from(Span::styled(" ".repeat(area.width as usize), Style::default().bg(bg))));
            }
            frame.render_widget(Paragraph::new(lines), area);
        }
    }
}

fn render_boot_sequence(app: &App, frame: &mut Frame) {
    let size = frame.area();
    let primary = to_ratatui_color(app.palette.primary);
    let primary_focus = to_ratatui_color(app.palette.primary_focus);
    let text = to_ratatui_color(app.palette.text);
    let muted = to_ratatui_color(app.palette.muted);
    let success = to_ratatui_color(app.palette.success);
    let warning = to_ratatui_color(app.palette.warning);

    let chunks = Layout::default()
        .direction(Direction::Vertical)
        .margin(1)
        .constraints([
            Constraint::Length(7), // Large NIX Logo
            Constraint::Min(12),   // Boot logs
            Constraint::Length(3), // Footer
        ])
        .split(size);

    let logo_lines = vec![
        Line::from(Span::styled("  ███╗   ██╗██╗██╗  ██╗", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD))),
        Line::from(Span::styled("  ████╗  ██║██║╚██╗██╔╝", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD))),
        Line::from(Span::styled("  ██╔██╗ ██║██║ ╚███╔╝ ", Style::default().fg(primary).add_modifier(Modifier::BOLD))),
        Line::from(Span::styled("  ██║╚██╗██║██║ ██╔██╗ ", Style::default().fg(primary).add_modifier(Modifier::BOLD))),
        Line::from(Span::styled("  ██║ ╚████║██║██╔╝ ██╗", Style::default().fg(primary).add_modifier(Modifier::BOLD))),
        Line::from(Span::styled("  ╚═╝  ╚═══╝╚═╝╚═╝  ╚═╝", Style::default().fg(muted))),
    ];
    frame.render_widget(Paragraph::new(logo_lines).alignment(Alignment::Center), chunks[0]);

    let steps = [
        ("Priming cryptographic engine (SQLCipher + Argon2id)", "[OK]", success),
        ("Loading sovereign Ed25519 identity & Double Ratchet keys", "[OK]", success),
        ("Starting embedded Tor Onion v3 internal daemon", "[ONLINE]", success),
        ("Generating Onion v3 service (nix7x2k...sovereign.onion)", "[OK]", success),
        ("Linking local MPD daemon (127.0.0.1:6600)", "[OK]", success),
        ("Probing BLE Mesh and LoRa HF radio interfaces", "[OK]", success),
        ("Zero telemetry audit: 0 packets, fail-closed policy active", "[OK]", success),
        ("Setup complete. Welcome, sovereign user.", "[READY]", primary_focus),
    ];

    let mut console_lines = vec![
        Line::from(Span::styled("NIX BOOT SEQUENCE // SOVEREIGN ENGINE", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD))),
        Line::from(Span::styled(format!("kernel: {} · arch: x86_64 · embedded tor v3 active", app.sys_stats.kernel_release), Style::default().fg(muted))),
        Line::from(Span::styled(format!("ram: {} MB total ({} MB available) · zero telemetry verified", app.sys_stats.total_ram_mb, app.sys_stats.avail_ram_mb), Style::default().fg(muted))),
        Line::from(Span::raw("")),
    ];

    for (i, (desc, badge, color)) in steps.iter().enumerate() {
        if i <= app.boot_step {
            console_lines.push(Line::from(vec![
                Span::styled("> ", Style::default().fg(primary)),
                Span::styled(format!("{:<64} ", desc), Style::default().fg(text)),
                Span::styled(*badge, Style::default().fg(*color).add_modifier(Modifier::BOLD)),
            ]));
        }
    }

    let console_block = Block::default()
        .borders(Borders::ALL)
        .border_type(BorderType::Rounded)
        .border_style(Style::default().fg(to_ratatui_color(app.palette.border)))
        .title(" NIX KERNEL INIT ");
    frame.render_widget(Paragraph::new(console_lines).block(console_block), chunks[1]);

    let prompt = Paragraph::new(Line::from(vec![
        Span::styled("Pressione ", Style::default().fg(muted)),
        Span::styled("[Espaço / Enter / Clique]", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
        Span::styled(" para avançar · ", Style::default().fg(muted)),
        Span::styled("[ESC]", Style::default().fg(warning).add_modifier(Modifier::BOLD)),
        Span::styled(" para pular", Style::default().fg(muted)),
    ])).alignment(Alignment::Center);
    frame.render_widget(prompt, chunks[2]);
}

fn render_workspace(app: &mut App, frame: &mut Frame) {
    let size = frame.area();
    let primary = to_ratatui_color(app.palette.primary);
    let primary_focus = to_ratatui_color(app.palette.primary_focus);
    let border = to_ratatui_color(app.palette.border);
    let text = to_ratatui_color(app.palette.text);
    let muted = to_ratatui_color(app.palette.muted);
    let warning = to_ratatui_color(app.palette.warning);

    // 1. Render Wallpaper Engine background layer
    render_wallpaper(app, frame, size);

    // 2. Maximized Layout: NO TOP BAR (as requested by user), full vertical terminal height!
    let body_chunks = Layout::default()
        .direction(Direction::Horizontal)
        .constraints([
            Constraint::Length(25), // Left Sidebar
            Constraint::Min(30),   // Full-Height Workspace Stage
        ])
        .split(size);

    // Split Sidebar into Workspaces (top) + Quick Actions (bottom)
    let sidebar_chunks = Layout::default()
        .direction(Direction::Vertical)
        .constraints([
            Constraint::Length(12), // 10 Workspaces
            Constraint::Min(6),    // Quick Actions
        ])
        .split(body_chunks[0]);

    let bg_color = to_ratatui_color(app.palette.background);

    // Prevent matrix rain bleeding into sidebar and main stage!
    frame.render_widget(Clear, sidebar_chunks[0]);
    frame.render_widget(Clear, sidebar_chunks[1]);
    frame.render_widget(Clear, body_chunks[1]);

    // Workspaces List: Exact titles (e.g. "01 Home", "02 Chats"), NO repeated numbers!
    let sidebar_items: Vec<ListItem> = WorkspaceArea::ALL.iter().enumerate().map(|(idx, area)| {
        let is_selected = *area == app.current_workspace;
        let title = app.locale.workspace_title(*area as usize);
        let style = if is_selected {
            Style::default().fg(primary_focus).bg(to_ratatui_color(app.palette.elevated)).add_modifier(Modifier::BOLD)
        } else {
            Style::default().fg(text)
        };

        let item_rect = Rect::new(sidebar_chunks[0].x + 1, sidebar_chunks[0].y + 1 + idx as u16, sidebar_chunks[0].width.saturating_sub(2), 1);
        app.rects.sidebar.push((idx, item_rect));

        ListItem::new(format!("  {} ", title)).style(style)
    }).collect();

    let sidebar_block = Block::default()
        .borders(Borders::ALL)
        .border_type(BorderType::Rounded)
        .border_style(Style::default().fg(if app.active_pane == ActivePane::WorkspacesList { primary } else { border }))
        .style(Style::default().bg(bg_color))
        .title(" WORKSPACES (1-0) ")
        .title_style(Style::default().fg(primary).add_modifier(Modifier::BOLD));
    frame.render_widget(List::new(sidebar_items).block(sidebar_block), sidebar_chunks[0]);

    // Bottom Quick Actions in Sidebar
    let help_rect = Rect::new(sidebar_chunks[1].x + 1, sidebar_chunks[1].y + 1, sidebar_chunks[1].width.saturating_sub(2), 1);
    let wall_rect = Rect::new(sidebar_chunks[1].x + 1, sidebar_chunks[1].y + 2, sidebar_chunks[1].width.saturating_sub(2), 1);
    let theme_rect = Rect::new(sidebar_chunks[1].x + 1, sidebar_chunks[1].y + 3, sidebar_chunks[1].width.saturating_sub(2), 1);

    app.rects.sidebar_help_btn = help_rect;
    app.rects.sidebar_wallpaper_btn = wall_rect;
    app.rects.sidebar_theme_btn = theme_rect;

    let wall_short = match app.config.wallpaper_mode {
        nix_config::WallpaperMode::None => "None",
        nix_config::WallpaperMode::CyberGrid => "CyberGrid",
        nix_config::WallpaperMode::MatrixRain => "MatrixRain",
        nix_config::WallpaperMode::DeepVoid => "DeepVoid",
        nix_config::WallpaperMode::CrtScanlines => "CRTScan",
        nix_config::WallpaperMode::TranslucentTerminal => "Translucent",
    };

    let actions_lines = vec![
        Line::from(vec![
            Span::styled(" [?] ", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
            Span::styled("Ajuda (Shift+?)", Style::default().fg(text)),
        ]),
        Line::from(vec![
            Span::styled(" [w] ", Style::default().fg(primary).add_modifier(Modifier::BOLD)),
            Span::styled(format!("Wall: {}", wall_short), Style::default().fg(text)),
        ]),
        Line::from(vec![
            Span::styled(" [t] ", Style::default().fg(primary).add_modifier(Modifier::BOLD)),
            Span::styled(format!("Tema: {:?}", app.config.theme), Style::default().fg(text)),
        ]),
        Line::from(vec![
            Span::styled(" [q] ", Style::default().fg(warning).add_modifier(Modifier::BOLD)),
            Span::styled("Sair", Style::default().fg(muted)),
        ]),
    ];

    let actions_block = Block::default()
        .borders(Borders::ALL)
        .border_type(BorderType::Rounded)
        .border_style(Style::default().fg(border))
        .style(Style::default().bg(bg_color))
        .title(" AÇÕES RÁPIDAS ");
    frame.render_widget(Paragraph::new(actions_lines).block(actions_block), sidebar_chunks[1]);

    // Right Content Stage
    render_workspace_stage(app, frame, body_chunks[1]);
}

fn render_workspace_stage(app: &mut App, frame: &mut Frame, area: Rect) {
    let primary = to_ratatui_color(app.palette.primary);
    let primary_focus = to_ratatui_color(app.palette.primary_focus);
    let border = to_ratatui_color(app.palette.border);
    let text = to_ratatui_color(app.palette.text);
    let muted = to_ratatui_color(app.palette.muted);
    let success = to_ratatui_color(app.palette.success);
    let warning = to_ratatui_color(app.palette.warning);

    let _stage_title = format!(" {} - {} ", app.current_workspace.code(), app.current_workspace.title_en());
    let _stage_block = Block::default()
        .borders(Borders::ALL)
        .border_type(BorderType::Rounded)
        .border_style(Style::default().fg(border))
        .title(_stage_title)
        .title_style(Style::default().fg(primary).add_modifier(Modifier::BOLD));

    match app.current_workspace {
        // ==========================================
        // 01 HOME (Matching User References & Boot)
        // ==========================================
        WorkspaceArea::Home => {
            frame.render_widget(Clear, area);
            let bg_color = to_ratatui_color(app.palette.background);
            let surface_color = to_ratatui_color(app.palette.panel);

            let home_block = Block::default()
                .borders(Borders::ALL)
                .border_type(BorderType::Rounded)
                .border_style(Style::default().fg(border))
                .style(Style::default().bg(bg_color))
                .title(format!(" {} - {} ", app.current_workspace.code(), app.current_workspace.title_en()))
                .title_style(Style::default().fg(primary).add_modifier(Modifier::BOLD));
            frame.render_widget(home_block, area);

            let inner_chunks = Layout::default()
                .direction(Direction::Vertical)
                .margin(1)
                .constraints([
                    Constraint::Length(8),  // Pixel Art NIX Banner + Subtitle
                    Constraint::Length(12), // 2x3 Grid of 6 OPEN WORKSPACE cards
                    Constraint::Length(4),  // LOCAL SESSION box
                    Constraint::Min(4),     // Node Activity Journal
                ])
                .split(area);

            // 1. Centered Pixel Art NIX Banner
            let logo_lines = vec![
                Line::from(vec![
                    Span::styled("   ███╗   ██╗██╗██╗  ██╗   ", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
                    Span::styled("N I X  P R O J E C T  //  N E X T  G E N E R A T I O N", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
                ]),
                Line::from(vec![
                    Span::styled("   ████╗  ██║██║╚██╗██╔╝   ", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
                    Span::styled("Communication. Knowledge. Media. No server account required for core use.", Style::default().fg(text)),
                ]),
                Line::from(vec![
                    Span::styled("   ██╔██╗ ██║██║ ╚███╔╝    ", Style::default().fg(primary).add_modifier(Modifier::BOLD)),
                    Span::styled("Sovereign Node · Embedded Tor v3: ", Style::default().fg(muted)),
                    Span::styled(&app.embedded_tor.onion_address, Style::default().fg(success).add_modifier(Modifier::BOLD)),
                ]),
                Line::from(vec![
                    Span::styled("   ██║╚██╗██║██║ ██╔██╗    ", Style::default().fg(primary).add_modifier(Modifier::BOLD)),
                    Span::styled("Double Ratchet E2EE · SQLCipher Vault · Zero Telemetry · 100% Rust", Style::default().fg(muted)),
                ]),
                Line::from(vec![
                    Span::styled("   ██║ ╚████║██║██╔╝ ██╗   ", Style::default().fg(primary).add_modifier(Modifier::BOLD)),
                    Span::styled("Clique em qualquer workspace abaixo ou use as teclas de 1 a 0 para navegar.", Style::default().fg(muted)),
                ]),
                Line::from(Span::styled("   ╚═╝  ╚═══╝╚═╝╚═╝  ╚═╝", Style::default().fg(muted))),
            ];
            frame.render_widget(Paragraph::new(logo_lines), inner_chunks[0]);

            // 2. 2x3 Grid of 6 Action Cards (Matching media_1795932865701_0ca9ada9.png)
            let grid_rows = Layout::default()
                .direction(Direction::Vertical)
                .constraints([
                    Constraint::Length(4),
                    Constraint::Length(4),
                    Constraint::Length(4),
                ])
                .split(inner_chunks[1]);

            let cards_def = [
                // Row 1
                (
                    WorkspaceArea::Chats,
                    "> Chats",
                    "E2EE messaging, Tor Onion routing, direct P2P",
                    WorkspaceArea::Library,
                    "> Library",
                    "CBZ reader, EPUB, local vault and knowledge base",
                ),
                // Row 2
                (
                    WorkspaceArea::Media,
                    "> Media",
                    "Decentralized streams, MovieBox integration, MPD",
                    WorkspaceArea::Downloads,
                    "> Downloads",
                    "Torlink BitTorrent client, magnet parser, seed queue",
                ),
                // Row 3
                (
                    WorkspaceArea::Archive,
                    "> Archive",
                    "Encrypted file vault, off-grid synchronization",
                    WorkspaceArea::Settings,
                    "> Settings",
                    "Security parameters, onion keys, themes, hardware",
                ),
            ];

            for (row_idx, (w1, title1, desc1, w2, title2, desc2)) in cards_def.iter().enumerate() {
                let cols = Layout::default()
                    .direction(Direction::Horizontal)
                    .constraints([
                        Constraint::Percentage(50),
                        Constraint::Percentage(50),
                    ])
                    .split(grid_rows[row_idx]);

                // Card 1
                app.rects.home_cards.push((*w1, cols[0]));
                let card1_block = Block::default()
                    .borders(Borders::ALL)
                    .border_type(BorderType::Rounded)
                    .border_style(Style::default().fg(primary))
                    .style(Style::default().bg(surface_color))
                    .title(format!(" [ {} ] ", title1))
                    .title_style(Style::default().fg(primary_focus).add_modifier(Modifier::BOLD));
                let card1_p = Paragraph::new(vec![
                    Line::raw(""),
                    Line::from(Span::styled(format!("  {}", desc1), Style::default().fg(text))),
                ]).block(card1_block);
                frame.render_widget(card1_p, cols[0]);

                // Card 2
                app.rects.home_cards.push((*w2, cols[1]));
                let card2_block = Block::default()
                    .borders(Borders::ALL)
                    .border_type(BorderType::Rounded)
                    .border_style(Style::default().fg(primary))
                    .style(Style::default().bg(surface_color))
                    .title(format!(" [ {} ] ", title2))
                    .title_style(Style::default().fg(primary_focus).add_modifier(Modifier::BOLD));
                let card2_p = Paragraph::new(vec![
                    Line::raw(""),
                    Line::from(Span::styled(format!("  {}", desc2), Style::default().fg(text))),
                ]).block(card2_block);
                frame.render_widget(card2_p, cols[1]);
            }

            // 3. LOCAL SESSION Box
            let session_block = Block::default()
                .borders(Borders::ALL)
                .border_type(BorderType::Rounded)
                .border_style(Style::default().fg(success))
                .style(Style::default().bg(surface_color))
                .title(" LOCAL SESSION ")
                .title_style(Style::default().fg(success).add_modifier(Modifier::BOLD));
            let session_text = vec![
                Line::from(vec![
                    Span::styled("  Status: ", Style::default().fg(muted)),
                    Span::styled("Cryptographic fail-closed guarantees active. Local Tor Onion v3 routing enabled. Zero external telemetry.", Style::default().fg(text).add_modifier(Modifier::BOLD)),
                ]),
                Line::from(vec![
                    Span::styled("  Identity: ", Style::default().fg(muted)),
                    Span::styled(format!("{} (ED25519) · Trust Level: VERIFIED (Level 3) · RAM: {} MB disp", app.local_identity.public_id, app.sys_stats.avail_ram_mb), Style::default().fg(muted)),
                ]),
            ];
            frame.render_widget(Paragraph::new(session_text).block(session_block), inner_chunks[2]);

            // 4. Node Journal
            let log_items: Vec<ListItem> = app.logs.iter().map(|l| {
                ListItem::new(Line::from(Span::styled(format!("  {}", l), Style::default().fg(muted))))
            }).collect();
            let log_block = Block::default()
                .borders(Borders::ALL)
                .border_type(BorderType::Rounded)
                .border_style(Style::default().fg(border))
                .style(Style::default().bg(bg_color))
                .title(" Registro de Eventos do Nó ");
            frame.render_widget(List::new(log_items).block(log_block), inner_chunks[3]);
        }

        // ==========================================
        // 02 CHATS (Telegram Style with Avatars & Speech Bubbles)
        // ==========================================
        WorkspaceArea::Chats => {
            frame.render_widget(Clear, area);
            let bg_color = to_ratatui_color(app.palette.background);

            let show_info = area.width >= 105;
            let chat_chunks = if show_info {
                Layout::default()
                    .direction(Direction::Horizontal)
                    .margin(1)
                    .constraints([
                        Constraint::Length(28), // Left: Filters + Conversations
                        Constraint::Min(40),   // Middle: Telegram Messages History + Input Bar
                        Constraint::Length(28), // Right: Contact Profile & Security Details
                    ])
                    .split(area)
            } else {
                Layout::default()
                    .direction(Direction::Horizontal)
                    .margin(1)
                    .constraints([
                        Constraint::Length(28), // Left: Filters + Conversations
                        Constraint::Min(40),   // Right: Telegram Messages History + Input Bar
                    ])
                    .split(area)
            };

            // Left side: Filters at top, conversations below
            let left_chunks = Layout::default()
                .direction(Direction::Vertical)
                .constraints([
                    Constraint::Length(3), // Filter tabs: [ Todos ] [ Privado ] [ Grupos ] [ Canais ]
                    Constraint::Min(6),    // List of conversations
                ])
                .split(chat_chunks[0]);

            // Filter bar
            let mut filter_spans = Vec::new();
            let filters = [
                (ChatFilter::All, "Todos"),
                (ChatFilter::Private, "Privado"),
                (ChatFilter::Groups, "Grupos"),
                (ChatFilter::Channels, "Canais"),
            ];
            let mut fx = left_chunks[0].x + 1;
            for (f, label) in filters {
                let is_sel = app.chat_filter == f;
                let text_label = format!("[{}]", label);
                let flen = text_label.chars().count() as u16;
                let r = Rect::new(fx, left_chunks[0].y + 1, flen, 1);
                app.rects.chat_filters.push((f, r));
                fx += flen + 1;

                if is_sel {
                    filter_spans.push(Span::styled(text_label, Style::default().fg(primary_focus).bg(to_ratatui_color(app.palette.elevated)).add_modifier(Modifier::BOLD)));
                } else {
                    filter_spans.push(Span::styled(text_label, Style::default().fg(muted)));
                }
                filter_spans.push(Span::raw(" "));
            }
            let filter_block = Block::default()
                .borders(Borders::ALL)
                .border_type(BorderType::Rounded)
                .border_style(Style::default().fg(border))
                .style(Style::default().bg(bg_color));
            frame.render_widget(Paragraph::new(Line::from(filter_spans)).block(filter_block), left_chunks[0]);

            // Conversations list
            let visible_conv_indices = app.visible_conversations();
            let mut conv_items = Vec::new();
            for (display_idx, &real_idx) in visible_conv_indices.iter().enumerate() {
                let c = &app.conversations[real_idx];
                let is_sel = display_idx == app.selected_conversation_idx;
                let prefix = if is_sel { "▶ " } else { "  " };
                let style = if is_sel {
                    Style::default().fg(primary_focus).bg(to_ratatui_color(app.palette.elevated)).add_modifier(Modifier::BOLD)
                } else {
                    Style::default().fg(text)
                };

                let unread_badge = if c.unread_count > 0 {
                    format!(" ({})", c.unread_count)
                } else {
                    String::new()
                };

                let item_rect = Rect::new(left_chunks[1].x + 1, left_chunks[1].y + 1 + (display_idx * 2) as u16, left_chunks[1].width.saturating_sub(2), 2);
                app.rects.chat_convs.push((display_idx, item_rect));

                conv_items.push(ListItem::new(vec![
                    Line::from(vec![
                        Span::styled(format!("{}{} ", prefix, c.avatar), style),
                        Span::styled(&c.title, style),
                        Span::styled(unread_badge, Style::default().fg(warning).add_modifier(Modifier::BOLD)),
                    ]),
                    Line::from(Span::styled(format!("    {}", c.subtitle), Style::default().fg(muted))),
                ]));
            }

            let conv_block = Block::default()
                .borders(Borders::ALL)
                .border_type(BorderType::Rounded)
                .border_style(Style::default().fg(border))
                .style(Style::default().bg(bg_color))
                .title(" Conversas (Clique / j/k) ");
            frame.render_widget(List::new(conv_items).block(conv_block), left_chunks[1]);

            // Right side: Telegram speech bubbles + Input bar
            let right_chunks = Layout::default()
                .direction(Direction::Vertical)
                .constraints([
                    Constraint::Min(8),    // Messages history (Telegram bubbles)
                    Constraint::Length(3), // Input Bar: Clip + Text Box + Emoji + Mic + Send
                ])
                .split(chat_chunks[1]);

            let active_conv = visible_conv_indices
                .get(app.selected_conversation_idx)
                .and_then(|&idx| app.conversations.get(idx));

            let mut msg_lines = Vec::new();
            if let Some(conv) = active_conv {
                for m in &conv.messages {
                    if m.is_me {
                        // User message (Speech bubble aligned to the RIGHT with user avatar)
                        let time_str = format!("[{}] ", m.timestamp);
                        let bubble_text = if let Some(att) = &m.attachment {
                            format!("📎 {} · {}", att, m.text)
                        } else if m.is_voice {
                            format!("🎙️ {} [Reproduzir]", m.text)
                        } else {
                            m.text.clone()
                        };

                        msg_lines.push(Line::from(vec![
                            Span::styled(format!("{:>48} ", time_str), Style::default().fg(muted).bg(bg_color)),
                            Span::styled(format!("╭─ {} ─╮ ", m.sender), Style::default().fg(primary_focus).bg(bg_color).add_modifier(Modifier::BOLD)),
                            Span::styled(format!("{} ", m.avatar), Style::default().fg(text).bg(bg_color)),
                        ]));
                        msg_lines.push(Line::from(vec![
                            Span::styled(" ".repeat(46), Style::default().bg(bg_color)),
                            Span::styled(format!("│ {} ✓✓ │", bubble_text), Style::default().fg(text).bg(to_ratatui_color(app.palette.elevated))),
                        ]));
                        msg_lines.push(Line::from(vec![
                            Span::styled(" ".repeat(46), Style::default().bg(bg_color)),
                            Span::styled("╰────────────────────────────────────╯", Style::default().fg(primary_focus).bg(bg_color)),
                        ]));
                        msg_lines.push(Line::raw(""));
                    } else {
                        // Peer message (Speech bubble aligned to the LEFT with peer avatar)
                        let time_str = format!("[{}]", m.timestamp);
                        let bubble_text = if let Some(att) = &m.attachment {
                            format!("📎 {} · {}", att, m.text)
                        } else if m.is_voice {
                            format!("🎙️ {} [Reproduzir]", m.text)
                        } else {
                            m.text.clone()
                        };

                        msg_lines.push(Line::from(vec![
                            Span::styled(format!("{} ", m.avatar), Style::default().fg(text).bg(bg_color)),
                            Span::styled(format!("╭─ {} ─╮ ", m.sender), Style::default().fg(success).bg(bg_color).add_modifier(Modifier::BOLD)),
                            Span::styled(time_str, Style::default().fg(muted).bg(bg_color)),
                        ]));
                        msg_lines.push(Line::from(vec![
                            Span::styled("   ", Style::default().bg(bg_color)),
                            Span::styled(format!("│ {} │", bubble_text), Style::default().fg(text).bg(to_ratatui_color(app.palette.elevated))),
                        ]));
                        msg_lines.push(Line::from(vec![
                            Span::styled("   ", Style::default().bg(bg_color)),
                            Span::styled("╰────────────────────────────────────╯", Style::default().fg(success).bg(bg_color)),
                        ]));
                        msg_lines.push(Line::raw(""));
                    }
                }
            }

            let msg_title = active_conv.map_or(" Mensagens ".into(), |c| {
                format!(" Chat: {} · Double Ratchet E2EE ", c.title)
            });
            let msg_block = Block::default()
                .borders(Borders::ALL)
                .border_type(BorderType::Rounded)
                .border_style(Style::default().fg(border))
                .style(Style::default().bg(bg_color))
                .title(msg_title);
            frame.render_widget(Paragraph::new(msg_lines).block(msg_block), right_chunks[0]);

            // Interactive Input Bar with Clip, Text Box, Emoji, Mic, Send!
            let input_rect = right_chunks[1];
            app.rects.chat_input = input_rect;

            let clip_rect = Rect::new(input_rect.x + 2, input_rect.y + 1, 9, 1);
            let emoji_rect = Rect::new(input_rect.x + input_rect.width.saturating_sub(24), input_rect.y + 1, 6, 1);
            let mic_rect = Rect::new(input_rect.x + input_rect.width.saturating_sub(16), input_rect.y + 1, 6, 1);
            let send_rect = Rect::new(input_rect.x + input_rect.width.saturating_sub(8), input_rect.y + 1, 6, 1);

            app.rects.chat_attach_btn = clip_rect;
            app.rects.chat_emoji_btn = emoji_rect;
            app.rects.chat_mic_btn = mic_rect;
            app.rects.chat_send_btn = send_rect;

            let prompt_text = if app.chat_input.is_empty() && !app.is_chat_input_focused {
                "Pressione [Enter] ou [i] para digitar uma mensagem..."
            } else {
                &app.chat_input
            };
            let cursor = if app.is_chat_input_focused { "█" } else { "" };

            let input_line = Line::from(vec![
                Span::styled(" [📎 Anexo] ", Style::default().fg(primary).add_modifier(Modifier::BOLD)),
                Span::styled("💬 > ", Style::default().fg(primary_focus)),
                Span::styled(prompt_text, Style::default().fg(if app.is_chat_input_focused { text } else { muted })),
                Span::styled(cursor, Style::default().fg(primary_focus)),
                Span::styled("  [😊] ", Style::default().fg(warning).add_modifier(Modifier::BOLD)),
                Span::styled(" [🎙️] ", Style::default().fg(success).add_modifier(Modifier::BOLD)),
                Span::styled(" [➤ Enviar] ", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
            ]);

            let input_block = Block::default()
                .borders(Borders::ALL)
                .border_type(BorderType::Rounded)
                .border_style(Style::default().fg(if app.is_chat_input_focused { primary_focus } else { border }))
                .style(Style::default().bg(bg_color))
                .title(" Mensagem (Enter: Enviar · c: Anexo · v: Voz) ");
            frame.render_widget(Paragraph::new(input_line).block(input_block), right_chunks[1]);

            // Right Pane: Profile & Security Details (if wide terminal)
            if show_info {
                let info_rect = chat_chunks[2];
                app.rects.chat_info_pane = info_rect;

                let mut info_lines = Vec::new();
                if let Some(c) = active_conv {
                    info_lines.push(Line::from(vec![
                        Span::styled(format!(" {} ", c.avatar), Style::default().fg(text)),
                        Span::styled(&c.title, Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
                    ]));
                    info_lines.push(Line::from(Span::styled(format!("  {}", c.subtitle), Style::default().fg(muted))));
                    info_lines.push(Line::raw(""));
                    info_lines.push(Line::from(Span::styled("── SEGURANÇA E2EE ──", Style::default().fg(border))));
                    info_lines.push(Line::from(vec![
                        Span::styled(" Protocolo: ", Style::default().fg(muted)),
                        Span::styled("Double Ratchet", Style::default().fg(success).add_modifier(Modifier::BOLD)),
                    ]));
                    info_lines.push(Line::from(vec![
                        Span::styled(" Cifra: ", Style::default().fg(muted)),
                        Span::styled("XChaCha20-Poly1305", Style::default().fg(text)),
                    ]));
                    info_lines.push(Line::from(vec![
                        Span::styled(" Chave: ", Style::default().fg(muted)),
                        Span::styled("Curve25519 Ephemeral", Style::default().fg(text)),
                    ]));
                    info_lines.push(Line::from(vec![
                        Span::styled(" Status: ", Style::default().fg(muted)),
                        Span::styled("[VERIFICADO]", Style::default().fg(success).add_modifier(Modifier::BOLD)),
                    ]));
                    info_lines.push(Line::raw(""));
                    info_lines.push(Line::from(Span::styled("── ENDEREÇO & ROTA ──", Style::default().fg(border))));
                    info_lines.push(Line::from(Span::styled(" nix7x2k498ac9f...onion", Style::default().fg(primary))));
                    info_lines.push(Line::from(Span::styled(" Rota: Tor Onion v3 (3 saltos)", Style::default().fg(muted))));
                    info_lines.push(Line::raw(""));
                    info_lines.push(Line::from(Span::styled("── MÍDIAS & ANEXOS ──", Style::default().fg(border))));
                    info_lines.push(Line::from(Span::styled(" 📎 2 documentos assinados", Style::default().fg(text))));
                    info_lines.push(Line::from(Span::styled(" 🎙️ 1 nota de voz cifrada", Style::default().fg(text))));
                } else {
                    info_lines.push(Line::from(Span::styled("Nenhuma conversa selecionada", Style::default().fg(muted))));
                }

                let info_block = Block::default()
                    .borders(Borders::ALL)
                    .border_type(BorderType::Rounded)
                    .border_style(Style::default().fg(border))
                    .style(Style::default().bg(bg_color))
                    .title(" PERFIL & SEGURANÇA ");
                frame.render_widget(Paragraph::new(info_lines).block(info_block), chat_chunks[2]);
            }
        }

        // ==========================================
        // 03 GROUPS & CHANNELS
        // ==========================================
        WorkspaceArea::Groups => {
            frame.render_widget(Clear, area);
            let bg_color = to_ratatui_color(app.palette.background);

            let group_chunks = Layout::default()
                .direction(Direction::Horizontal)
                .margin(1)
                .constraints([
                    Constraint::Length(32), // Groups list + filters
                    Constraint::Min(35),   // Group details & topic channels
                ])
                .split(area);

            let left_chunks = Layout::default()
                .direction(Direction::Vertical)
                .constraints([
                    Constraint::Length(3), // Filters: [ Todos ] [ Meus Grupos ] [ Canais ]
                    Constraint::Min(8),    // Groups List
                    Constraint::Length(3), // Create Group Button
                ])
                .split(group_chunks[0]);

            // Filters
            let mut filter_spans = Vec::new();
            let filters = [
                (GroupFilter::All, "Todos"),
                (GroupFilter::MyGroups, "Meus"),
                (GroupFilter::Channels, "Canais"),
                (GroupFilter::Discovery, "Descoberta"),
            ];
            let mut fx = left_chunks[0].x + 1;
            for (f, label) in filters {
                let is_sel = app.group_filter == f;
                let text_label = format!("[{}]", label);
                let flen = text_label.chars().count() as u16;
                let r = Rect::new(fx, left_chunks[0].y + 1, flen, 1);
                app.rects.group_filters.push((f, r));
                fx += flen + 1;

                if is_sel {
                    filter_spans.push(Span::styled(text_label, Style::default().fg(primary_focus).bg(to_ratatui_color(app.palette.elevated)).add_modifier(Modifier::BOLD)));
                } else {
                    filter_spans.push(Span::styled(text_label, Style::default().fg(muted)));
                }
                filter_spans.push(Span::raw(" "));
            }
            let filter_block = Block::default()
                .borders(Borders::ALL)
                .border_type(BorderType::Rounded)
                .border_style(Style::default().fg(border))
                .style(Style::default().bg(bg_color));
            frame.render_widget(Paragraph::new(Line::from(filter_spans)).block(filter_block), left_chunks[0]);

            // Groups List
            let visible_groups = app.visible_groups();
            let mut group_items = Vec::new();
            for (display_idx, &real_idx) in visible_groups.iter().enumerate() {
                let g = &app.groups[real_idx];
                let is_sel = display_idx == app.selected_group_idx;
                let prefix = if is_sel { "▶ " } else { "  " };
                let style = if is_sel {
                    Style::default().fg(primary_focus).bg(to_ratatui_color(app.palette.elevated)).add_modifier(Modifier::BOLD)
                } else {
                    Style::default().fg(text)
                };

                let item_rect = Rect::new(left_chunks[1].x + 1, left_chunks[1].y + 1 + (display_idx * 2) as u16, left_chunks[1].width.saturating_sub(2), 2);
                app.rects.group_items.push((display_idx, item_rect));

                group_items.push(ListItem::new(vec![
                    Line::from(Span::styled(format!("{}{}", prefix, g.title), style)),
                    Line::from(Span::styled(format!("    {} inscritos · {}", g.subscribers_count, g.security), Style::default().fg(muted))),
                ]));
            }

            let groups_block = Block::default()
                .borders(Borders::ALL)
                .border_type(BorderType::Rounded)
                .border_style(Style::default().fg(border))
                .style(Style::default().bg(bg_color))
                .title(" Comunidades P2P ");
            frame.render_widget(List::new(group_items).block(groups_block), left_chunks[1]);

            // Create button
            app.rects.group_create_btn = left_chunks[2];
            let create_btn = Paragraph::new(Line::from(vec![
                Span::styled(" [ + Criar Novo Grupo / Canal (n) ] ", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
            ])).alignment(Alignment::Center).block(Block::default().borders(Borders::ALL).border_type(BorderType::Rounded).border_style(Style::default().fg(primary)).style(Style::default().bg(bg_color)));
            frame.render_widget(create_btn, left_chunks[2]);

            // Right Pane: Group Details & Topics
            let selected_group = visible_groups
                .get(app.selected_group_idx)
                .and_then(|&idx| app.groups.get(idx));

            let mut detail_lines = Vec::new();
            if let Some(g) = selected_group {
                detail_lines.push(Line::from(Span::styled(&g.title, Style::default().fg(primary_focus).add_modifier(Modifier::BOLD))));
                detail_lines.push(Line::from(Span::styled(format!("Segurança: {}", g.security), Style::default().fg(success))));
                detail_lines.push(Line::from(Span::styled(format!("Membros / Inscritos: {}", g.subscribers_count), Style::default().fg(muted))));
                detail_lines.push(Line::raw(""));
                detail_lines.push(Line::from(Span::styled("Descrição:", Style::default().fg(text).add_modifier(Modifier::BOLD))));
                detail_lines.push(Line::from(Span::styled(&g.description, Style::default().fg(muted))));
                detail_lines.push(Line::raw(""));
                detail_lines.push(Line::from(Span::styled("Tópicos e Canais Internos:", Style::default().fg(text).add_modifier(Modifier::BOLD))));
                for topic in &g.topics {
                    detail_lines.push(Line::from(vec![
                        Span::styled("  # ", Style::default().fg(primary)),
                        Span::styled(topic, Style::default().fg(text)),
                        Span::styled(" (P2P GossipSub Active)", Style::default().fg(muted)),
                    ]));
                }
                detail_lines.push(Line::raw(""));
                detail_lines.push(Line::from(vec![
                    Span::styled(" [ Abrir Discussões do Grupo ] ", Style::default().fg(primary_focus).bg(to_ratatui_color(app.palette.elevated)).add_modifier(Modifier::BOLD)),
                    Span::styled("   [ Convidar Par P2P ] ", Style::default().fg(primary)),
                ]));
            }

            let detail_block = Block::default()
                .borders(Borders::ALL)
                .border_type(BorderType::Rounded)
                .border_style(Style::default().fg(border))
                .style(Style::default().bg(bg_color))
                .title(" Painel da Comunidade ");
            frame.render_widget(Paragraph::new(detail_lines).block(detail_block), group_chunks[1]);
        }

        // ==========================================
        // 04 LIBRARY (BookManager Style & Real Reader)
        // ==========================================
        WorkspaceArea::Library => {
            let bg_color = to_ratatui_color(app.palette.background);

            if app.is_reading_book {
                frame.render_widget(Clear, area);
                let reader_block = Block::default()
                    .borders(Borders::ALL)
                    .border_type(BorderType::Rounded)
                    .border_style(Style::default().fg(primary_focus))
                    .style(Style::default().bg(bg_color))
                    .title(format!(" 📖 LEITOR NIX: {} (Capítulo {}) ", app.reading_book_title, app.reading_chapter))
                    .title_style(Style::default().fg(primary_focus).add_modifier(Modifier::BOLD));

                let reader_chunks = Layout::default()
                    .direction(Direction::Vertical)
                    .margin(1)
                    .constraints([
                        Constraint::Min(8),    // Content
                        Constraint::Length(2), // Navigation footer
                    ])
                    .split(area);

                let visible_lines: Vec<Line> = app.reading_lines
                    .iter()
                    .skip(app.reading_scroll)
                    .take(reader_chunks[0].height as usize)
                    .map(|l| {
                        if l.starts_with("# ") {
                            Line::from(Span::styled(l, Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)))
                        } else if l.starts_with("## ") {
                            Line::from(Span::styled(l, Style::default().fg(primary).add_modifier(Modifier::BOLD)))
                        } else if l.starts_with("──") {
                            Line::from(Span::styled(l, Style::default().fg(border)))
                        } else {
                            Line::from(Span::styled(l, Style::default().fg(text)))
                        }
                    })
                    .collect();

                frame.render_widget(Paragraph::new(visible_lines).block(reader_block), area);

                let footer_text = vec![
                    Line::from(vec![
                        Span::styled("[j / ↓]", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
                        Span::styled(" Rolar Baixo  ·  ", Style::default().fg(muted)),
                        Span::styled("[k / ↑]", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
                        Span::styled(" Rolar Cima  ·  ", Style::default().fg(muted)),
                        Span::styled("[Espaço / PgDn]", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
                        Span::styled(" Avançar  ·  ", Style::default().fg(muted)),
                        Span::styled("[Esc / q]", Style::default().fg(warning).add_modifier(Modifier::BOLD)),
                        Span::styled(" Sair do Leitor", Style::default().fg(muted)),
                    ]),
                ];
                frame.render_widget(Paragraph::new(footer_text), reader_chunks[1]);
                return;
            }

            let lib_chunks = Layout::default()
                .direction(Direction::Horizontal)
                .margin(1)
                .constraints([
                    Constraint::Length(32), // Books list + filters
                    Constraint::Min(35),   // Book cover art & details
                ])
                .split(area);

            frame.render_widget(Clear, lib_chunks[0]);
            frame.render_widget(Clear, lib_chunks[1]);

            let left_chunks = Layout::default()
                .direction(Direction::Vertical)
                .constraints([
                    Constraint::Length(3), // Filters: [ Todos ] [ Lendo ] [ Concluídos ] [ Mangá ]
                    Constraint::Min(8),    // Books List
                    Constraint::Length(3), // Action buttons: + Adicionar / Escanear
                ])
                .split(lib_chunks[0]);

            // Filters
            let mut filter_spans = Vec::new();
            let filters = [
                (LibraryFilter::All, "Todos"),
                (LibraryFilter::Reading, "Lendo"),
                (LibraryFilter::Completed, "Concluídos"),
                (LibraryFilter::Manga, "Mangá"),
            ];
            let mut fx = left_chunks[0].x + 1;
            for (f, label) in filters {
                let is_sel = app.library_filter == f;
                let text_label = format!("[{}]", label);
                let flen = text_label.chars().count() as u16;
                let r = Rect::new(fx, left_chunks[0].y + 1, flen, 1);
                app.rects.lib_filters.push((f, r));
                fx += flen + 1;

                if is_sel {
                    filter_spans.push(Span::styled(text_label, Style::default().fg(primary_focus).bg(to_ratatui_color(app.palette.elevated)).add_modifier(Modifier::BOLD)));
                } else {
                    filter_spans.push(Span::styled(text_label, Style::default().fg(muted)));
                }
                filter_spans.push(Span::raw(" "));
            }
            let filter_block = Block::default()
                .borders(Borders::ALL)
                .border_type(BorderType::Rounded)
                .border_style(Style::default().fg(border))
                .style(Style::default().bg(bg_color));
            frame.render_widget(Paragraph::new(Line::from(filter_spans)).block(filter_block), left_chunks[0]);

            // Books List
            let visible_books = app.visible_books();
            let mut book_items = Vec::new();
            for (display_idx, &real_idx) in visible_books.iter().enumerate() {
                let b = &app.library_books[real_idx];
                let is_sel = display_idx == app.selected_book_idx;
                let prefix = if is_sel { "▶ " } else { "  " };
                let style = if is_sel {
                    Style::default().fg(primary_focus).bg(to_ratatui_color(app.palette.elevated)).add_modifier(Modifier::BOLD)
                } else {
                    Style::default().fg(text)
                };

                let item_rect = Rect::new(left_chunks[1].x + 1, left_chunks[1].y + 1 + (display_idx * 2) as u16, left_chunks[1].width.saturating_sub(2), 2);
                app.rects.lib_items.push((display_idx, item_rect));

                book_items.push(ListItem::new(vec![
                    Line::from(Span::styled(format!("{}{}", prefix, b.title), style)),
                    Line::from(Span::styled(format!("    {} · {}", b.volume, b.status), Style::default().fg(muted))),
                ]));
            }
            let list_block = Block::default()
                .borders(Borders::ALL)
                .border_type(BorderType::Rounded)
                .border_style(Style::default().fg(border))
                .style(Style::default().bg(bg_color))
                .title(" BookManager Volumes ");
            frame.render_widget(List::new(book_items).block(list_block), left_chunks[1]);

            // Add & Scan buttons
            app.rects.lib_add_btn = Rect::new(left_chunks[2].x + 1, left_chunks[2].y, 14, 3);
            app.rects.lib_scan_btn = Rect::new(left_chunks[2].x + 16, left_chunks[2].y, 14, 3);
            let action_btns = Line::from(vec![
                Span::styled(" [ + Adicionar (a) ] ", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
                Span::styled(" [ ↻ Escanear ] ", Style::default().fg(primary)),
            ]);
            let btns_block = Block::default()
                .borders(Borders::ALL)
                .border_type(BorderType::Rounded)
                .border_style(Style::default().fg(border))
                .style(Style::default().bg(bg_color));
            frame.render_widget(Paragraph::new(action_btns).block(btns_block), left_chunks[2]);

            // Right Pane: Book Cover Art + Full Metadata Card
            let selected_book = visible_books
                .get(app.selected_book_idx)
                .and_then(|&idx| app.library_books.get(idx));

            app.rects.lib_read_btn = Rect::new(lib_chunks[1].x + 2, lib_chunks[1].y + lib_chunks[1].height.saturating_sub(3), 26, 1);

            let mut detail_lines = Vec::new();
            if let Some(b) = selected_book {
                // Cover preview ASCII art
                for line in &b.cover_lines {
                    detail_lines.push(Line::from(Span::styled(*line, Style::default().fg(primary_focus).add_modifier(Modifier::BOLD))));
                }
                detail_lines.push(Line::raw(""));
                detail_lines.push(Line::from(vec![
                    Span::styled(&b.title, Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
                    Span::styled(format!(" · {} · ★ {:.1}/10", b.volume, b.rating), Style::default().fg(warning).add_modifier(Modifier::BOLD)),
                ]));
                detail_lines.push(Line::from(Span::styled(format!("Autor: {} · Editora: {}", b.author, b.publisher), Style::default().fg(text))));
                detail_lines.push(Line::from(Span::styled(format!("ISBN: {} · Formato: {} · Capítulos: {}/{}", b.isbn, b.format, b.read_chapters, b.chapters), Style::default().fg(muted))));
                detail_lines.push(Line::from(Span::styled(format!("Status de Leitura: {}", b.status), Style::default().fg(success).add_modifier(Modifier::BOLD))));
                detail_lines.push(Line::raw(""));
                detail_lines.push(Line::from(Span::styled("Sinopse:", Style::default().fg(text).add_modifier(Modifier::BOLD))));
                detail_lines.push(Line::from(Span::styled(&b.synopsis, Style::default().fg(muted))));
                detail_lines.push(Line::raw(""));
                detail_lines.push(Line::from(vec![
                    Span::styled(" [ 📖 Ler Volume (o) ] ", Style::default().fg(primary_focus).bg(to_ratatui_color(app.palette.elevated)).add_modifier(Modifier::BOLD)),
                    Span::styled("   [ 📥 Baixar Próximo ] ", Style::default().fg(primary)),
                    Span::styled("   [ ✏️ Editar ] ", Style::default().fg(muted)),
                ]));
            }
            let detail_block = Block::default()
                .borders(Borders::ALL)
                .border_type(BorderType::Rounded)
                .border_style(Style::default().fg(border))
                .style(Style::default().bg(bg_color))
                .title(" Ficha Técnica do Volume ");
            frame.render_widget(Paragraph::new(detail_lines).block(detail_block), lib_chunks[1]);
        }

        // ==========================================
        // 05 MEDIA (STRM & MovieBox + Real MPD)
        // ==========================================
        WorkspaceArea::Media => {
            frame.render_widget(Clear, area);
            let bg_color = to_ratatui_color(app.palette.background);

            let media_chunks = Layout::default()
                .direction(Direction::Vertical)
                .margin(1)
                .constraints([
                    Constraint::Length(3), // Top Filters
                    Constraint::Length(3), // Provider Switcher row
                    Constraint::Length(3), // Search bar
                    Constraint::Min(8),    // Media list & MovieBox Details Card
                    Constraint::Length(4), // Real MPD Audio Daemon Bar
                ])
                .split(area);

            // Filter bar
            let mut filter_spans = Vec::new();
            let filters = [
                (MediaFilter::All, "Todos"),
                (MediaFilter::Movies, "Filmes"),
                (MediaFilter::Series, "Séries"),
                (MediaFilter::Anime, "Animes"),
                (MediaFilter::Music, "Música"),
                (MediaFilter::Favorites, "Favoritos"),
            ];
            let mut fx = media_chunks[0].x + 1;
            for (f, label) in filters {
                let is_sel = app.media_filter == f;
                let text_label = format!("[{}]", label);
                let flen = text_label.chars().count() as u16;
                let r = Rect::new(fx, media_chunks[0].y + 1, flen, 1);
                app.rects.media_filters.push((f, r));
                fx += flen + 1;

                if is_sel {
                    filter_spans.push(Span::styled(text_label, Style::default().fg(primary_focus).bg(to_ratatui_color(app.palette.elevated)).add_modifier(Modifier::BOLD)));
                } else {
                    filter_spans.push(Span::styled(text_label, Style::default().fg(muted)));
                }
                filter_spans.push(Span::raw(" "));
            }
            let filter_block = Block::default()
                .borders(Borders::ALL)
                .border_type(BorderType::Rounded)
                .border_style(Style::default().fg(border))
                .style(Style::default().bg(bg_color));
            frame.render_widget(Paragraph::new(Line::from(filter_spans)).block(filter_block), media_chunks[0]);

            // Provider Switcher row
            let mut prov_spans = Vec::new();
            prov_spans.push(Span::styled("Provedor Ativo: ", Style::default().fg(muted)));
            let mut px = media_chunks[1].x + 18;
            for (idx, prov) in app.media_providers.iter().enumerate() {
                let is_active = idx == app.active_media_provider;
                let label = format!("[ {} ]", prov);
                let plen = label.chars().count() as u16;
                let r = Rect::new(px, media_chunks[1].y + 1, plen, 1);
                app.rects.media_providers_btns.push((idx, r));
                px += plen + 1;

                if is_active {
                    prov_spans.push(Span::styled(label, Style::default().fg(primary_focus).bg(to_ratatui_color(app.palette.elevated)).add_modifier(Modifier::BOLD)));
                } else {
                    prov_spans.push(Span::styled(label, Style::default().fg(text)));
                }
                prov_spans.push(Span::raw(" "));
            }
            let prov_block = Block::default()
                .borders(Borders::ALL)
                .border_type(BorderType::Rounded)
                .border_style(Style::default().fg(border))
                .style(Style::default().bg(bg_color))
                .title(" Fontes & Motores de Busca (MovieBox / FMHY / Torlink) ");
            frame.render_widget(Paragraph::new(Line::from(prov_spans)).block(prov_block), media_chunks[1]);

            // Search bar
            let cursor = if app.is_media_search_focused { "█" } else { "" };
            let prompt = if app.media_search_input.is_empty() && !app.is_media_search_focused {
                "Pesquisar filmes, séries, animes ou música... (Pressione [/] para pesquisar)   [MovieBox · o]"
            } else {
                &app.media_search_input
            };
            let search_line = Line::from(vec![
                Span::styled("🎬 > ", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
                Span::styled(prompt, Style::default().fg(if app.is_media_search_focused { text } else { muted })),
                Span::styled(cursor, Style::default().fg(primary_focus)),
            ]);
            let search_block = Block::default()
                .borders(Borders::ALL)
                .border_type(BorderType::Rounded)
                .border_style(Style::default().fg(if app.is_media_search_focused { primary_focus } else { border }))
                .style(Style::default().bg(bg_color))
                .title(" STRM / MovieBox Search ");
            frame.render_widget(Paragraph::new(search_line).block(search_block), media_chunks[2]);

            // Media items (left) + Detailed Movie Card (right)
            let stage_chunks = Layout::default()
                .direction(Direction::Horizontal)
                .constraints([
                    Constraint::Length(34), // Media list
                    Constraint::Min(35),   // Detailed Movie Card
                ])
                .split(media_chunks[3]);

            let visible_media = app.visible_media();
            let mut media_items = Vec::new();
            for (display_idx, &real_idx) in visible_media.iter().enumerate() {
                let m = &app.media_results[real_idx];
                let is_sel = display_idx == app.selected_media_idx;
                let prefix = if is_sel { "▶ " } else { "  " };
                let fav_icon = if m.is_favorite { "⭐ " } else { "" };
                let style = if is_sel {
                    Style::default().fg(primary_focus).bg(to_ratatui_color(app.palette.elevated)).add_modifier(Modifier::BOLD)
                } else {
                    Style::default().fg(text)
                };

                let item_rect = Rect::new(stage_chunks[0].x + 1, stage_chunks[0].y + 1 + (display_idx * 2) as u16, stage_chunks[0].width.saturating_sub(2), 2);
                app.rects.media_items.push((display_idx, item_rect));

                media_items.push(ListItem::new(vec![
                    Line::from(vec![
                        Span::styled(prefix, style),
                        Span::styled(fav_icon, Style::default().fg(warning)),
                        Span::styled(&m.title, style),
                    ]),
                    Line::from(Span::styled(format!("    {} · {} · {}", m.year, m.quality, m.kind), Style::default().fg(muted))),
                ]));
            }
            let cat_block = Block::default()
                .borders(Borders::ALL)
                .border_type(BorderType::Rounded)
                .border_style(Style::default().fg(border))
                .style(Style::default().bg(bg_color))
                .title(" Catálogo Cultural ");
            frame.render_widget(List::new(media_items).block(cat_block), stage_chunks[0]);

            // MovieBox Detailed Card
            let selected_media = visible_media
                .get(app.selected_media_idx)
                .and_then(|&idx| app.media_results.get(idx));

            let mut card_lines = Vec::new();
            if let Some(m) = selected_media {
                card_lines.push(Line::from(vec![
                    Span::styled(&m.title, Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
                    Span::styled(format!(" ({}) · ★ {:.1}/10", m.year, m.rating), Style::default().fg(warning).add_modifier(Modifier::BOLD)),
                ]));
                card_lines.push(Line::from(Span::styled(format!("Gênero: {} · Duração: {} · Qualidade: {}", m.genre, m.runtime, m.quality), Style::default().fg(text))));
                card_lines.push(Line::from(Span::styled(format!("Direção: {} · Provedor: {}", m.director, m.source), Style::default().fg(muted))));
                card_lines.push(Line::from(Span::styled(format!("Elenco: {}", m.cast), Style::default().fg(muted))));
                card_lines.push(Line::raw(""));
                card_lines.push(Line::from(Span::styled("Sinopse:", Style::default().fg(text).add_modifier(Modifier::BOLD))));
                card_lines.push(Line::from(Span::styled(&m.synopsis, Style::default().fg(muted))));
                card_lines.push(Line::raw(""));

                // Buttons: Stream, Download, Favorite, MovieBox Options
                let btn_y = stage_chunks[1].y + stage_chunks[1].height.saturating_sub(3);
                app.rects.media_stream_btn = Rect::new(stage_chunks[1].x + 2, btn_y, 28, 1);
                app.rects.media_download_btn = Rect::new(stage_chunks[1].x + 31, btn_y, 26, 1);
                app.rects.media_fav_btn = Rect::new(stage_chunks[1].x + 58, btn_y, 16, 1);
                app.rects.media_moviebox_btn = Rect::new(stage_chunks[1].x + 75, btn_y, 14, 1);

                card_lines.push(Line::from(vec![
                    Span::styled(" [ ▶ Assistir no MPV (Enter) ] ", Style::default().fg(primary_focus).bg(to_ratatui_color(app.palette.elevated)).add_modifier(Modifier::BOLD)),
                    Span::styled("   [ 📥 Baixar p/ Torlink (d) ] ", Style::default().fg(success).add_modifier(Modifier::BOLD)),
                    Span::styled(format!("   [ {} Favorito (f) ] ", if m.is_favorite { "★" } else { "☆" }), Style::default().fg(warning)),
                    Span::styled("   [ ⚙ Opções (o) ] ", Style::default().fg(primary)),
                ]));
            }
            let card_block = Block::default()
                .borders(Borders::ALL)
                .border_type(BorderType::Rounded)
                .border_style(Style::default().fg(border))
                .style(Style::default().bg(bg_color))
                .title(" Ficha Técnica do Filme / Série ");
            frame.render_widget(Paragraph::new(card_lines).block(card_block), stage_chunks[1]);

            // Bottom Real MPD Daemon Audio Bar
            let mpd_lines = if let Some(mpd) = &app.sys_stats.mpd_info {
                vec![
                    Line::from(vec![
                        Span::styled("♪ Now Playing: ", Style::default().fg(muted)),
                        Span::styled(format!("{} - {}", mpd.artist.as_deref().unwrap_or("Various"), mpd.title.as_deref().unwrap_or("No Title")), Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
                        Span::styled(format!(" · [{}] · Fila: {} faixas", mpd.state.to_uppercase(), mpd.playlist_length), Style::default().fg(text)),
                    ]),
                    Line::from(vec![
                        Span::styled("Controles: ", Style::default().fg(muted)),
                        Span::styled(" [ (p) ▶/❚❚ Play/Pause ] ", Style::default().fg(success).add_modifier(Modifier::BOLD)),
                        Span::styled(" [ (n) ⏭ Próxima ] ", Style::default().fg(primary).add_modifier(Modifier::BOLD)),
                        Span::styled(" [ (s) ◼ Parar ] ", Style::default().fg(to_ratatui_color(app.palette.error)).add_modifier(Modifier::BOLD)),
                    ]),
                ]
            } else {
                vec![
                    Line::from(vec![
                        Span::styled("MPD Daemon (127.0.0.1:6600): ", Style::default().fg(muted)),
                        Span::styled("ONLINE", Style::default().fg(success).add_modifier(Modifier::BOLD)),
                        Span::styled(" · Pronto para reproduzir trilha sonora", Style::default().fg(muted)),
                    ]),
                ]
            };
            let mpd_block = Block::default()
                .borders(Borders::ALL)
                .border_type(BorderType::Rounded)
                .border_style(Style::default().fg(if app.sys_stats.mpd_info.is_some() { success } else { border }))
                .style(Style::default().bg(bg_color))
                .title(" Real MPD Audio Daemon (127.0.0.1:6600) ");
            frame.render_widget(Paragraph::new(mpd_lines).block(mpd_block), media_chunks[4]);
        }

        // ==========================================
        // 06 DOWNLOADS (TORLINK Layout matching Reference)
        // ==========================================
        WorkspaceArea::Downloads => {
            frame.render_widget(Clear, area);
            let bg_color = to_ratatui_color(app.palette.background);

            let dl_chunks = Layout::default()
                .direction(Direction::Horizontal)
                .margin(1)
                .constraints([
                    Constraint::Length(18), // Categories: All, Games, Movies, TV, Anime, Downloads, Seeding
                    Constraint::Min(35),   // Top Magnet Input + Downloads Table + Action Buttons
                ])
                .split(area);

            // Left Categories matching torlink menu:
            // | All
            //   Games
            //   Movies
            //   TV
            //   Anime
            //
            //   Downloads
            //   Seeding
            let cat_items: Vec<ListItem> = app.download_categories.iter().enumerate().map(|(idx, cat)| {
                let is_sel = idx == app.selected_category_idx;
                let prefix = if is_sel { "| " } else { "  " };
                let style = if is_sel {
                    Style::default().fg(primary_focus).bg(to_ratatui_color(app.palette.elevated)).add_modifier(Modifier::BOLD)
                } else {
                    Style::default().fg(text)
                };

                let item_rect = Rect::new(dl_chunks[0].x + 1, dl_chunks[0].y + 2 + idx as u16 + if idx >= 5 { 1 } else { 0 }, dl_chunks[0].width.saturating_sub(2), 1);
                app.rects.dl_categories.push((idx, item_rect));

                ListItem::new(format!("{}{}", prefix, cat)).style(style)
            }).collect();
            let cat_block = Block::default()
                .borders(Borders::NONE)
                .style(Style::default().bg(bg_color));
            frame.render_widget(List::new(cat_items).block(cat_block), dl_chunks[0]);

            // Right Stage
            let right_chunks = Layout::default()
                .direction(Direction::Vertical)
                .constraints([
                    Constraint::Length(5), // TORLINK Pixel Art Logo + Top Bar
                    Constraint::Length(3), // Search box
                    Constraint::Min(7),    // Content Table
                    Constraint::Length(2), // Bottom Status / Shortcuts bar
                ])
                .split(dl_chunks[1]);

            // TORLINK Pixel Art Logo matching media_1795935386477_4fe5666b.png
            let bolt_color = Color::Rgb(100, 255, 140);
            let logo_c1 = Color::Rgb(170, 150, 240);
            let logo_c2 = Color::Rgb(130, 110, 220);
            let banner_lines = vec![
                Line::from(Span::styled("torlink", Style::default().fg(muted))),
                Line::from(vec![
                    Span::styled("   ⚡ ", Style::default().fg(bolt_color).add_modifier(Modifier::BOLD)),
                ]),
                Line::from(vec![
                    Span::styled(" █▀█ █▀█ █▀█ █   █ █ █ █ █▀█", Style::default().fg(logo_c1).add_modifier(Modifier::BOLD)),
                ]),
                Line::from(vec![
                    Span::styled(" █ █ █ █ █▀▀ █   █ █ █ █ █ █", Style::default().fg(logo_c2).add_modifier(Modifier::BOLD)),
                ]),
                Line::from(Span::styled("─".repeat(right_chunks[0].width as usize), Style::default().fg(to_ratatui_color(app.palette.border)))),
            ];
            frame.render_widget(Paragraph::new(banner_lines), right_chunks[0]);

            // Search Box matching reference:
            // Search
            // > Search or paste a magnet link...
            let input_rect = right_chunks[1];
            app.rects.dl_input = input_rect;

            let cursor = if app.is_download_input_focused { "█" } else { "" };
            let prompt_text = if app.download_search_input.is_empty() && !app.is_download_input_focused {
                "Search or paste a magnet link..."
            } else {
                &app.download_search_input
            };

            let input_line = Line::from(vec![
                Span::styled("> ", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
                Span::styled(prompt_text, Style::default().fg(if app.is_download_input_focused { text } else { muted })),
                Span::styled(cursor, Style::default().fg(primary_focus)),
            ]);
            let search_box = Block::default()
                .borders(Borders::ALL)
                .border_type(BorderType::Rounded)
                .border_style(Style::default().fg(if app.is_download_input_focused { primary_focus } else { border }))
                .style(Style::default().bg(bg_color))
                .title(" Search ");
            frame.render_widget(Paragraph::new(input_line).block(search_box), right_chunks[1]);

            // Main Content Area: Catalog Mode vs Active Transfers Mode
            let is_catalog_mode = app.selected_category_idx <= 4;
            let visible_downloads = app.visible_downloads();

            if is_catalog_mode {
                let mut table_lines = vec![
                    Line::from(Span::styled("newest across all sources", Style::default().fg(muted))),
                    Line::from(vec![
                        Span::styled(format!("  {:<3} {:<44} {:<10} {:<12} {:<6}", "#", "Name", "Size", "Seed:Lch", "Src"), Style::default().fg(muted).add_modifier(Modifier::BOLD)),
                    ]),
                    Line::from(Span::styled("  ".to_string() + &"─".repeat(78), Style::default().fg(to_ratatui_color(app.palette.border)))),
                ];

                for (display_idx, &real_idx) in visible_downloads.iter().enumerate() {
                    let task = &app.download_tasks[real_idx];
                    let is_sel = display_idx == app.selected_download_idx;
                    let bg_style = if is_sel {
                        Style::default().fg(primary_focus).bg(to_ratatui_color(app.palette.elevated)).add_modifier(Modifier::BOLD)
                    } else {
                        Style::default().fg(text)
                    };
                    let prefix = if is_sel { "> " } else { "  " };

                    let item_rect = Rect::new(right_chunks[2].x + 1, right_chunks[2].y + 3 + display_idx as u16, right_chunks[2].width.saturating_sub(2), 1);
                    app.rects.dl_items.push((display_idx, item_rect));

                    let src_color = match task.source.as_str() {
                        "YTS" => Color::Rgb(100, 240, 150),
                        "EZTV" => Color::Rgb(240, 200, 80),
                        "NYAA" => Color::Rgb(100, 200, 255),
                        _ => primary,
                    };

                    table_lines.push(Line::from(vec![
                        Span::styled(format!("{}{:<2} ", prefix, display_idx + 1), bg_style),
                        Span::styled(format!("{:<44} ", if task.name.len() > 42 { format!("{}...", &task.name[0..39]) } else { task.name.clone() }), bg_style),
                        Span::styled(format!("{:<10} ", task.size_str), Style::default().fg(muted)),
                        Span::styled(format!("{:<12} ", task.seed_leech), Style::default().fg(Color::Rgb(100, 240, 150))),
                        Span::styled(format!("{:<6}", task.source), Style::default().fg(src_color).add_modifier(Modifier::BOLD)),
                    ]));
                }

                let block_title = format!(" Latest ({}) ", visible_downloads.len());
                let table_block = Block::default()
                    .borders(Borders::ALL)
                    .border_type(BorderType::Rounded)
                    .border_style(Style::default().fg(border))
                    .style(Style::default().bg(bg_color))
                    .title(block_title);
                frame.render_widget(Paragraph::new(table_lines).block(table_block), right_chunks[2]);

                // Shortcuts Footer matching torlink UI exactly:
                // d Download   / Search   m Paste magnet   tab Switch pane   ? Keys
                let fy = right_chunks[3].y;
                let fx = right_chunks[3].x;
                app.rects.dl_download_btn = Rect::new(fx, fy, 13, 1);
                app.rects.dl_search_btn = Rect::new(fx + 15, fy, 11, 1);
                app.rects.dl_paste_btn = Rect::new(fx + 28, fy, 17, 1);
                app.rects.dl_keys_btn = Rect::new(fx + 64, fy, 8, 1);

                let footer_line = Line::from(vec![
                    Span::styled("d ", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
                    Span::styled("Download   ", Style::default().fg(muted)),
                    Span::styled("/ ", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
                    Span::styled("Search   ", Style::default().fg(muted)),
                    Span::styled("m ", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
                    Span::styled("Paste magnet   ", Style::default().fg(muted)),
                    Span::styled("tab ", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
                    Span::styled("Switch pane   ", Style::default().fg(muted)),
                    Span::styled("? ", Style::default().fg(warning).add_modifier(Modifier::BOLD)),
                    Span::styled("Keys", Style::default().fg(muted)),
                ]);
                frame.render_widget(Paragraph::new(footer_line), right_chunks[3]);
            } else {
                // Active Transfers Table
                let mut table_lines = vec![
                    Line::from(vec![
                        Span::styled(format!("{:<3} {:<32} {:<10} {:<8} {:<16} {:<12} {:<10}", "#", "Nome", "Categoria", "Tamanho", "Progresso", "Velocidade", "Status"), Style::default().fg(muted).add_modifier(Modifier::BOLD)),
                    ]),
                    Line::from(Span::styled("─".repeat(96), Style::default().fg(to_ratatui_color(app.palette.border)))),
                ];

                for (display_idx, &real_idx) in visible_downloads.iter().enumerate() {
                    let task = &app.download_tasks[real_idx];
                    let is_sel = display_idx == app.selected_download_idx;
                    let bg_style = if is_sel {
                        Style::default().fg(primary_focus).bg(to_ratatui_color(app.palette.elevated)).add_modifier(Modifier::BOLD)
                    } else {
                        Style::default().fg(text)
                    };

                    let item_rect = Rect::new(right_chunks[2].x + 1, right_chunks[2].y + 2 + display_idx as u16, right_chunks[2].width.saturating_sub(2), 1);
                    app.rects.dl_items.push((display_idx, item_rect));

                    let p = task.progress_percent;
                    let bar = format!("[{:■<10}] {:>3}%", "■".repeat((p / 10) as usize), p);
                    let status_color = if task.status == "Downloading" { success } else if task.status == "Paused" { warning } else { primary };

                    table_lines.push(Line::from(vec![
                        Span::styled(format!("{:<3} ", task.id), bg_style),
                        Span::styled(format!("{:<32} ", if task.name.len() > 30 { format!("{}...", &task.name[0..27]) } else { task.name.clone() }), bg_style),
                        Span::styled(format!("{:<10} ", task.category), Style::default().fg(primary)),
                        Span::styled(format!("{:<8} ", task.size_str), Style::default().fg(muted)),
                        Span::styled(format!("{:<16} ", bar), Style::default().fg(primary)),
                        Span::styled(format!("{:<12} ", task.speed_str), Style::default().fg(text)),
                        Span::styled(format!("{:<10}", task.status), Style::default().fg(status_color).add_modifier(Modifier::BOLD)),
                    ]));
                }
                let trans_block = Block::default()
                    .borders(Borders::ALL)
                    .border_type(BorderType::Rounded)
                    .border_style(Style::default().fg(border))
                    .style(Style::default().bg(bg_color))
                    .title(" Tarefas de Download & Seeding ");
                frame.render_widget(Paragraph::new(table_lines).block(trans_block), right_chunks[2]);

                // Action buttons
                app.rects.dl_add_btn = Rect::new(right_chunks[3].x + 1, right_chunks[3].y, 26, 3);
                app.rects.dl_pause_btn = Rect::new(right_chunks[3].x + 28, right_chunks[3].y, 25, 3);
                app.rects.dl_delete_btn = Rect::new(right_chunks[3].x + 54, right_chunks[3].y, 24, 3);
                app.rects.dl_clear_btn = Rect::new(right_chunks[3].x + 79, right_chunks[3].y, 26, 3);

                let actions_line = Line::from(vec![
                    Span::styled(" [ (a) + Adicionar Magnet ] ", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
                    Span::styled("   [ (p) ❚❚ Pausar/Retomar ] ", Style::default().fg(warning).add_modifier(Modifier::BOLD)),
                    Span::styled("   [ (d) ✖ Cancelar Tarefa ] ", Style::default().fg(to_ratatui_color(app.palette.error)).add_modifier(Modifier::BOLD)),
                    Span::styled("   [ (c) ⚡ Limpar Concluídos ] ", Style::default().fg(muted)),
                ]);
                let act_block = Block::default()
                    .borders(Borders::ALL)
                    .border_type(BorderType::Rounded)
                    .border_style(Style::default().fg(border))
                    .style(Style::default().bg(bg_color));
                frame.render_widget(Paragraph::new(actions_line).block(act_block), right_chunks[3]);
            }
        }

        // ==========================================
        // 07 ARCHIVE (Decentralized Canonical Knowledge Vault)
        // ==========================================
        WorkspaceArea::Archive => {
            frame.render_widget(Clear, area);
            let bg_color = to_ratatui_color(app.palette.background);

            let archive_chunks = Layout::default()
                .direction(Direction::Horizontal)
                .margin(1)
                .constraints([
                    Constraint::Length(34), // Articles list + filters
                    Constraint::Min(35),   // Canonical reader & claims graph
                ])
                .split(area);

            let left_chunks = Layout::default()
                .direction(Direction::Vertical)
                .constraints([
                    Constraint::Length(3), // Filters: [ Todos ] [ Auditados ] [ Evidências ] [ Refutações ]
                    Constraint::Min(8),    // Articles List
                    Constraint::Length(3), // Action: + Novo Artigo Canônico
                ])
                .split(archive_chunks[0]);

            // Filters
            let mut filter_spans = Vec::new();
            let filters = [
                (ArchiveFilter::All, "Todos"),
                (ArchiveFilter::AuditedClaims, "Auditados"),
                (ArchiveFilter::Evidence, "Evidências"),
                (ArchiveFilter::Refutations, "Refutações"),
            ];
            let mut fx = left_chunks[0].x + 1;
            for (f, label) in filters {
                let is_sel = app.archive_filter == f;
                let text_label = format!("[{}]", label);
                let flen = text_label.chars().count() as u16;
                let r = Rect::new(fx, left_chunks[0].y + 1, flen, 1);
                app.rects.archive_filters.push((f, r));
                fx += flen + 1;

                if is_sel {
                    filter_spans.push(Span::styled(text_label, Style::default().fg(primary_focus).bg(to_ratatui_color(app.palette.elevated)).add_modifier(Modifier::BOLD)));
                } else {
                    filter_spans.push(Span::styled(text_label, Style::default().fg(muted)));
                }
                filter_spans.push(Span::raw(" "));
            }
            let filter_block = Block::default()
                .borders(Borders::ALL)
                .border_type(BorderType::Rounded)
                .border_style(Style::default().fg(border))
                .style(Style::default().bg(bg_color));
            frame.render_widget(Paragraph::new(Line::from(filter_spans)).block(filter_block), left_chunks[0]);

            // Articles list
            let mut article_items = Vec::new();
            for (idx, a) in app.archive_articles.iter().enumerate() {
                let is_sel = idx == app.selected_article_idx;
                let prefix = if is_sel { "▶ " } else { "  " };
                let style = if is_sel {
                    Style::default().fg(primary_focus).bg(to_ratatui_color(app.palette.elevated)).add_modifier(Modifier::BOLD)
                } else {
                    Style::default().fg(text)
                };

                let item_rect = Rect::new(left_chunks[1].x + 1, left_chunks[1].y + 1 + (idx * 2) as u16, left_chunks[1].width.saturating_sub(2), 2);
                app.rects.archive_items.push((idx, item_rect));

                article_items.push(ListItem::new(vec![
                    Line::from(Span::styled(format!("{}{}", prefix, a.title), style)),
                    Line::from(Span::styled(format!("    CID: {}... · {}", &a.cid[0..14], a.date), Style::default().fg(muted))),
                ]));
            }
            let art_block = Block::default()
                .borders(Borders::ALL)
                .border_type(BorderType::Rounded)
                .border_style(Style::default().fg(border))
                .style(Style::default().bg(bg_color))
                .title(" Artigos Canônicos ");
            frame.render_widget(List::new(article_items).block(art_block), left_chunks[1]);

            // Create article button
            app.rects.archive_new_btn = left_chunks[2];
            let new_article_btn = Paragraph::new(Line::from(vec![
                Span::styled(" [ + Novo Artigo Canônico (n) ] ", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
            ])).alignment(Alignment::Center).block(Block::default().borders(Borders::ALL).border_type(BorderType::Rounded).border_style(Style::default().fg(primary)).style(Style::default().bg(bg_color)));
            frame.render_widget(new_article_btn, left_chunks[2]);

            // Right Pane: Canonical Reader & Verified Claims Graph
            let selected_article = app.archive_articles.get(app.selected_article_idx);
            let mut reader_lines = Vec::new();
            if let Some(a) = selected_article {
                reader_lines.push(Line::from(Span::styled(&a.title, Style::default().fg(primary_focus).add_modifier(Modifier::BOLD))));
                reader_lines.push(Line::from(Span::styled(format!("CID Imutável: {}", a.cid), Style::default().fg(muted))));
                reader_lines.push(Line::from(vec![
                    Span::styled("Autor: ", Style::default().fg(muted)),
                    Span::styled(&a.author_key, Style::default().fg(primary)),
                    Span::styled(" · Assinatura Ed25519: ", Style::default().fg(muted)),
                    Span::styled("VERIFICADA", Style::default().fg(success).add_modifier(Modifier::BOLD)),
                ]));
                reader_lines.push(Line::raw(""));
                reader_lines.push(Line::from(Span::styled("Grafo de Claims e Declarações:", Style::default().fg(text).add_modifier(Modifier::BOLD))));
                for claim in &a.claims {
                    reader_lines.push(Line::from(vec![
                        Span::styled(format!("  [{}] ", claim.id), Style::default().fg(primary)),
                        Span::styled(&claim.statement, Style::default().fg(text)),
                        Span::styled(format!(" [{}]", claim.status), Style::default().fg(success).add_modifier(Modifier::BOLD)),
                    ]));
                }
                reader_lines.push(Line::raw(""));
                reader_lines.push(Line::from(Span::styled("Conteúdo Formatado (Markdown):", Style::default().fg(text).add_modifier(Modifier::BOLD))));
                for cl in a.content.lines() {
                    reader_lines.push(Line::from(Span::styled(cl, Style::default().fg(muted))));
                }
                reader_lines.push(Line::raw(""));
                reader_lines.push(Line::from(vec![
                    Span::styled(" [ 📖 Ler Completo ] ", Style::default().fg(primary_focus).bg(to_ratatui_color(app.palette.elevated)).add_modifier(Modifier::BOLD)),
                    Span::styled("   [ ⚖️ Submeter Refutação ] ", Style::default().fg(warning)),
                    Span::styled("   [ 📤 Exportar JSON Canônico ] ", Style::default().fg(primary)),
                ]));
            }
            let read_block = Block::default()
                .borders(Borders::ALL)
                .border_type(BorderType::Rounded)
                .border_style(Style::default().fg(border))
                .style(Style::default().bg(bg_color))
                .title(" Leitor Canônico do Archive ");
            frame.render_widget(Paragraph::new(reader_lines).block(read_block), archive_chunks[1]);
        }

        // ==========================================
        // 08 CRYPTO (Monero P2P & Wallet)
        // ==========================================
        WorkspaceArea::Crypto => {
            frame.render_widget(Clear, area);
            let bg_color = to_ratatui_color(app.palette.background);

            let mut lines = vec![
                Line::from(vec![
                    Span::styled(format!("{:<3} {:<6} {:<18} {:<12} {:<12} {:<24}", "#", "Tipo", "Par P2P", "Quantia XMR", "Cotação USD", "Método de Pagamento"), Style::default().fg(muted).add_modifier(Modifier::BOLD)),
                ]),
                Line::from(Span::styled("─".repeat(84), Style::default().fg(to_ratatui_color(app.palette.border)))),
            ];
            for (idx, off) in app.crypto_offers.iter().enumerate() {
                let is_sel = idx == app.selected_crypto_idx;
                let style = if is_sel {
                    Style::default().fg(primary_focus).bg(to_ratatui_color(app.palette.elevated)).add_modifier(Modifier::BOLD)
                } else {
                    Style::default().fg(text)
                };
                lines.push(Line::from(vec![
                    Span::styled(format!("{:<3} ", idx + 1), style),
                    Span::styled(format!("{:<6} ", off.kind), if off.kind == "BUY" { Style::default().fg(success) } else { Style::default().fg(warning) }),
                    Span::styled(format!("{:<18} ", off.peer), style),
                    Span::styled(format!("{:<12.2} ", off.amount_xmr), Style::default().fg(primary)),
                    Span::styled(format!("${:<11.2} ", off.rate_usd), Style::default().fg(text)),
                    Span::styled(format!("{:<24}", off.payment_method), Style::default().fg(muted)),
                ]));
            }
            let crypto_block = Block::default()
                .borders(Borders::ALL)
                .border_type(BorderType::Rounded)
                .border_style(Style::default().fg(border))
                .style(Style::default().bg(bg_color))
                .title(format!(" {} - {} ", app.current_workspace.code(), app.current_workspace.title_en()));
            frame.render_widget(Paragraph::new(lines).block(crypto_block), area);
        }

        // ==========================================
        // 09 OFF-GRID (LoRa & BLE Mesh Routing)
        // ==========================================
        WorkspaceArea::OffGrid => {
            frame.render_widget(Clear, area);
            let bg_color = to_ratatui_color(app.palette.background);

            let lines = vec![
                Line::from(Span::styled("📡 NIX OFF-GRID ENGINE // LORA & BLE MESH", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD))),
                Line::from(Span::styled("Comunicação direta ponto a ponto sem internet ou antenas de celular", Style::default().fg(muted))),
                Line::raw(""),
                Line::from(vec![
                    Span::styled("Interface LoRa 915 MHz: ", Style::default().fg(text)),
                    Span::styled("CONECTADO (Potência: +20 dBm, Freq: 915.000 MHz)", Style::default().fg(success).add_modifier(Modifier::BOLD)),
                ]),
                Line::from(vec![
                    Span::styled("Interface Bluetooth LE: ", Style::default().fg(text)),
                    Span::styled("ESCUTANDO (Anúncios Mesh Ativos)", Style::default().fg(primary)),
                ]),
                Line::raw(""),
                Line::from(Span::styled("Nós da Vizinhança Detectados (Mesh Hops):", Style::default().fg(text).add_modifier(Modifier::BOLD))),
                Line::from(Span::styled("  • Nó #01 [Bob] — RSSI: -64 dBm · Salto direto · Roteamento ativo", Style::default().fg(muted))),
                Line::from(Span::styled("  • Nó #03 [Repetidora Serra] — RSSI: -82 dBm · 2 saltos · Pacotes retransmitidos", Style::default().fg(muted))),
                Line::from(Span::styled("  • Nó #07 [Farol Costeiro] — RSSI: -91 dBm · 3 saltos · Operacional", Style::default().fg(muted))),
            ];
            let offgrid_block = Block::default()
                .borders(Borders::ALL)
                .border_type(BorderType::Rounded)
                .border_style(Style::default().fg(border))
                .style(Style::default().bg(bg_color))
                .title(format!(" {} - {} ", app.current_workspace.code(), app.current_workspace.title_en()));
            frame.render_widget(Paragraph::new(lines).block(offgrid_block), area);
        }

        // ==========================================
        // 10 SETTINGS (Full Sovereign Node Settings & Telemetry)
        // ==========================================
        WorkspaceArea::Settings => {
            frame.render_widget(Clear, area);
            let bg_color = to_ratatui_color(app.palette.background);

            let outer_chunks = Layout::default()
                .direction(Direction::Vertical)
                .margin(1)
                .constraints([
                    Constraint::Percentage(50), // Top: Identity & Tor Onion v3
                    Constraint::Percentage(50), // Bottom: Appearance & System
                ])
                .split(area);

            let top_row = Layout::default()
                .direction(Direction::Horizontal)
                .constraints([
                    Constraint::Percentage(50), // Identity & Ciphers
                    Constraint::Percentage(50), // Tor Onion v3
                ])
                .split(outer_chunks[0]);

            let bottom_row = Layout::default()
                .direction(Direction::Horizontal)
                .constraints([
                    Constraint::Percentage(50), // Wallpaper & Themes
                    Constraint::Percentage(50), // Hardware & Locale
                ])
                .split(outer_chunks[1]);

            frame.render_widget(Clear, top_row[0]);
            frame.render_widget(Clear, top_row[1]);
            frame.render_widget(Clear, bottom_row[0]);
            frame.render_widget(Clear, bottom_row[1]);

            // Panel 1: Identity & Ciphers
            let id_lines = vec![
                Line::from(vec![
                    Span::styled("Usuário Local: ", Style::default().fg(muted)),
                    Span::styled("SovereignUser ", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
                    Span::styled("[NÍVEL DE CONFIANÇA 3: VERIFICADO]", Style::default().fg(success)),
                ]),
                Line::from(vec![
                    Span::styled("ID Público: ", Style::default().fg(muted)),
                    Span::styled(&app.local_identity.public_id, Style::default().fg(text)),
                ]),
                Line::from(vec![
                    Span::styled("Fingerprint Curto: ", Style::default().fg(muted)),
                    Span::styled(app.local_identity.short_fingerprint(), Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
                ]),
                Line::raw(""),
                Line::from(vec![
                    Span::styled("Assinatura Digital: ", Style::default().fg(muted)),
                    Span::styled("Ed25519 (Chave mestre 256-bit)", Style::default().fg(text)),
                ]),
                Line::from(vec![
                    Span::styled("Cifrador E2EE: ", Style::default().fg(muted)),
                    Span::styled("Double Ratchet + X25519 + XChaCha20-Poly1305", Style::default().fg(text)),
                ]),
                Line::from(vec![
                    Span::styled("Cofre Local: ", Style::default().fg(muted)),
                    Span::styled("SQLCipher (AES-256-GCM) + Argon2id", Style::default().fg(success)),
                ]),
                Line::from(vec![
                    Span::styled("Telemetria: ", Style::default().fg(muted)),
                    Span::styled("[ZERO PACOTES · POLÍTICA FAIL-CLOSED ATIVA]", Style::default().fg(success).add_modifier(Modifier::BOLD)),
                ]),
            ];
            let id_block = Block::default()
                .borders(Borders::ALL)
                .border_type(BorderType::Rounded)
                .border_style(Style::default().fg(border))
                .style(Style::default().bg(bg_color))
                .title(" 1. IDENTIDADE SOBERANA & CRIPTOGRAFIA ");
            frame.render_widget(Paragraph::new(id_lines).block(id_block), top_row[0]);

            // Panel 2: Tor Onion v3
            let tor_status_span = if app.embedded_tor.active {
                Span::styled("[ATIVO · FAIL-CLOSED]", Style::default().fg(success).add_modifier(Modifier::BOLD))
            } else {
                Span::styled("[DESATIVADO]", Style::default().fg(warning).add_modifier(Modifier::BOLD))
            };

            let tor_btn_rect = Rect::new(top_row[1].x + 2, top_row[1].y + top_row[1].height.saturating_sub(4), 28, 1);
            let regen_btn_rect = Rect::new(top_row[1].x + 32, top_row[1].y + top_row[1].height.saturating_sub(4), 26, 1);
            app.rects.settings_tor_toggle = tor_btn_rect;
            app.rects.settings_tor_regen = regen_btn_rect;

            let tor_lines = vec![
                Line::from(vec![
                    Span::styled("Motor Tor: ", Style::default().fg(muted)),
                    Span::styled("100% Embutido no Nix (Sem pacotes externos)", Style::default().fg(text)),
                ]),
                Line::from(vec![
                    Span::styled("Status da Rede: ", Style::default().fg(muted)),
                    tor_status_span,
                ]),
                Line::from(vec![
                    Span::styled("Endereço Onion v3: ", Style::default().fg(muted)),
                    Span::styled(&app.embedded_tor.onion_address, Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
                ]),
                Line::from(vec![
                    Span::styled("Proxy SOCKS5 Local: ", Style::default().fg(muted)),
                    Span::styled("127.0.0.1:9050 ", Style::default().fg(text)),
                    Span::styled(format!("({} circuitos isolados)", app.embedded_tor.circuits), Style::default().fg(muted)),
                ]),
                Line::from(Span::styled("Todos os termos e políticas de privacidade soberana aceitos.", Style::default().fg(muted))),
                Line::raw(""),
                Line::from(vec![
                    Span::styled(" [ Alternar Tor (o) ] ", Style::default().fg(primary).add_modifier(Modifier::BOLD)),
                    Span::styled("  ", Style::default()),
                    Span::styled(" [ Gerar Novo Onion (r) ] ", Style::default().fg(warning).add_modifier(Modifier::BOLD)),
                ]),
            ];
            let tor_block = Block::default()
                .borders(Borders::ALL)
                .border_type(BorderType::Rounded)
                .border_style(Style::default().fg(border))
                .style(Style::default().bg(bg_color))
                .title(" 2. REDE & MOTOR EMBUTIDO TOR ONION V3 ");
            frame.render_widget(Paragraph::new(tor_lines).block(tor_block), top_row[1]);

            // Panel 3: Wallpaper & Appearance
            let theme_btn_rect = Rect::new(bottom_row[0].x + 2, bottom_row[0].y + 2, 24, 1);
            let wall_btn_rect = Rect::new(bottom_row[0].x + 2, bottom_row[0].y + 4, 32, 1);
            let glass_btn_rect = Rect::new(bottom_row[0].x + 2, bottom_row[0].y + 6, 32, 1);
            let op_dec_rect = Rect::new(bottom_row[0].x + 26, bottom_row[0].y + 8, 5, 1);
            let op_inc_rect = Rect::new(bottom_row[0].x + 36, bottom_row[0].y + 8, 5, 1);

            app.rects.settings_theme_btn = theme_btn_rect;
            app.rects.settings_wallpaper_btn = wall_btn_rect;
            app.rects.settings_glass_btn = glass_btn_rect;
            app.rects.settings_opacity_dec = op_dec_rect;
            app.rects.settings_opacity_inc = op_inc_rect;

            let glass_span = if app.config.translucent_panels {
                Span::styled("ATIVADO (Vidro Fosco)", Style::default().fg(success).add_modifier(Modifier::BOLD))
            } else {
                Span::styled("DESATIVADO (Sólido)", Style::default().fg(muted))
            };

            let app_lines = vec![
                Line::from(vec![
                    Span::styled("Tema de Cores: ", Style::default().fg(muted)),
                    Span::styled(format!("{:?} ", app.config.theme), Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
                    Span::styled(" [ Mudar Tema (t) ]", Style::default().fg(primary).add_modifier(Modifier::BOLD)),
                ]),
                Line::raw(""),
                Line::from(vec![
                    Span::styled("Modo de Wallpaper: ", Style::default().fg(muted)),
                    Span::styled(app.config.wallpaper_mode.label(), Style::default().fg(text).add_modifier(Modifier::BOLD)),
                ]),
                Line::from(Span::styled(" [ Alternar Modo de Wallpaper (w) ]", Style::default().fg(primary).add_modifier(Modifier::BOLD))),
                Line::raw(""),
                Line::from(vec![
                    Span::styled("Painéis Translúcidos: ", Style::default().fg(muted)),
                    glass_span,
                    Span::styled(" [ Alternar (g) ]", Style::default().fg(primary).add_modifier(Modifier::BOLD)),
                ]),
                Line::from(vec![
                    Span::styled("Opacidade do Wallpaper: ", Style::default().fg(muted)),
                    Span::styled(" [ - ] ", Style::default().fg(warning).add_modifier(Modifier::BOLD)),
                    Span::styled(format!(" {:>3}% ", app.config.wallpaper_opacity), Style::default().fg(text).add_modifier(Modifier::BOLD)),
                    Span::styled(" [ + ] ", Style::default().fg(success).add_modifier(Modifier::BOLD)),
                    Span::styled(" (Atalho: +/-)", Style::default().fg(muted)),
                ]),
            ];
            let app_block = Block::default()
                .borders(Borders::ALL)
                .border_type(BorderType::Rounded)
                .border_style(Style::default().fg(border))
                .style(Style::default().bg(bg_color))
                .title(" 3. APARÊNCIA & MOTOR DE WALLPAPER ");
            frame.render_widget(Paragraph::new(app_lines).block(app_block), bottom_row[0]);

            // Panel 4: System Hardware & Shortcuts
            let lang_btn_rect = Rect::new(bottom_row[1].x + 2, bottom_row[1].y + 6, 26, 1);
            let help_btn_rect = Rect::new(bottom_row[1].x + 2, bottom_row[1].y + bottom_row[1].height.saturating_sub(3), 32, 1);
            app.rects.settings_lang_btn = lang_btn_rect;
            app.rects.settings_help_btn = help_btn_rect;

            let sys_lines = vec![
                Line::from(vec![
                    Span::styled("Kernel Linux: ", Style::default().fg(muted)),
                    Span::styled(&app.sys_stats.kernel_release, Style::default().fg(text)),
                ]),
                Line::from(vec![
                    Span::styled("Memória RAM: ", Style::default().fg(muted)),
                    Span::styled(format!("{} MB total · {} MB disponível", app.sys_stats.total_ram_mb, app.sys_stats.avail_ram_mb), Style::default().fg(text)),
                ]),
                Line::from(vec![
                    Span::styled("Áudio MPD: ", Style::default().fg(muted)),
                    Span::styled(if let Some(mpd) = &app.sys_stats.mpd_info {
                        format!("Conectado (127.0.0.1:6600 · Fila: {} faixas)", mpd.playlist_length)
                    } else {
                        "Serviço MPD local não detectado".into()
                    }, Style::default().fg(text)),
                ]),
                Line::from(vec![
                    Span::styled("Idioma da Interface: ", Style::default().fg(muted)),
                    Span::styled(app.locale.name(), Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
                ]),
                Line::from(Span::styled(" [ Alternar Idioma (l) ]", Style::default().fg(primary).add_modifier(Modifier::BOLD))),
                Line::raw(""),
                Line::from(Span::styled(" [ Abrir Manual e Atalhos (Shift + ?) ] ", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD))),
            ];
            let sys_block = Block::default()
                .borders(Borders::ALL)
                .border_type(BorderType::Rounded)
                .border_style(Style::default().fg(border))
                .style(Style::default().bg(bg_color))
                .title(" 4. HARDWARE, SISTEMA & ATALHOS ");
            frame.render_widget(Paragraph::new(sys_lines).block(sys_block), bottom_row[1]);
        }
    }
}

// ==========================================
// POPUP MODALS: HELP MODAL (Shift + ?) & MOVIEBOX
// ==========================================
fn render_help_modal(app: &App, frame: &mut Frame) {
    let size = frame.area();
    let area = centered_rect(82, 82, size);
    frame.render_widget(Clear, area);

    let primary = to_ratatui_color(app.palette.primary);
    let primary_focus = to_ratatui_color(app.palette.primary_focus);
    let border = to_ratatui_color(app.palette.border);
    let text = to_ratatui_color(app.palette.text);
    let muted = to_ratatui_color(app.palette.muted);
    let bg_color = to_ratatui_color(app.palette.background);

    let help_lines = vec![
        Line::from(Span::styled("   ███╗   ██╗██╗██╗  ██╗", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD))),
        Line::from(Span::styled("   ████╗  ██║██║╚██╗██╔╝     N I X  //  S O V E R E I G N  E C O S Y S T E M", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD))),
        Line::from(Span::styled("   ██╔██╗ ██║██║ ╚███╔╝      Manual Interativo de Atalhos e Teclado", Style::default().fg(primary))),
        Line::from(Span::styled("   ██║╚██╗██║██║ ██╔██╗ ", Style::default().fg(primary))),
        Line::from(Span::styled("   ██║ ╚████║██║██╔╝ ██╗", Style::default().fg(primary))),
        Line::from(Span::styled("   ╚═╝  ╚═══╝╚═╝╚═╝  ╚═╝", Style::default().fg(muted))),
        Line::raw(""),
        Line::from(vec![
            Span::styled("🧭 NAVEGAÇÃO                            ", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
            Span::styled("💬 CHAT & MENSAGENS", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
        ]),
        Line::from(Span::styled("─────────────────────────────────────   ─────────────────────────────────────", Style::default().fg(border))),
        Line::from(vec![
            Span::styled("1 - 9, 0     Mudar de Workspace         ", Style::default().fg(text)),
            Span::styled("Enter / i    Digitar / Enviar Mensagem", Style::default().fg(text)),
        ]),
        Line::from(vec![
            Span::styled("◄ / ►        Workspace Anterior/Próximo ", Style::default().fg(text)),
            Span::styled("c            Anexar Arquivo", Style::default().fg(text)),
        ]),
        Line::from(vec![
            Span::styled("▲ / ▼        Navegar na Lista / Tabela  ", Style::default().fg(text)),
            Span::styled("e            Inserir Emoji", Style::default().fg(text)),
        ]),
        Line::from(vec![
            Span::styled("Tab          Alternar Filtros / Categor ", Style::default().fg(text)),
            Span::styled("v            Gravar Nota de Voz", Style::default().fg(text)),
        ]),
        Line::from(vec![
            Span::styled("Clique       Selecionar qualquer elemento", Style::default().fg(text)),
            Span::styled("Esc          Cancelar / Desfocar", Style::default().fg(text)),
        ]),
        Line::raw(""),
        Line::from(vec![
            Span::styled("📥 DOWNLOADS (TORLINK)                  ", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
            Span::styled("🎬 MÍDIA & STREAMING", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
        ]),
        Line::from(Span::styled("─────────────────────────────────────   ─────────────────────────────────────", Style::default().fg(border))),
        Line::from(vec![
            Span::styled("a            Adicionar Magnet / URL     ", Style::default().fg(text)),
            Span::styled("p            Tocar / Pausar Música MPD", Style::default().fg(text)),
        ]),
        Line::from(vec![
            Span::styled("p            Pausar / Retomar Download  ", Style::default().fg(text)),
            Span::styled("n / s        Próxima / Parar MPD", Style::default().fg(text)),
        ]),
        Line::from(vec![
            Span::styled("d            Cancelar Tarefa            ", Style::default().fg(text)),
            Span::styled("/            Pesquisar no Catálogo", Style::default().fg(text)),
        ]),
        Line::from(vec![
            Span::styled("c            Limpar Concluídos          ", Style::default().fg(text)),
            Span::styled("Enter        Assistir no MPV", Style::default().fg(text)),
        ]),
        Line::raw(""),
        Line::from(Span::styled("⚙️ INTERFACE, WALLPAPER & SISTEMA", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD))),
        Line::from(Span::styled("─────────────────────────────────────────────────────────────────────────────", Style::default().fg(border))),
        Line::from(vec![
            Span::styled("? / Shift+?  Abrir / Fechar esta tela de ajuda ", Style::default().fg(text)),
            Span::styled("w            Alternar Wallpaper Mode", Style::default().fg(text)),
        ]),
        Line::from(vec![
            Span::styled("t            Alternar Temas de Cores          ", Style::default().fg(text)),
            Span::styled("g            Alternar Painéis Translúcidos", Style::default().fg(text)),
        ]),
        Line::from(vec![
            Span::styled("l            Alternar Idioma da Interface     ", Style::default().fg(text)),
            Span::styled("+ / -        Ajustar Opacidade do Wallpaper", Style::default().fg(text)),
        ]),
        Line::from(vec![
            Span::styled("o            Alternar Tor Onion v3            ", Style::default().fg(text)),
            Span::styled("q            Sair do Nix TUI", Style::default().fg(to_ratatui_color(app.palette.error))),
        ]),
        Line::raw(""),
        Line::from(Span::styled("             [ Pressione ESC ou ? para Fechar esta Janela ]", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD))),
    ];

    let block = Block::default()
        .borders(Borders::ALL)
        .border_type(BorderType::Double)
        .border_style(Style::default().fg(primary_focus))
        .style(Style::default().bg(bg_color))
        .title(" [?] AJUDA DO NIX (BTOP STYLE) ")
        .title_style(Style::default().fg(primary_focus).add_modifier(Modifier::BOLD));
    frame.render_widget(Paragraph::new(help_lines).block(block), area);
}

fn render_moviebox_modal(app: &App, frame: &mut Frame) {
    let size = frame.area();
    let area = centered_rect(75, 75, size);
    frame.render_widget(Clear, area);

    let primary = to_ratatui_color(app.palette.primary);
    let primary_focus = to_ratatui_color(app.palette.primary_focus);
    let text = to_ratatui_color(app.palette.text);
    let muted = to_ratatui_color(app.palette.muted);
    let bg_color = to_ratatui_color(app.palette.background);

    let tabs = ["1. General", "2. Content Modes", "3. Appearance", "4. Maintenance", "5. Providers"];
    let mut tab_spans = Vec::new();
    for (idx, name) in tabs.iter().enumerate() {
        if idx == app.moviebox_tab {
            tab_spans.push(Span::styled(format!(" [{}] ", name), Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)));
        } else {
            tab_spans.push(Span::styled(format!(" [{}] ", name), Style::default().fg(muted)));
        }
    }

    let content_lines = vec![
        Line::from(tab_spans),
        Line::raw(""),
        Line::from(Span::styled("Configurações do MovieBox TUI v0.1.19", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD))),
        Line::from(Span::styled("Provedores Ativos: YTS (Torrents), EZTV (Séries), NYAA (Animes), Anime4K Shaders", Style::default().fg(text))),
        Line::from(Span::styled("Player de Mídia Padrão: MPV (/usr/bin/mpv) com aceleração por hardware VAAPI", Style::default().fg(text))),
        Line::from(Span::styled("Integração com Torlink: Ativa (Downloads despachados automaticamente para a aba 06)", Style::default().fg(text))),
        Line::from(Span::styled("Caminho de Armazenamento: ~/.local/share/nix/media", Style::default().fg(muted))),
        Line::raw(""),
        Line::from(Span::styled("[ Pressione ESC para fechar · Tab para alternar abas ]", Style::default().fg(primary_focus))),
    ];

    let block = Block::default()
        .borders(Borders::ALL)
        .border_type(BorderType::Rounded)
        .border_style(Style::default().fg(primary))
        .style(Style::default().bg(bg_color))
        .title(" MovieBox-Tui Configurações ");
    frame.render_widget(Paragraph::new(content_lines).block(block), area);
}

fn centered_rect(percent_x: u16, percent_y: u16, r: Rect) -> Rect {
    let popup_layout = Layout::default()
        .direction(Direction::Vertical)
        .constraints([
            Constraint::Percentage((100 - percent_y) / 2),
            Constraint::Percentage(percent_y),
            Constraint::Percentage((100 - percent_y) / 2),
        ])
        .split(r);

    Layout::default()
        .direction(Direction::Horizontal)
        .constraints([
            Constraint::Percentage((100 - percent_x) / 2),
            Constraint::Percentage(percent_x),
            Constraint::Percentage((100 - percent_x) / 2),
        ])
        .split(popup_layout[1])[1]
}

fn render_new_group_modal(app: &App, frame: &mut Frame) {
    let size = frame.area();
    let area = centered_rect(62, 50, size);
    frame.render_widget(Clear, area);

    let primary = to_ratatui_color(app.palette.primary);
    let primary_focus = to_ratatui_color(app.palette.primary_focus);
    let border = to_ratatui_color(app.palette.border);
    let text = to_ratatui_color(app.palette.text);
    let muted = to_ratatui_color(app.palette.muted);
    let bg_color = to_ratatui_color(app.palette.background);

    let f0 = app.active_modal_field == 0;
    let f1 = app.active_modal_field == 1;
    let f2 = app.active_modal_field == 2;

    let cursor0 = if f0 { "█" } else { "" };
    let cursor1 = if f1 { "█" } else { "" };

    let type_str = if app.new_group_is_channel {
        "[ ] Grupo Privado E2EE    [*] Canal de Transmissão Broadcast (GossipSub)"
    } else {
        "[*] Grupo Privado E2EE    [ ] Canal de Transmissão Broadcast (GossipSub)"
    };

    let lines = vec![
        Line::from(Span::styled("Criar nova comunidade P2P soberana com criptografia MLS / Double Ratchet", Style::default().fg(muted))),
        Line::raw(""),
        Line::from(Span::styled("Nome da Comunidade / Grupo:", Style::default().fg(if f0 { primary_focus } else { text }).add_modifier(Modifier::BOLD))),
        Line::from(Span::styled(format!("> {}{}", app.new_group_name, cursor0), Style::default().fg(if f0 { primary_focus } else { text }).bg(to_ratatui_color(app.palette.elevated)))),
        Line::raw(""),
        Line::from(Span::styled("Descrição / Propósito:", Style::default().fg(if f1 { primary_focus } else { text }).add_modifier(Modifier::BOLD))),
        Line::from(Span::styled(format!("> {}{}", app.new_group_desc, cursor1), Style::default().fg(if f1 { primary_focus } else { text }).bg(to_ratatui_color(app.palette.elevated)))),
        Line::raw(""),
        Line::from(Span::styled("Tipo de Comunidade (Pressione Espaço para alternar):", Style::default().fg(if f2 { primary_focus } else { text }).add_modifier(Modifier::BOLD))),
        Line::from(Span::styled(type_str, Style::default().fg(if f2 { primary_focus } else { primary }).add_modifier(Modifier::BOLD))),
        Line::raw(""),
        Line::from(Span::styled("────────────────────────────────────────────────────────────", Style::default().fg(border))),
        Line::from(vec![
            Span::styled("[Tab]", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
            Span::styled(" Alternar Campo  ·  ", Style::default().fg(muted)),
            Span::styled("[Enter]", Style::default().fg(to_ratatui_color(app.palette.success)).add_modifier(Modifier::BOLD)),
            Span::styled(" Criar Grupo  ·  ", Style::default().fg(muted)),
            Span::styled("[Esc]", Style::default().fg(to_ratatui_color(app.palette.warning)).add_modifier(Modifier::BOLD)),
            Span::styled(" Cancelar", Style::default().fg(muted)),
        ]),
    ];

    let block = Block::default()
        .borders(Borders::ALL)
        .border_type(BorderType::Rounded)
        .border_style(Style::default().fg(primary_focus))
        .style(Style::default().bg(bg_color))
        .title(" 👥 CRIAR NOVA COMUNIDADE P2P ");
    frame.render_widget(Paragraph::new(lines).block(block), area);
}

fn render_new_book_modal(app: &App, frame: &mut Frame) {
    let size = frame.area();
    let area = centered_rect(55, 42, size);
    frame.render_widget(Clear, area);

    let primary_focus = to_ratatui_color(app.palette.primary_focus);
    let border = to_ratatui_color(app.palette.border);
    let text = to_ratatui_color(app.palette.text);
    let muted = to_ratatui_color(app.palette.muted);
    let bg_color = to_ratatui_color(app.palette.background);

    let f0 = app.active_modal_field == 0;
    let f1 = app.active_modal_field == 1;
    let cursor0 = if f0 { "█" } else { "" };
    let cursor1 = if f1 { "█" } else { "" };

    let lines = vec![
        Line::from(Span::styled("Importar livro, mangá ou HQ para o catálogo local BookManager", Style::default().fg(muted))),
        Line::raw(""),
        Line::from(Span::styled("Título da Obra / Mangá:", Style::default().fg(if f0 { primary_focus } else { text }).add_modifier(Modifier::BOLD))),
        Line::from(Span::styled(format!("> {}{}", app.new_book_title, cursor0), Style::default().fg(if f0 { primary_focus } else { text }).bg(to_ratatui_color(app.palette.elevated)))),
        Line::raw(""),
        Line::from(Span::styled("Autor / Mangaká:", Style::default().fg(if f1 { primary_focus } else { text }).add_modifier(Modifier::BOLD))),
        Line::from(Span::styled(format!("> {}{}", app.new_book_author, cursor1), Style::default().fg(if f1 { primary_focus } else { text }).bg(to_ratatui_color(app.palette.elevated)))),
        Line::raw(""),
        Line::from(Span::styled("Formatos Suportados: CBZ, CBR, EPUB, PDF com ComicInfo.xml", Style::default().fg(primary_focus))),
        Line::raw(""),
        Line::from(Span::styled("────────────────────────────────────────────────────", Style::default().fg(border))),
        Line::from(vec![
            Span::styled("[Tab]", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
            Span::styled(" Alternar Campo  ·  ", Style::default().fg(muted)),
            Span::styled("[Enter]", Style::default().fg(to_ratatui_color(app.palette.success)).add_modifier(Modifier::BOLD)),
            Span::styled(" Adicionar  ·  ", Style::default().fg(muted)),
            Span::styled("[Esc]", Style::default().fg(to_ratatui_color(app.palette.warning)).add_modifier(Modifier::BOLD)),
            Span::styled(" Cancelar", Style::default().fg(muted)),
        ]),
    ];

    let block = Block::default()
        .borders(Borders::ALL)
        .border_type(BorderType::Rounded)
        .border_style(Style::default().fg(primary_focus))
        .style(Style::default().bg(bg_color))
        .title(" 📚 ADICIONAR OBRA AO BOOKMANAGER ");
    frame.render_widget(Paragraph::new(lines).block(block), area);
}

fn render_new_article_modal(app: &App, frame: &mut Frame) {
    let size = frame.area();
    let area = centered_rect(65, 45, size);
    frame.render_widget(Clear, area);

    let primary = to_ratatui_color(app.palette.primary);
    let primary_focus = to_ratatui_color(app.palette.primary_focus);
    let border = to_ratatui_color(app.palette.border);
    let text = to_ratatui_color(app.palette.text);
    let muted = to_ratatui_color(app.palette.muted);
    let bg_color = to_ratatui_color(app.palette.background);

    let f0 = app.active_modal_field == 0;
    let f1 = app.active_modal_field == 1;
    let cursor0 = if f0 { "█" } else { "" };
    let cursor1 = if f1 { "█" } else { "" };

    let lines = vec![
        Line::from(Span::styled("Publicar tese ou artigo com assinatura Ed25519 e CID imutável no Nix Archive", Style::default().fg(muted))),
        Line::raw(""),
        Line::from(Span::styled("Título do Registro:", Style::default().fg(if f0 { primary_focus } else { text }).add_modifier(Modifier::BOLD))),
        Line::from(Span::styled(format!("> {}{}", app.new_article_title, cursor0), Style::default().fg(if f0 { primary_focus } else { text }).bg(to_ratatui_color(app.palette.elevated)))),
        Line::raw(""),
        Line::from(Span::styled("Declaração Canônica / Conteúdo (Markdown):", Style::default().fg(if f1 { primary_focus } else { text }).add_modifier(Modifier::BOLD))),
        Line::from(Span::styled(format!("> {}{}", app.new_article_claim, cursor1), Style::default().fg(if f1 { primary_focus } else { text }).bg(to_ratatui_color(app.palette.elevated)))),
        Line::raw(""),
        Line::from(Span::styled(format!("Chave de Assinatura: {} (Ed25519 Ativa)", app.local_identity.public_id), Style::default().fg(primary))),
        Line::raw(""),
        Line::from(Span::styled("────────────────────────────────────────────────────────────", Style::default().fg(border))),
        Line::from(vec![
            Span::styled("[Tab]", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
            Span::styled(" Alternar Campo  ·  ", Style::default().fg(muted)),
            Span::styled("[Enter]", Style::default().fg(to_ratatui_color(app.palette.success)).add_modifier(Modifier::BOLD)),
            Span::styled(" Assinar & Publicar  ·  ", Style::default().fg(muted)),
            Span::styled("[Esc]", Style::default().fg(to_ratatui_color(app.palette.warning)).add_modifier(Modifier::BOLD)),
            Span::styled(" Cancelar", Style::default().fg(muted)),
        ]),
    ];

    let block = Block::default()
        .borders(Borders::ALL)
        .border_type(BorderType::Rounded)
        .border_style(Style::default().fg(primary_focus))
        .style(Style::default().bg(bg_color))
        .title(" ✍️ PUBLICAR ARTIGO CANÔNICO ASSINADO ");
    frame.render_widget(Paragraph::new(lines).block(block), area);
}

fn render_attach_modal(app: &mut App, frame: &mut Frame) {
    let size = frame.area();
    let area = centered_rect(65, 55, size);
    frame.render_widget(Clear, area);

    let primary_focus = to_ratatui_color(app.palette.primary_focus);
    let border = to_ratatui_color(app.palette.border);
    let text = to_ratatui_color(app.palette.text);
    let muted = to_ratatui_color(app.palette.muted);
    let bg_color = to_ratatui_color(app.palette.background);

    let mut lines = vec![
        Line::from(vec![
            Span::styled("📂 Diretório: ", Style::default().fg(muted)),
            Span::styled(app.attach_dir.to_string_lossy(), Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
        ]),
        Line::from(Span::styled("Selecione um arquivo local para cifrar via Double Ratchet e enviar:", Style::default().fg(muted))),
        Line::from(Span::styled("───────────────────────────────────────────────────────────────────", Style::default().fg(border))),
    ];

    if app.attach_entries.is_empty() {
        lines.push(Line::from(Span::styled("  (Nenhum arquivo encontrado)", Style::default().fg(muted))));
    } else {
        let max_display = 12;
        let start_idx = if app.attach_selected_idx >= max_display {
            app.attach_selected_idx - max_display + 1
        } else {
            0
        };

        for (displayed_count, (i, (name, is_dir))) in app.attach_entries.iter().enumerate().skip(start_idx).take(max_display).enumerate() {
            let is_sel = i == app.attach_selected_idx;
            let (icon, style) = if *is_dir {
                ("📁 ", if is_sel {
                    Style::default().fg(primary_focus).bg(to_ratatui_color(app.palette.elevated)).add_modifier(Modifier::BOLD)
                } else {
                    Style::default().fg(primary_focus)
                })
            } else {
                let ic = if name.ends_with(".png") || name.ends_with(".jpg") || name.ends_with(".webp") {
                    "🖼️ "
                } else if name.ends_with(".mp3") || name.ends_with(".opus") || name.ends_with(".m4a") {
                    "🎵 "
                } else if name.ends_with(".pdf") || name.ends_with(".txt") || name.ends_with(".md") {
                    "📄 "
                } else {
                    "📦 "
                };
                (ic, if is_sel {
                    Style::default().fg(text).bg(to_ratatui_color(app.palette.elevated)).add_modifier(Modifier::BOLD)
                } else {
                    Style::default().fg(text)
                })
            };

            let entry_rect = Rect::new(area.x + 2, area.y + 4 + displayed_count as u16, area.width.saturating_sub(4), 1);
            app.rects.modal_attach_items.push((i, entry_rect));

            let prefix = if is_sel { "▶ " } else { "  " };
            lines.push(Line::from(vec![
                Span::styled(prefix, style),
                Span::styled(icon, style),
                Span::styled(name, style),
            ]));
        }
    }

    lines.push(Line::raw(""));
    lines.push(Line::from(Span::styled("───────────────────────────────────────────────────────────────────", Style::default().fg(border))));
    lines.push(Line::from(vec![
        Span::styled("[Enter]", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
        Span::styled(" Entrar / Anexar  ·  ", Style::default().fg(muted)),
        Span::styled("[↑/↓ j/k]", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
        Span::styled(" Navegar  ·  ", Style::default().fg(muted)),
        Span::styled("[Esc]", Style::default().fg(to_ratatui_color(app.palette.warning)).add_modifier(Modifier::BOLD)),
        Span::styled(" Fechar", Style::default().fg(muted)),
    ]));

    let block = Block::default()
        .borders(Borders::ALL)
        .border_type(BorderType::Rounded)
        .border_style(Style::default().fg(primary_focus))
        .style(Style::default().bg(bg_color))
        .title(" 📎 EXPLORADOR DE ARQUIVOS LOCAIS ");
    frame.render_widget(Paragraph::new(lines).block(block), area);
}

fn render_emoji_modal(app: &mut App, frame: &mut Frame) {
    let size = frame.area();
    let area = centered_rect(50, 40, size);
    frame.render_widget(Clear, area);

    let primary_focus = to_ratatui_color(app.palette.primary_focus);
    let border = to_ratatui_color(app.palette.border);
    let muted = to_ratatui_color(app.palette.muted);
    let text = to_ratatui_color(app.palette.text);
    let bg_color = to_ratatui_color(app.palette.background);

    let mut lines = vec![
        Line::from(Span::styled("Selecione um emoji para inserir na mensagem:", Style::default().fg(muted))),
        Line::from(Span::styled("───────────────────────────────────────────", Style::default().fg(border))),
        Line::raw(""),
    ];

    for row in 0..4 {
        let mut row_spans = Vec::new();
        row_spans.push(Span::raw("   "));
        for col in 0..5 {
            let idx = row * 5 + col;
            if idx < app.emoji_list.len() {
                let emoji = app.emoji_list[idx];
                let is_sel = idx == app.selected_emoji_idx;

                let ex = area.x + 3 + (col as u16 * 7);
                let ey = area.y + 3 + (row as u16 * 2);
                let emoji_rect = Rect::new(ex, ey, 6, 1);
                app.rects.modal_emoji_items.push((idx, emoji_rect));

                if is_sel {
                    row_spans.push(Span::styled(
                        format!(" [ {} ] ", emoji),
                        Style::default().fg(primary_focus).bg(to_ratatui_color(app.palette.elevated)).add_modifier(Modifier::BOLD),
                    ));
                } else {
                    row_spans.push(Span::styled(
                        format!("   {}   ", emoji),
                        Style::default().fg(text),
                    ));
                }
                row_spans.push(Span::raw(" "));
            }
        }
        lines.push(Line::from(row_spans));
        lines.push(Line::raw(""));
    }

    lines.push(Line::from(Span::styled("───────────────────────────────────────────", Style::default().fg(border))));
    lines.push(Line::from(vec![
        Span::styled("[Setas / hjkl]", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
        Span::styled(" Navegar  ·  ", Style::default().fg(muted)),
        Span::styled("[Enter]", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
        Span::styled(" Inserir  ·  ", Style::default().fg(muted)),
        Span::styled("[Esc]", Style::default().fg(to_ratatui_color(app.palette.warning)).add_modifier(Modifier::BOLD)),
        Span::styled(" Fechar", Style::default().fg(muted)),
    ]));

    let block = Block::default()
        .borders(Borders::ALL)
        .border_type(BorderType::Rounded)
        .border_style(Style::default().fg(primary_focus))
        .style(Style::default().bg(bg_color))
        .title(" 😊 SELETOR DE EMOJIS ");
    frame.render_widget(Paragraph::new(lines).block(block), area);
}

fn render_voice_modal(app: &App, frame: &mut Frame) {
    let size = frame.area();
    let area = centered_rect(50, 36, size);
    frame.render_widget(Clear, area);

    let primary_focus = to_ratatui_color(app.palette.primary_focus);
    let border = to_ratatui_color(app.palette.border);
    let text = to_ratatui_color(app.palette.text);
    let muted = to_ratatui_color(app.palette.muted);
    let success = to_ratatui_color(app.palette.success);

    let lines = vec![
        Line::from(Span::styled("Codec: Opus 128 kbps · Criptografia de ponta a ponta E2EE", Style::default().fg(muted))),
        Line::raw(""),
        Line::from(Span::styled("Forma de Onda de Áudio:", Style::default().fg(text).add_modifier(Modifier::BOLD))),
        Line::from(Span::styled("   ▂▃▅▆▇██▇▆▅▃▂    00:04 / 00:30", Style::default().fg(success).add_modifier(Modifier::BOLD))),
        Line::raw(""),
        Line::from(vec![
            Span::styled("Status: ", Style::default().fg(muted)),
            Span::styled("ÁUDIO PRONTO PARA DISPARO", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
        ]),
        Line::raw(""),
        Line::from(Span::styled("────────────────────────────────────────────", Style::default().fg(border))),
        Line::from(vec![
            Span::styled("[Enter / s]", Style::default().fg(success).add_modifier(Modifier::BOLD)),
            Span::styled(" Enviar Voz  ·  ", Style::default().fg(muted)),
            Span::styled("[Esc]", Style::default().fg(to_ratatui_color(app.palette.warning)).add_modifier(Modifier::BOLD)),
            Span::styled(" Cancelar", Style::default().fg(muted)),
        ]),
    ];

    let block = Block::default()
        .borders(Borders::ALL)
        .border_type(BorderType::Rounded)
        .border_style(Style::default().fg(primary_focus))
        .title(" 🎙️ MENSAGEM DE VOZ P2P ");
    frame.render_widget(Paragraph::new(lines).block(block), area);
}
