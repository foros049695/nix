import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/models/direct_message.dart';
import '../../core/models/pager_appearance.dart';
import '../../core/theme/nix_colors.dart';
import '../../core/theme/nix_tokens.dart';
import '../../state/nix_state.dart';
import '../media/lastwave_music_player_screen.dart';
import '../profile/nix_user_avatar.dart';
import '../profile/pager_appearance_dialog.dart';
import '../profile/pager_housing.dart';
import '../profile/pager_playlist_dialog.dart';
import '../profile/pager_wallpaper_layer.dart';
import '../profile/profile_avatar_editor.dart';
import '../profile/qr_code_painter.dart';

/// Pager 3D Pixel-Art Interativo integrado ao Dashboard da Home (abaixo de System Activity / Journal).
/// Reaproveita integralmente [PagerHousing], carcaça renderizada, botões físicos,
/// navegação entre ambientes, Card ID, personalização local e player de áudio.
class EmbeddedDashboardPager extends StatefulWidget {
  const EmbeddedDashboardPager({super.key});

  @override
  State<EmbeddedDashboardPager> createState() => _EmbeddedDashboardPagerState();
}

class _EmbeddedDashboardPagerState extends State<EmbeddedDashboardPager> {
  static const _pageTitles = <String>[
    '01 // CARD ID',
    '02 // AMBIENTES',
    '03 // SINAL & ÁUDIO',
    '04 // PERSONALIZAR',
  ];

  final PageController _pageController = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _goToPage(int target, bool reducedMotion) {
    final next = (target % _pageTitles.length + _pageTitles.length) % _pageTitles.length;
    if (!_pageController.hasClients) return;
    if (reducedMotion) {
      _pageController.jumpToPage(next);
    } else {
      _pageController.animateToPage(
        next,
        duration: NixTokens.motionMedium,
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _openPagerQuickMenu(BuildContext context, NixState state) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: NixColors.surfaceElevatedHigh,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: NixTokens.sharpBorders ? Radius.zero : const Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Row(
                  children: [
                    Icon(Icons.memory_rounded, size: 18, color: NixColors.accentPrimary),
                    const SizedBox(width: 8),
                    Text(
                      'MENU DO PAGER // ACESSO RÁPIDO',
                      style: NixTokens.monoCode(size: 12, color: NixColors.textPrimary)
                          .copyWith(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: NixColors.surfaceBorder),
              ListTile(
                dense: true,
                leading: const Icon(Icons.badge_outlined),
                title: const Text('Abrir Card ID & Perfil Completo'),
                onTap: () => Navigator.pop(ctx, 'card_id'),
              ),
              ListTile(
                dense: true,
                leading: const Icon(Icons.palette_outlined),
                title: const Text('Personalizar Cores da Carcaça & LCD'),
                onTap: () => Navigator.pop(ctx, 'appearance'),
              ),
              ListTile(
                dense: true,
                leading: const Icon(Icons.face_retouching_natural_rounded),
                title: const Text('Editar Foto / Avatar do Perfil'),
                onTap: () => Navigator.pop(ctx, 'avatar'),
              ),
              ListTile(
                dense: true,
                leading: const Icon(Icons.queue_music_rounded),
                title: const Text('Playlist Musical do Pager'),
                onTap: () => Navigator.pop(ctx, 'playlist'),
              ),
              ListTile(
                dense: true,
                leading: const Icon(Icons.settings_outlined),
                title: const Text('Configurações do Nix'),
                onTap: () => Navigator.pop(ctx, 'settings'),
              ),
            ],
          ),
        ),
      ),
    );
    if (!context.mounted || choice == null) return;
    switch (choice) {
      case 'card_id':
        state.selectHomeSubTab(HomeSubTab.cardId);
      case 'appearance':
        await showPagerAppearance(context);
      case 'avatar':
        showProfileAvatarEditor(context, state);
      case 'playlist':
        final pl = state.pagerPlaylist;
        if (pl != null) {
          await showDialog<void>(
            context: context,
            builder: (_) => PagerPlaylistDialog(
              playlist: pl,
              enableCatalog: true,
            ),
          );
        } else {
          LastWaveMusicPlayerScreen.open(context, state.musicPlayer);
        }
      case 'settings':
        state.openSettingsArea();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<NixState>();
    final reduced = state.settings.reducedMotion || MediaQuery.disableAnimationsOf(context);
    final lcd = state.settings.pagerLcdColor;
    final ink = lcd.inkColor;

    return Container(
      key: const Key('embedded_dashboard_pager'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: NixColors.surfaceDock.withValues(alpha: 0.65),
        borderRadius: NixTokens.sharpBorders
            ? BorderRadius.zero
            : BorderRadius.circular(NixTokens.radiusXs),
        border: Border.all(color: NixColors.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.memory_rounded, size: 15, color: NixColors.accentPrimary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'SOVEREIGN PAGER // ${_pageTitles[_page]}',
                  style: NixTokens.monoCode(size: 11.5, color: NixColors.accentPrimary)
                      .copyWith(fontWeight: FontWeight.w800),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              for (var i = 0; i < _pageTitles.length; i++)
                GestureDetector(
                  onTap: () => _goToPage(i, reduced),
                  child: Container(
                    width: i == _page ? 16 : 7,
                    height: 7,
                    margin: const EdgeInsets.only(left: 4),
                    decoration: BoxDecoration(
                      color: i == _page ? NixColors.accentPrimary : NixColors.surfaceBorderStrong,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, box) {
              return PagerHousing(
                reducedMotion: reduced,
                caseColor: state.settings.pagerCaseColor,
                lcdColor: lcd,
                minDisplayHeight: box.maxWidth < 460 ? 226 : 204,
                wallpaper: state.settings.pagerWallpaperAcrossPages
                    ? PagerWallpaperLayer(state: state, readable: true)
                    : null,
                onPrevious: () => _goToPage(_page - 1, reduced),
                onNext: () => _goToPage(_page + 1, reduced),
                onPlayPause: () => state.musicPlayer.togglePlayPause(),
                onMenu: () => _openPagerQuickMenu(context, state),
                screen: ScrollConfiguration(
                  behavior: ScrollConfiguration.of(context).copyWith(
                    dragDevices: const {
                      PointerDeviceKind.touch,
                      PointerDeviceKind.mouse,
                      PointerDeviceKind.trackpad,
                      PointerDeviceKind.stylus,
                    },
                  ),
                  child: PageView(
                    key: const Key('embedded_pager_pageview'),
                    controller: _pageController,
                    onPageChanged: (idx) => setState(() => _page = idx),
                    children: [
                      _buildIdentityLcd(context, state, ink),
                      _buildLauncherLcd(context, state, ink),
                      _buildStatusAndAudioLcd(context, state, ink),
                      _buildCustomizationLcd(context, state, ink),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _lcdHeader(String title, String pageTag, Color ink) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                color: ink,
                fontFamily: pagerDisplayFont,
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Text(
            pageTag,
            style: TextStyle(
              color: ink.withValues(alpha: 0.72),
              fontFamily: 'NixMono',
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _lcdActionChip({
    Key? key,
    required IconData icon,
    required String label,
    required Color ink,
    required VoidCallback onTap,
  }) {
    return InkWell(
      key: key,
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
        decoration: BoxDecoration(
          border: Border.all(color: ink.withValues(alpha: 0.55)),
          borderRadius: BorderRadius.circular(4),
          color: ink.withValues(alpha: 0.08),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12, color: ink),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                color: ink,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildIdentityLcd(BuildContext context, NixState state, Color ink) {
    final profile = state.userProfile;
    final gate = state.securityGate;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _lcdHeader('CARD ID // ${pagerNetworkLabel(gate).toUpperCase()}', '1/4', ink),
            Row(
              children: [
                NixUserAvatar(
                  size: 40,
                  showBorder: true,
                  onTap: () => showProfileAvatarEditor(context, state),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        profile.effectiveDisplayName,
                        style: TextStyle(
                          color: ink,
                          fontFamily: pagerDisplayFont,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (profile.bio.trim().isNotEmpty)
                        Text(
                          profile.bio.trim(),
                          style: TextStyle(color: ink.withValues(alpha: 0.82), fontSize: 11),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: ink.withValues(alpha: 0.09),
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: ink.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      profile.publicId,
                      style: TextStyle(
                        color: ink,
                        fontFamily: 'NixMono',
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Tooltip(
                    message: 'Copiar ID Público',
                    child: InkWell(
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: profile.publicId));
                        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                          const SnackBar(content: Text('Identificador público copiado.')),
                        );
                      },
                      child: Icon(Icons.copy_rounded, size: 13, color: ink),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _lcdActionChip(
                  icon: Icons.badge_outlined,
                  label: 'Card ID',
                  ink: ink,
                  onTap: () => state.selectHomeSubTab(HomeSubTab.cardId),
                ),
                _lcdActionChip(
                  icon: Icons.qr_code_2_rounded,
                  label: 'QR Code',
                  ink: ink,
                  onTap: () => showDialog<void>(
                    context: context,
                    builder: (_) => QrCodeZoomModal(
                      publicId: profile.publicId,
                      displayName: profile.effectiveDisplayName,
                      qrPayload: 'nix://id/${profile.publicId}',
                    ),
                  ),
                ),
                _lcdActionChip(
                  icon: Icons.settings_outlined,
                  label: 'Ajustes',
                  ink: ink,
                  onTap: state.openSettingsArea,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLauncherLcd(BuildContext context, NixState state, Color ink) {
    final targets = <(IconData, String, VoidCallback)>[
      (Icons.chat_bubble_outline_rounded, 'Salvas', state.openSavedMessages),
      (Icons.forum_outlined, 'Groups', state.openSpacesArea),
      (Icons.local_library_outlined, 'Library', state.openLibraryArea),
      (Icons.movie_outlined, 'Media', state.openMediaIndexArea),
      (Icons.downloading_rounded, 'Torlink', state.openDownloadsArea),
      (Icons.shield_outlined, 'Archive', state.openArchiveArea),
      (Icons.currency_exchange_rounded, 'Crypto', state.openMoneroP2pArea),
      (Icons.sensors_rounded, 'Off-Grid', state.openOffGridArea),
      (Icons.code_rounded, 'GitHub', state.openGithubDiscoveryArea),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _lcdHeader('NAVEGAÇÃO DE AMBIENTES', '2/4', ink),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final (icon, label, action) in targets)
                  _lcdActionChip(
                    icon: icon,
                    label: label,
                    ink: ink,
                    onTap: action,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusAndAudioLcd(BuildContext context, NixState state, Color ink) {
    final gate = state.securityGate;
    return ListenableBuilder(
      listenable: state.musicPlayer,
      builder: (context, _) {
        final player = state.musicPlayer;
        final track = player.currentTrack;
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _lcdHeader('REDE SOBERANA & PLAYER', '3/4', ink),
                Text(
                  'TRANSPORTE: ${pagerNetworkLabel(gate)} · COFRE SQLCIPHER ATIVO',
                  style: TextStyle(
                    color: ink,
                    fontFamily: 'NixMono',
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  track != null
                      ? '♪ ${track.name} — ${track.artist}'
                      : '♪ Player local em espera (LastWave / Playlist)',
                  style: TextStyle(color: ink.withValues(alpha: 0.88), fontSize: 11.5),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _lcdActionChip(
                      icon: player.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                      label: player.isPlaying ? 'Pausar' : 'Tocar',
                      ink: ink,
                      onTap: player.togglePlayPause,
                    ),
                    _lcdActionChip(
                      icon: Icons.queue_music_rounded,
                      label: 'Playlist',
                      ink: ink,
                      onTap: () {
                        final pl = state.pagerPlaylist;
                        if (pl != null) {
                          showDialog<void>(
                            context: context,
                            builder: (_) => PagerPlaylistDialog(
                              playlist: pl,
                              enableCatalog: true,
                            ),
                          );
                        } else {
                          LastWaveMusicPlayerScreen.open(context, player);
                        }
                      },
                    ),
                    _lcdActionChip(
                      icon: Icons.equalizer_rounded,
                      label: 'LastWave',
                      ink: ink,
                      onTap: () => LastWaveMusicPlayerScreen.open(context, player),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCustomizationLcd(BuildContext context, NixState state, Color ink) {
    final s = state.settings;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _lcdHeader('CARCAÇA & VISOR LCD', '4/4', ink),
            Text(
              'Carcaça: ${s.pagerCaseColor.label} · Visor: ${s.pagerLcdColor.label}',
              style: TextStyle(color: ink, fontSize: 11, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 5,
              runSpacing: 5,
              children: [
                for (final c in PagerCaseColor.values)
                  GestureDetector(
                    onTap: () => state.updateSettings(s.copyWith(pagerCaseColor: c)),
                    child: Tooltip(
                      message: 'Carcaça: ${c.label}',
                      child: Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(
                          color: Color(c.rgb),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: s.pagerCaseColor == c ? ink : ink.withValues(alpha: 0.35),
                            width: s.pagerCaseColor == c ? 2.2 : 1,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _lcdActionChip(
                  icon: Icons.color_lens_outlined,
                  label: 'Cores & LCD',
                  ink: ink,
                  onTap: () => showPagerAppearance(context),
                ),
                _lcdActionChip(
                  icon: Icons.tune_rounded,
                  label: 'Temas do Nix',
                  ink: ink,
                  onTap: state.openSettingsArea,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
