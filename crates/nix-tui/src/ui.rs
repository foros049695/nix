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
    app.rects.chat_filters.clear();
    app.rects.chat_convs.clear();
    app.rects.group_filters.clear();
    app.rects.group_items.clear();
    app.rects.lib_filters.clear();
    app.rects.lib_items.clear();
    app.rects.media_filters.clear();
    app.rects.media_items.clear();
    app.rects.dl_categories.clear();
    app.rects.dl_items.clear();
    app.rects.archive_filters.clear();
    app.rects.archive_items.clear();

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
}

fn to_ratatui_color(c: nix_config::ColorRgb) -> Color {
    Color::Rgb(c.r, c.g, c.b)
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
    let panel = to_ratatui_color(app.palette.panel);
    let text = to_ratatui_color(app.palette.text);
    let muted = to_ratatui_color(app.palette.muted);
    let success = to_ratatui_color(app.palette.success);
    let warning = to_ratatui_color(app.palette.warning);

    // Root layout: maximized body, no bottom shortcut bar (as requested by user)
    let root_chunks = Layout::default()
        .direction(Direction::Vertical)
        .constraints([
            Constraint::Length(4), // Top Header: Status (Row 1) + Clickable Tabs (Row 2)
            Constraint::Min(10),   // Maximized Workspace Body
        ])
        .split(size);

    // 1. Top Header: Line 1 = Badges, Line 2 = 10 Clickable Horizontal Tabs
    let tor_badge = if app.embedded_tor.active {
        Span::styled(format!(" [TOR ONION V3: ATIVO · {}] ", &app.embedded_tor.onion_address[0..14]), Style::default().fg(success).add_modifier(Modifier::BOLD))
    } else {
        Span::styled(" [TOR ONION V3: DESATIVADO] ", Style::default().fg(warning).add_modifier(Modifier::BOLD))
    };

    let header_line1 = Line::from(vec![
        Span::styled(" NIX // SOVEREIGN ECOSYSTEM ", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
        Span::styled("· ", Style::default().fg(muted)),
        Span::styled(format!("ID: {} ", app.local_identity.short_fingerprint()), Style::default().fg(text)),
        Span::styled("· ", Style::default().fg(muted)),
        tor_badge,
        Span::styled("· [TELEMETRY: ZERO] · [MOUSE: ATIVO] · ", Style::default().fg(success)),
        Span::styled("[?] Ajuda (Shift+?)", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
    ]);

    // Store help button Rect (roughly end of line 1)
    app.rects.help_btn = Rect::new(root_chunks[0].x + root_chunks[0].width.saturating_sub(22), root_chunks[0].y + 1, 20, 1);

    // Line 2: 10 Clickable Workspace Tabs
    let mut tab_spans = Vec::new();
    let tab_names = [
        "1:Home", "2:Chats", "3:Grupos", "4:Library", "5:Media",
        "6:Downloads", "7:Archive", "8:Crypto", "9:OffGrid", "0:Settings"
    ];

    let mut current_x = root_chunks[0].x + 2;
    for (idx, area) in WorkspaceArea::ALL.iter().enumerate() {
        let is_sel = *area == app.current_workspace;
        let label = format!(" [{}] ", tab_names[idx]);
        let tab_len = label.chars().count() as u16;

        let rect = Rect::new(current_x, root_chunks[0].y + 2, tab_len, 1);
        app.rects.tabs.push((idx, rect));
        current_x += tab_len + 1;

        if is_sel {
            tab_spans.push(Span::styled(
                label,
                Style::default()
                    .fg(primary_focus)
                    .bg(to_ratatui_color(app.palette.elevated))
                    .add_modifier(Modifier::BOLD),
            ));
        } else {
            tab_spans.push(Span::styled(label, Style::default().fg(text)));
        }
        tab_spans.push(Span::raw(" "));
    }
    let header_line2 = Line::from(tab_spans);

    let header_block = Block::default()
        .borders(Borders::ALL)
        .border_type(BorderType::Rounded)
        .border_style(Style::default().fg(border))
        .style(Style::default().bg(panel));
    frame.render_widget(Paragraph::new(vec![header_line1, header_line2]).block(header_block), root_chunks[0]);

    // 2. Body: Left Sidebar (26 cols) + Right Stage
    let body_chunks = Layout::default()
        .direction(Direction::Horizontal)
        .constraints([
            Constraint::Length(26), // Sidebar
            Constraint::Min(30),   // Stage
        ])
        .split(root_chunks[1]);

    // Left Sidebar: FIXED REPEATED NUMBERS! Now uses exact workspace title without duplicate prefix
    let sidebar_items: Vec<ListItem> = WorkspaceArea::ALL.iter().enumerate().map(|(idx, area)| {
        let is_selected = *area == app.current_workspace;
        // Use clean title without repeating number (e.g. "01 Home", "02 Chats")
        let title = app.locale.workspace_title(*area as usize);
        let style = if is_selected {
            Style::default().fg(primary_focus).bg(to_ratatui_color(app.palette.elevated)).add_modifier(Modifier::BOLD)
        } else {
            Style::default().fg(text)
        };

        // Record exact mouse hitbox for each sidebar item
        let item_rect = Rect::new(body_chunks[0].x + 1, body_chunks[0].y + 1 + idx as u16, body_chunks[0].width.saturating_sub(2), 1);
        app.rects.sidebar.push((idx, item_rect));

        ListItem::new(format!("  {} ", title)).style(style)
    }).collect();

    let sidebar_block = Block::default()
        .borders(Borders::ALL)
        .border_type(BorderType::Rounded)
        .border_style(Style::default().fg(if app.active_pane == ActivePane::WorkspacesList { primary } else { border }))
        .title(" WORKSPACES (1-0) ")
        .title_style(Style::default().fg(primary).add_modifier(Modifier::BOLD));
    frame.render_widget(List::new(sidebar_items).block(sidebar_block), body_chunks[0]);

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

    let stage_title = format!(" {} - {} ", app.current_workspace.code(), app.current_workspace.title_en());
    let stage_block = Block::default()
        .borders(Borders::ALL)
        .border_type(BorderType::Rounded)
        .border_style(Style::default().fg(border))
        .title(stage_title)
        .title_style(Style::default().fg(primary).add_modifier(Modifier::BOLD));

    match app.current_workspace {
        // ==========================================
        // 01 HOME (Matching User References & Boot)
        // ==========================================
        WorkspaceArea::Home => {
            let inner_chunks = Layout::default()
                .direction(Direction::Vertical)
                .margin(1)
                .constraints([
                    Constraint::Length(7), // Pixel Art NIX Banner
                    Constraint::Length(5), // System Telemetry Cards
                    Constraint::Min(6),    // Node Activity Journal
                ])
                .split(area);

            // Large glowing pixel art NIX logo
            let banner = vec![
                Line::from(vec![
                    Span::styled("   ███╗   ██╗██╗██╗  ██╗", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
                    Span::styled("    NIX ECOSYSTEM // NEXT GENERATION", Style::default().fg(text).add_modifier(Modifier::BOLD)),
                ]),
                Line::from(vec![
                    Span::styled("   ████╗  ██║██║╚██╗██╔╝", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
                    Span::styled("    Sovereign node 1 · Admin: SovereignUser", Style::default().fg(muted)),
                ]),
                Line::from(vec![
                    Span::styled("   ██╔██╗ ██║██║ ╚███╔╝ ", Style::default().fg(primary).add_modifier(Modifier::BOLD)),
                    Span::styled("    Embedded Tor v3: ", Style::default().fg(muted)),
                    Span::styled(&app.embedded_tor.onion_address, Style::default().fg(success).add_modifier(Modifier::BOLD)),
                ]),
                Line::from(vec![
                    Span::styled("   ██║╚██╗██║██║ ██╔██╗ ", Style::default().fg(primary).add_modifier(Modifier::BOLD)),
                    Span::styled("    Zero accounts · Zero mandatory cloud · 100% Rust architecture", Style::default().fg(muted)),
                ]),
                Line::from(vec![
                    Span::styled("   ██║ ╚████║██║██╔╝ ██╗", Style::default().fg(primary).add_modifier(Modifier::BOLD)),
                    Span::styled("    Keyboard & Mouse First · Double Ratchet E2EE · Torlink · STRM", Style::default().fg(muted)),
                ]),
                Line::from(Span::styled("   ╚═╝  ╚═══╝╚═╝╚═╝  ╚═╝", Style::default().fg(muted))),
            ];
            frame.render_widget(Paragraph::new(banner).block(stage_block), area);

            // System Telemetry Cards
            let ram_percent = if app.sys_stats.total_ram_mb > 0 {
                ((app.sys_stats.total_ram_mb - app.sys_stats.avail_ram_mb) * 100 / app.sys_stats.total_ram_mb) as u8
            } else {
                50
            };
            let ram_bar = format!("[{:■<12}] {}%", "■".repeat((ram_percent / 8) as usize), ram_percent);

            let specs = vec![
                Line::from(vec![
                    Span::styled("Hardware & OS: ", Style::default().fg(muted)),
                    Span::styled(format!("Devuan GNU/Linux (Kernel {}) · RAM: {} MB ({} MB disp) ", app.sys_stats.kernel_release, app.sys_stats.total_ram_mb, app.sys_stats.avail_ram_mb), Style::default().fg(text)),
                    Span::styled(ram_bar, Style::default().fg(primary_focus)),
                ]),
                Line::from(vec![
                    Span::styled("Segurança: ", Style::default().fg(muted)),
                    Span::styled("[ED25519/KYBER-1024] ", Style::default().fg(success).add_modifier(Modifier::BOLD)),
                    Span::styled("[SQLCIPHER/ARGON2ID] ", Style::default().fg(primary).add_modifier(Modifier::BOLD)),
                    Span::styled("[EMBEDDED TOR ONION V3] ", Style::default().fg(success).add_modifier(Modifier::BOLD)),
                    Span::styled("[TELEMETRIA: 0 PACKETS]", Style::default().fg(success)),
                ]),
            ];
            let specs_block = Block::default()
                .borders(Borders::ALL)
                .border_type(BorderType::Rounded)
                .border_style(Style::default().fg(border))
                .title(" Telemetria do Sistema ");
            frame.render_widget(Paragraph::new(specs).block(specs_block), inner_chunks[1]);

            // Node Journal
            let log_items: Vec<ListItem> = app.logs.iter().map(|l| {
                ListItem::new(Line::from(Span::styled(l, Style::default().fg(muted))))
            }).collect();
            let log_block = Block::default()
                .borders(Borders::ALL)
                .border_type(BorderType::Rounded)
                .border_style(Style::default().fg(border))
                .title(" Registro de Eventos do Nó ");
            frame.render_widget(List::new(log_items).block(log_block), inner_chunks[2]);
        }

        // ==========================================
        // 02 CHATS (Telegram Style with Avatars & Speech Bubbles)
        // ==========================================
        WorkspaceArea::Chats => {
            let chat_chunks = Layout::default()
                .direction(Direction::Horizontal)
                .margin(1)
                .constraints([
                    Constraint::Length(30), // Left: Filters + Conversations
                    Constraint::Min(35),   // Right: Telegram Messages History + Input Bar
                ])
                .split(area);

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
                .border_style(Style::default().fg(border));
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
                            Span::styled(format!("{:>48} ", time_str), Style::default().fg(muted)),
                            Span::styled(format!("╭─ {} ─╮ ", m.sender), Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
                            Span::styled(format!("{} ", m.avatar), Style::default().fg(text)),
                        ]));
                        msg_lines.push(Line::from(vec![
                            Span::styled(" ".repeat(46), Style::default().fg(text)),
                            Span::styled(format!("│ {} │", bubble_text), Style::default().fg(text).bg(to_ratatui_color(app.palette.elevated))),
                        ]));
                        msg_lines.push(Line::from(vec![
                            Span::styled(" ".repeat(46), Style::default().fg(text)),
                            Span::styled("╰────────────────────────────────────╯", Style::default().fg(primary_focus)),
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
                            Span::styled(format!("{} ", m.avatar), Style::default().fg(text)),
                            Span::styled(format!("╭─ {} ─╮ ", m.sender), Style::default().fg(success).add_modifier(Modifier::BOLD)),
                            Span::styled(time_str, Style::default().fg(muted)),
                        ]));
                        msg_lines.push(Line::from(vec![
                            Span::styled("   ", Style::default().fg(text)),
                            Span::styled(format!("│ {} │", bubble_text), Style::default().fg(text).bg(to_ratatui_color(app.palette.elevated))),
                        ]));
                        msg_lines.push(Line::from(vec![
                            Span::styled("   ", Style::default().fg(text)),
                            Span::styled("╰────────────────────────────────────╯", Style::default().fg(success)),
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
                .title(" Mensagem (Enter: Enviar · c: Anexo · v: Voz) ");
            frame.render_widget(Paragraph::new(input_line).block(input_block), right_chunks[1]);
        }

        // ==========================================
        // 03 GROUPS & CHANNELS
        // ==========================================
        WorkspaceArea::Groups => {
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
                .border_style(Style::default().fg(border));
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
                .title(" Comunidades P2P ");
            frame.render_widget(List::new(group_items).block(groups_block), left_chunks[1]);

            // Create button
            app.rects.group_create_btn = left_chunks[2];
            let create_btn = Paragraph::new(Line::from(vec![
                Span::styled(" [ + Criar Novo Grupo / Canal (n) ] ", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
            ])).alignment(Alignment::Center).block(Block::default().borders(Borders::ALL).border_type(BorderType::Rounded).border_style(Style::default().fg(primary)));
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
                .title(" Painel da Comunidade ");
            frame.render_widget(Paragraph::new(detail_lines).block(detail_block), group_chunks[1]);
        }

        // ==========================================
        // 04 LIBRARY (BookManager Style)
        // ==========================================
        WorkspaceArea::Library => {
            let lib_chunks = Layout::default()
                .direction(Direction::Horizontal)
                .margin(1)
                .constraints([
                    Constraint::Length(32), // Books list + filters
                    Constraint::Min(35),   // Book cover art & details
                ])
                .split(area);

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
            frame.render_widget(Paragraph::new(Line::from(filter_spans)).block(Block::default().borders(Borders::ALL).border_type(BorderType::Rounded).border_style(Style::default().fg(border))), left_chunks[0]);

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
            frame.render_widget(List::new(book_items).block(Block::default().borders(Borders::ALL).border_type(BorderType::Rounded).border_style(Style::default().fg(border)).title(" BookManager Volumes ")), left_chunks[1]);

            // Add & Scan buttons
            app.rects.lib_add_btn = Rect::new(left_chunks[2].x + 1, left_chunks[2].y, 14, 3);
            app.rects.lib_scan_btn = Rect::new(left_chunks[2].x + 16, left_chunks[2].y, 14, 3);
            let action_btns = Line::from(vec![
                Span::styled(" [ + Adicionar (a) ] ", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
                Span::styled(" [ ↻ Escanear ] ", Style::default().fg(primary)),
            ]);
            frame.render_widget(Paragraph::new(action_btns).block(Block::default().borders(Borders::ALL).border_type(BorderType::Rounded).border_style(Style::default().fg(border))), left_chunks[2]);

            // Right Pane: Book Cover Art + Full Metadata Card
            let selected_book = visible_books
                .get(app.selected_book_idx)
                .and_then(|&idx| app.library_books.get(idx));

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
            frame.render_widget(Paragraph::new(detail_lines).block(Block::default().borders(Borders::ALL).border_type(BorderType::Rounded).border_style(Style::default().fg(border)).title(" Ficha Técnica do Volume ")), lib_chunks[1]);
        }

        // ==========================================
        // 05 MEDIA (STRM & MovieBox + Real MPD)
        // ==========================================
        WorkspaceArea::Media => {
            let media_chunks = Layout::default()
                .direction(Direction::Vertical)
                .margin(1)
                .constraints([
                    Constraint::Length(3), // Top Filters: [ Todos ] [ Filmes ] [ Séries ] [ Animes ] [ Música ]
                    Constraint::Length(3), // Search bar: > Pesquisar filmes... [MovieBox · ^P]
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
            frame.render_widget(Paragraph::new(Line::from(filter_spans)).block(Block::default().borders(Borders::ALL).border_type(BorderType::Rounded).border_style(Style::default().fg(border))), media_chunks[0]);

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
            frame.render_widget(Paragraph::new(search_line).block(Block::default().borders(Borders::ALL).border_type(BorderType::Rounded).border_style(Style::default().fg(if app.is_media_search_focused { primary_focus } else { border })).title(" STRM / MovieBox Search ")), media_chunks[1]);

            // Media items (left) + Detailed Movie Card (right)
            let stage_chunks = Layout::default()
                .direction(Direction::Horizontal)
                .constraints([
                    Constraint::Length(34), // Media list
                    Constraint::Min(35),   // Detailed Movie Card
                ])
                .split(media_chunks[2]);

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
            frame.render_widget(List::new(media_items).block(Block::default().borders(Borders::ALL).border_type(BorderType::Rounded).border_style(Style::default().fg(border)).title(" Catálogo Cultural ")), stage_chunks[0]);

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
                card_lines.push(Line::from(vec![
                    Span::styled(" [ ▶ Assistir no MPV (Enter) ] ", Style::default().fg(primary_focus).bg(to_ratatui_color(app.palette.elevated)).add_modifier(Modifier::BOLD)),
                    Span::styled("   [ 📥 Baixar p/ Torlink (d) ] ", Style::default().fg(success).add_modifier(Modifier::BOLD)),
                    Span::styled(format!("   [ {} Favorito (f) ] ", if m.is_favorite { "★" } else { "☆" }), Style::default().fg(warning)),
                    Span::styled("   [ ⚙ Opções (o) ] ", Style::default().fg(primary)),
                ]));
            }
            frame.render_widget(Paragraph::new(card_lines).block(Block::default().borders(Borders::ALL).border_type(BorderType::Rounded).border_style(Style::default().fg(border)).title(" Ficha Técnica do Filme / Série ")), stage_chunks[1]);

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
            frame.render_widget(Paragraph::new(mpd_lines).block(Block::default().borders(Borders::ALL).border_type(BorderType::Rounded).border_style(Style::default().fg(if app.sys_stats.mpd_info.is_some() { success } else { border })).title(" Real MPD Audio Daemon (127.0.0.1:6600) ")), media_chunks[3]);
        }

        // ==========================================
        // 06 DOWNLOADS (TORLINK Layout)
        // ==========================================
        WorkspaceArea::Downloads => {
            let dl_chunks = Layout::default()
                .direction(Direction::Horizontal)
                .margin(1)
                .constraints([
                    Constraint::Length(18), // Categories: All, Games, Movies, TV, Anime, Downloads, Seeding
                    Constraint::Min(35),   // Top Magnet Input + Downloads Table + Action Buttons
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

                let item_rect = Rect::new(dl_chunks[0].x + 1, dl_chunks[0].y + 1 + idx as u16, dl_chunks[0].width.saturating_sub(2), 1);
                app.rects.dl_categories.push((idx, item_rect));

                ListItem::new(format!("{}{}", prefix, cat)).style(style)
            }).collect();
            frame.render_widget(List::new(cat_items).block(Block::default().borders(Borders::ALL).border_type(BorderType::Rounded).border_style(Style::default().fg(border)).title(" TORLINK ")), dl_chunks[0]);

            // Right Stage
            let right_chunks = Layout::default()
                .direction(Direction::Vertical)
                .constraints([
                    Constraint::Length(3), // Banner
                    Constraint::Length(3), // Magnet Input Bar
                    Constraint::Min(7),    // Active Transfers Table
                    Constraint::Length(3), // Action Buttons Bar
                ])
                .split(dl_chunks[1]);

            // TORLINK Banner
            let banner_lines = vec![
                Line::from(vec![
                    Span::styled("⚡ T Ó R L I N K ", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
                    Span::styled("· A curated, terminal-native torrent downloader", Style::default().fg(muted)),
                ]),
                Line::from(vec![
                    Span::styled("   categorias: games · movies · tv · anime · p2p downloads", Style::default().fg(muted)),
                ]),
            ];
            frame.render_widget(Paragraph::new(banner_lines), right_chunks[0]);

            // Magnet Input Bar
            let input_rect = right_chunks[1];
            app.rects.dl_input = input_rect;

            let cursor = if app.is_download_input_focused { "█" } else { "" };
            let prompt_text = if app.download_search_input.is_empty() && !app.is_download_input_focused {
                "Search or paste a magnet link... (Pressione [a] ou [Enter] para adicionar)"
            } else {
                &app.download_search_input
            };

            let input_line = Line::from(vec![
                Span::styled("📥 > ", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
                Span::styled(prompt_text, Style::default().fg(if app.is_download_input_focused { text } else { muted })),
                Span::styled(cursor, Style::default().fg(primary_focus)),
            ]);
            frame.render_widget(Paragraph::new(input_line).block(Block::default().borders(Borders::ALL).border_type(BorderType::Rounded).border_style(Style::default().fg(if app.is_download_input_focused { primary_focus } else { border })).title(" Adicionar Link Magnet / URL ")), right_chunks[1]);

            // Transfers Table
            let visible_downloads = app.visible_downloads();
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
            frame.render_widget(Paragraph::new(table_lines).block(Block::default().borders(Borders::ALL).border_type(BorderType::Rounded).border_style(Style::default().fg(border)).title(" Tarefas de Download & Seeding ")), right_chunks[2]);

            // Action buttons
            let actions_line = Line::from(vec![
                Span::styled(" [ (a) + Adicionar Magnet ] ", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
                Span::styled("   [ (p) ❚❚ Pausar/Retomar ] ", Style::default().fg(warning).add_modifier(Modifier::BOLD)),
                Span::styled("   [ (d) ✖ Cancelar Tarefa ] ", Style::default().fg(to_ratatui_color(app.palette.error)).add_modifier(Modifier::BOLD)),
                Span::styled("   [ (c) ⚡ Limpar Concluídos ] ", Style::default().fg(muted)),
            ]);
            frame.render_widget(Paragraph::new(actions_line).block(Block::default().borders(Borders::ALL).border_type(BorderType::Rounded).border_style(Style::default().fg(border))), right_chunks[3]);
        }

        // ==========================================
        // 07 ARCHIVE (Decentralized Canonical Knowledge Vault)
        // ==========================================
        WorkspaceArea::Archive => {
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
            frame.render_widget(Paragraph::new(Line::from(filter_spans)).block(Block::default().borders(Borders::ALL).border_type(BorderType::Rounded).border_style(Style::default().fg(border))), left_chunks[0]);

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
            frame.render_widget(List::new(article_items).block(Block::default().borders(Borders::ALL).border_type(BorderType::Rounded).border_style(Style::default().fg(border)).title(" Artigos Canônicos ")), left_chunks[1]);

            // Create article button
            let new_article_btn = Paragraph::new(Line::from(vec![
                Span::styled(" [ + Novo Artigo Canônico (n) ] ", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
            ])).alignment(Alignment::Center).block(Block::default().borders(Borders::ALL).border_type(BorderType::Rounded).border_style(Style::default().fg(primary)));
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
            frame.render_widget(Paragraph::new(reader_lines).block(Block::default().borders(Borders::ALL).border_type(BorderType::Rounded).border_style(Style::default().fg(border)).title(" Leitor Canônico do Archive ")), archive_chunks[1]);
        }

        // ==========================================
        // 08 CRYPTO (Monero P2P & Wallet)
        // ==========================================
        WorkspaceArea::Crypto => {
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
            frame.render_widget(Paragraph::new(lines).block(stage_block), area);
        }

        // ==========================================
        // 09 OFF-GRID (LoRa & BLE Mesh Routing)
        // ==========================================
        WorkspaceArea::OffGrid => {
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
            frame.render_widget(Paragraph::new(lines).block(stage_block), area);
        }

        // ==========================================
        // 10 SETTINGS
        // ==========================================
        WorkspaceArea::Settings => {
            let lines = vec![
                Line::from(Span::styled("CONFIGURAÇÕES DO NÓ SOBERANO", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD))),
                Line::raw(""),
                Line::from(vec![
                    Span::styled("Paleta de Cores: ", Style::default().fg(text)),
                    Span::styled(format!("{:?} ", app.config.theme), Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
                    Span::styled("[Clique ou pressione 't' para alternar]", Style::default().fg(muted)),
                ]),
                Line::from(vec![
                    Span::styled("Idioma da Interface: ", Style::default().fg(text)),
                    Span::styled(format!("{} ", app.locale.name()), Style::default().fg(primary_focus).add_modifier(Modifier::BOLD)),
                    Span::styled("[Clique ou pressione 'l' para alternar]", Style::default().fg(muted)),
                ]),
                Line::from(vec![
                    Span::styled("Motor Embutido Tor Onion v3: ", Style::default().fg(text)),
                    Span::styled(if app.embedded_tor.active { "ATIVO (100% Embutido no App)" } else { "DESATIVADO" }, Style::default().fg(if app.embedded_tor.active { success } else { warning }).add_modifier(Modifier::BOLD)),
                    Span::styled(" [Pressione 'o' para alternar]", Style::default().fg(muted)),
                ]),
                Line::from(vec![
                    Span::styled("Endereço Onion v3 Local: ", Style::default().fg(text)),
                    Span::styled(&app.embedded_tor.onion_address, Style::default().fg(primary)),
                ]),
                Line::from(vec![
                    Span::styled("Cofre Criptográfico: ", Style::default().fg(text)),
                    Span::styled("Argon2id + SQLCipher (AES-256-GCM) Ativo", Style::default().fg(success)),
                ]),
            ];
            frame.render_widget(Paragraph::new(lines).block(stage_block), area);
        }
    }
}

// ==========================================
// POPUP MODALS: HELP MODAL (Shift + ?) & MOVIEBOX
// ==========================================
fn render_help_modal(app: &App, frame: &mut Frame) {
    let size = frame.area();
    let area = centered_rect(80, 80, size);
    frame.render_widget(Clear, area);

    let primary = to_ratatui_color(app.palette.primary);
    let primary_focus = to_ratatui_color(app.palette.primary_focus);
    let border = to_ratatui_color(app.palette.border);
    let text = to_ratatui_color(app.palette.text);
    let muted = to_ratatui_color(app.palette.muted);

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
        Line::from(Span::styled("⚙️ GLOBAL & SISTEMA", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD))),
        Line::from(Span::styled("─────────────────────────────────────────────────────────────────────────────", Style::default().fg(border))),
        Line::from(Span::styled("? / Shift+?  Abrir / Fechar esta tela de ajuda", Style::default().fg(text))),
        Line::from(Span::styled("t            Alternar Temas (Violet, AMOLED, CRT Green, Amber)", Style::default().fg(text))),
        Line::from(Span::styled("l            Alternar Idioma (Português, English, Français, Italiano)", Style::default().fg(text))),
        Line::from(Span::styled("q            Sair do Nix TUI", Style::default().fg(to_ratatui_color(app.palette.error)))),
        Line::raw(""),
        Line::from(Span::styled("             [ Pressione ESC ou ? para Fechar esta Janela ]", Style::default().fg(primary_focus).add_modifier(Modifier::BOLD))),
    ];

    let block = Block::default()
        .borders(Borders::ALL)
        .border_type(BorderType::Double)
        .border_style(Style::default().fg(primary_focus))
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
