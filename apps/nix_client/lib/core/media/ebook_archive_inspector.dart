import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:html/parser.dart' as html_parser;
import '../security/platform_runtime.dart';

/// Entrada individual lida de um arquivo PKZIP (`.cbz` ou `.epub`) sem dependências externas.
class ZipArchiveEntry {
  final String name;
  final int compressionMethod;
  final int compressedSize;
  final int uncompressedSize;
  final int localHeaderOffset;

  const ZipArchiveEntry({
    required this.name,
    required this.compressionMethod,
    required this.compressedSize,
    required this.uncompressedSize,
    required this.localHeaderOffset,
  });
}

/// Metadados e capa reais extraídos localmente de arquivos `.cbz`, `.epub`, `.md` ou `.txt`.
class ExtractedEbookMetadata {
  final String title;
  final String? series;
  final String? creator;
  final String? publisher;
  final int? releaseYear;
  final int? volumeNumber;
  final int? totalVolumes;
  final int? pageOrChapterCount;
  final String? synopsis;
  final List<String> genres;
  final String? readingDirection; // 'rtl' ou 'ltr'
  final String? cachedCoverPath;
  final Map<String, dynamic> comicInfo;

  const ExtractedEbookMetadata({
    required this.title,
    this.series,
    this.creator,
    this.publisher,
    this.releaseYear,
    this.volumeNumber,
    this.totalVolumes,
    this.pageOrChapterCount,
    this.synopsis,
    this.genres = const [],
    this.readingDirection,
    this.cachedCoverPath,
    this.comicInfo = const {},
  });
}

/// Capítulo textual extraído de um `.epub` para o leitor embutido.
class EpubReadableChapter {
  final String title;
  final String plainText;

  const EpubReadableChapter({
    required this.title,
    required this.plainText,
  });
}

/// Leitor nativo em Dart puro para arquivos PKZIP (`.cbz` e `.epub`),
/// extraindo `ComicInfo.xml`, metadados OPF Dublin Core, capas reais para
/// `NixPlatformPaths.coversDirectory`, páginas de mangá/HQ e capítulos EPUB.
class EbookArchiveInspector {
  EbookArchiveInspector._();

  static const Set<String> _imageExtensions = {
    '.jpg',
    '.jpeg',
    '.png',
    '.webp',
    '.gif',
    '.bmp',
  };

  /// Lista todas as entradas do diretório central de um arquivo ZIP (`.cbz` / `.epub`).
  static List<ZipArchiveEntry> listZipEntries(Uint8List bytes) {
    if (bytes.length < 22) return const [];
    final data = ByteData.sublistView(bytes);

    // Localiza End of Central Directory (0x06054b50) de trás para frente
    int eocdOffset = -1;
    final minSearch = (bytes.length - 65557).clamp(0, bytes.length - 22);
    for (int i = bytes.length - 22; i >= minSearch; i--) {
      if (data.getUint32(i, Endian.little) == 0x06054b50) {
        eocdOffset = i;
        break;
      }
    }
    if (eocdOffset < 0) return const [];

    final totalEntries = data.getUint16(eocdOffset + 10, Endian.little);
    final cdSize = data.getUint32(eocdOffset + 12, Endian.little);
    final cdOffset = data.getUint32(eocdOffset + 16, Endian.little);
    if (cdOffset + cdSize > bytes.length) return const [];

    final entries = <ZipArchiveEntry>[];
    int ptr = cdOffset;
    for (int idx = 0; idx < totalEntries && ptr + 46 <= bytes.length; idx++) {
      final sig = data.getUint32(ptr, Endian.little);
      if (sig != 0x02014b50) break;

      final method = data.getUint16(ptr + 10, Endian.little);
      final compSize = data.getUint32(ptr + 20, Endian.little);
      final uncompSize = data.getUint32(ptr + 24, Endian.little);
      final nameLen = data.getUint16(ptr + 28, Endian.little);
      final extraLen = data.getUint16(ptr + 30, Endian.little);
      final commentLen = data.getUint16(ptr + 32, Endian.little);
      final localOffset = data.getUint32(ptr + 42, Endian.little);

      if (ptr + 46 + nameLen > bytes.length) break;
      final nameBytes = bytes.sublist(ptr + 46, ptr + 46 + nameLen);
      final name = utf8.decode(nameBytes, allowMalformed: true);

      entries.add(
        ZipArchiveEntry(
          name: name,
          compressionMethod: method,
          compressedSize: compSize,
          uncompressedSize: uncompSize,
          localHeaderOffset: localOffset,
        ),
      );
      ptr += 46 + nameLen + extraLen + commentLen;
    }
    return entries;
  }

  /// Descompacta os bytes brutos de uma entrada específica do arquivo ZIP.
  static Uint8List? extractEntryBytes(Uint8List archiveBytes, ZipArchiveEntry entry) {
    final offset = entry.localHeaderOffset;
    if (offset + 30 > archiveBytes.length) return null;
    final data = ByteData.sublistView(archiveBytes);
    if (data.getUint32(offset, Endian.little) != 0x04034b50) return null;

    final nameLen = data.getUint16(offset + 26, Endian.little);
    final extraLen = data.getUint16(offset + 28, Endian.little);
    final dataStart = offset + 30 + nameLen + extraLen;
    final dataEnd = dataStart + entry.compressedSize;
    if (dataStart < 0 || dataEnd > archiveBytes.length) return null;

    final slice = archiveBytes.sublist(dataStart, dataEnd);
    if (entry.compressionMethod == 0) {
      return slice;
    }
    if (entry.compressionMethod == 8) {
      try {
        return Uint8List.fromList(ZLibCodec(raw: true).decode(slice));
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  static bool _isImageName(String name) {
    if (name.endsWith('/')) return false;
    final lower = name.toLowerCase();
    if (lower.contains('__macosx/')) return false;
    return _imageExtensions.any(lower.endsWith);
  }

  static String _extensionOf(String name) {
    final dot = name.lastIndexOf('.');
    if (dot < 0) return '.jpg';
    final ext = name.substring(dot).toLowerCase();
    return _imageExtensions.contains(ext) ? ext : '.jpg';
  }

  static String? _readXmlTag(String xml, String tagName) {
    final re = RegExp(
      '<(?:[a-zA-Z0-9_-]+:)?$tagName(?:\\s[^>]*)?>(.*?)</(?:[a-zA-Z0-9_-]+:)?$tagName>',
      caseSensitive: false,
      dotAll: true,
    );
    final m = re.firstMatch(xml);
    if (m == null) return null;
    final raw = m.group(1)?.trim() ?? '';
    if (raw.isEmpty) return null;
    return _unescapeXml(raw);
  }

  static List<String> _readAllXmlTags(String xml, String tagName) {
    final re = RegExp(
      '<(?:[a-zA-Z0-9_-]+:)?$tagName(?:\\s[^>]*)?>(.*?)</(?:[a-zA-Z0-9_-]+:)?$tagName>',
      caseSensitive: false,
      dotAll: true,
    );
    return re
        .allMatches(xml)
        .map((m) => _unescapeXml(m.group(1)?.trim() ?? ''))
        .where((s) => s.isNotEmpty)
        .toList();
  }

  static String _unescapeXml(String s) {
    return s
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&apos;', "'")
        .replaceAll(RegExp(r'<[^>]+>'), ' ')
        .replaceAll(RegExp(r'\s{2,}'), ' ')
        .trim();
  }

  static Future<String?> _saveCoverToCache(
    String itemId,
    Uint8List imageBytes,
    String ext,
  ) async {
    if (imageBytes.isEmpty) return null;
    try {
      final safeId = itemId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
      final coversDir = Directory(NixPlatformPaths.coversDirectory);
      await coversDir.create(recursive: true);
      final outPath = '${coversDir.path}${Platform.pathSeparator}$safeId$ext';
      await File(outPath).writeAsBytes(imageBytes, flush: true);
      return outPath;
    } catch (_) {
      return null;
    }
  }

  /// Inspeciona um arquivo local (`.cbz`, `.epub`, `.pdf`, `.md`, `.txt`) e extrai
  /// capa real para `NixPlatformPaths.coversDirectory` + metadados estruturados.
  static Future<ExtractedEbookMetadata> inspectLocalFile({
    required String filePath,
    required String itemId,
  }) async {
    final file = File(filePath);
    final fileName = file.uri.pathSegments.isNotEmpty
        ? file.uri.pathSegments.last
        : filePath.split(Platform.pathSeparator).last;
    final dot = fileName.lastIndexOf('.');
    final fallbackTitle = dot > 0 ? fileName.substring(0, dot) : fileName;
    final ext = dot > 0 ? fileName.substring(dot + 1).toLowerCase() : '';

    // Verifica se há capa sidecar na mesma pasta (cover.jpg, folder.jpg, <nome>.jpg)
    String? sidecarCover;
    try {
      final parent = file.parent;
      for (final cand in [
        '$fallbackTitle.jpg',
        '$fallbackTitle.png',
        '$fallbackTitle.webp',
        'cover.jpg',
        'cover.png',
        'folder.jpg',
      ]) {
        final f = File('${parent.path}${Platform.pathSeparator}$cand');
        if (f.existsSync()) {
          final bytes = await f.readAsBytes();
          sidecarCover = await _saveCoverToCache(
            itemId,
            bytes,
            _extensionOf(cand),
          );
          if (sidecarCover != null) break;
        }
      }
    } catch (_) {}

    if (!file.existsSync()) {
      return ExtractedEbookMetadata(
        title: fallbackTitle,
        cachedCoverPath: sidecarCover,
      );
    }

    if (ext == 'cbz') {
      return _inspectCbz(file, itemId, fallbackTitle, sidecarCover);
    }
    if (ext == 'epub') {
      return _inspectEpub(file, itemId, fallbackTitle, sidecarCover);
    }

    return ExtractedEbookMetadata(
      title: fallbackTitle,
      cachedCoverPath: sidecarCover,
    );
  }

  static Future<ExtractedEbookMetadata> _inspectCbz(
    File file,
    String itemId,
    String fallbackTitle,
    String? sidecarCover,
  ) async {
    try {
      final bytes = await file.readAsBytes();
      final entries = listZipEntries(bytes);

      // 1. Páginas de imagem ordenadas naturalmente
      final imageEntries = entries.where((e) => _isImageName(e.name)).toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

      String? coverPath = sidecarCover;
      if (coverPath == null && imageEntries.isNotEmpty) {
        final coverCandidate = imageEntries.firstWhere(
          (e) => e.name.toLowerCase().contains('cover'),
          orElse: () => imageEntries.first,
        );
        final imgBytes = extractEntryBytes(bytes, coverCandidate);
        if (imgBytes != null && imgBytes.isNotEmpty) {
          coverPath = await _saveCoverToCache(
            itemId,
            imgBytes,
            _extensionOf(coverCandidate.name),
          );
        }
      }

      // 2. ComicInfo.xml se presente dentro do CBZ
      final comicInfoEntry = entries
          .where((e) => e.name.toLowerCase().endsWith('comicinfo.xml'))
          .firstOrNull;
      if (comicInfoEntry != null) {
        final xmlBytes = extractEntryBytes(bytes, comicInfoEntry);
        if (xmlBytes != null) {
          final xml = utf8.decode(xmlBytes, allowMalformed: true);
          final title = _readXmlTag(xml, 'Title');
          final series = _readXmlTag(xml, 'Series');
          final writer = _readXmlTag(xml, 'Writer');
          final penciller = _readXmlTag(xml, 'Penciller');
          final publisher = _readXmlTag(xml, 'Publisher');
          final summary = _readXmlTag(xml, 'Summary');
          final year = int.tryParse(_readXmlTag(xml, 'Year') ?? '');
          final volume = int.tryParse(
            _readXmlTag(xml, 'Volume') ?? _readXmlTag(xml, 'Number') ?? '',
          );
          final count = int.tryParse(_readXmlTag(xml, 'Count') ?? '');
          final pageCount =
              int.tryParse(_readXmlTag(xml, 'PageCount') ?? '') ??
                  imageEntries.length;
          final genreStr = _readXmlTag(xml, 'Genre');
          final ageRating = _readXmlTag(xml, 'AgeRating');
          final mangaTag = (_readXmlTag(xml, 'Manga') ?? '').toLowerCase();
          final readingDir =
              mangaTag.contains('yes') || mangaTag.contains('righttoleft')
                  ? 'rtl'
                  : null;

          final genres = genreStr != null
              ? genreStr
                  .split(',')
                  .map((s) => s.trim())
                  .where((s) => s.isNotEmpty)
                  .toList()
              : const <String>[];

          final displayTitle = (series != null && series.isNotEmpty)
              ? (volume != null ? '$series Vol. $volume' : series)
              : (title ?? fallbackTitle);

          return ExtractedEbookMetadata(
            title: displayTitle,
            series: series ?? displayTitle,
            creator: writer ?? penciller,
            publisher: publisher,
            releaseYear: year,
            volumeNumber: volume,
            totalVolumes: count,
            pageOrChapterCount: pageCount > 0 ? pageCount : null,
            synopsis: summary,
            genres: genres,
            readingDirection: readingDir ?? 'rtl',
            cachedCoverPath: coverPath,
            comicInfo: {
              if (series != null) 'series': series,
              if (writer != null) 'writer': writer,
              if (penciller != null) 'penciller': penciller,
              if (publisher != null) 'publisher': publisher,
              if (ageRating != null) 'ageRating': ageRating,
            },
          );
        }
      }

      return ExtractedEbookMetadata(
        title: fallbackTitle,
        pageOrChapterCount: imageEntries.isNotEmpty ? imageEntries.length : null,
        readingDirection: 'rtl',
        cachedCoverPath: coverPath,
      );
    } catch (_) {
      return ExtractedEbookMetadata(
        title: fallbackTitle,
        cachedCoverPath: sidecarCover,
      );
    }
  }

  static Future<ExtractedEbookMetadata> _inspectEpub(
    File file,
    String itemId,
    String fallbackTitle,
    String? sidecarCover,
  ) async {
    try {
      final bytes = await file.readAsBytes();
      final entries = listZipEntries(bytes);

      // Localiza OPF via META-INF/container.xml ou extensão .opf
      String? opfPath;
      final containerEntry = entries
          .where((e) => e.name.toLowerCase() == 'meta-inf/container.xml')
          .firstOrNull;
      if (containerEntry != null) {
        final cBytes = extractEntryBytes(bytes, containerEntry);
        if (cBytes != null) {
          final cXml = utf8.decode(cBytes, allowMalformed: true);
          final m = RegExp(r'full-path\s*=\s*"([^"]+)"').firstMatch(cXml);
          opfPath = m?.group(1);
        }
      }
      final opfEntry = (opfPath != null
              ? entries.where((e) => e.name == opfPath).firstOrNull
              : null) ??
          entries.where((e) => e.name.toLowerCase().endsWith('.opf')).firstOrNull;

      String? title;
      String? creator;
      String? publisher;
      String? description;
      int? year;
      List<String> subjects = const [];
      String? coverHref;
      String opfDir = '';

      if (opfEntry != null) {
        final slash = opfEntry.name.lastIndexOf('/');
        if (slash >= 0) {
          opfDir = opfEntry.name.substring(0, slash + 1);
        }
        final opfBytes = extractEntryBytes(bytes, opfEntry);
        if (opfBytes != null) {
          final opfXml = utf8.decode(opfBytes, allowMalformed: true);
          title = _readXmlTag(opfXml, 'title');
          creator = _readXmlTag(opfXml, 'creator');
          publisher = _readXmlTag(opfXml, 'publisher');
          description = _readXmlTag(opfXml, 'description');
          final dateStr = _readXmlTag(opfXml, 'date');
          if (dateStr != null) {
            final ym = RegExp(r'\b(18\d{2}|19\d{2}|20\d{2})\b').firstMatch(dateStr);
            if (ym != null) year = int.tryParse(ym.group(1)!);
          }
          subjects = _readAllXmlTags(opfXml, 'subject');

          // Procura item de capa no manifest OPF
          final propCover = RegExp(
            r'<item\b[^>]*properties="[^"]*cover-image[^"]*"[^>]*href="([^"]+)"',
            caseSensitive: false,
          ).firstMatch(opfXml);
          final propCoverRev = RegExp(
            r'<item\b[^>]*href="([^"]+)"[^>]*properties="[^"]*cover-image[^"]*"',
            caseSensitive: false,
          ).firstMatch(opfXml);
          if (propCover != null) {
            coverHref = propCover.group(1);
          } else if (propCoverRev != null) {
            coverHref = propCoverRev.group(1);
          } else {
            final metaCover = RegExp(
              r'<meta\b[^>]*name="cover"[^>]*content="([^"]+)"',
              caseSensitive: false,
            ).firstMatch(opfXml);
            final coverId = metaCover?.group(1);
            if (coverId != null) {
              final itemMatch = RegExp(
                '<item\\b[^>]*id="${RegExp.escape(coverId)}"[^>]*href="([^"]+)"',
                caseSensitive: false,
              ).firstMatch(opfXml);
              coverHref = itemMatch?.group(1);
            }
          }
        }
      }

      String? coverPath = sidecarCover;
      if (coverPath == null) {
        ZipArchiveEntry? coverImgEntry;
        if (coverHref != null) {
          final resolvedHref = Uri.decodeFull('$opfDir$coverHref');
          coverImgEntry = entries
              .where(
                (e) =>
                    e.name == resolvedHref ||
                    e.name.endsWith('/$coverHref') ||
                    e.name == coverHref,
              )
              .firstOrNull;
        }
        coverImgEntry ??= entries
            .where(
              (e) =>
                  _isImageName(e.name) &&
                  e.name.toLowerCase().contains('cover'),
            )
            .firstOrNull;
        final imageEntries = entries.where((e) => _isImageName(e.name)).toList();
        coverImgEntry ??= imageEntries.firstOrNull;

        if (coverImgEntry != null) {
          final imgBytes = extractEntryBytes(bytes, coverImgEntry);
          if (imgBytes != null && imgBytes.isNotEmpty) {
            coverPath = await _saveCoverToCache(
              itemId,
              imgBytes,
              _extensionOf(coverImgEntry.name),
            );
          }
        }
      }

      final htmlChapters = entries
          .where(
            (e) =>
                e.name.toLowerCase().endsWith('.xhtml') ||
                e.name.toLowerCase().endsWith('.html') ||
                e.name.toLowerCase().endsWith('.htm'),
          )
          .length;

      return ExtractedEbookMetadata(
        title: (title != null && title.isNotEmpty) ? title : fallbackTitle,
        creator: creator,
        publisher: publisher,
        releaseYear: year,
        pageOrChapterCount: htmlChapters > 0 ? htmlChapters : null,
        synopsis: description,
        genres: subjects,
        readingDirection: 'ltr',
        cachedCoverPath: coverPath,
        comicInfo: {
          if (publisher != null) 'publisher': publisher,
          if (creator != null) 'writer': creator,
        },
      );
    } catch (_) {
      return ExtractedEbookMetadata(
        title: fallbackTitle,
        cachedCoverPath: sidecarCover,
      );
    }
  }

  /// Extrai todas as páginas de imagem de um arquivo `.cbz` para leitura embutida.
  static Future<List<Uint8List>> extractCbzPages(String filePath) async {
    final file = File(filePath);
    if (!file.existsSync()) return const [];
    final bytes = Platform.environment.containsKey('FLUTTER_TEST')
        ? file.readAsBytesSync()
        : await file.readAsBytes();
    final entries = listZipEntries(bytes)
        .where((e) => _isImageName(e.name))
        .toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

    final pages = <Uint8List>[];
    for (final entry in entries) {
      final img = extractEntryBytes(bytes, entry);
      if (img != null && img.isNotEmpty) {
        pages.add(img);
      }
    }
    return pages;
  }

  /// Extrai os capítulos legíveis de um arquivo `.epub`.
  static Future<List<EpubReadableChapter>> extractEpubChapters(String filePath) async {
    final file = File(filePath);
    if (!file.existsSync()) return const [];
    final bytes = Platform.environment.containsKey('FLUTTER_TEST')
        ? file.readAsBytesSync()
        : await file.readAsBytes();
    final entries = listZipEntries(bytes);

    // Determina ordem de leitura pelo spine do OPF quando disponível
    final orderedEntries = <ZipArchiveEntry>[];
    final opfEntry = entries
        .where((e) => e.name.toLowerCase().endsWith('.opf'))
        .firstOrNull;
    if (opfEntry != null) {
      final slash = opfEntry.name.lastIndexOf('/');
      final opfDir = slash >= 0 ? opfEntry.name.substring(0, slash + 1) : '';
      final opfBytes = extractEntryBytes(bytes, opfEntry);
      if (opfBytes != null) {
        final opfXml = utf8.decode(opfBytes, allowMalformed: true);
        final idToHref = <String, String>{};
        for (final m in RegExp(
          r'<item\b[^>]*id="([^"]+)"[^>]*href="([^"]+)"',
          caseSensitive: false,
        ).allMatches(opfXml)) {
          idToHref[m.group(1)!] = Uri.decodeFull('$opfDir${m.group(2)!}');
        }
        for (final m in RegExp(
          r'<itemref\b[^>]*idref="([^"]+)"',
          caseSensitive: false,
        ).allMatches(opfXml)) {
          final href = idToHref[m.group(1)!];
          if (href != null) {
            final found = entries.where((e) => e.name == href).firstOrNull;
            if (found != null) orderedEntries.add(found);
          }
        }
      }
    }

    if (orderedEntries.isEmpty) {
      orderedEntries.addAll(
        entries.where((e) {
          final lower = e.name.toLowerCase();
          return (lower.endsWith('.xhtml') ||
                  lower.endsWith('.html') ||
                  lower.endsWith('.htm')) &&
              !lower.contains('toc') &&
              !lower.contains('nav');
        }).toList()
          ..sort((a, b) => a.name.compareTo(b.name)),
      );
    }

    final chapters = <EpubReadableChapter>[];
    int idx = 0;
    for (final entry in orderedEntries) {
      final rawBytes = extractEntryBytes(bytes, entry);
      if (rawBytes == null) continue;
      final htmlStr = utf8.decode(rawBytes, allowMalformed: true);
      final doc = html_parser.parse(htmlStr);
      final heading = doc.querySelector('h1, h2, h3, title')?.text.trim();
      for (final el in doc.querySelectorAll('script, style')) {
        el.remove();
      }
      final bodyText = (doc.body?.text ?? doc.documentElement?.text ?? '')
          .replaceAll(RegExp(r'\n{3,}'), '\n\n')
          .trim();
      if (bodyText.length < 10) continue;
      idx++;
      chapters.add(
        EpubReadableChapter(
          title: (heading != null && heading.isNotEmpty)
              ? heading
              : 'Capítulo $idx',
          plainText: bodyText,
        ),
      );
    }
    return chapters;
  }
}
