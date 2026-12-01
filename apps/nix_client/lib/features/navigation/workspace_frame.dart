import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/models/direct_message.dart';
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
  home('Início', '01 Home', Icons.home_outlined, Icons.home_rounded),
  spaces('Grupos', '02 Groups', Icons.forum_outlined, Icons.forum_rounded),
  library('Biblioteca', '03 Library', Icons.local_library_outlined, Icons.local_library_rounded),
  media('Mídia', '04 Media', Icons.movie_outlined, Icons.movie_rounded),
  downloads('Downloads', '05 Downloads', Icons.downloading_outlined, Icons.downloading_rounded),
  archive('Arquivo', '06 Archive', Icons.shield_outlined, Icons.shield_rounded),
  market('Mercado', '07 Crypto', Icons.currency_exchange_rounded, Icons.currency_exchange_rounded),
  offGrid('Off-Grid', '08 Off-grid', Icons.sensors_outlined, Icons.sensors_rounded),
  settings('Ajustes', '09 Settings', Icons.settings_outlined, Icons.settings_rounded);

  const WorkspaceTab(this.label, this.desktopLabel, this.icon, this.activeIcon);

  final String label;
  final String desktopLabel;
  final IconData icon;
  final IconData activeIcon;

  static const mobileTabs = [home, spaces, media, archive, market];

  static WorkspaceTab forArea(NixActiveArea area, {HomeSubTab? homeSubTab}) {
    if (area == NixActiveArea.homePrivate) {
      return home;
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
        state.openHomePrivateArea(toggleDashboard: true);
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

    final primaryCtx = FocusManager.instance.primaryFocus?.context;
    final isTypingInField = primaryCtx != null &&
        (primaryCtx.widget is EditableText ||
            primaryCtx.findAncestorWidgetOfExactType<EditableText>() != null);
    if (isTypingInField &&
        !HardwareKeyboard.instance.isControlPressed &&
        !HardwareKeyboard.instance.isAltPressed) {
      return KeyEventResult.ignored;
    }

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

    // Atalhos 1-9 para Workspaces unificados
    if (event.logicalKey == LogicalKeyboardKey.digit1) {
      WorkspaceTab.home.open(state);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.digit2) {
      WorkspaceTab.spaces.open(state);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.digit3) {
      WorkspaceTab.library.open(state);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.digit4) {
      WorkspaceTab.media.open(state);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.digit5) {
      WorkspaceTab.downloads.open(state);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.digit6) {
      WorkspaceTab.archive.open(state);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.digit7) {
      WorkspaceTab.market.open(state);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.digit8) {
      WorkspaceTab.offGrid.open(state);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.digit9 ||
        event.logicalKey == LogicalKeyboardKey.digit0) {
      WorkspaceTab.settings.open(state);
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final area = state.activeArea;
    final isSpace = area == NixActiveArea.spaces;
    final hasSidebar = area == NixActiveArea.spaces || area == NixActiveArea.homePrivate;
    final isWorkArea = area == NixActiveArea.mediaIndex || area == NixActiveArea.library;
    final activeWork = isWorkArea ? state.activeWorkDetail : null;
    final canShowInfo = showInfoPanel &&
        (isSpace ||
            (area == NixActiveArea.homePrivate &&
                state.homeSubTab == HomeSubTab.directChat &&
                state.selectedDm != null));
    final panel = activeWork != null
        ? SizedBox(
            width: 360,
            child: CulturalWorkSheet(
              item: activeWork,
              isSidebar: true,
              onClose: state.closeWorkDetail,
            ),
          )
        : canShowInfo
            ? ConversationInfoPanel(
                directMessage: isSpace ? null : state.selectedDm,
                channel: isSpace ? state.currentChannel : null,
              )
            : isSpace && state.isMembersPanelOpen
                ? const MembersPanel()
                : null;
    final showMatrixRain = state.matrixRainEnabled;

    return Focus(
      autofocus: true,
      onKeyEvent: (node, event) => _handleGlobalKeyEvent(node, event, context),
      child: Scaffold(
        backgroundColor: Colors.transparent,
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
                      final maxSidebar = width * .42 < 220 ? 220.0 : width * .42;
                      final sidebarWidth = state.sidebarWidth.clamp(190.0, maxSidebar);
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
                                background: Colors.transparent,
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
