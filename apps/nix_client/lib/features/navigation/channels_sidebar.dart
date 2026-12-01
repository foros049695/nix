import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/models/channel.dart';
import '../../core/models/forum_post.dart';
import '../../core/models/space.dart';
import '../../core/theme.dart';
import '../../core/theme/nix_colors.dart';
import '../../core/theme/nix_emoji_text.dart';
import '../../core/theme/nix_tokens.dart';
import '../../state/nix_state.dart';
import '../calls/active_call_bar.dart';
import '../dialogs/create_channel_dialog.dart';
import '../dialogs/create_space_dialog.dart';
import '../forum/forum_channel_view.dart';
import '../profile/nix_user_avatar.dart';
import 'workspace_drag_source.dart';
import 'workspace_image.dart';

/// Área 2 (Conversas / Grupos / Canais estilo Telegram Desktop).
class ChannelsSidebar extends StatelessWidget {
  final double? width;

  const ChannelsSidebar({super.key, this.width});

  @override
  Widget build(BuildContext context) {
    final nixState = context.watch<NixState>();
    final space = nixState.currentSpace;
    final visibleSpaces = nixState.visibleSpacesForFolder;
    final query = nixState.conversationSearchQuery.trim().toLowerCase();
    final effectiveWidth = width ?? nixState.sidebarWidth;

    final Map<String, List<Channel>> categorized = {};
    for (final ch in nixState.channelsInActiveFolder(space)) {
      if (query.isNotEmpty && !ch.name.toLowerCase().contains(query)) continue;
      if (nixState.conversationFilter == ConversationFilter.unread &&
          ch.unreadCount == 0) {
        continue;
      }
      if (nixState.conversationFilter == ConversationFilter.pinned &&
          !ch.isPinned) {
        continue;
      }
      if (nixState.conversationFilter == ConversationFilter.muted &&
          !ch.isMuted) {
        continue;
      }
      if (nixState.conversationFilter == ConversationFilter.channels &&
          ch.type != ChannelType.announcement &&
          ch.type != ChannelType.publication) {
        continue;
      }
      categorized.putIfAbsent(ch.category, () => []).add(ch);
    }

    return Container(
      width: effectiveWidth,
      child: Column(
        children: [
          _SpaceHeader(space: space),
          WorkspaceBannerView(banner: space.banner, height: 68),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
            child: Column(
              children: [
                TextField(
                  onChanged: (v) => nixState.setConversationSearchQuery(v),
                  style:
                      TextStyle(color: NixColors.textPrimary, fontSize: 12.5),
                  decoration: InputDecoration(
                    hintText: 'Pesquisar grupos, canais e chats...',
                    hintStyle:
                        TextStyle(color: NixColors.textMuted, fontSize: 11.5),
                    prefixIcon: Icon(Icons.search_rounded,
                        size: 16, color: NixColors.textMuted),
                    isDense: true,
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    fillColor: NixColors.background,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: BorderSide(color: NixColors.surfaceBorder),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: BorderSide(color: NixColors.surfaceBorder),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                ScrollConfiguration(
                  behavior: ScrollConfiguration.of(context).copyWith(
                    dragDevices: const {
                      PointerDeviceKind.touch,
                      PointerDeviceKind.mouse,
                      PointerDeviceKind.trackpad,
                      PointerDeviceKind.stylus,
                    },
                  ),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: Row(
                      children: [
                        _chip(context, nixState, ConversationFilter.all, 'Todos'),
                        const SizedBox(width: 4),
                        _chip(context, nixState, ConversationFilter.unread,
                            'Não lidos'),
                        const SizedBox(width: 4),
                        _chip(context, nixState, ConversationFilter.pinned,
                            'Fixados'),
                        const SizedBox(width: 4),
                        _chip(context, nixState, ConversationFilter.channels,
                            'Canais'),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Botão Criar Grupo / Canal
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            child: InkWell(
              key: const Key('create_group_or_channel_button'),
              onTap: () {
                showModalBottomSheet<void>(
                  context: context,
                  backgroundColor: Colors.transparent,
                  builder: (ctx) => Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: NixColors.surfaceCard,
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                      border: Border.all(color: NixColors.surfaceBorder),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'CRIAR NOVO GRUPO OU CANAL SOBERANO',
                          style: TextStyle(
                            color: NixColors.textPrimary,
                            fontFamily: 'monospace',
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 14),
                        ListTile(
                          leading: Icon(Icons.group_add_rounded, color: NixColors.accentPrimary),
                          title: const Text('Novo Espaço Comunitário / Grupo'),
                          subtitle: const Text('Cria uma comunidade privada para troca de mensagens e arquivos'),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          onTap: () {
                            Navigator.pop(ctx);
                            showDialog(
                              context: context,
                              builder: (_) => const CreateSpaceDialog(),
                            );
                          },
                        ),
                        const SizedBox(height: 8),
                        ListTile(
                          leading: Icon(Icons.podcasts_rounded, color: NixColors.accentCyan),
                          title: const Text('Novo Canal de Transmissão'),
                          subtitle: const Text('Canal de comunicados, publicações ou fórum temático'),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          onTap: () {
                            Navigator.pop(ctx);
                            showDialog(
                              context: context,
                              builder: (_) => const CreateChannelDialog(),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                );
              },
              borderRadius: BorderRadius.circular(6),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                decoration: BoxDecoration(
                  color: NixColors.accentPrimary.withValues(alpha: 0.15),
                  border: Border.all(color: NixColors.accentPrimary.withValues(alpha: 0.6), width: 1.0),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.add, size: 16, color: NixColors.accentPrimary),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        '[+ Criar Grupo / Canal]',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: NixColors.accentPrimary,
                          fontFamily: 'monospace',
                          fontWeight: FontWeight.bold,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Seletor horizontal rolável de grupos/espaços (mouse wheel, drag, touchpad, setas e busca rápida)
          if (visibleSpaces.isNotEmpty)
            _HorizontalSpacesStrip(
              spaces: visibleSpaces,
              activeSpaceId: space.id,
            ),

          Divider(height: 1, color: NixColors.surfaceBorder),

          // Atalho rápido para Mensagens Salvas & Ferramentas Principais
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 2),
            child: InkWell(
              key: const Key('channels_sidebar_saved_messages'),
              onTap: () => nixState.openSavedMessages(),
              borderRadius: NixTokens.borderSm,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: NixColors.surfaceCard,
                  borderRadius: NixTokens.borderSm,
                  border: Border.all(color: NixColors.surfaceBorder),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: context.accentColor,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.bookmark_rounded,
                          size: 14, color: context.onAccentColor),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Mensagens Salvas',
                        style: TextStyle(
                          color: NixColors.textPrimary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      '${nixState.savedMessagesThread.messages.length}',
                      style:
                          TextStyle(color: NixColors.textMuted, fontSize: 11),
                    ),
                  ],
                ),
              ),
            ),
          ),

          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 6),
              children: categorized.entries.map((entry) {
                return _CategoryGroup(
                  categoryName: entry.key,
                  channels: entry.value,
                  currentChannelId: nixState.currentChannel.id,
                  onSelectChannel: (ch) {
                    nixState.selectChannel(ch);
                    if (ch.type == ChannelType.voice) {
                      nixState.joinCall(ch);
                    }
                  },
                  onAddChannel: space.isAnnouncementOnly
                      ? null
                      : () {
                          showDialog(
                            context: context,
                            builder: (_) =>
                                CreateChannelDialog(defaultCategory: entry.key),
                          );
                        },
                );
              }).toList(),
            ),
          ),
          if (nixState.callState.isConnected) const ActiveCallBar(),
          const _UserProfileBar(),
        ],
      ),
    );
  }

  Widget _chip(
    BuildContext context,
    NixState state,
    ConversationFilter filter,
    String label,
  ) {
    final active = state.conversationFilter == filter;
    final accent = context.accentColor;
    return InkWell(
      onTap: () => state.setConversationFilter(filter),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: active ? accent : NixColors.surfaceCard,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: active ? accent : NixColors.surfaceBorder),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? context.onAccentColor : NixColors.textSecondary,
            fontSize: 10.5,
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _SpaceHeader extends StatelessWidget {
  final Space space;

  const _SpaceHeader({required this.space});

  Future<void> _showImageEditor(BuildContext context, NixState state) async {
    var path = space.customImagePath;
    var banner = space.banner;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (context, refresh) => AlertDialog(
          scrollable: true,
          title: Text('Imagens de ${space.name}'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('Avatar'),
            WorkspaceImageField(path: path, onChanged: (value) => refresh(() => path = value)),
            WorkspaceBannerField(banner: banner, onChanged: (value) => refresh(() => banner = value)),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('Salvar')),
          ],
        ),
      ),
    );
    if (!context.mounted || confirmed != true) return;
    if (path != space.customImagePath) state.editSpaceImage(space.id, path);
    if (!identical(banner, space.banner)) await state.editSpaceBanner(space.id, banner);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<NixState>();
    return Container(
      height: 50,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      alignment: Alignment.centerLeft,
      child: Row(
        children: [
          WorkspaceImage(
            path: space.customImagePath,
            size: 28,
            fallback: Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: context.accentColor,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Center(
                child: Text(space.initials,
                    style: TextStyle(
                        color: context.onAccentColor,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800)),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  space.name,
                  style: TextStyle(
                    color: NixColors.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                Row(
                  children: [
                    Icon(Icons.lock_outline_rounded,
                        size: 10, color: NixColors.textSecondary),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        'Tor Onion · E2EE',
                        style:
                            TextStyle(color: NixColors.textMuted, fontSize: 10),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (state.canEditSpaceImage(space))
            IconButton(
              icon: Icon(Icons.image_outlined,
                  size: 18, color: NixColors.textSecondary),
              tooltip: 'Editar imagem do grupo',
              onPressed: () => _showImageEditor(context, state),
            ),
          if (!space.isAnnouncementOnly)
            IconButton(
              icon: Icon(Icons.add_rounded,
                  size: 20, color: NixColors.textSecondary),
              tooltip: 'Adicionar Sala / Tópico',
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (_) => const CreateChannelDialog(),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _CategoryGroup extends StatelessWidget {
  final String categoryName;
  final List<Channel> channels;
  final String currentChannelId;
  final Function(Channel) onSelectChannel;
  final VoidCallback? onAddChannel;

  const _CategoryGroup({
    required this.categoryName,
    required this.channels,
    required this.currentChannelId,
    required this.onSelectChannel,
    this.onAddChannel,
  });

  @override
  Widget build(BuildContext context) {
    final state = context.watch<NixState>();
    final showHeader = onAddChannel != null && categoryName.trim().isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showHeader)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      categoryName,
                      style: NixTokens.labelUppercase(),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  InkWell(
                    onTap: onAddChannel,
                    borderRadius: BorderRadius.circular(4),
                    child: Padding(
                      padding: const EdgeInsets.all(2),
                      child:
                          Icon(Icons.add, size: 14, color: NixColors.textMuted),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 2),
          ...channels.map((ch) {
            final isSelected = ch.id == currentChannelId;
            final isForum = ch.type == ChannelType.forum;
            final forumPosts = isForum ? state.forumPostsFor(ch.id) : const <ForumPost>[];
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _ChannelItem(
                  channel: ch,
                  isSelected: isSelected,
                  onTap: () => onSelectChannel(ch),
                ),
                if (isForum && isSelected) ...[
                  ...forumPosts.map((post) {
                    final isPostSelected = state.selectedForumPost?.id == post.id;
                    return _TopicSidebarItem(
                      post: post,
                      isSelected: isPostSelected,
                      onTap: () => state.selectForumPost(post),
                    );
                  }),
                  _AddTopicSidebarButton(
                    onTap: () => ForumChannelView.showCreateTopicModal(
                      context,
                      state,
                      ch,
                    ),
                  ),
                ],
              ],
            );
          }),
        ],
      ),
    );
  }
}

class _TopicSidebarItem extends StatelessWidget {
  final ForumPost post;
  final bool isSelected;
  final VoidCallback onTap;

  const _TopicSidebarItem({
    required this.post,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final accent = context.accentColor;
    return Container(
      margin: const EdgeInsets.only(left: 32, right: 10, top: 1, bottom: 1),
      decoration: BoxDecoration(
        color: isSelected ? accent.withValues(alpha: 0.16) : Colors.transparent,
        borderRadius: BorderRadius.circular(6),
        border: isSelected ? Border.all(color: accent.withValues(alpha: 0.45), width: 1) : null,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(6),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            child: Row(
              children: [
                Icon(
                  Icons.chat_bubble_outline_rounded,
                  size: 13,
                  color: isSelected ? context.accentTextColor : NixColors.textMuted,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    post.title,
                    style: TextStyle(
                      color: isSelected ? NixColors.textPrimary : NixColors.textSecondary,
                      fontSize: 12,
                      fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (post.comments.isNotEmpty) ...[
                  const SizedBox(width: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    decoration: BoxDecoration(
                      color: NixColors.surfaceElevatedHigh,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${post.comments.length}',
                      style: TextStyle(
                          color: NixColors.textMuted,
                          fontSize: 9.5,
                          fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AddTopicSidebarButton extends StatelessWidget {
  final VoidCallback onTap;

  const _AddTopicSidebarButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final accent = context.accentColor;
    return Container(
      margin: const EdgeInsets.only(left: 32, right: 10, top: 2, bottom: 4),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(6),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            child: Row(
              children: [
                Icon(Icons.add_rounded, size: 14, color: accent),
                const SizedBox(width: 6),
                Text(
                  'Novo Tópico',
                  style: TextStyle(
                    color: accent,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ChannelItem extends StatelessWidget {
  final Channel channel;
  final bool isSelected;
  final VoidCallback onTap;

  const _ChannelItem({
    required this.channel,
    required this.isSelected,
    required this.onTap,
  });

  List<PopupMenuEntry<String>> _menuItems(NixState state) => [
        PopupMenuItem(
          value: 'pin',
          child: Text(channel.isPinned ? 'Desafixar canal' : 'Fixar canal'),
        ),
        PopupMenuItem(
          value: 'mute',
          child: Text(channel.isMuted ? 'Ativar som' : 'Silenciar canal'),
        ),
        if (state.folders.any((f) => f.conversationIds.contains(channel.id)))
          const PopupMenuItem(
              value: 'ungroup', child: Text('Retirar canal da pasta')),
        ...state.folders.where((f) => f.id != 'all' && f.id != 'private').map(
              (f) => PopupMenuItem(
                value: 'folder:${f.id}',
                child: Text('Mover canal para "${f.name}"'),
              ),
            ),
      ];

  void _handleAction(NixState state, String? selection) {
    if (selection == null) return;
    if (selection == 'pin') state.togglePinChannel(channel.id);
    if (selection == 'mute') state.toggleMuteChannel(channel.id);
    if (selection == 'ungroup') state.ungroupWorkspaceItem(channel.id);
    if (selection.startsWith('folder:')) {
      state.assignItemToFolder(channel.id, selection.substring(7));
    }
  }

  Future<void> _showMenu(
      BuildContext context, NixState state, Offset pos) async {
    final overlay =
        Overlay.of(context).context.findRenderObject()! as RenderBox;
    _handleAction(
        state,
        await showMenu<String>(
          context: context,
          position: RelativeRect.fromSize(pos & Size.zero, overlay.size),
          items: _menuItems(state),
        ));
  }

  @override
  Widget build(BuildContext context) {
    final state = context.read<NixState>();
    final accent = context.accentColor;
    final accentText = context.accentTextColor;

    final child = GestureDetector(
      onSecondaryTapDown: (d) => _showMenu(context, state, d.globalPosition),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 1.5),
        decoration: BoxDecoration(
          color:
              isSelected ? accent.withValues(alpha: 0.16) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: isSelected
              ? Border.all(color: accent.withValues(alpha: 0.45), width: 1)
              : null,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: ListTile(
            dense: true,
            visualDensity: const VisualDensity(vertical: -2, horizontal: -4),
            contentPadding: const EdgeInsets.symmetric(horizontal: 10),
            onTap: onTap,
            leading: WorkspaceImage(
              path: channel.customImagePath,
              size: 24,
              fallback: Icon(channel.icon,
                  size: 17,
                  color: isSelected ? accentText : NixColors.iconMuted),
            ),
            title: Row(
              children: [
                Expanded(
                  child: Text(
                    channel.name,
                    style: TextStyle(
                      color: isSelected
                          ? NixColors.textPrimary
                          : NixColors.textSecondary,
                      fontWeight:
                          isSelected ? FontWeight.w700 : FontWeight.w500,
                      fontSize: 13,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (channel.isMuted)
                  Icon(Icons.volume_off_rounded,
                      size: 12, color: NixColors.textMuted),
                if (channel.isPinned)
                  Padding(
                    padding: const EdgeInsets.only(left: 3),
                    child: Icon(Icons.push_pin_rounded,
                        size: 12, color: NixColors.textMuted),
                  ),
              ],
            ),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              if (channel.unreadCount > 0)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(
                    color: channel.isMuted
                        ? NixColors.surfaceElevatedHigh
                        : accent,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${channel.unreadCount}',
                    style: TextStyle(
                      color: channel.isMuted
                          ? NixColors.textSecondary
                          : context.onAccentColor,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              PopupMenuButton<String>(
                tooltip: 'Opções de ${channel.name}',
                icon:
                    Icon(Icons.more_vert, size: 16, color: NixColors.iconMuted),
                padding: EdgeInsets.zero,
                itemBuilder: (_) => _menuItems(state),
                onSelected: (action) => _handleAction(state, action),
              ),
            ]),
          ),
        ),
      ),
    );

    return DragTarget<String>(
      onWillAcceptWithDetails: (details) =>
          details.data != channel.id && state.isWorkspaceItem(details.data),
      onAcceptWithDetails: (details) =>
          state.combineSpacesIntoFolder(details.data, channel.id),
      builder: (context, candidates, _) => DecoratedBox(
        decoration: BoxDecoration(
          color: candidates.isEmpty ? null : accent.withValues(alpha: 0.16),
          borderRadius: NixTokens.borderSm,
        ),
        child: WorkspaceDragSource(
            id: channel.id, label: channel.name, child: child),
      ),
    );
  }
}

class _HorizontalSpacesStrip extends StatefulWidget {
  final List<Space> spaces;
  final String activeSpaceId;

  const _HorizontalSpacesStrip({
    required this.spaces,
    required this.activeSpaceId,
  });

  @override
  State<_HorizontalSpacesStrip> createState() => _HorizontalSpacesStripState();
}

class _HorizontalSpacesStripState extends State<_HorizontalSpacesStrip> {
  final ScrollController _scroll = ScrollController();
  bool _canLeft = false;
  bool _canRight = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_syncArrows);
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncArrows());
  }

  @override
  void didUpdateWidget(covariant _HorizontalSpacesStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncArrows());
  }

  void _syncArrows() {
    if (!mounted || !_scroll.hasClients) return;
    final pos = _scroll.position;
    final left = pos.pixels > 2;
    final right = pos.pixels < pos.maxScrollExtent - 2;
    if (left != _canLeft || right != _canRight) {
      setState(() {
        _canLeft = left;
        _canRight = right;
      });
    }
  }

  void _step(double delta) {
    if (!_scroll.hasClients) return;
    final target = (_scroll.offset + delta)
        .clamp(0.0, _scroll.position.maxScrollExtent);
    _scroll.animateTo(
      target,
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _scroll.removeListener(_syncArrows);
    _scroll.dispose();
    super.dispose();
  }

  void _showSpaceMenu(BuildContext context, NixState state, Space sp, Offset pos) async {
    final choice = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(pos.dx, pos.dy, pos.dx + 1, pos.dy + 1),
      items: [
        const PopupMenuItem(value: 'open', child: Text('Abrir Grupo / Comunidade')),
        if (!sp.isAnnouncementOnly)
          const PopupMenuItem(value: 'new_channel', child: Text('Novo Canal ou Sala')),
        const PopupMenuItem(value: 'members', child: Text('Ver Membros & Permissões')),
        ...state.folders.map((f) => PopupMenuItem(
              value: 'folder:${f.id}',
              child: Text('Mover para pasta "${f.name}"'),
            )),
      ],
    );
    if (!context.mounted || choice == null) return;
    if (choice == 'open') {
      state.selectSpace(sp);
    } else if (choice == 'new_channel') {
      state.selectSpace(sp);
      showDialog<void>(context: context, builder: (_) => const CreateChannelDialog());
    } else if (choice == 'members') {
      state.selectSpace(sp);
      if (!state.isMembersPanelOpen) state.toggleMembersPanel();
    } else if (choice.startsWith('folder:')) {
      state.assignItemToFolder(sp.id, choice.substring(7));
    }
  }

  void _showAllSpacesPicker(BuildContext context, NixState state) {
    var filter = '';
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDlg) {
          final q = filter.trim().toLowerCase();
          final matches = q.isEmpty
              ? widget.spaces
              : widget.spaces.where((s) => s.name.toLowerCase().contains(q)).toList();
          return AlertDialog(
            title: Text('Grupos & Comunidades (${widget.spaces.length})'),
            content: SizedBox(
              width: 420,
              height: 400,
              child: Column(
                children: [
                  TextField(
                    key: const Key('all_spaces_search_input'),
                    autofocus: true,
                    onChanged: (v) => setDlg(() => filter = v),
                    decoration: const InputDecoration(
                      hintText: 'Filtrar grupo por nome...',
                      prefixIcon: Icon(Icons.search_rounded, size: 18),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView.builder(
                      itemCount: matches.length,
                      itemBuilder: (context, idx) {
                        final sp = matches[idx];
                        final selected = sp.id == widget.activeSpaceId;
                        return ListTile(
                          dense: true,
                          selected: selected,
                          leading: WorkspaceImage(
                            path: sp.customImagePath,
                            size: 30,
                            fallback: CircleAvatar(
                              radius: 15,
                              backgroundColor: context.accentColor.withValues(alpha: 0.2),
                              child: Text(
                                sp.initials,
                                style: TextStyle(
                                  color: context.accentTextColor,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                          title: EmojiText(sp.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                          subtitle: Text(
                            '${sp.channels.length} canais',
                            style: TextStyle(color: NixColors.textMuted, fontSize: 11),
                          ),
                          trailing: sp.unreadCount > 0
                              ? Badge.count(count: sp.unreadCount)
                              : (selected ? Icon(Icons.check_rounded, color: context.accentTextColor, size: 18) : null),
                          onTap: () {
                            Navigator.pop(ctx);
                            state.selectSpace(sp);
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Fechar')),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final nixState = context.read<NixState>();
    return SizedBox(
      key: const Key('horizontal_spaces_strip'),
      height: 40,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: Row(
          children: [
            if (_canLeft || widget.spaces.length > 3)
              SizedBox(
                width: 24,
                height: 32,
                child: IconButton(
                  key: const Key('spaces_scroll_left'),
                  padding: EdgeInsets.zero,
                  tooltip: 'Rolar grupos para a esquerda',
                  onPressed: _canLeft ? () => _step(-180) : null,
                  icon: Icon(
                    Icons.chevron_left_rounded,
                    size: 18,
                    color: _canLeft ? NixColors.textPrimary : NixColors.textDisabled,
                  ),
                ),
              ),
            Expanded(
              child: Listener(
                onPointerSignal: (signal) {
                  if (signal is PointerScrollEvent && _scroll.hasClients) {
                    final delta = signal.scrollDelta.dx.abs() > signal.scrollDelta.dy.abs()
                        ? signal.scrollDelta.dx
                        : signal.scrollDelta.dy;
                    final target = (_scroll.offset + delta)
                        .clamp(0.0, _scroll.position.maxScrollExtent);
                    _scroll.jumpTo(target);
                  }
                },
                child: ScrollConfiguration(
                  behavior: ScrollConfiguration.of(context).copyWith(
                    dragDevices: const {
                      PointerDeviceKind.touch,
                      PointerDeviceKind.mouse,
                      PointerDeviceKind.trackpad,
                      PointerDeviceKind.stylus,
                    },
                  ),
                  child: ListView.builder(
                    key: const Key('spaces_horizontal_listview'),
                    controller: _scroll,
                    scrollDirection: Axis.horizontal,
                    itemCount: widget.spaces.length,
                    itemBuilder: (context, idx) {
                      final sp = widget.spaces[idx];
                      final active = sp.id == widget.activeSpaceId;
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: WorkspaceDragSource(
                          id: sp.id,
                          label: sp.name,
                          child: GestureDetector(
                            onSecondaryTapDown: (d) =>
                                _showSpaceMenu(context, nixState, sp, d.globalPosition),
                            onLongPressStart: (d) =>
                                _showSpaceMenu(context, nixState, sp, d.globalPosition),
                            child: InkWell(
                              key: Key('space_pill_${sp.id}'),
                              onTap: () => nixState.selectSpace(sp),
                              borderRadius: NixTokens.borderSm,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                                decoration: BoxDecoration(
                                  color: active
                                      ? context.accentColor.withValues(alpha: 0.22)
                                      : NixColors.surfaceCard,
                                  borderRadius: NixTokens.borderSm,
                                  border: Border.all(
                                    color: active ? context.accentColor : NixColors.surfaceBorder,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    WorkspaceImage(
                                      path: sp.customImagePath,
                                      size: 18,
                                      fallback: Text(
                                        sp.initials,
                                        style: TextStyle(
                                          color: active ? context.accentTextColor : NixColors.textMuted,
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 5),
                                    ConstrainedBox(
                                      constraints: const BoxConstraints(maxWidth: 112),
                                      child: EmojiText(
                                        sp.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: active ? context.accentTextColor : NixColors.textSecondary,
                                          fontSize: 11.5,
                                          fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                    if (sp.unreadCount > 0) ...[
                                      const SizedBox(width: 5),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                        decoration: BoxDecoration(
                                          color: context.accentColor,
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          '${sp.unreadCount}',
                                          style: TextStyle(
                                            color: context.onAccentColor,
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
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
            if (_canRight || widget.spaces.length > 3)
              SizedBox(
                width: 24,
                height: 32,
                child: IconButton(
                  key: const Key('spaces_scroll_right'),
                  padding: EdgeInsets.zero,
                  tooltip: 'Rolar grupos para a direita',
                  onPressed: _canRight ? () => _step(180) : null,
                  icon: Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: _canRight ? NixColors.textPrimary : NixColors.textDisabled,
                  ),
                ),
              ),
            if (widget.spaces.length > 2)
              SizedBox(
                width: 26,
                height: 32,
                child: IconButton(
                  key: const Key('spaces_all_dialog_button'),
                  padding: EdgeInsets.zero,
                  tooltip: 'Ver todos os grupos (${widget.spaces.length})',
                  onPressed: () => _showAllSpacesPicker(context, nixState),
                  icon: Icon(Icons.grid_view_rounded, size: 15, color: NixColors.textSecondary),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _UserProfileBar extends StatelessWidget {
  const _UserProfileBar();

  @override
  Widget build(BuildContext context) {
    final nixState = context.watch<NixState>();
    final profile = nixState.userProfile;

    return Container(
      height: 54,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: NixColors.surfaceDock.withValues(alpha: 0.55),
        border:
            Border(top: BorderSide(color: NixColors.surfaceBorder, width: 1)),
      ),
      child: Row(
        children: [
          NixUserAvatar(
            size: 32,
            showBorder: true,
            onTap: () => nixState.openProfileOverlay(),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: InkWell(
              onTap: () => nixState.openProfileOverlay(),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    profile.effectiveDisplayName,
                    style: TextStyle(
                      color: NixColors.textPrimary,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    profile.publicId.replaceFirst('NIX-', ''),
                    style: TextStyle(
                      color: NixColors.textMuted,
                      fontSize: 9.5,
                      fontFamily: 'monospace',
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ),
          ListenableBuilder(
            listenable: nixState.calls,
            builder: (context, _) {
              final muted = nixState.calls.isMuted;
              return IconButton(
                icon: Icon(muted ? Icons.mic_off_rounded : Icons.mic_none_rounded,
                  size: 18, color: muted ? NixColors.accentDanger : NixColors.textSecondary),
                tooltip: muted ? 'Desmutar microfone' : 'Mutar microfone',
                onPressed: nixState.toggleMute,
              );
            },
          ),
          IconButton(
            icon: Icon(
              Icons.settings_outlined,
              size: 17,
              color: NixColors.textSecondary,
            ),
            tooltip: 'Abrir Central de Configurações',
            onPressed: () => nixState.openProfileOverlay(startInSettings: true),
          ),
        ],
      ),
    );
  }
}
