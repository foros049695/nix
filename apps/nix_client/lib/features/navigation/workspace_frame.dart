import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/models/direct_message.dart';
import '../../core/theme.dart';
import '../../core/theme/nix_colors.dart';
import '../../state/nix_state.dart';
import '../chat/conversation_info_panel.dart';
import '../design/nix_surfaces.dart';
import '../design/nix_glass.dart';
import '../home/home_sidebar.dart';
import '../members/members_panel.dart';
import '../media/cultural_work_sheet.dart';
import 'btop_help_modal.dart';
import 'matrix_rain.dart';
import 'channels_sidebar.dart';
import 'panel_resize_divider.dart';
import 'resizable_window_frame.dart';
import 'spaces_dock.dart';

enum WorkspaceTab {
  home('Início', '01 Home', Icons.dashboard_outlined, Icons.dashboard_rounded),
  chats('Conversas', '02 Chats', Icons.chat_bubble_outline_rounded, Icons.chat_bubble_rounded),
  spaces('Grupos', '03 Groups', Icons.forum_outlined, Icons.forum_rounded),
  library('Acervo', '04 Library', Icons.local_library_outlined, Icons.local_library_rounded),
  media('Acervo', '05 Media', Icons.queue_music_outlined, Icons.queue_music_rounded),
  downloads('Downloads', '06 Downloads', Icons.downloading_outlined, Icons.downloading_rounded),
  archive('Arquivo', '07 Archive', Icons.shield_outlined, Icons.shield_rounded),
  market('Mercado', '08 Crypto', Icons.currency_exchange_rounded, Icons.currency_exchange_rounded),
  offGrid('Off-Grid', '09 Off-grid', Icons.sensors_outlined, Icons.sensors_rounded),
  settings('Ajustes', '10 Settings', Icons.settings_outlined, Icons.settings_rounded);

  const WorkspaceTab(this.label, this.desktopLabel, this.icon, this.activeIcon);

  final String label;
  final String desktopLabel;
  final IconData icon;
  final IconData activeIcon;

  static const mobileTabs = [chats, spaces, media, archive, market];

  static WorkspaceTab forArea(NixActiveArea area, {HomeSubTab? homeSubTab}) {
    if (area == NixActiveArea.homePrivate) {
      if (homeSubTab == HomeSubTab.dashboard) return home;
      return chats;
    }
    return switch (area) {
      NixActiveArea.spaces => spaces,
      NixActiveArea.library => library,
      NixActiveArea.mediaIndex => media,
      NixActiveArea.downloads => downloads,
      NixActiveArea.archive => archive,
      NixActiveArea.moneroP2p => market,
      NixActiveArea.offGrid => offGrid,
      NixActiveArea.settings => settings,
      _ => home,
    };
  }

  void open(NixState state) {
    switch (this) {
      case home:
        state.openHomePrivateArea(resetToDashboard: true);
      case chats:
        state.openHomePrivateArea();
      case spaces:
        state.openSpacesArea();
      case library:
        state.openLibraryArea();
      case media:
        state.openMediaIndexArea();
      case downloads:
        state.openDownloadsArea();
      case archive:
        state.openArchiveArea();
      case market:
        state.openMoneroP2pArea();
      case offGrid:
        state.openOffGridArea();
      case settings:
        state.openSettingsArea();
    }
  }
}

class NixDesktopWorkspace extends StatelessWidget {
  final NixState state;
  final Widget stage;
  final Widget? offGridBanner;
  final bool showInfoPanel;

  const NixDesktopWorkspace({
    super.key,
    required this.state,
    required this.stage,
    required this.showInfoPanel,
    this.offGridBanner,
  });

  KeyEventResult _handleGlobalKeyEvent(FocusNode node, KeyEvent event, BuildContext context) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;

    // Shift + ? ou / -> Ajuda estilo BTOP
    if (event.logicalKey == LogicalKeyboardKey.slash &&
        HardwareKeyboard.instance.isShiftPressed) {
      BtopHelpModal.show(context);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.question) {
      BtopHelpModal.show(context);
      return KeyEventResult.handled;
    }

    // Atalhos 1-0 para Workspaces
    if (event.logicalKey == LogicalKeyboardKey.digit1) {
      WorkspaceTab.home.open(state);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.digit2) {
      WorkspaceTab.chats.open(state);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.digit3) {
      WorkspaceTab.spaces.open(state);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.digit4) {
      WorkspaceTab.library.open(state);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.digit5) {
      WorkspaceTab.media.open(state);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.digit6) {
      WorkspaceTab.downloads.open(state);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.digit7) {
      WorkspaceTab.archive.open(state);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.digit8) {
      WorkspaceTab.market.open(state);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.digit9) {
      WorkspaceTab.offGrid.open(state);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.digit0) {
      WorkspaceTab.settings.open(state);
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final area = state.activeArea;
    final isSpace = area == NixActiveArea.spaces;
    final hasSidebar = area == NixActiveArea.spaces ||
        (area == NixActiveArea.homePrivate && state.homeSubTab != HomeSubTab.dashboard);
    final activeWork = state.activeWorkDetail;
    final panel = activeWork != null
        ? SizedBox(
            width: 360,
            child: CulturalWorkSheet(
              item: activeWork,
              isSidebar: true,
              onClose: state.closeWorkDetail,
            ),
          )
        : showInfoPanel
            ? ConversationInfoPanel(
                directMessage: isSpace ? null : state.selectedDm,
                channel: isSpace ? state.currentChannel : null,
              )
            : isSpace && state.isMembersPanelOpen
                ? const MembersPanel()
                : null;
    final wallpaper = state.settings.interfaceWallpaper;
    final wallpaperVisible = wallpaper.image != null && wallpaper.opacity > 0;
    final showMatrixRain = state.matrixRainEnabled;

    return Focus(
      autofocus: true,
      onKeyEvent: (node, event) => _handleGlobalKeyEvent(node, event, context),
      child: Scaffold(
        backgroundColor: context.bgColor,
        body: ResizableWindowFrame(
          isFloating: state.settings.floatingWindowMode,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Matrix Rain Wallpaper Layer se ativado
              if (showMatrixRain)
                Positioned.fill(
                  child: MatrixRain(
                    color: NixColors.accentPrimary,
                    opacity: 0.28,
                  ),
                ),

              Column(
                children: [
                  Expanded(
                    child: LayoutBuilder(builder: (context, constraints) {
                      final width = constraints.maxWidth;
                      final sidebarWidth = state.sidebarWidth
                          .clamp(200.0, width * .30 < 200 ? 200.0 : width * .30);
                      final showSideBySide = panel != null && width >= 900;
                      return Padding(
                        padding: const EdgeInsets.fromLTRB(8, 6, 10, 10),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            NixGlass(child: SpacesDock(width: state.dockWidth)),
                            PanelResizeDivider(
                              key: const Key('dock_resize_divider'),
                              onDeltaDrag: (delta) =>
                                  state.updateDockWidth(state.dockWidth + delta),
                              onDoubleTapReset: state.resetDockWidth,
                              tooltip:
                                  'Redimensionar Workspaces (Duplo clique para 168px)',
                            ),
                            if (hasSidebar) ...[
                              NixGlass(
                                  child: isSpace
                                      ? ChannelsSidebar(width: sidebarWidth)
                                      : HomeSidebar(width: sidebarWidth)),
                              PanelResizeDivider(
                                key: const Key('sidebar_resize_divider'),
                                onDeltaDrag: (delta) => state
                                    .updateSidebarWidth(state.sidebarWidth + delta),
                                onDoubleTapReset: state.resetSidebarWidth,
                                tooltip:
                                    'Redimensionar Conversas (Duplo clique para 288px)',
                              ),
                            ],
                            Expanded(
                              child: NixFrame(
                                raised: false,
                                background: (wallpaperVisible || showMatrixRain)
                                    ? Colors.transparent
                                    : context.bgColor,
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    stage,
                                    if (panel != null && !showSideBySide)
                                      Positioned(
                                        top: 0,
                                        right: 0,
                                        bottom: 0,
                                        child: panel,
                                      ),
                                  ],
                                ),
                              ),
                            ),
                            if (showSideBySide)
                              Padding(
                                padding: const EdgeInsets.only(left: 8),
                                child: NixFrame(child: panel),
                              ),
                          ],
                        ),
                      );
                    }),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
