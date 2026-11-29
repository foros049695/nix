import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/models/direct_message.dart';
import '../../core/theme/nix_colors.dart';
import '../../core/theme/nix_palette.dart';
import '../../core/theme/nix_tokens.dart';
import '../../state/nix_state.dart';

class CommandPaletteItem {
  final String title;
  final String subtitle;
  final IconData icon;
  final String shortcut;
  final String category;
  final VoidCallback onSelect;

  const CommandPaletteItem({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.shortcut,
    required this.category,
    required this.onSelect,
  });
}

class NixCommandPalette extends StatefulWidget {
  final NixState state;

  const NixCommandPalette({super.key, required this.state});

  static Future<void> show(BuildContext context, NixState state) {
    return showDialog<void>(
      context: context,
      barrierColor: const Color(0x99000000),
      builder: (ctx) => NixCommandPalette(state: state),
    );
  }

  @override
  State<NixCommandPalette> createState() => _NixCommandPaletteState();
}

class _NixCommandPaletteState extends State<NixCommandPalette> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  int _selectedIndex = 0;
  String _query = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  List<CommandPaletteItem> _buildCommands(BuildContext context) {
    final state = widget.state;
    return [
      // Section 8 Workspaces
      CommandPaletteItem(
        category: 'Workspaces',
        title: '01 Home Dashboard',
        subtitle: 'Sovereign overview, identity fingerprint & logs',
        icon: Icons.dashboard_outlined,
        shortcut: '1',
        onSelect: () {
          Navigator.of(context).pop();
          state.openHomePrivateArea();
          state.selectHomeSubTab(HomeSubTab.cardId);
        },
      ),
      CommandPaletteItem(
        category: 'Workspaces',
        title: '02 Private Chats',
        subtitle: 'E2EE direct messages & saved notes',
        icon: Icons.chat_bubble_outline_rounded,
        shortcut: '2',
        onSelect: () {
          Navigator.of(context).pop();
          state.openHomePrivateArea();
          state.selectHomeSubTab(HomeSubTab.friends);
        },
      ),
      CommandPaletteItem(
        category: 'Workspaces',
        title: '03 Groups & Spaces',
        subtitle: 'Community spaces, forums & channels',
        icon: Icons.forum_outlined,
        shortcut: '3',
        onSelect: () {
          Navigator.of(context).pop();
          state.selectFolder('all');
          if (state.spaces.isNotEmpty) state.selectSpace(state.currentSpace);
        },
      ),
      CommandPaletteItem(
        category: 'Workspaces',
        title: '04 Library',
        subtitle: 'BookManager, manga volumes & ComicInfo metadata',
        icon: Icons.menu_book_outlined,
        shortcut: '4',
        onSelect: () {
          Navigator.of(context).pop();
          state.openMediaIndexArea();
        },
      ),
      CommandPaletteItem(
        category: 'Workspaces',
        title: '05 Media & Streaming',
        subtitle: 'Cultural index, STRM search & MPD audio player',
        icon: Icons.movie_outlined,
        shortcut: '5',
        onSelect: () {
          Navigator.of(context).pop();
          state.openMediaIndexArea();
        },
      ),
      CommandPaletteItem(
        category: 'Workspaces',
        title: '06 Accelerated Downloads',
        subtitle: 'aria2c, spotdl, yt-dlp & torrent index',
        icon: Icons.downloading_outlined,
        shortcut: '6',
        onSelect: () {
          Navigator.of(context).pop();
          state.openDownloadsArea();
        },
      ),
      CommandPaletteItem(
        category: 'Workspaces',
        title: '07 Sovereign Archive',
        subtitle: 'Encrypted document vault and permanent records',
        icon: Icons.auto_stories_outlined,
        shortcut: '7',
        onSelect: () {
          Navigator.of(context).pop();
          state.openArchiveArea();
        },
      ),
      CommandPaletteItem(
        category: 'Workspaces',
        title: '08 Monero P2P Marketplace',
        subtitle: 'Non-custodial XMR/BTC atomic exchange & wallet',
        icon: Icons.currency_exchange_rounded,
        shortcut: '8',
        onSelect: () {
          Navigator.of(context).pop();
          state.openMoneroP2pArea();
        },
      ),
      CommandPaletteItem(
        category: 'Workspaces',
        title: '09 Off-Grid Mesh Mode',
        subtitle: 'BLE / LoRa transport (Zero Internet)',
        icon: Icons.cell_tower_rounded,
        shortcut: '9',
        onSelect: () {
          Navigator.of(context).pop();
          if (state.isStrictOffGridMode) {
            state.exitOffGridModeAndConnectTor();
          } else {
            state.enterStrictOffGridMode();
          }
        },
      ),
      CommandPaletteItem(
        category: 'Workspaces',
        title: '10 Settings',
        subtitle: 'Preferences, keyrings & privacy settings',
        icon: Icons.settings_outlined,
        shortcut: '0',
        onSelect: () {
          Navigator.of(context).pop();
          state.openProfileOverlay(startInSettings: true);
        },
      ),

      // Actions
      CommandPaletteItem(
        category: 'Actions',
        title: 'Inspect 3D Pager / Card ID',
        subtitle: 'View decoupled 3D retro pager sovereign identity',
        icon: Icons.badge_outlined,
        shortcut: 'P',
        onSelect: () {
          Navigator.of(context).pop();
          state.openHomePrivateArea();
          state.selectHomeSubTab(HomeSubTab.cardId);
        },
      ),
      CommandPaletteItem(
        category: 'Actions',
        title: 'Security Settings & Vault',
        subtitle: 'Configure Argon2id passphrase & encryption keys',
        icon: Icons.lock_outline_rounded,
        shortcut: 'S',
        onSelect: () {
          Navigator.of(context).pop();
          state.openProfileOverlay(startInSettings: true);
        },
      ),

      // Themes
      CommandPaletteItem(
        category: 'Themes',
        title: 'Theme: Nix Violet (NextGen Default)',
        subtitle: '#09070F background · #A786F5 primary',
        icon: Icons.palette_outlined,
        shortcut: 'T1',
        onSelect: () {
          Navigator.of(context).pop();
          state.updatePalette(NixPaletteType.violet);
          state.updateThemeMode(NixThemeMode.darkYellow);
        },
      ),
      CommandPaletteItem(
        category: 'Themes',
        title: 'Theme: Nix AMOLED',
        subtitle: '#000000 pure dark · maximum contrast',
        icon: Icons.dark_mode_outlined,
        shortcut: 'T2',
        onSelect: () {
          Navigator.of(context).pop();
          state.updateThemeMode(NixThemeMode.amoled);
        },
      ),
      CommandPaletteItem(
        category: 'Themes',
        title: 'Theme: Nix CRT Green',
        subtitle: '#79D8A4 phosphorescent terminal green',
        icon: Icons.terminal_rounded,
        shortcut: 'T3',
        onSelect: () {
          Navigator.of(context).pop();
          state.updatePalette(NixPaletteType.terminal);
        },
      ),
      CommandPaletteItem(
        category: 'Themes',
        title: 'Theme: Nix Amber',
        subtitle: '#EAC16A tactical amber CRT display',
        icon: Icons.lightbulb_outline,
        shortcut: 'T4',
        onSelect: () {
          Navigator.of(context).pop();
          state.updatePalette(NixPaletteType.amber);
        },
      ),
      CommandPaletteItem(
        category: 'Themes',
        title: 'Theme: Nix Blue',
        subtitle: '#0EA5E9 cyber sky blue accent',
        icon: Icons.water_drop_outlined,
        shortcut: 'T5',
        onSelect: () {
          Navigator.of(context).pop();
          state.updatePalette(NixPaletteType.blue);
        },
      ),
      CommandPaletteItem(
        category: 'Themes',
        title: 'Theme: Nix Crimson',
        subtitle: '#F16A73 vivid crimson security accent',
        icon: Icons.warning_amber_rounded,
        shortcut: 'T6',
        onSelect: () {
          Navigator.of(context).pop();
          state.updatePalette(NixPaletteType.crimson);
        },
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final allCommands = _buildCommands(context);
    final filtered = allCommands.where((cmd) {
      if (_query.isEmpty) return true;
      final q = _query.toLowerCase();
      return cmd.title.toLowerCase().contains(q) ||
          cmd.subtitle.toLowerCase().contains(q) ||
          cmd.category.toLowerCase().contains(q);
    }).toList();

    final safeIndex = filtered.isEmpty ? 0 : _selectedIndex.clamp(0, filtered.length - 1);

    return KeyboardListener(
      focusNode: FocusNode(),
      onKeyEvent: (event) {
        if (event is KeyDownEvent) {
          if (event.logicalKey == LogicalKeyboardKey.arrowDown ||
              (HardwareKeyboard.instance.isControlPressed && event.logicalKey == LogicalKeyboardKey.keyJ)) {
            if (filtered.isNotEmpty) {
              setState(() {
                _selectedIndex = (safeIndex + 1) % filtered.length;
              });
            }
          } else if (event.logicalKey == LogicalKeyboardKey.arrowUp ||
              (HardwareKeyboard.instance.isControlPressed && event.logicalKey == LogicalKeyboardKey.keyK)) {
            if (filtered.isNotEmpty) {
              setState(() {
                _selectedIndex = (safeIndex - 1 + filtered.length) % filtered.length;
              });
            }
          } else if (event.logicalKey == LogicalKeyboardKey.enter) {
            if (filtered.isNotEmpty) {
              filtered[safeIndex].onSelect();
            }
          } else if (event.logicalKey == LogicalKeyboardKey.escape) {
            Navigator.of(context).pop();
          }
        }
      },
      child: Center(
        child: Container(
          width: 580,
          margin: const EdgeInsets.symmetric(horizontal: 20),
          decoration: BoxDecoration(
            color: NixColors.surfaceDock,
            borderRadius: BorderRadius.circular(NixTokens.radiusXs),
            border: Border.all(color: NixColors.surfaceBorderStrong, width: 1.5),
            boxShadow: const [
              BoxShadow(
                color: Color(0xBB000000),
                blurRadius: 32,
                spreadRadius: 8,
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Search Header
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: NixColors.surfaceElevated,
                  border: Border(
                    bottom: BorderSide(color: NixColors.surfaceBorder),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(Icons.search, size: 18, color: NixColors.accentPrimary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        focusNode: _focusNode,
                        style: TextStyle(
                          color: NixColors.textPrimary,
                          fontSize: 14,
                          fontFamily: 'monospace',
                        ),
                        decoration: InputDecoration(
                          hintText: 'Type a command, workspace name or shortcut...',
                          hintStyle: TextStyle(
                            color: NixColors.textMuted,
                            fontSize: 13,
                            fontFamily: 'monospace',
                          ),
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: EdgeInsets.zero,
                        ),
                        onChanged: (val) {
                          setState(() {
                            _query = val;
                            _selectedIndex = 0;
                          });
                        },
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: NixColors.surfaceDock,
                        borderRadius: BorderRadius.circular(3),
                        border: Border.all(color: NixColors.surfaceBorder),
                      ),
                      child: Text(
                        'ESC to exit',
                        style: TextStyle(
                          color: NixColors.textMuted,
                          fontSize: 9,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Commands List
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 360),
                child: filtered.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(24),
                        child: Center(
                          child: Text(
                            'No matching commands found.',
                            style: TextStyle(
                              color: NixColors.textMuted,
                              fontFamily: 'monospace',
                              fontSize: 12,
                            ),
                          ),
                        ),
                      )
                    : ListView.builder(
                        shrinkWrap: true,
                        itemCount: filtered.length,
                        itemBuilder: (context, idx) {
                          final item = filtered[idx];
                          final isSelected = idx == safeIndex;
                          return InkWell(
                            onTap: item.onSelect,
                            child: Container(
                              color: isSelected
                                  ? NixColors.surfaceActive
                                  : Colors.transparent,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 10,
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    item.icon,
                                    size: 16,
                                    color: isSelected
                                        ? NixColors.accentPrimary
                                        : NixColors.textSecondary,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item.title,
                                          style: TextStyle(
                                            color: isSelected
                                                ? NixColors.accentPrimary
                                                : NixColors.textPrimary,
                                            fontSize: 13,
                                            fontFamily: 'monospace',
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        Text(
                                          item.subtitle,
                                          style: TextStyle(
                                            color: NixColors.textMuted,
                                            fontSize: 10,
                                            fontFamily: 'monospace',
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: NixColors.surfaceElevated,
                                      borderRadius: BorderRadius.circular(3),
                                      border: Border.all(
                                        color: isSelected
                                            ? NixColors.accentPrimary.withValues(alpha: 0.4)
                                            : NixColors.surfaceBorder,
                                      ),
                                    ),
                                    child: Text(
                                      item.shortcut,
                                      style: TextStyle(
                                        color: isSelected
                                            ? NixColors.accentPrimary
                                            : NixColors.textMuted,
                                        fontSize: 10,
                                        fontFamily: 'monospace',
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),

              // Bottom Status Bar
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: NixColors.surfaceElevated,
                  border: Border(
                    top: BorderSide(color: NixColors.surfaceBorder),
                  ),
                ),
                child: Row(
                  children: [
                    Text(
                      '↑↓ or Ctrl+J/K to navigate · Enter to select · Esc to close',
                      style: TextStyle(
                        color: NixColors.textMuted,
                        fontSize: 10,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
