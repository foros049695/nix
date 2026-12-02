import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../core/security/platform_runtime.dart';
import '../../core/theme/nix_colors.dart';
import '../../core/theme/nix_tokens.dart';
import '../chat/emoji_catalog.dart';

/// Família de fontes de emoji usada em toda a interface (COLR colorida empacotada
/// + Noto Color Emoji do sistema como segundo fallback).
const List<String> nixEmojiFontFallback = ['NixEmoji', 'Noto Color Emoji'];

const TextStyle nixEmojiTextStyle = TextStyle(
  fontFamily: 'NixEmoji',
  fontFamilyFallback: nixEmojiFontFallback,
  height: 1.15,
);

/// Preferências persistentes do seletor (recentes, favoritos, tom de pele).
class NixEmojiPrefs extends ChangeNotifier {
  NixEmojiPrefs._();
  static final NixEmojiPrefs instance = NixEmojiPrefs._();

  static const _maxRecents = 32;
  final List<String> _recents = [];
  final List<String> _favorites = [];
  int _skinTone = 0; // 0 = padrão amarelo, 1..5 = Fitzpatrick 1-2..6
  bool _loaded = false;

  List<String> get recents => List.unmodifiable(_recents);
  List<String> get favorites => List.unmodifiable(_favorites);
  int get skinTone => _skinTone;

  @visibleForTesting
  static String Function() pathResolver =
      () => NixPlatformPaths.resolveDataFile('emoji_prefs.json');

  Future<void> ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final file = File(pathResolver());
      if (!await file.exists()) return;
      final data = jsonDecode(await file.readAsString());
      if (data is Map) {
        _recents
          ..clear()
          ..addAll((data['recents'] as List? ?? const []).whereType<String>());
        _favorites
          ..clear()
          ..addAll((data['favorites'] as List? ?? const []).whereType<String>());
        _skinTone = (data['skinTone'] as num?)?.toInt().clamp(0, 5) ?? 0;
      }
    } catch (_) {
      // Arquivo corrompido: mantém padrões sem travar a UI.
    }
    notifyListeners();
  }

  Future<void> _save() async {
    try {
      final file = File(pathResolver());
      await file.parent.create(recursive: true);
      await file.writeAsString(jsonEncode({
        'recents': _recents,
        'favorites': _favorites,
        'skinTone': _skinTone,
      }));
    } catch (_) {}
  }

  Future<void> reload() async {
    _loaded = false;
    await ensureLoaded();
  }

  Future<void> recordUse(String emoji) {
    _recents.remove(emoji);
    _recents.insert(0, emoji);
    if (_recents.length > _maxRecents) _recents.removeLast();
    notifyListeners();
    return _save();
  }

  bool isFavorite(String emoji) => _favorites.contains(emoji);

  Future<void> toggleFavorite(String emoji) {
    if (!_favorites.remove(emoji)) _favorites.insert(0, emoji);
    notifyListeners();
    return _save();
  }

  Future<void> setSkinTone(int tone) {
    _skinTone = tone.clamp(0, 5);
    notifyListeners();
    return _save();
  }
}

const _skinModifiers = ['', '\u{1F3FB}', '\u{1F3FC}', '\u{1F3FD}', '\u{1F3FE}', '\u{1F3FF}'];
const _skinPreview = ['✋', '✋🏻', '✋🏼', '✋🏽', '✋🏾', '✋🏿'];

/// Emojis que aceitam modificador de tom de pele (base sem VS16).
const Set<String> _skinCapable = {
  '👍', '👎', '👊', '✊', '🤛', '🤜', '👏', '🙌', '👐', '🤲', '🙏', '✌', '🤞', '🤟',
  '🤘', '🤙', '👈', '👉', '👋', '✋', '🤚', '🖐', '👌', '🤌', '🤏', '☝', '👆', '👇',
  '💪', '🫶', '🫡', '🧑‍💻', '👶', '🧒', '🧑', '👩', '👨', '🧓',
};

/// Aplica o tom de pele a um emoji compatível (inclui sequências ZWJ simples).
String applySkinTone(String emoji, int tone) {
  if (tone <= 0) return emoji;
  final base = emoji.replaceAll('\uFE0F', '');
  if (!_skinCapable.contains(base)) return emoji;
  final runes = base.runes.toList();
  final first = String.fromCharCode(runes.first);
  final rest = String.fromCharCodes(runes.skip(1));
  return '$first${_skinModifiers[tone]}$rest';
}

const Map<String, IconData> _categoryIcons = {
  'Sorrisos': Icons.sentiment_satisfied_alt_rounded,
  'Gestos': Icons.back_hand_outlined,
  'Segurança & Símbolos': Icons.shield_outlined,
  'Cultura & Objetos': Icons.lightbulb_outline_rounded,
  'Rostos e emoções': Icons.mood_rounded,
  'Corações e reações': Icons.favorite_border_rounded,
  'Natureza e animais': Icons.eco_outlined,
  'Comida e viagem': Icons.restaurant_rounded,
  'Música e atividades': Icons.sports_esports_outlined,
  'Bandeiras': Icons.flag_outlined,
  'Pessoas & ZWJ': Icons.people_outline_rounded,
};

/// Bandeiras (pares de indicadores regionais) e sequências ZWJ compostas.
const Map<String, List<String>> nixExtraEmojiCategories = {
  'Pessoas & ZWJ': [
    '👨‍👩‍👧', '👨‍👩‍👧‍👦', '👩‍❤️‍👨', '🧑‍💻', '👩‍🚀', '🧑‍🔬', '🧑‍🎨', '🧑‍🍳',
    '🕵️‍♀️', '🏃‍♂️', '🧙‍♂️', '🧛', '🧟', '🥷', '❤️‍🔥', '❤️‍🩹', '🏳️‍🌈', '🏳️‍⚧️',
    '🏴‍☠️', '😶‍🌫️', '😮‍💨', '😵‍💫', '🐈‍⬛', '🐻‍❄️',
  ],
  'Bandeiras': [
    '🇧🇷', '🇵🇹', '🇺🇸', '🇬🇧', '🇨🇦', '🇲🇽', '🇦🇷', '🇨🇱', '🇨🇴', '🇺🇾', '🇵🇾', '🇧🇴',
    '🇵🇪', '🇪🇸', '🇫🇷', '🇩🇪', '🇮🇹', '🇳🇱', '🇨🇭', '🇸🇪', '🇳🇴', '🇫🇮', '🇮🇸', '🇺🇦',
    '🇯🇵', '🇰🇷', '🇨🇳', '🇮🇳', '🇦🇺', '🇳🇿', '🇿🇦', '🇳🇬', '🇪🇬', '🇹🇷', '🇮🇱', '🇪🇺',
    '🏁', '🚩', '🏴', '🏳️',
  ],
};

/// Palavras-chave para busca (pt/en). Emojis sem entrada continuam pesquisáveis
/// pela categoria a que pertencem.
const Map<String, String> nixEmojiKeywords = {
  '😀': 'sorriso feliz alegre smile happy', '😂': 'rindo chorando lol risada',
  '🤣': 'rolando rindo rofl', '😍': 'apaixonado amor coração olhos',
  '😎': 'oculos cool descolado', '🤔': 'pensando duvida hmm', '😭': 'chorando triste cry',
  '😡': 'raiva bravo angry', '🥳': 'festa comemorar party', '😴': 'sono dormindo sleep',
  '👍': 'joinha positivo ok sim like', '👎': 'negativo nao dislike',
  '👏': 'palmas aplauso clap', '🙏': 'por favor obrigado reza pray',
  '👋': 'ola tchau acenar wave', '💪': 'forca musculo strong', '🤝': 'acordo aperto mao parceria',
  '❤️': 'coração amor love vermelho', '🔥': 'fogo alta tendencia fire hot',
  '✅': 'check verificado ok feito', '❌': 'errado nao x cancelar', '⚡': 'raio rapido energia flash',
  '🔒': 'cadeado seguro cripto fechado lock', '🔓': 'aberto desbloqueado unlock',
  '🛡️': 'escudo seguranca defesa verificado shield', '🔑': 'chave acesso senha key',
  '📡': 'antena radio rede tor', '📌': 'fixar pin alfinete', '🎬': 'filme cinema movie',
  '📚': 'livros biblioteca estudo books', '🎧': 'musica audio fone music',
  '💿': 'disco cd album', '✨': 'brilho novo sparkles', '👁️': 'olho privacidade eye',
  '🇧🇷': 'brasil bandeira brazil', '🇵🇹': 'portugal bandeira', '🇺🇸': 'eua usa estados unidos',
  '🏳️‍🌈': 'arco iris orgulho pride', '❤️‍🔥': 'coração fogo paixão', '🧑‍💻': 'programador hacker dev',
  '🏴‍☠️': 'pirata caveira', '🚀': 'foguete lançamento rocket', '🎮': 'jogo videogame game',
  '🍕': 'pizza comida', '☕': 'cafe coffee', '🐈': 'gato cat', '🐕': 'cachorro dog',
};

Map<String, List<String>> get nixAllEmojiCategories => {
      ...nixEmojiCategories,
      ...nixExtraEmojiCategories,
    };

/// Seletor compacto e reutilizável estilo Telegram.
class NixEmojiPicker extends StatefulWidget {
  const NixEmojiPicker({
    super.key,
    required this.onSelected,
    this.onClose,
    this.title,
    this.showQuickRow = false,
  });

  final ValueChanged<String> onSelected;
  final VoidCallback? onClose;
  final String? title;
  final bool showQuickRow;

  @override
  State<NixEmojiPicker> createState() => _NixEmojiPickerState();
}

class _NixEmojiPickerState extends State<NixEmojiPicker> {
  static const _recentKey = '__recent__';
  static const _favKey = '__fav__';
  final _search = TextEditingController();
  final _tabsScroll = ScrollController();
  String _category = _recentKey;
  final _prefs = NixEmojiPrefs.instance;

  @override
  void initState() {
    super.initState();
    _prefs.addListener(_onPrefs);
    _prefs.ensureLoaded().then((_) {
      if (mounted && _prefs.recents.isEmpty && _category == _recentKey) {
        setState(() => _category = nixEmojiCategories.keys.first);
      }
    });
  }

  void _onPrefs() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _prefs.removeListener(_onPrefs);
    _search.dispose();
    _tabsScroll.dispose();
    super.dispose();
  }

  List<String> get _visible {
    final q = _search.text.trim().toLowerCase();
    final all = nixAllEmojiCategories;
    if (q.isNotEmpty) {
      final out = <String>{};
      for (final entry in all.entries) {
        final catMatch = entry.key.toLowerCase().contains(q);
        for (final e in entry.value) {
          if (catMatch || e == q || (nixEmojiKeywords[e] ?? '').contains(q)) out.add(e);
        }
      }
      return out.toList();
    }
    if (_category == _recentKey) return _prefs.recents;
    if (_category == _favKey) return _prefs.favorites;
    return all[_category] ?? const [];
  }

  void _pick(String raw) {
    final emoji = applySkinTone(raw, _prefs.skinTone);
    _prefs.recordUse(emoji);
    widget.onSelected(emoji);
  }

  Widget _tab(String key, IconData icon, String label) {
    final selected = _category == key && _search.text.isEmpty;
    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: InkWell(
        borderRadius: NixTokens.borderSm,
        onTap: () => setState(() {
          _search.clear();
          _category = key;
        }),
        child: Container(
          height: 28,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: selected ? NixColors.accentPrimary.withValues(alpha: .22) : NixColors.surfaceElevated,
            borderRadius: NixTokens.borderSm,
            border: Border.all(
              color: selected ? NixColors.accentPrimary : NixColors.surfaceBorder,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon,
                  size: 13.5, color: selected ? NixColors.accentPrimary : NixColors.textSecondary),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  color: selected ? NixColors.textPrimary : NixColors.textSecondary,
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = _visible;
    return Material(
      color: NixColors.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: NixTokens.borderMd,
        side: BorderSide(color: NixColors.surfaceBorderStrong),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.max,
        children: [
          if (widget.title != null || widget.onClose != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 4, 0),
              child: Row(children: [
                Expanded(
                  child: Text(widget.title ?? '',
                      style: TextStyle(
                          color: NixColors.textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w700)),
                ),
                if (widget.onClose != null)
                  IconButton(
                    key: const Key('emoji_picker_close'),
                    tooltip: 'Fechar',
                    visualDensity: VisualDensity.compact,
                    icon: Icon(Icons.close_rounded, size: 18, color: NixColors.textMuted),
                    onPressed: widget.onClose,
                  ),
              ]),
            ),
          if (widget.showQuickRow)
            SizedBox(
              height: 42,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                children: [
                  for (final e in nixQuickReactions)
                    _EmojiCell(emoji: e, size: 24, onTap: () => _pick(e)),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
            child: SizedBox(
              height: 34,
              child: TextField(
                key: const Key('emoji_search_input'),
                controller: _search,
                onChanged: (_) => setState(() {}),
                style: TextStyle(color: NixColors.textPrimary, fontSize: 13),
                decoration: InputDecoration(
                  hintText: 'Pesquisar emoji (pt/en)…',
                  prefixIcon: Icon(Icons.search_rounded, size: 17, color: NixColors.textMuted),
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 8),
                  suffixIcon: PopupMenuButton<int>(
                    key: const Key('emoji_skin_tone'),
                    tooltip: 'Tom de pele',
                    initialValue: _prefs.skinTone,
                    onSelected: _prefs.setSkinTone,
                    itemBuilder: (_) => [
                      for (var i = 0; i < _skinPreview.length; i++)
                        PopupMenuItem(
                          value: i,
                          child: Text(_skinPreview[i],
                              style: nixEmojiTextStyle.copyWith(fontSize: 20)),
                        ),
                    ],
                    child: Center(
                      widthFactor: 1,
                      child: Text(_skinPreview[_prefs.skinTone],
                          style: nixEmojiTextStyle.copyWith(fontSize: 17)),
                    ),
                  ),
                ),
              ),
            ),
          ),
          SizedBox(
            height: 32,
            child: Row(
              children: [
                InkWell(
                  key: const Key('emoji_cats_scroll_left'),
                  onTap: () {
                    if (_tabsScroll.hasClients) {
                      final target = (_tabsScroll.offset - 120.0)
                          .clamp(0.0, _tabsScroll.position.maxScrollExtent);
                      _tabsScroll.animateTo(
                        target,
                        duration: const Duration(milliseconds: 180),
                        curve: Curves.easeOut,
                      );
                    }
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                    child: Icon(Icons.chevron_left_rounded,
                        size: 16, color: NixColors.textSecondary),
                  ),
                ),
                Expanded(
                  child: Listener(
                    onPointerSignal: (signal) {
                      // Rolagem horizontal das categorias com a roda do mouse.
                      if (signal is PointerScrollEvent && _tabsScroll.hasClients) {
                        final target = (_tabsScroll.offset + signal.scrollDelta.dy)
                            .clamp(0.0, _tabsScroll.position.maxScrollExtent);
                        _tabsScroll.jumpTo(target);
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
                      child: SingleChildScrollView(
                        controller: _tabsScroll,
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: Row(
                          children: [
                            _tab(_recentKey, Icons.history_rounded, 'Recentes'),
                            _tab(_favKey, Icons.star_border_rounded, 'Favoritos'),
                            for (final cat in nixAllEmojiCategories.keys)
                              _tab(cat, _categoryIcons[cat] ?? Icons.emoji_emotions_outlined, cat),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                InkWell(
                  key: const Key('emoji_cats_scroll_right'),
                  onTap: () {
                    if (_tabsScroll.hasClients) {
                      final target = (_tabsScroll.offset + 120.0)
                          .clamp(0.0, _tabsScroll.position.maxScrollExtent);
                      _tabsScroll.animateTo(
                        target,
                        duration: const Duration(milliseconds: 180),
                        curve: Curves.easeOut,
                      );
                    }
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                    child: Icon(Icons.chevron_right_rounded,
                        size: 16, color: NixColors.textSecondary),
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: NixColors.surfaceBorder),
          Expanded(
            child: items.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        _category == _favKey
                            ? 'Sem favoritos. Clique com o botão direito (ou segure) em um emoji para favoritar.'
                            : _search.text.isNotEmpty
                                ? 'Nenhum emoji encontrado.'
                                : 'Nenhum emoji usado recentemente.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: NixColors.textMuted, fontSize: 12.5),
                      ),
                    ),
                  )
                : GridView.builder(
                    key: ValueKey('$_category|${_search.text}'),
                    padding: const EdgeInsets.all(6),
                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 40,
                      mainAxisExtent: 38,
                    ),
                    itemCount: items.length,
                    itemBuilder: (context, i) {
                      final e = items[i];
                      return _EmojiCell(
                        emoji: applySkinTone(e, _prefs.skinTone),
                        favorite: _prefs.isFavorite(e),
                        onTap: () => _pick(e),
                        onToggleFavorite: () => _prefs.toggleFavorite(e),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _EmojiCell extends StatefulWidget {
  const _EmojiCell({
    required this.emoji,
    required this.onTap,
    this.onToggleFavorite,
    this.favorite = false,
    this.size = 22,
  });

  final String emoji;
  final VoidCallback onTap;
  final VoidCallback? onToggleFavorite;
  final bool favorite;
  final double size;

  @override
  State<_EmojiCell> createState() => _EmojiCellState();
}

class _EmojiCellState extends State<_EmojiCell> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onSecondaryTap: widget.onToggleFavorite,
        onLongPress: widget.onToggleFavorite,
        child: InkWell(
          onTap: widget.onTap,
          borderRadius: NixTokens.borderSm,
          child: Container(
            width: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: _hover ? NixColors.surfaceActive : Colors.transparent,
              borderRadius: NixTokens.borderSm,
            ),
            child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
              Text(widget.emoji,
                  style: nixEmojiTextStyle.copyWith(fontSize: widget.size)),
              if (widget.favorite)
                Positioned(
                  right: -4,
                  top: -4,
                  child: Icon(Icons.star_rounded, size: 10, color: NixColors.accentYellow),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Abre o seletor como popover ancorado próximo a [anchor] (coordenadas globais),
/// sempre limitado à área visível da janela. Sem âncora, centraliza.
Future<String?> showNixEmojiPopover(
  BuildContext context, {
  Rect? anchor,
  String title = 'Reagir à mensagem',
}) {
  return showGeneralDialog<String>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Fechar seletor de emojis',
    barrierColor: Colors.black26,
    transitionDuration: const Duration(milliseconds: 120),
    pageBuilder: (ctx, _, __) {
      final size = MediaQuery.sizeOf(ctx);
      final w = math.min(352.0, size.width - 16);
      final h = math.min(380.0, size.height - 16);
      double left, top;
      if (anchor != null) {
        left = anchor.center.dx - w / 2;
        // Preferência: abaixo da mensagem; se não couber, acima.
        top = anchor.bottom + 6;
        if (top + h > size.height - 8) top = anchor.top - h - 6;
      } else {
        left = (size.width - w) / 2;
        top = (size.height - h) / 2;
      }
      left = left.clamp(8.0, math.max(8.0, size.width - w - 8));
      top = top.clamp(8.0, math.max(8.0, size.height - h - 8));
      return Stack(children: [
        Positioned(
          left: left,
          top: top,
          width: w,
          height: h,
          child: NixEmojiPicker(
            key: const Key('nix_emoji_popover'),
            title: title,
            showQuickRow: true,
            onClose: () => Navigator.of(ctx).pop(),
            onSelected: (e) => Navigator.of(ctx).pop(e),
          ),
        ),
      ]);
    },
  );
}

/// Retorna o retângulo global de um widget pelo seu contexto.
Rect? globalRectOf(BuildContext context) {
  final box = context.findRenderObject();
  if (box is! RenderBox || !box.hasSize) return null;
  final origin = box.localToGlobal(Offset.zero);
  return origin & box.size;
}
