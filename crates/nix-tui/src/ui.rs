use ratatui::{
    layout::{Alignment, Constraint, Direction, Layout, Rect},
    style::{Color, Modifier, Style},
    text::{Line, Span},
    widgets::{Block, BorderType, Borders, List, ListItem, Paragraph},
    Frame,
};

use crate::app::{ActivePane, App, AppScreen};
use nix_config::ColorRgb;
use nix_core::WorkspaceArea;

fn to_ratatui_color(c: ColorRgb) -> Color {
    Color::Rgb(c.r, c.g, c.b)
}

pub fn render(app: &App, frame: &mut Frame) {
    let bg = to_ratatui_color(app.palette.background);
    frame.render_widget(Block::default().style(Style::default().bg(bg)), frame.area());

    match app.screen {
        AppScreen::BootSequence => render_boot_sequence(app, frame),
        AppScreen::Workspace => render_workspace(app, frame),
    }
}

fn render_boot_sequence(app: &App, frame: &mut Frame) {
    let size = frame.area();
    let primary = to_ratatui_color(app.palette.primary);
    let primary_focus = to_ratatui_color(app.palette.primary_focus);
    let text = to_ratatui_color(app.palette.text);
    let muted = to_ratatui_color(app.palette.muted);
    let success = to_ratatui_color(app.palette.success);

    let chunks = Layout::default()
        .direction(Direction::Vertical)
        .margin(2)
        .constraints([
            Constraint::Length(7),
            Constraint::Min(10),
            Constraint::Length(3),
        ])
        .split(size);

    // EVOXAO ASCII Banner
    let banner = vec![
        Line::from(Span::styled("   ███████╗██╗   ██╗ ██████╗ ██╗  ██╗ █████╗  ██████╗ ", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD))),
        Line::from(Span::styled("   ██╔════╝██║   ██║██╔═══██╗╚██╗██╔╝██╔══██╗██╔═══██╗", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD))),
        Line::from(Span::styled("   █████╗  ██║   ██║██║   ██║ ╚███╔╝ ███████║██║   ██║", Style::default().fg(primary).add_modifier(Modifier::BOLD))),
        Line::from(Span::styled("   ██╔══╝  ╚██╗ ██╔╝██║   ██║ ██╔██╗ ██╔══██║██║   ██║", Style::default().fg(primary).add_modifier(Modifier::BOLD))),
        Line::from(Span::styled("   ███████╗ ╚████╔╝ ╚██████╔╝██╔╝ ██╗██║  ██║╚██████╔╝", Style::default().fg(primary).add_modifier(Modifier::BOLD))),
        Line::from(Span::styled("   ╚══════╝  ╚═══╝   ╚═════╝ ╚═╝  ╚═╝╚═╝  ╚═╝ ╚═════╝ ", Style::default().fg(muted))),
    ];
    frame.render_widget(Paragraph::new(banner).alignment(Alignment::Center), chunks[0]);

    // Boot Console Log (Inspired by EVOXAO Reference)
    let mut console_lines = vec![
        Line::from(vec![
            Span::styled("evoxao // node 1 of 1 · admin: sovereign_core", Style::default().fg(muted)),
        ]),
        Line::from(vec![
            Span::styled("system v2.6.150 // shaped through countless nights", Style::default().fg(muted)),
        ]),
        Line::from(Span::raw("")),
        Line::from(Span::styled("> boot nix_core", Style::default().fg(primary).add_modifier(Modifier::BOLD))),
        Line::from(Span::styled("640K base memory, 0 bad sectors", Style::default().fg(text))),
        Line::from(Span::raw("")),
    ];

    let steps = [
        "Reconstructing cryptographic state ...",
        "Loading Ed25519 identity keys & Double Ratchet cache ...",
        "Verifying Argon2id key vault & SQLCipher database ...",
        "Probing Tor Onion v3 hidden service (Fail-Closed) ...",
        "Initializing offline-first cultural index & MPD IPC ...",
        "Checking BLE Mesh / LoRa packet routing interfaces ...",
        "Setup complete. Zero telemetry verified.",
    ];

    for (i, step) in steps.iter().enumerate() {
        if app.boot_step >= i {
            console_lines.push(Line::from(vec![
                Span::styled(format!("> {} ", step), Style::default().fg(text)),
                Span::styled("[OK]", Style::default().fg(success).add_modifier(Modifier::BOLD)),
            ]));
        }
    }

    if app.boot_step >= steps.len() {
        console_lines.push(Line::from(Span::raw("")));
        console_lines.push(Line::from(Span::styled(
            "> Welcome, sovereign user. Press [Enter] or [Space] to enter workspace.",
            Style::default().fg(primary_focus).add_modifier(Modifier::BOLD),
        )));
    }

    let console_block = Block::default()
        .borders(Borders::ALL)
        .border_type(BorderType::Rounded)
        .border_style(Style::default().fg(to_ratatui_color(app.palette.border)))
        .title(" EVOXAO BOOT SEQUENCE ")
        .title_style(Style::default().fg(primary).add_modifier(Modifier::BOLD));

    frame.render_widget(Paragraph::new(console_lines).block(console_block), chunks[1]);

    // Footer
    let prompt = Paragraph::new(Line::from(vec![
        Span::styled("Press ", Style::default().fg(muted)),
        Span::styled("[Space / Enter]", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
        Span::styled(" to step/continue · ", Style::default().fg(muted)),
        Span::styled("[q]", Style::default().fg(to_ratatui_color(app.palette.error)).add_modifier(Modifier::BOLD)),
        Span::styled(" to quit", Style::default().fg(muted)),
    ])).alignment(Alignment::Center);
    frame.render_widget(prompt, chunks[2]);
}

fn render_workspace(app: &App, frame: &mut Frame) {
    let size = frame.area();
    let primary = to_ratatui_color(app.palette.primary);
    let primary_focus = to_ratatui_color(app.palette.primary_focus);
    let border = to_ratatui_color(app.palette.border);
    let panel = to_ratatui_color(app.palette.panel);
    let text = to_ratatui_color(app.palette.text);
    let muted = to_ratatui_color(app.palette.muted);
    let success = to_ratatui_color(app.palette.success);
    let warning = to_ratatui_color(app.palette.warning);

    let root_chunks = Layout::default()
        .direction(Direction::Vertical)
        .constraints([
            Constraint::Length(3), // Header
            Constraint::Min(10),   // Central Body
            Constraint::Length(3), // Footer / Command Bar
        ])
        .split(size);

    // 1. Top Header
    let transport_status = if app.config.strict_off_grid {
        Span::styled(" [OFF-GRID MESH: ACTIVE] ", Style::default().fg(warning).add_modifier(Modifier::BOLD))
    } else {
        Span::styled(" [TOR ONION V3: FAIL-CLOSED] ", Style::default().fg(success).add_modifier(Modifier::BOLD))
    };

    let header_line = Line::from(vec![
        Span::styled(" NIX // NEXT GENERATION ", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
        Span::styled("· ", Style::default().fg(muted)),
        Span::styled(format!("ID: {} ", app.local_identity.short_fingerprint()), Style::default().fg(text)),
        Span::styled("· ", Style::default().fg(muted)),
        transport_status,
        Span::styled("· [TELEMETRY: ZERO]", Style::default().fg(success)),
    ]);

    let header_block = Block::default()
        .borders(Borders::ALL)
        .border_type(BorderType::Rounded)
        .border_style(Style::default().fg(border))
        .style(Style::default().bg(panel));

    frame.render_widget(Paragraph::new(header_line).block(header_block), root_chunks[0]);

    // 2. Body: Left Workspace Sidebar (28 cols) + Right Stage
    let body_chunks = Layout::default()
        .direction(Direction::Horizontal)
        .constraints([
            Constraint::Length(28),
            Constraint::Min(20),
        ])
        .split(root_chunks[1]);

    // Left Workspace List
    let items: Vec<ListItem> = WorkspaceArea::ALL.iter().map(|area| {
        let is_selected = *area == app.current_workspace;
        let title = format!("{} {}", area.code(), app.locale.workspace_title(*area as usize));
        let style = if is_selected {
            Style::default().fg(primary_focus).bg(to_ratatui_color(app.palette.elevated)).add_modifier(Modifier::BOLD)
        } else {
            Style::default().fg(text)
        };
        ListItem::new(format!("  {} ", title)).style(style)
    }).collect();

    let sidebar_block = Block::default()
        .borders(Borders::ALL)
        .border_type(BorderType::Rounded)
        .border_style(Style::default().fg(if app.active_pane == ActivePane::WorkspacesList { primary } else { border }))
        .title(" WORKSPACES (1-0) ")
        .title_style(Style::default().fg(primary).add_modifier(Modifier::BOLD));

    frame.render_widget(List::new(items).block(sidebar_block), body_chunks[0]);

    // Right Content Stage
    render_workspace_stage(app, frame, body_chunks[1]);

    // 3. Footer / Command Bar
    if app.is_command_mode {
        let cmd_line = Line::from(vec![
            Span::styled(":", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
            Span::styled(&app.command_buffer, Style::default().fg(text)),
            Span::styled("█", Style::default().fg(primary)),
        ]);
        let cmd_block = Block::default()
            .borders(Borders::ALL)
            .border_type(BorderType::Rounded)
            .border_style(Style::default().fg(primary_focus));
        frame.render_widget(Paragraph::new(cmd_line).block(cmd_block), root_chunks[2]);
    } else {
        let status = app.status_message.as_deref().unwrap_or("Ready.");
        let footer_line = Line::from(vec![
            Span::styled(" [Tab] ", Style::default().fg(primary).add_modifier(Modifier::BOLD)),
            Span::styled("Pane  ", Style::default().fg(muted)),
            Span::styled("[1-0] ", Style::default().fg(primary).add_modifier(Modifier::BOLD)),
            Span::styled("Workspace  ", Style::default().fg(muted)),
            Span::styled("[:] ", Style::default().fg(primary).add_modifier(Modifier::BOLD)),
            Span::styled("Command  ", Style::default().fg(muted)),
            Span::styled("[Ctrl+K] ", Style::default().fg(primary).add_modifier(Modifier::BOLD)),
            Span::styled("Palette  ", Style::default().fg(muted)),
            Span::styled("[q] ", Style::default().fg(to_ratatui_color(app.palette.error)).add_modifier(Modifier::BOLD)),
            Span::styled("Quit · ", Style::default().fg(muted)),
            Span::styled(status, Style::default().fg(text)),
        ]);

        let footer_block = Block::default()
            .borders(Borders::ALL)
            .border_type(BorderType::Rounded)
            .border_style(Style::default().fg(border));

        frame.render_widget(Paragraph::new(footer_line).block(footer_block), root_chunks[2]);
    }
}

fn render_workspace_stage(app: &App, frame: &mut Frame, area: Rect) {
    let primary = to_ratatui_color(app.palette.primary);
    let border = to_ratatui_color(app.palette.border);
    let text = to_ratatui_color(app.palette.text);
    let muted = to_ratatui_color(app.palette.muted);
    let success = to_ratatui_color(app.palette.success);
    let warning = to_ratatui_color(app.palette.warning);

    let stage_title = format!(" {} - {} ", app.current_workspace.code(), app.current_workspace.title_en());
    let stage_block = Block::default()
        .borders(Borders::ALL)
        .border_type(BorderType::Rounded)
        .border_style(Style::default().fg(border))
        .title(stage_title)
        .title_style(Style::default().fg(primary).add_modifier(Modifier::BOLD));

    match app.current_workspace {
        WorkspaceArea::Home => {
            let inner_chunks = Layout::default()
                .direction(Direction::Vertical)
                .margin(1)
                .constraints([
                    Constraint::Length(4), // Security Chips
                    Constraint::Length(6), // Identity Fingerprint
                    Constraint::Min(6),    // Journal & Activity Log
                ])
                .split(area);

            // Chips
            let chips = vec![
                Line::from(vec![
                    Span::styled("[CRYPTO: ED25519/XCHACHA20] ", Style::default().fg(success).add_modifier(Modifier::BOLD)),
                    Span::styled("[STORAGE: SQLCIPHER/ARGON2ID] ", Style::default().fg(primary).add_modifier(Modifier::BOLD)),
                    Span::styled("[TELEMETRY: ZERO / AIR-GAPPED] ", Style::default().fg(success).add_modifier(Modifier::BOLD)),
                ]),
                Line::from(vec![
                    Span::styled("Transport mode: ", Style::default().fg(muted)),
                    Span::styled(app.config.default_transport.label(), Style::default().fg(warning).add_modifier(Modifier::BOLD)),
                ]),
            ];
            frame.render_widget(Paragraph::new(chips).block(stage_block), area);

            // Identity
            let id_info = vec![
                Line::from(vec![
                    Span::styled("Sovereign User: ", Style::default().fg(muted)),
                    Span::styled(&app.local_identity.display_name, Style::default().fg(text).add_modifier(Modifier::BOLD)),
                ]),
                Line::from(vec![
                    Span::styled("Public ID: ", Style::default().fg(muted)),
                    Span::styled(&app.local_identity.public_id, Style::default().fg(primary)),
                ]),
                Line::from(vec![
                    Span::styled("Trust Level: ", Style::default().fg(muted)),
                    Span::styled("VERIFIED (Level 3)", Style::default().fg(success).add_modifier(Modifier::BOLD)),
                ]),
            ];
            frame.render_widget(Paragraph::new(id_info), inner_chunks[1]);

            // Logs
            let log_items: Vec<ListItem> = app.logs.iter().map(|l| {
                ListItem::new(Line::from(Span::styled(l, Style::default().fg(muted))))
            }).collect();
            let log_block = Block::default()
                .borders(Borders::ALL)
                .border_type(BorderType::Rounded)
                .border_style(Style::default().fg(border))
                .title(" SYSTEM JOURNAL ");
            frame.render_widget(List::new(log_items).block(log_block), inner_chunks[2]);
        }

        WorkspaceArea::Library => {
            let lines = vec![
                Line::from(Span::styled("BookManager - Sovereign Manga & Comic Reader", Style::default().fg(primary).add_modifier(Modifier::BOLD))),
                Line::from(Span::styled("Metadata standard: ComicInfo.xml · Local-First Library", Style::default().fg(muted))),
                Line::from(Span::raw("")),
                Line::from(Span::styled("Tracking Volumes:", Style::default().fg(text).add_modifier(Modifier::BOLD))),
                Line::from(Span::styled("  • One Piece [Vol. 108] - Eiichiro Oda (114 total chapters)", Style::default().fg(text))),
                Line::from(Span::styled("  • Berserk [Vol. 42] - Kentaro Miura", Style::default().fg(text))),
                Line::from(Span::styled("  • Vinland Saga [Vol. 27] - Makoto Yukimura", Style::default().fg(text))),
                Line::from(Span::raw("")),
                Line::from(Span::styled("Use [j/k] to scroll volumes · Press [o] to open reader · [s] to sync ComicInfo.xml", Style::default().fg(muted))),
            ];
            frame.render_widget(Paragraph::new(lines).block(stage_block), area);
        }

        WorkspaceArea::Media => {
            let lines = vec![
                Line::from(Span::styled("STRM & MovieBox-TUI Cultural Index", Style::default().fg(primary).add_modifier(Modifier::BOLD))),
                Line::from(Span::styled("Connectors: Local MPD (127.0.0.1:6600) · mov-cli provider engine", Style::default().fg(muted))),
                Line::from(Span::raw("")),
                Line::from(vec![
                    Span::styled("Search [STRM]: ", Style::default().fg(muted)),
                    Span::styled("type movie, anime or series name...", Style::default().fg(text)),
                ]),
                Line::from(Span::raw("")),
                Line::from(Span::styled("MPD Now Playing:", Style::default().fg(text).add_modifier(Modifier::BOLD))),
                Line::from(Span::styled("  ♪ Agnaldo Rayol - Alguém Cantou [128 kbps] (Kitty Artwork Active)", Style::default().fg(success))),
                Line::from(Span::raw("")),
                Line::from(Span::styled("Press [/] to search media · [p] toggle play/pause · [n] next track", Style::default().fg(muted))),
            ];
            frame.render_widget(Paragraph::new(lines).block(stage_block), area);
        }

        WorkspaceArea::Downloads => {
            let lines = vec![
                Line::from(Span::styled("Accelerated Download Manager", Style::default().fg(primary).add_modifier(Modifier::BOLD))),
                Line::from(Span::styled("Engines: aria2c (multi-connection) · yt-dlp · spotdl", Style::default().fg(muted))),
                Line::from(Span::raw("")),
                Line::from(vec![
                    Span::styled("[aria2c] ", Style::default().fg(primary)),
                    Span::styled("Debian-13-live-amd64.iso  [████████████████----] 82% · 14.2 MB/s · ETA: 01:14", Style::default().fg(text)),
                ]),
                Line::from(vec![
                    Span::styled("[yt-dlp] ", Style::default().fg(warning)),
                    Span::styled("Bach - Brandenburg Concertos [████████████████████] 100% · COMPLETE", Style::default().fg(success)),
                ]),
                Line::from(Span::raw("")),
                Line::from(Span::styled("Press [a] to add URL/magnet · [d] cancel · [c] clear finished", Style::default().fg(muted))),
            ];
            frame.render_widget(Paragraph::new(lines).block(stage_block), area);
        }

        _ => {
            let lines = vec![
                Line::from(Span::styled(format!("Workspace {} Active", app.current_workspace.title_en()), Style::default().fg(primary).add_modifier(Modifier::BOLD))),
                Line::from(Span::styled(app.current_workspace.description_en(), Style::default().fg(muted))),
                Line::from(Span::raw("")),
                Line::from(Span::styled("All cryptographic operations, Double Ratchet sessions and storage operate local-first.", Style::default().fg(text))),
            ];
            frame.render_widget(Paragraph::new(lines).block(stage_block), area);
        }
    }
}
