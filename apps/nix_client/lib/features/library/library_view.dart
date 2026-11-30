import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/models/cultural_item.dart';
import '../../core/models/cultural_tracking.dart';
import '../../core/security/local_image_helper.dart';
import '../../core/theme/nix_colors.dart';
import '../../core/theme/nix_tokens.dart';
import '../../state/nix_state.dart';
import '../profile/book_manga_manager_sheet.dart';

/// Workspace 04: Acervo & Biblioteca Soberana (BookManager, Mangás, PDFs, Leitores).
class NixLibraryView extends StatefulWidget {
  const NixLibraryView({super.key});

  @override
  State<NixLibraryView> createState() => _NixLibraryViewState();
}

class _NixLibraryViewState extends State<NixLibraryView> {
  final TextEditingController _searchController = TextEditingController();
  String _selectedCategory = 'all'; // all, books, mangas, reading
  final List<CulturalItem> _localBooks = [];

  @override
  void initState() {
    super.initState();
    // Carrega itens culturais já salvos no perfil do usuário
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final state = context.read<NixState>();
      final items = state.userProfile.culturalItems
          .where((i) =>
              i.category == CulturalCategory.books ||
              i.category == CulturalCategory.manga)
          .toList();
      setState(() {
        _localBooks.addAll(items);
      });
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _pickAndAddBook() async {
    try {
      final paths = await LocalImageHelper.filePickerAdapter.pickAttachments(
        allowedExtensions: ['pdf', 'epub', 'cbz', 'cbr', 'md', 'txt'],
        allowMultiple: true,
      );

      if (paths.isEmpty) return;

      final state = context.read<NixState>();
      for (final path in paths) {
        final file = File(path);
        final filename = file.uri.pathSegments.last;
        final nameWithoutExt = filename.contains('.')
            ? filename.substring(0, filename.lastIndexOf('.'))
            : filename;
        final ext = filename.split('.').last.toLowerCase();
        final isManga = ext == 'cbz' || ext == 'cbr';

        final newItem = CulturalItem(
          id: 'book_${DateTime.now().millisecondsSinceEpoch}_${nameWithoutExt.hashCode}',
          title: nameWithoutExt,
          creatorOrYear: 'Autor Local (${DateTime.now().year})',
          creator: 'Autor Local',
          releaseYear: DateTime.now().year,
          category: isManga ? CulturalCategory.manga : CulturalCategory.books,
          monogram: nameWithoutExt.isNotEmpty
              ? nameWithoutExt.substring(0, 1).toUpperCase()
              : 'B',
          rating: '5.0',
          synopsis: 'Arquivo local: $path',
          format: ext,
          tracking: const CulturalTracking(
            stage: CulturalStage.active,
            current: 0,
            total: 100,
          ),
        );

        setState(() {
          _localBooks.insert(0, newItem);
        });

        // Persiste no estado e banco real
        state.addCulturalItem(newItem);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${paths.length} item(ns) adicionado(s) ao acervo!'),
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

  void _openReader(CulturalItem book) {
    // Se for arquivo local de texto ou markdown, exibe leitor embutido
    final path = book.synopsis != null &&
            book.synopsis!.startsWith('Arquivo local: ')
        ? book.synopsis!.substring('Arquivo local: '.length)
        : null;

    if (path != null && (path.endsWith('.md') || path.endsWith('.txt'))) {
      _showEmbeddedTextReader(book.title, path);
      return;
    }

    // Caso contrário abre leitor seguro do sistema operacional
    if (path != null) {
      if (Platform.isLinux) {
        Process.run('xdg-open', [path]);
      } else if (Platform.isMacOS) {
        Process.run('open', [path]);
      } else if (Platform.isWindows) {
        Process.run('powershell.exe', ['Start-Process', path]);
      }
    } else {
      // Abre gerenciador de volumes e metadados
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => BookMangaManagerSheet(
          item: book,
          onClose: () => Navigator.pop(context),
        ),
      );
    }
  }

  void _showEmbeddedTextReader(String title, String path) {
    showDialog<void>(
      context: context,
      builder: (ctx) {
        String content = '';
        try {
          content = File(path).readAsStringSync();
        } catch (e) {
          content = 'Não foi possível ler o arquivo: $e';
        }

        return Dialog(
          backgroundColor: Colors.black,
          insetPadding: const EdgeInsets.all(24),
          child: Container(
            width: 800,
            height: 600,
            decoration: BoxDecoration(
              color: const Color(0xFF07090E),
              borderRadius: BorderRadius.circular(NixTokens.radiusSm),
              border: Border.all(
                color: NixColors.accentPrimary.withValues(alpha: 0.8),
                width: 1.2,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: NixColors.surfaceDock,
                    border: Border(
                      bottom: BorderSide(color: NixColors.surfaceBorder),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.article_outlined,
                          size: 18, color: NixColors.accentPrimary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'LEITOR // $title',
                          style: TextStyle(
                            color: NixColors.textPrimary,
                            fontFamily: 'monospace',
                            fontWeight: FontWeight.bold,
                            fontSize: 12.5,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Icons.close, size: 18),
                        color: NixColors.textMuted,
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: SelectableText(
                      content,
                      style: TextStyle(
                        color: NixColors.textSecondary,
                        fontFamily: 'monospace',
                        fontSize: 12.5,
                        height: 1.5,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final query = _searchController.text.trim().toLowerCase();

    final filtered = _localBooks.where((book) {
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
        final matchesTitle = book.title.toLowerCase().contains(query);
        final creatorStr = book.creator ?? book.creatorOrYear;
        final matchesCreator = creatorStr.toLowerCase().contains(query);
        if (!matchesTitle && !matchesCreator) return false;
      }
      return true;
    }).toList();

    return Container(
      color: Colors.transparent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top Bar do Workspace 04
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            decoration: BoxDecoration(
              color: NixColors.surfaceDock.withValues(alpha: 0.65),
              border: Border(bottom: BorderSide(color: NixColors.surfaceBorder)),
            ),
            child: Row(
              children: [
                Icon(Icons.local_library_rounded,
                    size: 20, color: NixColors.accentPrimary),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '04 LIBRARY // ACERVO SOBERANO',
                      style: TextStyle(
                        color: NixColors.textPrimary,
                        fontFamily: 'monospace',
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        letterSpacing: 1.1,
                      ),
                    ),
                    Text(
                      'BookManager · Kavita/Komga · ComicInfo.xml · Leitores de PDF e Markdown',
                      style: TextStyle(
                        color: NixColors.textMuted,
                        fontFamily: 'monospace',
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                ElevatedButton.icon(
                  onPressed: _pickAndAddBook,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: NixColors.accentPrimary,
                    foregroundColor: Colors.white,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text(
                    '[+ Adicionar Livro / Documento]',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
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
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: TextField(
                    controller: _searchController,
                    onChanged: (_) => setState(() {}),
                    style: TextStyle(
                      color: NixColors.textPrimary,
                      fontFamily: 'monospace',
                      fontSize: 12,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Pesquisar acervo por título ou autor...',
                      hintStyle: TextStyle(
                        color: NixColors.textDim,
                        fontFamily: 'monospace',
                        fontSize: 12,
                      ),
                      prefixIcon: Icon(Icons.search,
                          size: 16, color: NixColors.iconSecondary),
                      filled: true,
                      fillColor: NixColors.surfaceInput,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(4),
                        borderSide: BorderSide(color: NixColors.surfaceBorder),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(4),
                        borderSide: BorderSide(
                          color: NixColors.accentPrimary.withValues(alpha: 0.8),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                _buildFilterChip('all', 'Todos (${_localBooks.length})'),
                const SizedBox(width: 8),
                _buildFilterChip(
                  'books',
                  'Livros (${_localBooks.where((b) => b.category == CulturalCategory.books).length})',
                ),
                const SizedBox(width: 8),
                _buildFilterChip(
                  'mangas',
                  'Mangás (${_localBooks.where((b) => b.category == CulturalCategory.manga).length})',
                ),
                const SizedBox(width: 8),
                _buildFilterChip(
                  'reading',
                  'Lendo (${_localBooks.where((b) => b.tracking.stage == CulturalStage.active).length})',
                ),
              ],
            ),
          ),

          // Grid de Livros / Acervo
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.menu_book_outlined,
                          size: 48,
                          color: NixColors.textDim.withValues(alpha: 0.4),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _localBooks.isEmpty
                              ? 'Nenhum item no acervo local ainda.\nClique em "[+ Adicionar Livro / Documento]" para importar PDF, EPUB, CBZ, CBR ou Markdown.'
                              : 'Nenhum resultado encontrado para o filtro atual.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: NixColors.textMuted,
                            fontFamily: 'monospace',
                            fontSize: 12,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  )
                : GridView.builder(
                    padding: const EdgeInsets.all(20),
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 220,
                      childAspectRatio: 0.65,
                      crossAxisSpacing: 16,
                      mainAxisSpacing: 16,
                    ),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final book = filtered[index];
                      return _buildBookCard(book);
                    },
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
            width: 1,
          ),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected
                ? NixColors.accentPrimary
                : NixColors.textSecondary,
            fontFamily: 'monospace',
            fontSize: 11,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
    );
  }

  Widget _buildBookCard(CulturalItem book) {
    return Container(
      decoration: BoxDecoration(
        color: NixColors.surfaceCard.withValues(alpha: 0.7),
        borderRadius: NixTokens.sharpBorders ? BorderRadius.zero : BorderRadius.circular(NixTokens.radiusSm),
        border: Border.all(
          color: NixColors.surfaceBorder,
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Capa
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                Container(
                  color: const Color(0xFF0B0E14),
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          book.category == CulturalCategory.manga
                              ? Icons.menu_book_rounded
                              : Icons.auto_stories_rounded,
                          size: 36,
                          color: NixColors.accentPrimary.withValues(alpha: 0.5),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          book.category == CulturalCategory.manga
                              ? 'MANGÁ'
                              : 'LIVRO',
                          style: TextStyle(
                            color: NixColors.accentPrimary,
                            fontFamily: 'monospace',
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  top: 6,
                  right: 6,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.75),
                      borderRadius: BorderRadius.circular(3),
                      border: Border.all(
                        color: NixColors.accentGreen.withValues(alpha: 0.6),
                        width: 0.8,
                      ),
                    ),
                    child: Text(
                      book.tracking.stage == CulturalStage.active
                          ? 'LENDO'
                          : 'SALVO',
                      style: TextStyle(
                        color: NixColors.accentGreen,
                        fontFamily: 'monospace',
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Informações e Ações
          Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  book.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: NixColors.textPrimary,
                    fontFamily: 'monospace',
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  book.creator ?? book.creatorOrYear,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: NixColors.textMuted,
                    fontFamily: 'monospace',
                    fontSize: 10,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => _openReader(book),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: NixColors.accentPrimary,
                          side: BorderSide(
                            color: NixColors.accentPrimary.withValues(alpha: 0.6),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                        child: const Text(
                          'Ler / Abrir',
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    InkWell(
                      onTap: () {
                        setState(() {
                          _localBooks.removeWhere((b) => b.id == book.id);
                        });
                        final state = context.read<NixState>();
                        state.removeCulturalItem(book.id);
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Icon(
                          Icons.delete_outline,
                          size: 16,
                          color: Colors.redAccent.withValues(alpha: 0.7),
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
