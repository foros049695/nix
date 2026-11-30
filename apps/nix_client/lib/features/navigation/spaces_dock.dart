import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/models/direct_message.dart';
import '../../core/theme.dart';
import '../../core/theme/nix_colors.dart';
import '../../core/theme/nix_tokens.dart';
import '../../core/theme/nix_palette.dart';
import '../../state/nix_state.dart';
import '../dialogs/create_space_dialog.dart';
import '../offline/share_app_offline_dialog.dart';
import '../profile/nix_user_avatar.dart';
import 'btop_help_modal.dart';

/// Área 1 — Painel Vertical Unificado de Workspaces (01 a 10) & Ações Rápidas.
/// Estética HUD CLI/TUI retrofuturista, AMOLED, monoespaçada preta e roxa.
class SpacesDock extends StatelessWidget {
  final double? width;

  const SpacesDock({super.key, this.width});

  @override
  Widget build(BuildContext context) {
    final nixState = context.watch<NixState>();
    final effectiveWidth = width ?? nixState.dockWidth;
    final isCompact = effectiveWidth < 90;

    final totalUnreadSpaces =
        nixState.spaces.fold<int>(0, (sum, s) => sum + s.unreadCount);
    final totalUnreadDms =
        nixState.directMessages.fold<int>(0, (sum, d) => sum + d.unreadCount);

    final area = nixState.activeArea;
    final isHome = area == NixActiveArea.homePrivate &&
        nixState.homeSubTab == HomeSubTab.dashboard;
    final isChats = area == NixActiveArea.homePrivate &&
        nixState.homeSubTab != HomeSubTab.dashboard;

    return Material(
      color: Colors.transparent,
      child: Container(
        width: effectiveWidth,
        decoration: BoxDecoration(
          color: Colors.transparent,
          border: Border(right: BorderSide(color: NixColors.surfaceBorder.withValues(alpha: 0.5))),
        ),
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 8),

          // 1. Logo / Perfil / Card ID Trigger
          Center(
            child: _NixBrandProfileTrigger(
              isOverlayOpen: nixState.isProfileOverlayOpen,
              onTap: () => nixState.openProfileOverlay(),
            ),
          ),
          const SizedBox(height: 10),

          // 2. Header TUI
          if (!isCompact)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: Text(
                'WORKSPACES (1-0)',
                style: TextStyle(
                  color: NixColors.accentPrimary,
                  fontFamily: 'monospace',
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.2,
                ),
              ),
            ),
          const SizedBox(height: 2),

          // 3. Lista dos 10 Workspaces
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              children: [
                _buildWorkspaceItem(
                  context: context,
                  key: const Key('workspace_tab_home'),
                  code: '01',
                  name: 'Home',
                  icon: Icons.dashboard_outlined,
                  activeIcon: Icons.dashboard_rounded,
                  isSelected: isHome,
                  isCompact: isCompact,
                  onTap: () => nixState.openHomePrivateArea(resetToDashboard: true),
                ),
                _buildWorkspaceItem(
                  context: context,
                  key: const Key('workspace_tab_chats'),
                  secondaryKey: const Key('dock_home_private_button'),
                  code: '02',
                  name: 'Chats',
                  icon: Icons.chat_bubble_outline_rounded,
                  activeIcon: Icons.chat_bubble_rounded,
                  unreadCount: totalUnreadDms + nixState.contactRequests.length,
                  isSelected: isChats,
                  isCompact: isCompact,
                  onTap: () => nixState.openHomePrivateArea(),
                ),
                _buildWorkspaceItem(
                  context: context,
                  key: const Key('workspace_tab_spaces'),
                  secondaryKey: const Key('folder_tab_all'),
                  code: '03',
                  name: 'Groups',
                  icon: Icons.forum_outlined,
                  activeIcon: Icons.forum_rounded,
                  unreadCount: totalUnreadSpaces,
                  isSelected: area == NixActiveArea.spaces,
                  isCompact: isCompact,
                  onTap: () => nixState.openSpacesArea(),
                ),
                _buildWorkspaceItem(
                  context: context,
                  key: const Key('workspace_tab_library'),
                  code: '04',
                  name: 'Library',
                  icon: Icons.local_library_outlined,
                  activeIcon: Icons.local_library_rounded,
                  isSelected: area == NixActiveArea.library,
                  isCompact: isCompact,
                  onTap: () => nixState.openLibraryArea(),
                ),
                _buildWorkspaceItem(
                  context: context,
                  key: const Key('workspace_tab_media'),
                  code: '05',
                  name: 'Media',
                  icon: Icons.queue_music_outlined,
                  activeIcon: Icons.queue_music_rounded,
                  isSelected: area == NixActiveArea.mediaIndex,
                  isCompact: isCompact,
                  onTap: () => nixState.openMediaIndexArea(),
                ),
                _buildWorkspaceItem(
                  context: context,
                  key: const Key('workspace_tab_downloads'),
                  code: '06',
                  name: 'Downloads',
                  icon: Icons.downloading_outlined,
                  activeIcon: Icons.downloading_rounded,
                  isSelected: area == NixActiveArea.downloads,
                  isCompact: isCompact,
                  onTap: () => nixState.openDownloadsArea(),
                ),
                _buildWorkspaceItem(
                  context: context,
                  key: const Key('workspace_tab_archive'),
                  code: '07',
                  name: 'Archive',
                  icon: Icons.shield_outlined,
                  activeIcon: Icons.shield_rounded,
                  isSelected: area == NixActiveArea.archive,
                  isCompact: isCompact,
                  onTap: () => nixState.openArchiveArea(),
                ),
                _buildWorkspaceItem(
                  context: context,
                  key: const Key('workspace_tab_crypto'),
                  secondaryKey: const Key('workspace_tab_market'),
                  code: '08',
                  name: 'Crypto',
                  icon: Icons.currency_exchange_rounded,
                  activeIcon: Icons.currency_exchange_rounded,
                  isSelected: area == NixActiveArea.moneroP2p,
                  isCompact: isCompact,
                  onTap: () => nixState.openMoneroP2pArea(),
                ),
                _buildWorkspaceItem(
                  context: context,
                  key: const Key('workspace_tab_offGrid'),
                  code: '09',
                  name: 'Off-grid',
                  icon: Icons.sensors_outlined,
                  activeIcon: Icons.sensors_rounded,
                  isSelected: area == NixActiveArea.offGrid,
                  isCompact: isCompact,
                  onTap: () => nixState.openOffGridArea(),
                ),
                _buildWorkspaceItem(
                  context: context,
                  key: const Key('workspace_tab_settings'),
                  code: '10',
                  name: 'Settings',
                  icon: Icons.settings_outlined,
                  activeIcon: Icons.settings_rounded,
                  isSelected: area == NixActiveArea.settings,
                  isCompact: isCompact,
                  onTap: () => nixState.openSettingsArea(),
                ),

                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Divider(color: NixColors.surfaceBorder, height: 1),
                ),
                const SizedBox(height: 8),

                // Seção Ações Rápidas (Ajuda BTOP, Matrix Rain, Tema, Bloquear)
                if (!isCompact)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    child: Text(
                      'AÇÕES RÁPIDAS',
                      style: TextStyle(
                        color: NixColors.textMuted,
                        fontFamily: 'monospace',
                        fontSize: 9.5,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.1,
                      ),
                    ),
                  ),

                _buildQuickActionItem(
                  context: context,
                  key: const Key('quick_action_help'),
                  shortcut: '[?]',
                  label: 'Ajuda (Shift+?)',
                  icon: Icons.help_outline_rounded,
                  isCompact: isCompact,
                  onTap: () => BtopHelpModal.show(context),
                ),
                _buildQuickActionItem(
                  context: context,
                  key: const Key('quick_action_matrix_rain'),
                  shortcut: '[w]',
                  label: nixState.matrixRainEnabled ? 'Wall: Matrix [ON]' : 'Wall: MatrixRain',
                  icon: Icons.grain_rounded,
                  isActive: nixState.matrixRainEnabled,
                  isCompact: isCompact,
                  onTap: () => nixState.toggleMatrixRain(),
                ),
                _buildQuickActionItem(
                  context: context,
                  key: const Key('quick_action_theme'),
                  shortcut: '[t]',
                  label: 'Tema: ${nixState.currentPalette.name}',
                  icon: Icons.palette_outlined,
                  isCompact: isCompact,
                  onTap: () {
                    // Alterna ciclicamente entre Violet, Terminal, Amber, Blue
                    final next = switch (nixState.currentPalette.type) {
                      NixPaletteType.violet => NixPaletteType.terminal,
                      NixPaletteType.terminal => NixPaletteType.amber,
                      NixPaletteType.amber => NixPaletteType.blue,
                      _ => NixPaletteType.violet,
                    };
                    nixState.updatePalette(next);
                  },
                ),
                _buildQuickActionItem(
                  context: context,
                  key: const Key('dock_share_offline_button'),
                  shortcut: '[s]',
                  label: 'Share Offline',
                  icon: Icons.wifi_tethering_rounded,
                  isCompact: isCompact,
                  onTap: () {
                    showDialog(
                      context: context,
                      builder: (_) => const ShareAppOfflineDialog(),
                    );
                  },
                ),
                _buildQuickActionItem(
                  context: context,
                  key: const Key('dock_explore_button'),
                  shortcut: '[e]',
                  label: 'Explorar',
                  icon: Icons.explore_outlined,
                  isCompact: isCompact,
                  onTap: () => nixState.openExploreArea(),
                ),
                _buildQuickActionItem(
                  context: context,
                  key: const Key('dock_add_space_button'),
                  shortcut: '[+]',
                  label: 'Novo Espaço',
                  icon: Icons.add_circle_outline_rounded,
                  isCompact: isCompact,
                  onTap: () {
                    showDialog(
                      context: context,
                      builder: (_) => const CreateSpaceDialog(),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
      ),
    );
  }

  Widget _buildWorkspaceItem({
    required BuildContext context,
    required Key key,
    Key? secondaryKey,
    required String code,
    required String name,
    required IconData icon,
    required IconData activeIcon,
    int unreadCount = 0,
    required bool isSelected,
    required bool isCompact,
    required VoidCallback onTap,
  }) {
    final accent = context.accentColor;
    final accentText = context.accentTextColor;

    Widget child = MouseRegion(
      cursor: SystemMouseCursors.click,
      child: InkWell(
        key: key,
        onTap: onTap,
        borderRadius: BorderRadius.circular(4),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          margin: const EdgeInsets.symmetric(vertical: 2),
          padding: EdgeInsets.symmetric(
            horizontal: isCompact ? 6 : 10,
            vertical: 7,
          ),
          decoration: BoxDecoration(
            color: isSelected
                ? accent.withValues(alpha: 0.22)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(
              color: isSelected
                  ? accent.withValues(alpha: 0.8)
                  : Colors.transparent,
              width: 1.0,
            ),
          ),
          child: Row(
            children: [
              // Código monoespaçado (01, 02, etc.)
              Text(
                code,
                style: TextStyle(
                  color: isSelected ? accentText : NixColors.textMuted,
                  fontFamily: 'monospace',
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(width: 8),

              Icon(
                isSelected ? activeIcon : icon,
                size: 16,
                color: isSelected ? accentText : NixColors.iconSecondary,
              ),

              if (!isCompact) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isSelected ? NixColors.textPrimary : NixColors.textSecondary,
                      fontFamily: 'monospace',
                      fontSize: 11.5,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                    ),
                  ),
                ),
              ],

              if (unreadCount > 0) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(
                    color: NixColors.accentCyan,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    unreadCount > 99 ? '99+' : '$unreadCount',
                    style: const TextStyle(
                      color: Colors.black,
                      fontFamily: 'monospace',
                      fontSize: 9.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );

    if (secondaryKey != null) {
      // Envolve com chave secundária invisível para manter retrocompatibilidade com testes existentes
      child = KeyedSubtree(key: secondaryKey, child: child);
    }

    return child;
  }

  Widget _buildQuickActionItem({
    required BuildContext context,
    required Key key,
    required String shortcut,
    required String label,
    required IconData icon,
    bool isActive = false,
    required bool isCompact,
    required VoidCallback onTap,
  }) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: InkWell(
        key: key,
        onTap: onTap,
        borderRadius: BorderRadius.circular(3),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: isCompact ? 6 : 8,
            vertical: 4,
          ),
          child: Row(
            children: [
              Text(
                shortcut,
                style: TextStyle(
                  color: isActive ? NixColors.accentGreen : NixColors.accentPrimary,
                  fontFamily: 'monospace',
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (!isCompact) ...[
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isActive ? NixColors.accentGreen : NixColors.textMuted,
                      fontFamily: 'monospace',
                      fontSize: 10,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _NixBrandProfileTrigger extends StatefulWidget {
  final bool isOverlayOpen;
  final VoidCallback onTap;

  const _NixBrandProfileTrigger({
    required this.isOverlayOpen,
    required this.onTap,
  });

  @override
  State<_NixBrandProfileTrigger> createState() =>
      _NixBrandProfileTriggerState();
}

class _NixBrandProfileTriggerState extends State<_NixBrandProfileTrigger> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final nixState = context.watch<NixState>();
    final accent = context.accentColor;
    final shape = nixState.settings.avatarFrameShape;
    final isSquare = shape == 'square' ||
        nixState.settings.roundedSquareAvatar ||
        nixState.settings.avatarFrameStyle == 'roundedSquare';
    final cornerRadiusRatio =
        (nixState.settings.avatarCornerRadius / 36.0).clamp(0.0, 0.5);
    final dockBorderRadius =
        isSquare ? BorderRadius.circular(48 * cornerRadiusRatio) : null;

    return Tooltip(
      message: 'Nix ID & Perfil Soberano',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          key: const Key('nix_brand_profile_trigger'),
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: NixTokens.motionFast,
            width: 44,
            height: 44,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: NixColors.surfaceCard,
              shape: isSquare ? BoxShape.rectangle : BoxShape.circle,
              borderRadius: dockBorderRadius,
              border: Border.all(
                color: widget.isOverlayOpen || _hovered
                    ? accent
                    : NixColors.surfaceBorderStrong,
                width: widget.isOverlayOpen || _hovered ? 1.8 : 1.1,
              ),
              boxShadow: widget.isOverlayOpen || _hovered
                  ? [
                      BoxShadow(
                        color: context.glowColor,
                        blurRadius: 10,
                      ),
                    ]
                  : null,
            ),
            child: const NixUserAvatar(
              size: 38,
              showBorder: false,
            ),
          ),
        ),
      ),
    );
  }
}
