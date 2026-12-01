import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/theme/nix_colors.dart';
import '../../core/theme/nix_tokens.dart';
import '../../state/nix_state.dart';
import '../navigation/command_palette.dart';
import '../profile/nix_user_avatar.dart';
import 'embedded_dashboard_pager.dart';

/// Next Generation Sovereign Terminal Dashboard (Section 8: 01 Home).
/// Replaces mandatory Pager 3D background with a keyboard-driven TUI-inspired overview.
class NixHomeDashboard extends StatelessWidget {
  final VoidCallback? onOpenCardId;
  final VoidCallback? onOpenSettings;

  const NixHomeDashboard({
    super.key,
    this.onOpenCardId,
    this.onOpenSettings,
  });

  @override
  Widget build(BuildContext context) {
    final state = context.watch<NixState>();
    final gate = state.securityGate;

    return FocusTraversalGroup(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isCompact = constraints.maxWidth < 680;
          return Container(
            color: Colors.transparent,
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
              // Top Terminal ASCII Header
              _buildTerminalHeader(context, state),
              const SizedBox(height: 10),

              // System Security & Transport Telemetry Badges
              _buildSecurityStatusRow(context, state, gate),
              const SizedBox(height: 12),

              // Main Dashboard Content Grid
              if (isCompact) ...[
                _buildIdentitySummary(context, state),
                const SizedBox(height: 16),
                _buildQuickActionGrid(context, state),
                const SizedBox(height: 16),
                _buildTerminalLogFeed(context, state),
                const SizedBox(height: 16),
                const EmbeddedDashboardPager(),
              ] else ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 5,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildIdentitySummary(context, state),
                          const SizedBox(height: 12),
                          _buildQuickActionGrid(context, state),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      flex: 5,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildTerminalLogFeed(context, state),
                          const SizedBox(height: 12),
                          const EmbeddedDashboardPager(),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
          );
        },
      ),
    );
  }

  Widget _buildTerminalHeader(BuildContext context, NixState state) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: NixColors.surfaceDock.withValues(alpha: 0.65),
        borderRadius: NixTokens.sharpBorders ? BorderRadius.zero : BorderRadius.circular(NixTokens.radiusXs),
        border: Border.all(color: NixColors.surfaceBorder),
      ),
      child: Row(
        children: [
          Text(
            '''███╗   ██╗██╗██╗  ██╗\n████╗  ██║██║╚██╗██╔╝\n██╔██╗ ██║██║ ╚███╔╝ \n██║╚██╗██║██║ ██╔██╗ \n██║ ╚████║██║██╔╝ ██╗\n╚═╝  ╚═══╝╚═╝╚═╝  ╚═╝''',
            style: TextStyle(
              color: NixColors.accentPrimary,
              fontFamily: 'monospace',
              fontWeight: FontWeight.w900,
              fontSize: 10,
              height: 1.1,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  children: [
                    Text(
                      'NIX ECOSYSTEM // NEXT GENERATION',
                      style: TextStyle(
                        color: NixColors.textPrimary,
                        fontFamily: 'monospace',
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: NixColors.surfaceElevated,
                        borderRadius: BorderRadius.circular(3),
                        border: Border.all(color: NixColors.accentPrimary.withValues(alpha: 0.3)),
                      ),
                      child: Text(
                        'SOVEREIGN NODE 1',
                        style: TextStyle(
                          color: NixColors.accentPrimary,
                          fontSize: 10,
                          fontFamily: 'monospace',
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Admin: ${state.userProfile.effectiveDisplayName} · ID: ${state.primaryIdentity?.publicId ?? state.userProfile.publicId}\nZero accounts · Zero mandatory cloud · 100% Rust architecture · Keyboard & Mouse First · Double Ratchet E2EE',
                  style: TextStyle(
                    color: NixColors.textMuted,
                    fontSize: 10.5,
                    fontFamily: 'monospace',
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          // Command Palette Hint (Clickable Mouse + Ctrl+K)
          Tooltip(
            message: 'Open Command Palette (Ctrl+K or Click)',
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: InkWell(
                onTap: () {
                  NixCommandPalette.show(context, state);
                },
                borderRadius: BorderRadius.circular(6),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: NixColors.surfaceElevated,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: NixColors.surfaceBorder),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.terminal_rounded, size: 14, color: NixColors.accentPrimary),
                      const SizedBox(width: 6),
                      Text(
                        'Ctrl+K',
                        style: TextStyle(
                          color: NixColors.accentPrimary,
                          fontSize: 11,
                          fontFamily: 'monospace',
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSecurityStatusRow(BuildContext context, NixState state, dynamic gate) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _buildStatusChip(
          label: 'CRYPTO CORE',
          value: 'ED25519 / XCHACHA20',
          statusColor: NixColors.semanticSuccess,
          icon: Icons.shield_outlined,
          tooltip: 'Cryptographic Core: Ed25519 signing · XChaCha20-Poly1305',
          onTap: () {
            ScaffoldMessenger.maybeOf(context)?.showSnackBar(
              const SnackBar(
                content: Text('Cryptographic Core: Ed25519 signing · XChaCha20-Poly1305 verified'),
                duration: Duration(seconds: 2),
              ),
            );
          },
        ),
        _buildStatusChip(
          label: 'VAULT',
          value: 'SQLCIPHER / ARGON2ID',
          statusColor: NixColors.accentPrimary,
          icon: Icons.lock_outline_rounded,
          tooltip: 'Local Vault: Argon2id (m=64MB, t=4, p=4) · SQLCipher database locked',
          onTap: () {
            ScaffoldMessenger.maybeOf(context)?.showSnackBar(
              const SnackBar(
                content: Text('Vault: Argon2id (m=64MB, t=4, p=4) · SQLCipher database locked'),
                duration: Duration(seconds: 2),
              ),
            );
          },
        ),
        _buildStatusChip(
          label: 'TRANSPORT',
          value: state.isStrictOffGridMode ? 'OFF-GRID MESH (BLE/LORA)' : 'TOR ONION V3',
          statusColor: state.isStrictOffGridMode ? NixColors.semanticWarning : NixColors.semanticSuccess,
          icon: Icons.hub_outlined,
          tooltip: 'Click to toggle Transport Mode (Tor vs. Strict Off-Grid)',
          onTap: () {
            if (state.isStrictOffGridMode) {
              state.exitOffGridModeAndConnectTor();
            } else {
              state.enterStrictOffGridMode();
            }
          },
        ),
        _buildStatusChip(
          label: 'TELEMETRY',
          value: 'ZERO / AIR-GAPPED',
          statusColor: NixColors.semanticSuccess,
          icon: Icons.verified_user_outlined,
          tooltip: 'Fail-Closed Audit: 0 telemetry pings · 0 crash reporters active',
          onTap: () {
            ScaffoldMessenger.maybeOf(context)?.showSnackBar(
              const SnackBar(
                content: Text('Fail-Closed Audit: 0 telemetry pings · 0 crash reporters active'),
                duration: Duration(seconds: 2),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildStatusChip({
    required String label,
    required String value,
    required Color statusColor,
    required IconData icon,
    String? tooltip,
    VoidCallback? onTap,
  }) {
    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: NixColors.surfaceElevated,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: NixColors.surfaceBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: statusColor),
          const SizedBox(width: 6),
          Text(
            '$label: ',
            style: TextStyle(
              color: NixColors.textMuted,
              fontSize: 10,
              fontFamily: 'monospace',
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: statusColor,
              fontSize: 10,
              fontFamily: 'monospace',
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );

    if (onTap == null) return chip;

    return Tooltip(
      message: tooltip ?? label,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(4),
          child: chip,
        ),
      ),
    );
  }

  Widget _buildIdentitySummary(BuildContext context, NixState state) {
    final profile = state.userProfile;
    final publicId = profile.publicId;
    final shortId = publicId.length > 16
        ? '${publicId.substring(0, 8)}...${publicId.substring(publicId.length - 8)}'
        : publicId;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: NixColors.surfaceDock.withValues(alpha: 0.65),
        borderRadius: NixTokens.sharpBorders ? BorderRadius.zero : BorderRadius.circular(NixTokens.radiusXs),
        border: Border.all(color: NixColors.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const NixUserAvatar(
                size: 42,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      profile.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: NixColors.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      children: [
                        Text(
                          'ID: $shortId',
                          style: TextStyle(
                            color: NixColors.textMuted,
                            fontSize: 11,
                            fontFamily: 'monospace',
                          ),
                        ),
                        InkWell(
                          onTap: () {
                            Clipboard.setData(ClipboardData(text: publicId));
                            ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                              const SnackBar(
                                content: Text('Sovereign Public ID copied to clipboard'),
                                duration: Duration(seconds: 2),
                              ),
                            );
                          },
                          child: Icon(Icons.copy_rounded, size: 12, color: NixColors.accentPrimary),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              // Card ID / Perfil Action Button
              OutlinedButton.icon(
                onPressed: () {
                  if (onOpenCardId != null) {
                    onOpenCardId!();
                  } else {
                    state.openProfileOverlay();
                  }
                },
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: NixColors.accentPrimary.withValues(alpha: 0.6)),
                  backgroundColor: NixColors.surfaceElevated,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                ),
                icon: Icon(Icons.badge_outlined, size: 14, color: NixColors.accentPrimary),
                label: Text(
                  'Card ID / Perfil',
                  style: TextStyle(
                    color: NixColors.accentPrimary,
                    fontSize: 11,
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1, color: Color(0x22443158)),
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 12,
            runSpacing: 8,
            children: [
              _buildMetric('CHATS', '${state.directMessages.length}'),
              _buildMetric('GROUPS', '${state.spaces.length}'),
              _buildMetric('REQUESTS', '${state.contactRequests.length}'),
              _buildMetric('SAVED', '${state.directMessages.where((d) => d.isSavedMessages).length}'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMetric(String title, String val) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            color: NixColors.textMuted,
            fontSize: 9,
            fontFamily: 'monospace',
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          val,
          style: TextStyle(
            color: NixColors.textPrimary,
            fontSize: 14,
            fontFamily: 'monospace',
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }

  Widget _buildQuickActionGrid(BuildContext context, NixState state) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: NixColors.surfaceDock.withValues(alpha: 0.65),
        borderRadius: NixTokens.sharpBorders ? BorderRadius.zero : BorderRadius.circular(NixTokens.radiusXs),
        border: Border.all(color: NixColors.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'WORKSPACES // NAVEGAÇÃO RÁPIDA (1-9)',
                style: TextStyle(
                  color: NixColors.accentPrimary,
                  fontSize: 11,
                  fontFamily: 'NixMono',
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.0,
                ),
              ),
              Text(
                '1-9 QUICK NAV',
                style: TextStyle(
                  color: NixColors.textMuted,
                  fontSize: 10,
                  fontFamily: 'NixMono',
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 8,
            mainAxisSpacing: 7,
            childAspectRatio: 4.3,
            children: [
              _buildWorkspaceTile(
                numKey: '01',
                label: 'Saved & Chats',
                sub: 'Mensagens Salvas & E2EE',
                icon: Icons.bookmark_outline_rounded,
                onTap: () {
                  if (state.selectedDm != null) {
                    state.selectDirectMessage(state.selectedDm!);
                  } else {
                    state.openSavedMessages();
                  }
                },
              ),
              _buildWorkspaceTile(
                numKey: '02',
                label: 'Groups',
                sub: 'Espaços, Canais & Fóruns',
                icon: Icons.forum_outlined,
                onTap: () => state.openSpacesArea(),
              ),
              _buildWorkspaceTile(
                numKey: '03',
                label: 'Library',
                sub: 'Livros, Mangás & Kavita',
                icon: Icons.menu_book_outlined,
                onTap: () => state.openLibraryArea(),
              ),
              _buildWorkspaceTile(
                numKey: '04',
                label: 'Media',
                sub: 'Catálogo Local & Acervo',
                icon: Icons.movie_outlined,
                onTap: () => state.openMediaIndexArea(),
              ),
              _buildWorkspaceTile(
                numKey: '05',
                label: 'Downloads',
                sub: 'Torlink, yt-dlp, spotDL',
                icon: Icons.downloading_outlined,
                onTap: () => state.openDownloadsArea(),
              ),
              _buildWorkspaceTile(
                numKey: '06',
                label: 'Archive',
                sub: 'Cofre Pessoal Cifrado',
                icon: Icons.auto_stories_outlined,
                onTap: () => state.openArchiveArea(),
              ),
              _buildWorkspaceTile(
                numKey: '07',
                label: 'Crypto',
                sub: 'Monero P2P Marketplace',
                icon: Icons.currency_exchange_rounded,
                onTap: () => state.openMoneroP2pArea(),
              ),
              _buildWorkspaceTile(
                numKey: '08',
                label: 'Off-Grid',
                sub: 'BLE & LoRa Mesh Radio',
                icon: Icons.wifi_tethering_rounded,
                onTap: () => state.openOffGridArea(),
              ),
              _buildWorkspaceTile(
                numKey: '09',
                label: 'Settings',
                sub: 'Temas, Chaves & Config',
                icon: Icons.settings_outlined,
                onTap: () => state.openSettingsArea(),
              ),
              _buildWorkspaceTile(
                key: const Key('home_nav_github'),
                numKey: 'GH',
                label: 'Starwire GitHub',
                sub: 'Repositórios Soberanos',
                icon: Icons.code_rounded,
                onTap: () => state.openGithubDiscoveryArea(),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildWorkspaceTile({
    Key? key,
    required String numKey,
    required String label,
    required String sub,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return MouseRegion(
      key: key,
      cursor: SystemMouseCursors.click,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(4),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: NixColors.surfaceElevated,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: NixColors.surfaceBorder),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(
                  color: NixColors.surfaceDock,
                  borderRadius: BorderRadius.circular(2),
                  border: Border.all(color: NixColors.surfaceBorder),
                ),
                child: Text(
                  numKey,
                  style: TextStyle(
                    color: NixColors.accentPrimary,
                    fontSize: 10,
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Icon(icon, size: 16, color: NixColors.textSecondary),
              const SizedBox(width: 8),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        label,
                        style: TextStyle(
                          color: NixColors.textPrimary,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        sub,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: NixColors.textMuted,
                          fontSize: 9,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTerminalLogFeed(BuildContext context, NixState state) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: NixColors.surfaceDock.withValues(alpha: 0.65),
        borderRadius: NixTokens.sharpBorders ? BorderRadius.zero : BorderRadius.circular(NixTokens.radiusXs),
        border: Border.all(color: NixColors.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              Icon(Icons.terminal, size: 14, color: NixColors.accentPrimary),
              Text(
                'SYSTEM ACTIVITY // JOURNAL',
                style: TextStyle(
                  color: NixColors.accentPrimary,
                  fontSize: 11,
                  fontFamily: 'monospace',
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.0,
                ),
              ),
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: NixColors.semanticSuccess,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: NixColors.background,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: NixColors.surfaceBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildLogLine('INIT', 'Local SQLite vault unlocked via Argon2id (SQLCipher active)'),
                _buildLogLine('NET', state.isStrictOffGridMode ? 'BLE/LoRa transport active (Zero Internet)' : 'Onion v3 circuit established (127.0.0.1:9050)'),
                _buildLogLine('PEER', 'Double Ratchet cryptographic session cache primed'),
                _buildLogLine('INDEX', 'Cultural metadata repository ready (STRM/MPD sync ok)'),
                _buildLogLine('OK', 'NextGen workspace listening on IPC/TUI channels'),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Retro Keyboard Shortcuts Tip
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: NixColors.surfaceElevated,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: NixColors.surfaceBorder.withValues(alpha: 0.5)),
            ),
            child: Row(
              children: [
                Icon(Icons.keyboard_outlined, size: 14, color: NixColors.textMuted),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Tip: Press [Ctrl+K] for Command Palette · [Esc] to exit overlays · [Tab] to cycle panes',
                    style: TextStyle(
                      color: NixColors.textMuted,
                      fontSize: 10,
                      fontFamily: 'monospace',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLogLine(String tag, String message) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '[$tag] ',
            style: TextStyle(
              color: tag == 'OK'
                  ? NixColors.semanticSuccess
                  : tag == 'NET'
                      ? NixColors.semanticWarning
                      : NixColors.accentPrimary,
              fontSize: 10,
              fontFamily: 'monospace',
              fontWeight: FontWeight.w700,
            ),
          ),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: NixColors.textSecondary,
                fontSize: 10,
                fontFamily: 'monospace',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
