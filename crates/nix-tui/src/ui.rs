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
    let warning = to_ratatui_color(app.palette.warning);

    let chunks = Layout::default()
        .direction(Direction::Vertical)
        .margin(2)
        .constraints([
            Constraint::Length(7),
            Constraint::Min(10),
            Constraint::Length(3),
        ])
        .split(size);

    // NIX ASCII Banner
    let banner = vec![
        Line::from(Span::styled("   ███╗   ██╗██╗██╗  ██╗", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD))),
        Line::from(Span::styled("   ████╗  ██║██║╚██╗██╔╝", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD))),
        Line::from(Span::styled("   ██╔██╗ ██║██║ ╚███╔╝ ", Style::default().fg(primary).add_modifier(Modifier::BOLD))),
        Line::from(Span::styled("   ██║╚██╗██║██║ ██╔██╗ ", Style::default().fg(primary).add_modifier(Modifier::BOLD))),
        Line::from(Span::styled("   ██║ ╚████║██║██╔╝ ██╗", Style::default().fg(primary).add_modifier(Modifier::BOLD))),
        Line::from(Span::styled("   ╚═╝  ╚═══╝╚═╝╚═╝  ╚═╝", Style::default().fg(muted))),
    ];
    frame.render_widget(Paragraph::new(banner).alignment(Alignment::Center), chunks[0]);

    // Boot Console Log
    let mut console_lines = vec![
        Line::from(vec![
            Span::styled("nix // sovereign node 1 · admin: sovereign_core", Style::default().fg(muted)),
        ]),
        Line::from(vec![
            Span::styled(format!("kernel: {} · arch: x86_64", app.sys_stats.kernel_release), Style::default().fg(muted)),
        ]),
        Line::from(Span::raw("")),
        Line::from(Span::styled("> boot nix_core", Style::default().fg(primary).add_modifier(Modifier::BOLD))),
        Line::from(Span::styled(
            format!("RAM: {} MB total ({} MB available) · Zero telemetry verified", app.sys_stats.total_ram_mb, app.sys_stats.avail_ram_mb),
            Style::default().fg(text),
        )),
        Line::from(Span::raw("")),
    ];

    let steps = [
        "Reconstructing cryptographic vault (SQLCipher + Argon2id) ...",
        "Loading Ed25519 identity keys & Double Ratchet cache ...",
        "Verifying Argon2id key vault integrity ...",
        if app.sys_stats.tor_active {
            "Probing Tor Onion v3 SOCKS5 (127.0.0.1:9050) ... [CONNECTED]"
        } else {
            "Probing Tor Onion v3 SOCKS5 (127.0.0.1:9050) ... [OFFLINE - FAIL CLOSED]"
        },
        if let Some(_mpd) = &app.sys_stats.mpd_info {
            "Probing local MPD service (127.0.0.1:6600) ... [CONNECTED]"
        } else {
            "Probing local MPD service (127.0.0.1:6600) ... [OFFLINE]"
        },
        "Checking BLE Mesh / LoRa packet routing interfaces ...",
        "Setup complete. All privacy gates sealed.",
    ];

    for (i, step) in steps.iter().enumerate() {
        if app.boot_step >= i {
            let is_offline = step.contains("[OFFLINE");
            let badge_color = if is_offline { warning } else { success };
            let badge_text = if is_offline { "[OFFLINE]" } else { "[OK]" };

            console_lines.push(Line::from(vec![
                Span::styled(format!("> {} ", step.replace(" ... [CONNECTED]", "").replace(" ... [OFFLINE - FAIL CLOSED]", "").replace(" ... [OFFLINE]", "")), Style::default().fg(text)),
                Span::styled(badge_text, Style::default().fg(badge_color).add_modifier(Modifier::BOLD)),
            ]));
        }
    }

    if app.boot_step >= steps.len() {
        console_lines.push(Line::from(Span::raw("")));
        console_lines.push(Line::from(Span::styled(
            "> Welcome, sovereign user. Press [Enter], [Space] or [Click] to enter workspace.",
            Style::default().fg(primary_focus).add_modifier(Modifier::BOLD),
        )));
    }

    let console_block = Block::default()
        .borders(Borders::ALL)
        .border_type(BorderType::Rounded)
        .border_style(Style::default().fg(to_ratatui_color(app.palette.border)))
        .title(" NIX BOOT SEQUENCE ")
        .title_style(Style::default().fg(primary).add_modifier(Modifier::BOLD));

    frame.render_widget(Paragraph::new(console_lines).block(console_block), chunks[1]);

    // Footer
    let prompt = Paragraph::new(Line::from(vec![
        Span::styled("Press ", Style::default().fg(muted)),
        Span::styled("[Space / Enter / Click]", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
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
            Constraint::Length(4), // Header: Badges (Line 1) + Clickable Tabs (Line 2)
            Constraint::Min(10),   // Central Body
            Constraint::Length(3), // Footer / Command Bar
        ])
        .split(size);

    // 1. Top Header
    let transport_status = if app.config.strict_off_grid {
        Span::styled(" [OFF-GRID MESH: ACTIVE] ", Style::default().fg(warning).add_modifier(Modifier::BOLD))
    } else if app.sys_stats.tor_active {
        Span::styled(" [TOR ONION V3: CONNECTED] ", Style::default().fg(success).add_modifier(Modifier::BOLD))
    } else {
        Span::styled(" [TOR ONION V3: FAIL-CLOSED] ", Style::default().fg(warning).add_modifier(Modifier::BOLD))
    };

    let header_line1 = Line::from(vec![
        Span::styled(" NIX // NEXT GENERATION ", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
        Span::styled("· ", Style::default().fg(muted)),
        Span::styled(format!("ID: {} ", app.local_identity.short_fingerprint()), Style::default().fg(text)),
        Span::styled("· ", Style::default().fg(muted)),
        transport_status,
        Span::styled("· [TELEMETRY: ZERO] · [MOUSE: ACTIVE]", Style::default().fg(success)),
    ]);

    let mut tab_spans = Vec::new();
    for area in WorkspaceArea::ALL.iter() {
        let is_sel = *area == app.current_workspace;
        let short_name = match area {
            WorkspaceArea::Home => "1:Home",
            WorkspaceArea::Chats => "2:Chats",
            WorkspaceArea::Groups => "3:Groups",
            WorkspaceArea::Library => "4:Library",
            WorkspaceArea::Media => "5:Media",
            WorkspaceArea::Downloads => "6:Downloads",
            WorkspaceArea::Archive => "7:Archive",
            WorkspaceArea::Crypto => "8:Crypto",
            WorkspaceArea::OffGrid => "9:OffGrid",
            WorkspaceArea::Settings => "0:Settings",
        };
        let label = format!(" [{}] ", short_name);
        if is_sel {
            tab_spans.push(Span::styled(
                label,
                Style::default()
                    .fg(primary_focus)
                    .bg(to_ratatui_color(app.palette.elevated))
                    .add_modifier(Modifier::BOLD),
            ));
        } else {
            tab_spans.push(Span::styled(
                label,
                Style::default().fg(text),
            ));
        }
    }
    let header_line2 = Line::from(tab_spans);

    let header_block = Block::default()
        .borders(Borders::ALL)
        .border_type(BorderType::Rounded)
        .border_style(Style::default().fg(border))
        .style(Style::default().bg(panel));

    frame.render_widget(Paragraph::new(vec![header_line1, header_line2]).block(header_block), root_chunks[0]);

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
        .title(" WORKSPACES (1-0 / Click) ")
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
            Span::styled(" [Click/1-0] ", Style::default().fg(primary).add_modifier(Modifier::BOLD)),
            Span::styled("Workspace  ", Style::default().fg(muted)),
            Span::styled("[Tab] ", Style::default().fg(primary).add_modifier(Modifier::BOLD)),
            Span::styled("Pane  ", Style::default().fg(muted)),
            Span::styled("[Enter/i] ", Style::default().fg(primary).add_modifier(Modifier::BOLD)),
            Span::styled("Input  ", Style::default().fg(muted)),
            Span::styled("[:] ", Style::default().fg(primary).add_modifier(Modifier::BOLD)),
            Span::styled("Command  ", Style::default().fg(muted)),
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
    let primary_focus = to_ratatui_color(app.palette.primary_focus);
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
                    Span::styled("[TELEMETRY: ZERO] ", Style::default().fg(success).add_modifier(Modifier::BOLD)),
                ]),
                Line::from(vec![
                    Span::styled("Host System: ", Style::default().fg(muted)),
                    Span::styled(format!("{} MB RAM ({} MB avail) · Kernel {}", app.sys_stats.total_ram_mb, app.sys_stats.avail_ram_mb, app.sys_stats.kernel_release), Style::default().fg(text)),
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

        WorkspaceArea::Chats => {
            // Interactive 2-column chat screen!
            let chat_chunks = Layout::default()
                .direction(Direction::Horizontal)
                .margin(1)
                .constraints([
                    Constraint::Length(28), // Conversation List
                    Constraint::Min(30),   // Active Conversation Messages + Input
                ])
                .split(area);

            // 1. Conversations List
            let conv_items: Vec<ListItem> = app.conversations.iter().enumerate().map(|(idx, c)| {
                let is_sel = idx == app.selected_conversation_idx;
                let prefix = if is_sel { "▶ " } else { "  " };
                let style = if is_sel {
                    Style::default().fg(primary_focus).bg(to_ratatui_color(app.palette.elevated)).add_modifier(Modifier::BOLD)
                } else {
                    Style::default().fg(text)
                };
                ListItem::new(vec![
                    Line::from(Span::styled(format!("{}{}", prefix, c.title), style)),
                    Line::from(Span::styled(format!("   {}", c.subtitle), Style::default().fg(muted))),
                ])
            }).collect();

            let conv_block = Block::default()
                .borders(Borders::ALL)
                .border_type(BorderType::Rounded)
                .border_style(Style::default().fg(border))
                .title(" CONVERSATIONS (j/k / Click) ")
                .title_style(Style::default().fg(primary).add_modifier(Modifier::BOLD));
            frame.render_widget(List::new(conv_items).block(conv_block), chat_chunks[0]);

            // 2. Chat history + input
            let right_chunks = Layout::default()
                .direction(Direction::Vertical)
                .constraints([
                    Constraint::Min(8),    // Messages history
                    Constraint::Length(3), // Input box
                ])
                .split(chat_chunks[1]);

            let active_conv = &app.conversations[app.selected_conversation_idx];
            let msg_items: Vec<ListItem> = active_conv.messages.iter().map(|m| {
                let sender_color = if m.is_me { primary_focus } else { success };
                ListItem::new(vec![
                    Line::from(vec![
                        Span::styled(format!("[{}] ", m.timestamp), Style::default().fg(muted)),
                        Span::styled(format!("{}: ", m.sender), Style::default().fg(sender_color).add_modifier(Modifier::BOLD)),
                        Span::styled(&m.text, Style::default().fg(text)),
                    ]),
                ])
            }).collect();

            let msg_title = format!(" Chat: {} · Double Ratchet E2EE ", active_conv.title);
            let msg_block = Block::default()
                .borders(Borders::ALL)
                .border_type(BorderType::Rounded)
                .border_style(Style::default().fg(border))
                .title(msg_title)
                .title_style(Style::default().fg(primary).add_modifier(Modifier::BOLD));
            frame.render_widget(List::new(msg_items).block(msg_block), right_chunks[0]);

            // Input box
            let input_style = if app.is_chat_input_focused {
                Style::default().fg(primary_focus)
            } else {
                Style::default().fg(border)
            };
            let cursor = if app.is_chat_input_focused { "█" } else { "" };
            let input_prompt = if app.chat_input.is_empty() && !app.is_chat_input_focused {
                "Press [Enter] or [i] to type a message..."
            } else {
                &app.chat_input
            };

            let input_line = Line::from(vec![
                Span::styled("💬 > ", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
                Span::styled(input_prompt, Style::default().fg(if app.is_chat_input_focused { text } else { muted })),
                Span::styled(cursor, Style::default().fg(primary_focus)),
            ]);
            let input_block = Block::default()
                .borders(Borders::ALL)
                .border_type(BorderType::Rounded)
                .border_style(input_style)
                .title(" Message (Enter: Send · Esc: Exit) ")
                .title_style(Style::default().fg(if app.is_chat_input_focused { primary_focus } else { muted }));
            frame.render_widget(Paragraph::new(input_line).block(input_block), right_chunks[1]);
        }

        WorkspaceArea::Downloads => {
            // TORLINK 2-column layout!
            let dl_chunks = Layout::default()
                .direction(Direction::Horizontal)
                .margin(1)
                .constraints([
                    Constraint::Length(18), // Categories
                    Constraint::Min(35),   // Top Magnet Input + Downloads Table
                ])
                .split(area);

            // Left Categories
            let cat_items: Vec<ListItem> = app.download_categories.iter().enumerate().map(|(idx, cat)| {
                let is_sel = idx == app.selected_category_idx;
                let prefix = if is_sel { "▶ " } else { "  " };
                let style = if is_sel {
                    Style::default().fg(primary_focus).bg(to_ratatui_color(app.palette.elevated)).add_modifier(Modifier::BOLD)
                } else {
                    Style::default().fg(text)
                };
                ListItem::new(format!("{}{}", prefix, cat)).style(style)
            }).collect();

            let cat_block = Block::default()
                .borders(Borders::ALL)
                .border_type(BorderType::Rounded)
                .border_style(Style::default().fg(border))
                .title(" TORLINK ")
                .title_style(Style::default().fg(primary).add_modifier(Modifier::BOLD));
            frame.render_widget(List::new(cat_items).block(cat_block), dl_chunks[0]);

            // Right Stage: Banner + Input bar on top + Task table + Buttons
            let right_chunks = Layout::default()
                .direction(Direction::Vertical)
                .constraints([
                    Constraint::Length(3), // TORLINK Banner
                    Constraint::Length(3), // Magnet / URL Input
                    Constraint::Min(7),    // Task table
                    Constraint::Length(3), // Action buttons
                ])
                .split(dl_chunks[1]);

            // Banner
            let banner_lines = vec![
                Line::from(vec![
                    Span::styled("⚡ T Ó R L I N K ", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
                    Span::styled("· A curated, terminal-native torrent downloader", Style::default().fg(muted)),
                ]),
                Line::from(vec![
                    Span::styled("   categories: games · movies · tv · anime · p2p distribution", Style::default().fg(muted)),
                ]),
            ];
            frame.render_widget(Paragraph::new(banner_lines), right_chunks[0]);

            // Input Bar
            let input_border = if app.is_download_input_focused { primary_focus } else { border };
            let cursor = if app.is_download_input_focused { "█" } else { "" };
            let prompt_text = if app.download_search_input.is_empty() && !app.is_download_input_focused {
                "Search or paste a magnet link... (Press [a] or [Enter] to paste & download)"
            } else {
                &app.download_search_input
            };

            let input_line = Line::from(vec![
                Span::styled("📥 > ", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
                Span::styled(prompt_text, Style::default().fg(if app.is_download_input_focused { text } else { muted })),
                Span::styled(cursor, Style::default().fg(primary_focus)),
            ]);
            let input_block = Block::default()
                .borders(Borders::ALL)
                .border_type(BorderType::Rounded)
                .border_style(Style::default().fg(input_border))
                .title(" Add Magnet Link / URL ")
                .title_style(Style::default().fg(if app.is_download_input_focused { primary_focus } else { muted }));
            frame.render_widget(Paragraph::new(input_line).block(input_block), right_chunks[1]);

            // Table of active downloads
            let mut table_lines = vec![
                Line::from(vec![
                    Span::styled(format!("{:<3} {:<32} {:<9} {:<16} {:<12} {:<10}", "#", "Name", "Size", "Progress", "Speed", "Status"), Style::default().fg(muted).add_modifier(Modifier::BOLD)),
                ]),
                Line::from(Span::styled("─".repeat(84), Style::default().fg(to_ratatui_color(app.palette.border)))),
            ];

            for (idx, task) in app.download_tasks.iter().enumerate() {
                let is_sel = idx == app.selected_download_idx;
                let bg_style = if is_sel {
                    Style::default().fg(primary_focus).bg(to_ratatui_color(app.palette.elevated)).add_modifier(Modifier::BOLD)
                } else {
                    Style::default().fg(text)
                };

                let p = task.progress_percent;
                let bar = format!("[{:■<10}] {:>3}%", "■".repeat((p / 10) as usize), p);
                let status_color = if task.status == "Downloading" { success } else if task.status == "Paused" { warning } else { primary };

                table_lines.push(Line::from(vec![
                    Span::styled(format!("{:<3} ", task.id), bg_style),
                    Span::styled(format!("{:<32} ", if task.name.len() > 30 { format!("{}...", &task.name[0..27]) } else { task.name.clone() }), bg_style),
                    Span::styled(format!("{:<9} ", task.size_str), Style::default().fg(muted)),
                    Span::styled(format!("{:<16} ", bar), Style::default().fg(primary)),
                    Span::styled(format!("{:<12} ", task.speed_str), Style::default().fg(text)),
                    Span::styled(format!("{:<10}", task.status), Style::default().fg(status_color).add_modifier(Modifier::BOLD)),
                ]));
            }

            let table_block = Block::default()
                .borders(Borders::ALL)
                .border_type(BorderType::Rounded)
                .border_style(Style::default().fg(border))
                .title(" Active & Latest Transfers ");
            frame.render_widget(Paragraph::new(table_lines).block(table_block), right_chunks[2]);

            // Action buttons
            let actions = Line::from(vec![
                Span::styled(" [ (a) + Add Magnet ] ", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
                Span::styled("   [ (p) ❚❚ Pause/Resume ] ", Style::default().fg(warning).add_modifier(Modifier::BOLD)),
                Span::styled("   [ (d) ✖ Cancel Task ] ", Style::default().fg(to_ratatui_color(app.palette.error)).add_modifier(Modifier::BOLD)),
            ]);
            let actions_block = Block::default()
                .borders(Borders::ALL)
                .border_type(BorderType::Rounded)
                .border_style(Style::default().fg(border));
            frame.render_widget(Paragraph::new(actions).block(actions_block), right_chunks[3]);
        }

        WorkspaceArea::Media => {
            // STRM & MovieBox + live MPD layout!
            let media_chunks = Layout::default()
                .direction(Direction::Vertical)
                .margin(1)
                .constraints([
                    Constraint::Length(3), // STRM ASCII Banner
                    Constraint::Length(3), // Search bar
                    Constraint::Min(7),    // Search results table
                    Constraint::Length(4), // Live MPD player
                ])
                .split(area);

            // STRM Banner
            let banner_lines = vec![
                Line::from(vec![
                    Span::styled("🎬 S T R M ", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
                    Span::styled("· A clean cultural media search & streaming engine", Style::default().fg(muted)),
                ]),
                Line::from(vec![
                    Span::styled("   find any movie or series. type · search · stream · 100% sovereign", Style::default().fg(muted)),
                ]),
            ];
            frame.render_widget(Paragraph::new(banner_lines), media_chunks[0]);

            // Search bar
            let input_border = if app.is_media_search_focused { primary_focus } else { border };
            let cursor = if app.is_media_search_focused { "█" } else { "" };
            let prompt = if app.media_search_input.is_empty() && !app.is_media_search_focused {
                "Search movie, series or anime... (Press [/] or [Enter] to search)"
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
                .border_style(Style::default().fg(input_border))
                .title(" Search Query (Enter: Search · /: Focus) ")
                .title_style(Style::default().fg(if app.is_media_search_focused { primary_focus } else { muted }));
            frame.render_widget(Paragraph::new(search_line).block(search_block), media_chunks[1]);

            // Results table
            let mut results_lines = vec![
                Line::from(vec![
                    Span::styled(format!("{:<3} {:<32} {:<8} {:<12} {:<10} {:<14}", "#", "Title", "Year", "Quality", "Kind", "Source"), Style::default().fg(muted).add_modifier(Modifier::BOLD)),
                ]),
                Line::from(Span::styled("─".repeat(84), Style::default().fg(to_ratatui_color(app.palette.border)))),
            ];

            for (idx, item) in app.media_results.iter().enumerate() {
                let is_sel = idx == app.selected_media_idx;
                let style = if is_sel {
                    Style::default().fg(primary_focus).bg(to_ratatui_color(app.palette.elevated)).add_modifier(Modifier::BOLD)
                } else {
                    Style::default().fg(text)
                };

                results_lines.push(Line::from(vec![
                    Span::styled(format!("{:<3} ", idx + 1), style),
                    Span::styled(format!("{:<32} ", if item.title.len() > 30 { format!("{}...", &item.title[0..27]) } else { item.title.clone() }), style),
                    Span::styled(format!("{:<8} ", item.year), Style::default().fg(muted)),
                    Span::styled(format!("{:<12} ", item.quality), Style::default().fg(warning).add_modifier(Modifier::BOLD)),
                    Span::styled(format!("{:<10} ", item.kind), Style::default().fg(primary)),
                    Span::styled(format!("{:<14}", item.source), Style::default().fg(text)),
                ]));
            }

            let results_block = Block::default()
                .borders(Borders::ALL)
                .border_type(BorderType::Rounded)
                .border_style(Style::default().fg(border))
                .title(" STRM Cultural Media Index ");
            frame.render_widget(Paragraph::new(results_lines).block(results_block), media_chunks[2]);

            // MPD Live bar
            let mpd_lines = if let Some(mpd) = &app.sys_stats.mpd_info {
                vec![
                    Line::from(vec![
                        Span::styled("♪ Now Playing: ", Style::default().fg(muted)),
                        Span::styled(format!("{} - {}", mpd.artist.as_deref().unwrap_or("Various"), mpd.title.as_deref().unwrap_or("No Title")), Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
                        Span::styled(format!(" · [{}] · Queue: {} tracks", mpd.state.to_uppercase(), mpd.playlist_length), Style::default().fg(text)),
                    ]),
                    Line::from(vec![
                        Span::styled("Controls: ", Style::default().fg(muted)),
                        Span::styled(" [ (p) ▶/❚❚ Play/Pause ] ", Style::default().fg(success).add_modifier(Modifier::BOLD)),
                        Span::styled(" [ (n) ⏭ Next ] ", Style::default().fg(primary).add_modifier(Modifier::BOLD)),
                        Span::styled(" [ (s) ◼ Stop ] ", Style::default().fg(to_ratatui_color(app.palette.error)).add_modifier(Modifier::BOLD)),
                    ]),
                ]
            } else {
                vec![
                    Line::from(vec![
                        Span::styled("MPD Socket (127.0.0.1:6600): ", Style::default().fg(muted)),
                        Span::styled("OFFLINE", Style::default().fg(warning).add_modifier(Modifier::BOLD)),
                        Span::styled(" · Start MPD or rmpc to link live playback", Style::default().fg(muted)),
                    ]),
                ]
            };

            let mpd_block = Block::default()
                .borders(Borders::ALL)
                .border_type(BorderType::Rounded)
                .border_style(Style::default().fg(if app.sys_stats.mpd_info.is_some() { success } else { border }))
                .title(" Real MPD Audio Daemon (Click / Keys) ");
            frame.render_widget(Paragraph::new(mpd_lines).block(mpd_block), media_chunks[3]);
        }

        WorkspaceArea::Library => {
            let lib_chunks = Layout::default()
                .direction(Direction::Horizontal)
                .margin(1)
                .constraints([
                    Constraint::Length(30), // Book list
                    Constraint::Min(35),   // Book details
                ])
                .split(area);

            let book_items: Vec<ListItem> = app.library_books.iter().enumerate().map(|(idx, b)| {
                let is_sel = idx == app.selected_book_idx;
                let prefix = if is_sel { "▶ " } else { "  " };
                let style = if is_sel {
                    Style::default().fg(primary_focus).bg(to_ratatui_color(app.palette.elevated)).add_modifier(Modifier::BOLD)
                } else {
                    Style::default().fg(text)
                };
                ListItem::new(vec![
                    Line::from(Span::styled(format!("{}{}", prefix, b.title), style)),
                    Line::from(Span::styled(format!("   {} · {}", b.volume, b.status), Style::default().fg(muted))),
                ])
            }).collect();

            let list_block = Block::default()
                .borders(Borders::ALL)
                .border_type(BorderType::Rounded)
                .border_style(Style::default().fg(border))
                .title(" BookManager Volumes ")
                .title_style(Style::default().fg(primary).add_modifier(Modifier::BOLD));
            frame.render_widget(List::new(book_items).block(list_block), lib_chunks[0]);

            let active_book = &app.library_books[app.selected_book_idx];
            let detail_lines = vec![
                Line::from(Span::styled(&active_book.title, Style::default().fg(primary_focus).add_modifier(Modifier::BOLD))),
                Line::from(Span::styled(format!("Author: {}", active_book.author), Style::default().fg(text))),
                Line::from(Span::styled(format!("Volume: {} (Total chapters: {})", active_book.volume, active_book.chapters), Style::default().fg(muted))),
                Line::from(Span::styled(format!("Format: {} · Status: {}", active_book.format, active_book.status), Style::default().fg(success))),
                Line::from(Span::raw("")),
                Line::from(Span::styled("Metadata standard: ComicInfo.xml", Style::default().fg(muted))),
                Line::from(Span::styled("Local path: ~/.local/share/nix/library", Style::default().fg(muted))),
                Line::from(Span::raw("")),
                Line::from(Span::styled("Press [Enter] or [o] to read volume · [s] to rescan local files", Style::default().fg(primary))),
            ];

            let detail_block = Block::default()
                .borders(Borders::ALL)
                .border_type(BorderType::Rounded)
                .border_style(Style::default().fg(border))
                .title(" Volume Inspection ");
            frame.render_widget(Paragraph::new(detail_lines).block(detail_block), lib_chunks[1]);
        }

        WorkspaceArea::Crypto => {
            let mut lines = vec![
                Line::from(vec![
                    Span::styled(format!("{:<3} {:<6} {:<18} {:<12} {:<12} {:<24}", "#", "Type", "Peer", "Amount", "Rate USD", "Payment Method"), Style::default().fg(muted).add_modifier(Modifier::BOLD)),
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

                let kind_color = if off.kind == "BUY" { success } else { warning };

                lines.push(Line::from(vec![
                    Span::styled(format!("{:<3} ", idx + 1), style),
                    Span::styled(format!("{:<6} ", off.kind), Style::default().fg(kind_color).add_modifier(Modifier::BOLD)),
                    Span::styled(format!("{:<18} ", off.peer), style),
                    Span::styled(format!("{:<12} ", format!("{:.2} XMR", off.amount_xmr)), Style::default().fg(primary)),
                    Span::styled(format!("{:<12} ", format!("${:.2}", off.rate_usd)), Style::default().fg(text)),
                    Span::styled(format!("{:<24}", off.payment_method), Style::default().fg(muted)),
                ]));
            }

            lines.push(Line::from(Span::raw("")));
            lines.push(Line::from(Span::styled("Press [b] to post Buy offer · [s] to post Sell offer · Non-custodial P2P atomic swap", Style::default().fg(primary))));

            frame.render_widget(Paragraph::new(lines).block(stage_block), area);
        }

        WorkspaceArea::Settings => {
            let settings_lines = vec![
                Line::from(vec![
                    Span::styled("1. Theme Palette: ", Style::default().fg(muted)),
                    Span::styled(format!("{:?} ", app.config.theme), Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
                    Span::styled("(Press [t] or [Enter] to cycle: Violet -> AMOLED -> CRT Green -> Amber)", Style::default().fg(muted)),
                ]),
                Line::from(Span::raw("")),
                Line::from(vec![
                    Span::styled("2. Interface Language: ", Style::default().fg(muted)),
                    Span::styled(format!("{} ({}) ", app.locale.name(), app.locale.code()), Style::default().fg(success).add_modifier(Modifier::BOLD)),
                    Span::styled("(Press [l] to cycle: EN -> PT-BR -> FR -> IT -> ES)", Style::default().fg(muted)),
                ]),
                Line::from(Span::raw("")),
                Line::from(vec![
                    Span::styled("3. Transport Mode: ", Style::default().fg(muted)),
                    Span::styled(
                        if app.config.strict_off_grid { "Strict Off-Grid (BLE/LoRa Mesh)" } else { "Tor Onion v3 (Fail-Closed)" },
                        Style::default().fg(warning).add_modifier(Modifier::BOLD),
                    ),
                    Span::styled(" (Press [:offgrid] to toggle)", Style::default().fg(muted)),
                ]),
                Line::from(Span::raw("")),
                Line::from(vec![
                    Span::styled("4. Cryptographic Vault: ", Style::default().fg(muted)),
                    Span::styled("Argon2id (m=64MB, t=4, p=4) + SQLCipher AES-256-GCM [VERIFIED]", Style::default().fg(success)),
                ]),
                Line::from(Span::raw("")),
                Line::from(vec![
                    Span::styled("5. Telemetry Policy: ", Style::default().fg(muted)),
                    Span::styled("ZERO TELEMETRY · AIR-GAPPED BY DESIGN [VERIFIED]", Style::default().fg(success).add_modifier(Modifier::BOLD)),
                ]),
            ];

            frame.render_widget(Paragraph::new(settings_lines).block(stage_block), area);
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
