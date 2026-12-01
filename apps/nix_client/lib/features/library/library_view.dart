import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/media/ebook_archive_inspector.dart';
import '../../core/media/kavita_komga_client.dart';
import '../../core/models/cultural_item.dart';
import '../../core/models/cultural_tracking.dart';
import '../../core/security/local_image_helper.dart';
import '../../core/security/platform_runtime.dart';
import '../../core/theme/nix_colors.dart';
import '../../core/theme/nix_tokens.dart';
import '../../state/nix_state.dart';
import '../profile/book_manga_manager_sheet.dart';
import '../profile/cultural_cover_art.dart';
import 'kavita_komga_sheet.dart';
import 'nix_ebook_reader_dialog.dart';

/// Workspace 03 (Library): Acervo Unificado de Livros, Mangás & HQs.
///
/// Compartilha exatamente a mesma fonte reativa (`NixState.userProfile.culturalItems`)
/// e o mesmo pipeline de capas (`CulturalCoverArt` + `NixPlatformPaths.coversDirectory`)
/// do workspace Media, eliminando qualquer inconsistência entre abas.
class NixLibraryView extends StatefulWidget {
  const NixLibraryView({super.key});

  @override
  State<NixLibraryView> createState() => _NixLibraryViewState();
}

class _NixLibraryViewState extends State<NixLibraryView> {
  final TextEditingController _searchController = TextEditingController();
  String _selectedCategory = 'all'; // all, books, mangas, reading
  final KavitaKomgaManager _serverManager = KavitaKomgaManager.instance;

  @override
  void initState() {
    super.initState();
    _serverManager.addListener(_onServerChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final repo = context.read<NixState>().preferencesRepo;
      _serverManager.loadFromRepository(repo);
    });
  }

  void _onServerChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _serverManager.removeListener(_onServerChanged);
    _searchController.dispose();
    super.dispose();
  }

  String? _resolveLocalFilePath(CulturalItem book) {
    final direct = book.externalIds['local_file_path'];
    if (direct is String && direct.isNotEmpty) return direct;
    final syn = book.synopsis;
    if (syn != null && syn.startsWith('Arquivo local: ')) {
      return syn.substring('Arquivo local: '.length).trim();
    }
    return null;
  }

  Future<void> _pickAndAddBook() async {
    try {
      final paths = await LocalImageHelper.filePickerAdapter.pickAttachments(
        allowedExtensions: const ['pdf', 'epub', 'cbz', 'cbr', 'md', 'txt'],
        allowMultiple: true,
      );
      if (paths.isEmpty || !mounted) return;

      final state = context.read<NixState>();
      int addedCount = 0;

      for (final path in paths) {
        final file = File(path);
        final filename = file.uri.pathSegments.isNotEmpty
            ? file.uri.pathSegments.last
            : path.split(Platform.pathSeparator).last;
        final ext = filename.contains('.')
            ? filename.split('.').last.toLowerCase()
            : 'txt';
        final isManga = ext == 'cbz' || ext == 'cbr';
        final itemId =
            'book_${DateTime.now().millisecondsSinceEpoch}_${path.hashCode.abs()}';

        final extracted = await EbookArchiveInspector.inspectLocalFile(
          filePath: path,
          itemId: itemId,
        );

        final creatorLabel = extracted.creator ??
            extracted.publisher ??
            (extracted.releaseYear != null
                ? '${extracted.releaseYear}'
                : (isManga ? 'Mangá Local' : 'Livro Local'));

        final newItem = CulturalItem(
          id: itemId,
          title: extracted.title,
          creator: extracted.creator,
          creatorOrYear: [
            if (extracted.creator != null) extracted.creator!,
            if (extracted.releaseYear != null) '${extracted.releaseYear}',
          ].isNotEmpty
              ? [
                  if (extracted.creator != null) extracted.creator!,
                  if (extracted.releaseYear != null) '${extracted.releaseYear}',
                ].join(' · ')
              : creatorLabel,
          releaseYear: extracted.releaseYear,
          category: isManga ? CulturalCategory.manga : CulturalCategory.books,
          monogram: extracted.title.trim().length >= 2
              ? extracted.title.trim().substring(0, 2).toUpperCase()
              : (extracted.title.isNotEmpty
                  ? extracted.title[0].toUpperCase()
                  : 'BK'),
          localImagePath: extracted.cachedCoverPath,
          synopsis: extracted.synopsis ?? 'Arquivo local: $path',
          genres: extracted.genres,
          externalIds: {'local_file_path': path},
          source: 'manual',
          format: ext,
          currentVolume: extracted.volumeNumber,
          totalVolumes: extracted.totalVolumes,
          ownedVolumes: extracted.volumeNumber != null
              ? [extracted.volumeNumber!]
              : const [1],
          readingDirection:
              extracted.readingDirection ?? (isManga ? 'rtl' : 'ltr'),
          comicInfo: extracted.comicInfo,
          tracking: CulturalTracking(
            stage: CulturalStage.active,
            current: 0,
            total: extracted.pageOrChapterCount,
          ),
        );

        state.addCulturalItem(newItem);
        addedCount++;
      }

      if (mounted && addedCount > 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '$addedCount obra(s) importada(s) com extração local de capa e metadados!',
            ),
            backgroundColor: NixColors.accentGreen,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao importar arquivo: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  Future<void> _importOrReplaceCover(CulturalItem book) async {
    try {
      final picked = await LocalImageHelper.filePickerAdapter.pickImage(
        allowedExtensions: const ['png', 'jpg', 'jpeg', 'webp'],
      );
      if (picked == null || picked.isEmpty || !mounted) return;
      final srcFile = File(picked);
      if (!srcFile.existsSync()) return;

      final ext = picked.contains('.')
          ? '.${picked.split('.').last.toLowerCase()}'
          : '.jpg';
      final safeId = book.id.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
      final coversDir = Directory(NixPlatformPaths.coversDirectory);
      await coversDir.create(recursive: true);
      final destPath = '${coversDir.path}${Platform.pathSeparator}${safeId}_custom$ext';
      await srcFile.copy(destPath);

      if (!mounted) return;
      final state = context.read<NixState>();
      state.addCulturalItem(book.copyWith(localImagePath: destPath));

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Capa atualizada para "${book.title}"!')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Falha ao atualizar capa: $e')),
      );
    }
  }

  void _openReader(CulturalItem book) {
    final path = _resolveLocalFilePath(book);
    if (path != null && File(path).existsSync()) {
      final lower = path.toLowerCase();
      if (lower.endsWith('.cbz') ||
          lower.endsWith('.epub') ||
          lower.endsWith('.md') ||
          lower.endsWith('.txt')) {
        NixEbookReaderDialog.show(context, item: book, filePath: path);
        return;
      }
      if (Platform.isLinux) {
        Process.start('xdg-open', [path], mode: ProcessStartMode.detached);
        return;
      } else if (Platform.isMacOS) {
        Process.start('open', [path], mode: ProcessStartMode.detached);
        return;
      } else if (Platform.isWindows) {
        Process.start(
          'cmd',
          ['/c', 'start', '', path],
          mode: ProcessStartMode.detached,
        );
        return;
      }
    }

    // Se a obra veio de Kavita/Komga ou do Acervo sem arquivo local anexado, abre o gerenciador completo
    BookMangaManagerSheet.showModal(context, item: book);
  }

  String _serverSummaryLabel() {
    final kavitaSt = _serverManager.statusFor(BookServerKind.kavita);
    final komgaSt = _serverManager.statusFor(BookServerKind.komga);
    if (kavitaSt == BookServerConnectionStatus.connected &&
        komgaSt == BookServerConnectionStatus.connected) {
      return 'Kavita & Komga: Conectados';
    }
    if (kavitaSt == BookServerConnectionStatus.connected) {
      return 'Kavita: Conectado';
    }
    if (komgaSt == BookServerConnectionStatus.connected) {
      return 'Komga: Conectado';
    }
    if (kavitaSt == BookServerConnectionStatus.syncing ||
        komgaSt == BookServerConnectionStatus.syncing) {
      return 'Sincronizando...';
    }
    if (kavitaSt == BookServerConnectionStatus.error ||
        komgaSt == BookServerConnectionStatus.error) {
      return 'Kavita/Komga (Erro)';
    }
    return 'Kavita / Komga';
  }

  @override
  Widget build(BuildContext context) {
    final nixState = context.watch<NixState>();
    // Fonte única e reativa compartilhada com o ambiente Media!
    final allBooksAndMangas = nixState.userProfile.culturalItems
        .where((i) => i.isBookOrManga)
        .toList();

    final query = _searchController.text.trim().toLowerCase();
    final filtered = allBooksAndMangas.where((book) {
      if (_selectedCategory == 'books' &&
          book.category != CulturalCategory.books) {
        return false;
      }
      if (_selectedCategory == 'mangas' &&
          book.category != CulturalCategory.manga) {
        return false;
      }
      if (_selectedCategory == 'reading' &&
          book.tracking.stage != CulturalStage.active) {
        return false;
      }
      if (query.isNotEmpty) {
        final matchesTitle = book.title.toLowerCase().contains(query) ||
            (book.originalTitle?.toLowerCase().contains(query) ?? false);
        final creatorStr = book.creator ?? book.creatorOrYear;
        final matchesCreator = creatorStr.toLowerCase().contains(query);
        if (!matchesTitle && !matchesCreator) return false;
      }
      return true;
    }).toList();

    // Contraste legível garantido inclusive no tema Nix Platinum (branco) ou Amarelo
    final accentBg = NixColors.accentPrimary;
    final accentFg =
        ThemeData.estimateBrightnessForColor(accentBg) == Brightness.light
            ? const Color(0xFF0A0912)
            : Colors.white;

    return Container(
      color: Colors.transparent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top Bar da Library
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            decoration: BoxDecoration(
              color: NixColors.surfaceDock.withValues(alpha: 0.68),
              border: Border(bottom: BorderSide(color: NixColors.surfaceBorder)),
            ),
            child: Wrap(
              spacing: 10,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.local_library_rounded,
                      size: 20,
                      color: NixColors.accentPrimary,
                    ),
                    const SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'LIBRARY // ACERVO DE LIVROS, MANGÁS & HQS',
                          style: TextStyle(
                            color: NixColors.textPrimary,
                            fontFamily: 'NixMono',
                            fontWeight: FontWeight.bold,
                            fontSize: 13.5,
                            letterSpacing: 0.9,
                          ),
                        ),
                        Text(
                          'Sincronizado com Media · Leitor CBZ (RTL/Zoom) & EPUB · ComicInfo.xml · Kavita & Komga',
                          style: TextStyle(
                            color: NixColors.textMuted,
                            fontFamily: 'NixMono',
                            fontSize: 10.5,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    OutlinedButton.icon(
                      key: const Key('library_kavita_komga_btn'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF22D3EE),
                        side: const BorderSide(color: Color(0xFF0891B2)),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            NixTokens.sharpBorders ? 0 : 6,
                          ),
                        ),
                      ),
                      onPressed: () => KavitaKomgaIntegrationSheet.show(context),
                      icon: const Icon(Icons.dns_outlined, size: 15),
                      label: Text(
                        _serverSummaryLabel(),
                        style: const TextStyle(
                          fontFamily: 'NixMono',
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    ElevatedButton.icon(
                      key: const Key('library_import_book_btn'),
                      onPressed: _pickAndAddBook,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: accentBg,
                        foregroundColor: accentFg,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 9,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            NixTokens.sharpBorders ? 0 : 6,
                          ),
                        ),
                      ),
                      icon: Icon(Icons.add_rounded, size: 16, color: accentFg),
                      label: Text(
                        'Importar CBZ / EPUB / PDF',
                        style: TextStyle(
                          color: accentFg,
                          fontFamily: 'NixMono',
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Filtros de Categoria + Campo de Pesquisa
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            decoration: BoxDecoration(
              color: NixColors.surfaceElevated.withValues(alpha: 0.5),
              border: Border(bottom: BorderSide(color: NixColors.surfaceBorder)),
            ),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 240, maxWidth: 420),
                  child: TextField(
                    controller: _searchController,
                    onChanged: (_) => setState(() {}),
                    style: TextStyle(
                      color: NixColors.textPrimary,
                      fontFamily: 'NixMono',
                      fontSize: 12,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Pesquisar livros e mangás por título ou autor...',
                      hintStyle: TextStyle(
                        color: NixColors.textDim,
                        fontFamily: 'NixMono',
                        fontSize: 11.5,
                      ),
                      prefixIcon: Icon(
                        Icons.search,
                        size: 16,
                        color: NixColors.iconSecondary,
                      ),
                      filled: true,
                      fillColor: NixColors.surfaceInput,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(4),
                        borderSide: BorderSide(color: NixColors.surfaceBorder),
                      ),
                    ),
                  ),
                ),
                _buildFilterChip(
                  'all',
                  'Todos (${allBooksAndMangas.length})',
                ),
                _buildFilterChip(
                  'books',
                  'Livros (${allBooksAndMangas.where((b) => b.category == CulturalCategory.books).length})',
                ),
                _buildFilterChip(
                  'mangas',
                  'Mangás (${allBooksAndMangas.where((b) => b.category == CulturalCategory.manga).length})',
                ),
                _buildFilterChip(
                  'reading',
                  'Lendo (${allBooksAndMangas.where((b) => b.tracking.stage == CulturalStage.active).length})',
                ),
              ],
            ),
          ),

          // Grid unificado de Livros & Mangás com Capas Reais
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.menu_book_outlined,
                            size: 48,
                            color: NixColors.textDim.withValues(alpha: 0.45),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            allBooksAndMangas.isEmpty
                                ? 'Nenhum livro ou mangá no acervo.\nImporte arquivos CBZ, EPUB, PDF ou Markdown, adicione obras pela aba Media ou sincronize seu servidor Kavita / Komga.'
                                : 'Nenhum resultado encontrado para o filtro atual.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: NixColors.textMuted,
                              fontFamily: 'NixMono',
                              fontSize: 12,
                              height: 1.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : GridView.builder(
                    padding: const EdgeInsets.all(18),
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 225,
                      childAspectRatio: 0.60,
                      crossAxisSpacing: 16,
                      mainAxisSpacing: 16,
                    ),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) =>
                        _buildBookCard(filtered[index]),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String key, String label) {
    final isSelected = _selectedCategory == key;
    return InkWell(
      onTap: () => setState(() => _selectedCategory = key),
      borderRadius: BorderRadius.circular(4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? NixColors.accentPrimary.withValues(alpha: 0.2)
              : NixColors.surfaceCard,
          border: Border.all(
            color: isSelected
                ? NixColors.accentPrimary
                : NixColors.surfaceBorder,
          ),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected
                ? NixColors.accentPrimary
                : NixColors.textSecondary,
            fontFamily: 'NixMono',
            fontSize: 11,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
    );
  }

  Widget _buildBookCard(CulturalItem book) {
    final state = context.read<NixState>();
    final hasProgress = (book.tracking.current ?? 0) > 0;
    final progressLabel = hasProgress
        ? (book.tracking.total != null && book.tracking.total! > 0
            ? '${book.tracking.current}/${book.tracking.total}'
            : '${book.tracking.current}')
        : book.category
            .trackingLabel(book.tracking.stage ?? CulturalStage.planned)
            .toUpperCase();

    return Container(
      key: Key('library_card_${book.id}'),
      decoration: BoxDecoration(
        color: NixColors.surfaceCard.withValues(alpha: 0.8),
        borderRadius: NixTokens.sharpBorders
            ? BorderRadius.zero
            : BorderRadius.circular(NixTokens.radiusSm),
        border: Border.all(color: NixColors.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Capa Real unificada com Media (`CulturalCoverArt`)
          Expanded(
            child: InkWell(
              onTap: () => _openReader(book),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ClipRRect(
                    borderRadius: NixTokens.sharpBorders
                        ? BorderRadius.zero
                        : const BorderRadius.vertical(top: Radius.circular(6)),
                    child: FittedBox(
                      fit: BoxFit.cover,
                      clipBehavior: Clip.hardEdge,
                      child: CulturalCoverArt(
                        item: book,
                        width: 180,
                        forceFlat: true,
                      ),
                    ),
                  ),
                  // Badge superior de status / progresso
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.78),
                        borderRadius: BorderRadius.circular(3),
                        border: Border.all(
                          color: NixColors.accentGreen.withValues(alpha: 0.7),
                          width: 0.8,
                        ),
                      ),
                      child: Text(
                        progressLabel,
                        style: TextStyle(
                          color: NixColors.accentGreen,
                          fontFamily: 'NixMono',
                          fontSize: 9.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  // Botão rápido para importar/substituir capa
                  Positioned(
                    top: 6,
                    left: 6,
                    child: Material(
                      color: Colors.black.withValues(alpha: 0.68),
                      borderRadius: BorderRadius.circular(4),
                      child: InkWell(
                        key: Key('library_replace_cover_${book.id}'),
                        borderRadius: BorderRadius.circular(4),
                        onTap: () => _importOrReplaceCover(book),
                        child: const Tooltip(
                          message: 'Importar ou substituir capa manualmente',
                          child: Padding(
                            padding: EdgeInsets.all(4),
                            child: Icon(
                              Icons.image_outlined,
                              size: 14,
                              color: Colors.white70,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Título, Autor/Volumes e Ações
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  book.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: NixColors.textPrimary,
                    fontFamily: 'NixMono',
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    book.creator ?? book.creatorOrYear,
                    if (book.format != null) book.format!.toUpperCase(),
                  ].where((s) => s.trim().isNotEmpty).join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: NixColors.textMuted,
                    fontFamily: 'NixMono',
                    fontSize: 10,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        key: Key('library_read_btn_${book.id}'),
                        onPressed: () => _openReader(book),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: NixColors.accentPrimary,
                          side: BorderSide(
                            color: NixColors.accentPrimary.withValues(alpha: 0.65),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          minimumSize: const Size(0, 28),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                        child: const Text(
                          'Ler / Abrir',
                          style: TextStyle(
                            fontFamily: 'NixMono',
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Tooltip(
                      message: 'Editar volumes, progresso e metadados ComicInfo.xml',
                      child: InkWell(
                        key: Key('library_manage_btn_${book.id}'),
                        onTap: () =>
                            BookMangaManagerSheet.showModal(context, item: book),
                        borderRadius: BorderRadius.circular(4),
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(
                            Icons.tune_rounded,
                            size: 16,
                            color: NixColors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                    Tooltip(
                      message: 'Remover do acervo',
                      child: InkWell(
                        onTap: () => state.removeCulturalItem(book.id),
                        borderRadius: BorderRadius.circular(4),
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(
                            Icons.delete_outline,
                            size: 16,
                            color: Colors.redAccent.withValues(alpha: 0.75),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
