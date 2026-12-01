import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/media/ebook_archive_inspector.dart';
import '../../core/models/cultural_item.dart';
import '../../core/models/cultural_tracking.dart';
import '../../core/theme/nix_colors.dart';
import '../../state/nix_state.dart';

/// Leitor nativo embutido para `.cbz` (Mangá/HQ com modo RTL/LTR e Zoom),
/// `.epub` (Capítulos OPF/XHTML com ajuste tipográfico) e `.md`/`.txt`,
/// persistindo automaticamente o progresso real e direção de leitura no `NixState`.
class NixEbookReaderDialog extends StatefulWidget {
  final CulturalItem item;
  final String filePath;

  const NixEbookReaderDialog({
    super.key,
    required this.item,
    required this.filePath,
  });

  static Future<void> show(
    BuildContext context, {
    required CulturalItem item,
    required String filePath,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => NixEbookReaderDialog(item: item, filePath: filePath),
    );
  }

  @override
  State<NixEbookReaderDialog> createState() => _NixEbookReaderDialogState();
}

class _NixEbookReaderDialogState extends State<NixEbookReaderDialog> {
  bool _loading = true;
  String? _error;

  // Estado CBZ (Páginas de imagem)
  List<Uint8List> _cbzPages = const [];
  PageController? _pageController;
  final TransformationController _zoomController = TransformationController();
  double _zoomScale = 1.0;

  // Estado EPUB (Capítulos)
  List<EpubReadableChapter> _epubChapters = const [];

  // Estado Texto/Markdown
  String? _plainContent;

  late bool _isRtl;
  int _currentIndex = 0; // 0-based página ou capítulo
  double _fontSize = 14.5;
  final FocusNode _focusNode = FocusNode();

  String get _ext {
    final dot = widget.filePath.lastIndexOf('.');
    return dot >= 0 ? widget.filePath.substring(dot + 1).toLowerCase() : '';
  }

  @override
  void initState() {
    super.initState();
    _isRtl = (widget.item.readingDirection ??
            (widget.item.category == CulturalCategory.manga ? 'rtl' : 'ltr')) ==
        'rtl';
    final savedProgress = widget.item.tracking.current;
    _currentIndex = (savedProgress != null && savedProgress > 0)
        ? savedProgress - 1
        : 0;
    _loadDocument();
  }

  Future<void> _loadDocument() async {
    try {
      if (_ext == 'cbz') {
        final pages = await EbookArchiveInspector.extractCbzPages(widget.filePath);
        if (pages.isEmpty) {
          setState(() {
            _loading = false;
            _error = 'Nenhuma página de imagem encontrada dentro do arquivo CBZ.';
          });
          return;
        }
        final clamped = _currentIndex.clamp(0, pages.length - 1);
        _pageController = PageController(initialPage: clamped);
        setState(() {
          _cbzPages = pages;
          _currentIndex = clamped;
          _loading = false;
        });
        _persistProgress(clamped + 1, pages.length);
        return;
      }

      if (_ext == 'epub') {
        final chapters =
            await EbookArchiveInspector.extractEpubChapters(widget.filePath);
        if (chapters.isEmpty) {
          setState(() {
            _loading = false;
            _error = 'Nenhum capítulo XHTML legível encontrado neste EPUB.';
          });
          return;
        }
        final clamped = _currentIndex.clamp(0, chapters.length - 1);
        setState(() {
          _epubChapters = chapters;
          _currentIndex = clamped;
          _loading = false;
        });
        _persistProgress(clamped + 1, chapters.length);
        return;
      }

      // Texto simples / Markdown
      final text = await File(widget.filePath).readAsString();
      setState(() {
        _plainContent = text;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Falha ao abrir documento: $e';
      });
    }
  }

  void _persistProgress(int current1Based, int totalCount) {
    if (!mounted) return;
    final state = context.read<NixState>();
    final latest = state.userProfile.culturalItems
            .where((i) => i.id == widget.item.id)
            .firstOrNull ??
        widget.item;

    final nextStage = current1Based >= totalCount && totalCount > 0
        ? CulturalStage.finished
        : CulturalStage.active;

    final updated = latest.copyWith(
      readingDirection: _isRtl ? 'rtl' : 'ltr',
      currentChapter: _ext == 'epub' ? current1Based : latest.currentChapter,
      totalChapters: _ext == 'epub' ? totalCount : latest.totalChapters,
      tracking: latest.tracking.copyWith(
        stage: nextStage,
        current: current1Based,
        total: totalCount,
      ),
    );
    state.addCulturalItem(updated);
  }

  void _goToIndex(int newIdx) {
    final total = _cbzPages.isNotEmpty
        ? _cbzPages.length
        : _epubChapters.length;
    if (total <= 0) return;
    final target = newIdx.clamp(0, total - 1);
    if (target == _currentIndex) return;
    _resetZoom();
    setState(() => _currentIndex = target);
    if (_cbzPages.isNotEmpty) {
      _pageController?.jumpToPage(target);
    }
    _persistProgress(target + 1, total);
  }

  void _setZoom(double scale) {
    final clamped = scale.clamp(1.0, 4.0);
    setState(() {
      _zoomScale = clamped;
      _zoomController.value = Matrix4.identity()..scale(clamped);
    });
  }

  void _resetZoom() => _setZoom(1.0);

  void _toggleRtl() {
    setState(() => _isRtl = !_isRtl);
    final total = _cbzPages.isNotEmpty
        ? _cbzPages.length
        : (_epubChapters.isNotEmpty ? _epubChapters.length : 1);
    _persistProgress(_currentIndex + 1, total);
  }

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
      // No modo Mangá RTL, seta para a direita volta uma página; para a esquerda avança!
      _goToIndex(_isRtl ? _currentIndex - 1 : _currentIndex + 1);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
      _goToIndex(_isRtl ? _currentIndex + 1 : _currentIndex - 1);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.space) {
      _goToIndex(_currentIndex + 1);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  void dispose() {
    _pageController?.dispose();
    _zoomController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final totalItems = _cbzPages.isNotEmpty
        ? _cbzPages.length
        : _epubChapters.length;

    return Focus(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: _handleKey,
      child: Dialog(
        backgroundColor: const Color(0xFF06060B),
        insetPadding: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: NixColors.accentPrimary.withValues(alpha: 0.7)),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1080, maxHeight: 780),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Barra superior de controles do leitor
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFF100F1C),
                  border: Border(bottom: BorderSide(color: NixColors.surfaceBorder)),
                ),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Icon(
                      _ext == 'cbz'
                          ? Icons.collections_bookmark_rounded
                          : Icons.auto_stories_rounded,
                      size: 18,
                      color: const Color(0xFFA78BFA),
                    ),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 340),
                      child: Text(
                        widget.item.title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13.5,
                          fontFamily: 'NixMono',
                          fontWeight: FontWeight.bold,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (_cbzPages.isNotEmpty) ...[
                      // Modo de Leitura RTL / LTR
                      OutlinedButton.icon(
                        key: const Key('reader_toggle_rtl_btn'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF22D3EE),
                          side: const BorderSide(color: Color(0xFF0891B2)),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                        ),
                        onPressed: _toggleRtl,
                        icon: Icon(
                          _isRtl
                              ? Icons.format_textdirection_r_to_l_rounded
                              : Icons.format_textdirection_l_to_r_rounded,
                          size: 15,
                        ),
                        label: Text(
                          _isRtl ? 'Mangá (RTL ←)' : 'Ocidental (LTR →)',
                          style: const TextStyle(
                            fontSize: 11,
                            fontFamily: 'NixMono',
                          ),
                        ),
                      ),
                      // Controles de Zoom
                      IconButton(
                        key: const Key('reader_zoom_out_btn'),
                        tooltip: 'Reduzir Zoom',
                        visualDensity: VisualDensity.compact,
                        onPressed:
                            _zoomScale > 1.0 ? () => _setZoom(_zoomScale - 0.5) : null,
                        icon: const Icon(Icons.zoom_out_rounded,
                            size: 18, color: Colors.white70),
                      ),
                      InkWell(
                        onTap: _resetZoom,
                        child: Text(
                          '${(_zoomScale * 100).round()}%',
                          style: const TextStyle(
                            color: Color(0xFFDDD6FE),
                            fontSize: 11,
                            fontFamily: 'NixMono',
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      IconButton(
                        key: const Key('reader_zoom_in_btn'),
                        tooltip: 'Ampliar Zoom',
                        visualDensity: VisualDensity.compact,
                        onPressed:
                            _zoomScale < 4.0 ? () => _setZoom(_zoomScale + 0.5) : null,
                        icon: const Icon(Icons.zoom_in_rounded,
                            size: 18, color: Colors.white70),
                      ),
                    ] else ...[
                      // Controles tipográficos para EPUB / Markdown / TXT
                      IconButton(
                        tooltip: 'Diminuir fonte',
                        visualDensity: VisualDensity.compact,
                        onPressed: _fontSize > 11
                            ? () => setState(() => _fontSize -= 1.5)
                            : null,
                        icon: const Icon(Icons.text_decrease_rounded,
                            size: 16, color: Colors.white70),
                      ),
                      Text(
                        '${_fontSize.toStringAsFixed(0)}pt',
                        style: const TextStyle(
                          color: Color(0xFFDDD6FE),
                          fontSize: 11,
                          fontFamily: 'NixMono',
                        ),
                      ),
                      IconButton(
                        tooltip: 'Aumentar fonte',
                        visualDensity: VisualDensity.compact,
                        onPressed: _fontSize < 26
                            ? () => setState(() => _fontSize += 1.5)
                            : null,
                        icon: const Icon(Icons.text_increase_rounded,
                            size: 16, color: Colors.white70),
                      ),
                    ],
                    if (_epubChapters.length > 1)
                      DropdownButton<int>(
                        value: _currentIndex,
                        dropdownColor: const Color(0xFF161526),
                        underline: const SizedBox.shrink(),
                        style: const TextStyle(
                          color: Color(0xFF22D3EE),
                          fontSize: 11.5,
                          fontFamily: 'NixMono',
                        ),
                        items: [
                          for (int i = 0; i < _epubChapters.length; i++)
                            DropdownMenuItem(
                              value: i,
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 220),
                                child: Text(
                                  _epubChapters[i].title,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                        ],
                        onChanged: (v) {
                          if (v != null) _goToIndex(v);
                        },
                      ),
                    IconButton(
                      key: const Key('reader_close_btn'),
                      tooltip: 'Fechar Leitor',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded,
                          size: 20, color: Color(0xFF94A3B8)),
                    ),
                  ],
                ),
              ),

              // Área principal de leitura
              Expanded(
                child: _loading
                    ? const Center(
                        child: CircularProgressIndicator(color: Color(0xFF8B5CF6)),
                      )
                    : _error != null
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Text(
                                _error!,
                                style: const TextStyle(
                                  color: Color(0xFFF87171),
                                  fontSize: 13,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          )
                        : _cbzPages.isNotEmpty
                            ? PageView.builder(
                                controller: _pageController,
                                reverse: _isRtl,
                                itemCount: _cbzPages.length,
                                onPageChanged: (idx) {
                                  setState(() => _currentIndex = idx);
                                  _persistProgress(idx + 1, _cbzPages.length);
                                },
                                itemBuilder: (_, idx) {
                                  return InteractiveViewer(
                                    transformationController:
                                        idx == _currentIndex ? _zoomController : null,
                                    minScale: 1.0,
                                    maxScale: 4.0,
                                    child: Center(
                                      child: Image.memory(
                                        _cbzPages[idx],
                                        fit: BoxFit.contain,
                                        filterQuality: FilterQuality.medium,
                                      ),
                                    ),
                                  );
                                },
                              )
                            : _epubChapters.isNotEmpty
                                ? SingleChildScrollView(
                                    key: ValueKey('epub_ch_$_currentIndex'),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 36,
                                      vertical: 24,
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          _epubChapters[_currentIndex].title,
                                          style: TextStyle(
                                            color: const Color(0xFFDDD6FE),
                                            fontSize: _fontSize + 4,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        const SizedBox(height: 14),
                                        SelectableText(
                                          _epubChapters[_currentIndex].plainText,
                                          style: TextStyle(
                                            color: const Color(0xFFE2E8F0),
                                            fontSize: _fontSize,
                                            height: 1.65,
                                          ),
                                        ),
                                      ],
                                    ),
                                  )
                                : SingleChildScrollView(
                                    padding: const EdgeInsets.all(24),
                                    child: SelectableText(
                                      _plainContent ?? '',
                                      style: TextStyle(
                                        color: const Color(0xFFE2E8F0),
                                        fontFamily: 'NixMono',
                                        fontSize: _fontSize,
                                        height: 1.55,
                                      ),
                                    ),
                                  ),
              ),

              // Barra inferior de paginação e persistência
              if (totalItems > 0)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF100F1C),
                    border: Border(top: BorderSide(color: NixColors.surfaceBorder)),
                  ),
                  child: Row(
                    children: [
                      OutlinedButton.icon(
                        key: const Key('reader_prev_btn'),
                        onPressed: _currentIndex > 0
                            ? () => _goToIndex(_currentIndex - 1)
                            : null,
                        icon: const Icon(Icons.navigate_before_rounded, size: 16),
                        label: const Text('Anterior', style: TextStyle(fontSize: 11.5)),
                      ),
                      Expanded(
                        child: Slider(
                          value: (_currentIndex + 1)
                              .toDouble()
                              .clamp(1.0, totalItems.toDouble()),
                          min: 1.0,
                          max: totalItems > 1 ? totalItems.toDouble() : 2.0,
                          divisions: totalItems > 1 ? totalItems - 1 : 1,
                          activeColor: const Color(0xFF8B5CF6),
                          onChanged: totalItems > 1
                              ? (v) => _goToIndex(v.round() - 1)
                              : null,
                        ),
                      ),
                      Text(
                        _cbzPages.isNotEmpty
                            ? 'Pág. ${_currentIndex + 1} / $totalItems'
                            : 'Cap. ${_currentIndex + 1} / $totalItems',
                        style: const TextStyle(
                          color: Color(0xFFDDD6FE),
                          fontSize: 11.5,
                          fontFamily: 'NixMono',
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(width: 10),
                      OutlinedButton.icon(
                        key: const Key('reader_next_btn'),
                        onPressed: _currentIndex < totalItems - 1
                            ? () => _goToIndex(_currentIndex + 1)
                            : null,
                        icon: const Icon(Icons.navigate_next_rounded, size: 16),
                        label: const Text('Próxima', style: TextStyle(fontSize: 11.5)),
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
