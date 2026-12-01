import '../../core/media/catalog_database.dart';
import '../../core/models/cultural_item.dart';
import '../../core/torrent_index/models/torrent_record.dart';

/// Metadados técnicos reais extraídos deterministicamente de um release indexado.
/// Campos não informados no título/tags permanecem `null` ou vazios (zero dados fictícios).
class ParsedTorrentRelease {
  final TorrentIndexRecord record;
  final String canonicalWorkTitle;
  final String normalizedWorkKey;
  final int? releaseYear;
  final int? seasonNumber;
  final int? episodeNumber;
  final bool isSeasonPack;
  final String? resolution; // '2160p', '1440p', '1080p', '720p', '480p'
  final String? codec; // 'AV1', 'HEVC/x265', 'H.264/x264', 'FLAC', 'MP3', 'OPUS'
  final String? qualitySource; // 'REMUX', 'BluRay', 'WEB-DL', 'WEBRip', 'HDTV', 'DVDRip', 'CBZ', 'EPUB', 'PDF'
  final String? hdrBadge; // 'DV/HDR', 'HDR10+', 'HDR', '10-bit'
  final List<String> audioLanguages;
  final List<String> subtitleLanguages;

  const ParsedTorrentRelease({
    required this.record,
    required this.canonicalWorkTitle,
    required this.normalizedWorkKey,
    this.releaseYear,
    this.seasonNumber,
    this.episodeNumber,
    this.isSeasonPack = false,
    this.resolution,
    this.codec,
    this.qualitySource,
    this.hdrBadge,
    this.audioLanguages = const [],
    this.subtitleLanguages = const [],
  });

  String? get episodeTag {
    if (seasonNumber != null && episodeNumber != null) {
      return 'S${seasonNumber!.toString().padLeft(2, '0')}E${episodeNumber!.toString().padLeft(2, '0')}';
    }
    if (seasonNumber != null && isSeasonPack) {
      return 'S${seasonNumber!.toString().padLeft(2, '0')} (Temporada)';
    }
    if (seasonNumber != null) {
      return 'T${seasonNumber!.toString().padLeft(2, '0')}';
    }
    if (episodeNumber != null) {
      return 'Ep. ${episodeNumber!.toString().padLeft(2, '0')}';
    }
    return null;
  }

  List<String> get providerNames {
    final names = <String>{
      if (record.sourceName.trim().isNotEmpty) record.sourceName.trim(),
      for (final p in record.provenances)
        if (p.sourceName.trim().isNotEmpty) p.sourceName.trim(),
    };
    return names.toList();
  }

  bool get hasPlayableOrDownloadableLink =>
      (record.magnetUri != null && record.magnetUri!.trim().isNotEmpty) ||
      (record.torrentFileUrl != null && record.torrentFileUrl!.trim().isNotEmpty);
}

/// Obra canônica agrupada no Torlink (experiência estilo MovieBoxTUI),
/// enriquecida exclusivamente com dados locais (Catálogo Offline + Acervo do usuário).
class TorlinkGroupedWork {
  final String workKey;
  final String displayTitle;
  final String? originalTitle;
  final TorrentCategory primaryCategory;
  final int? year;
  final int? durationMinutes;
  final String? classificationOrRating;
  final List<String> genres;
  final String? synopsis;
  final CulturalItem? matchedAcervoItem;
  final CatalogWork? matchedCatalogWork;
  final List<ParsedTorrentRelease> releases;

  const TorlinkGroupedWork({
    required this.workKey,
    required this.displayTitle,
    this.originalTitle,
    required this.primaryCategory,
    this.year,
    this.durationMinutes,
    this.classificationOrRating,
    this.genres = const [],
    this.synopsis,
    this.matchedAcervoItem,
    this.matchedCatalogWork,
    required this.releases,
  });

  int get totalReleases => releases.length;

  /// Retorna o maior número de seeds reportado entre os releases, ou `null` se nenhum informou.
  int? get maxSeeders {
    int? best;
    for (final r in releases) {
      final s = r.record.seeders;
      if (s != null && (best == null || s > best)) {
        best = s;
      }
    }
    return best;
  }

  int? get totalPeers {
    int? sum;
    for (final r in releases) {
      final l = r.record.leechers;
      if (l != null) sum = (sum ?? 0) + l;
    }
    return sum;
  }

  List<String> get availableResolutions {
    const order = ['2160p', '1440p', '1080p', '720p', '480p'];
    final found = <String>{
      for (final r in releases)
        if (r.resolution != null) r.resolution!,
    };
    return [
      for (final res in order)
        if (found.contains(res)) res,
      for (final other in found)
        if (!order.contains(other)) other,
    ];
  }

  List<String> get availableAudioTracks {
    final set = <String>{
      for (final r in releases) ...r.audioLanguages,
    };
    return set.toList()..sort();
  }

  List<String> get availableSubtitleTracks {
    final set = <String>{
      for (final r in releases) ...r.subtitleLanguages,
    };
    return set.toList()..sort();
  }

  List<String> get providers {
    final set = <String>{
      for (final r in releases) ...r.providerNames,
    };
    return set.toList()..sort();
  }

  List<int> get seasons {
    final set = <int>{
      for (final r in releases)
        if (r.seasonNumber != null) r.seasonNumber!,
    };
    final list = set.toList()..sort();
    return list;
  }

  List<int> episodesForSeason(int? season) {
    final set = <int>{
      for (final r in releases)
        if ((season == null || r.seasonNumber == season) && r.episodeNumber != null)
          r.episodeNumber!,
    };
    final list = set.toList()..sort();
    return list;
  }

  String get monogram {
    if (matchedAcervoItem != null) return matchedAcervoItem!.monogram;
    final words = displayTitle
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.length >= 2) {
      return '${words[0][0]}${words[1][0]}'.toUpperCase();
    }
    if (displayTitle.trim().length >= 2) {
      return displayTitle.trim().substring(0, 2).toUpperCase();
    }
    return 'NX';
  }
}

/// Motor determinístico de parsing e agrupamento de obras para o Torlink.
class TorlinkWorkGrouper {
  TorlinkWorkGrouper._();

  static final RegExp _leadingGroupBracket = RegExp(r'^\s*(\[[^\]]+\]|\([^\)]+\))\s*');
  static final RegExp _sxxExxRegex =
      RegExp(r'\bS(\d{1,2})[\s._-]?E(\d{1,3})\b', caseSensitive: false);
  static final RegExp _altSxERegex =
      RegExp(r'\b(\d{1,2})x(\d{1,3})\b', caseSensitive: false);
  static final RegExp _seasonOnlyRegex = RegExp(
    r'\b(?:S(\d{1,2})|Season[\s._-]*(\d{1,2})|Temporada[\s._-]*(\d{1,2}))\b',
    caseSensitive: false,
  );
  static final RegExp _animeDashEpRegex =
      RegExp(r'\s-\s(\d{1,4})(?:\s|\[|\(|v\d|$)');
  static final RegExp _yearRegex = RegExp(r'\b(19\d{2}|20[0-3]\d)\b');

  static final RegExp _cutStopTokens = RegExp(
    r'\b(2160p|4k|uhd|1440p|1080p|720p|480p|bluray|bdrip|brrip|remux|web-?dl|webrip|hdtv|dvdrip|x264|x265|h\.?264|h\.?265|hevc|av1|10bit|hdr|hdr10|dv|dolby|dual[\s._-]?audio|multi[\s._-]?audio|dublado|legendado|pt-?br|proper|repack|complete|season\s*\d+|temporada\s*\d+|s\d{1,2}e\d{1,3}|s\d{1,2})\b',
    caseSensitive: false,
  );

  /// Extrai metadados técnicos reais de um `TorrentIndexRecord`.
  static ParsedTorrentRelease parseRelease(TorrentIndexRecord record) {
    final raw = record.title.trim();
    final combinedLower =
        '${record.title} ${record.tags.join(' ')} ${record.subcategory ?? ''} ${record.language ?? ''}'
            .toLowerCase();

    // 1. Resolução real
    String? resolution;
    if (RegExp(r'\b(2160p|4k|uhd)\b', caseSensitive: false).hasMatch(combinedLower)) {
      resolution = '2160p';
    } else if (RegExp(r'\b1440p\b', caseSensitive: false).hasMatch(combinedLower)) {
      resolution = '1440p';
    } else if (RegExp(r'\b1080[pi]\b', caseSensitive: false).hasMatch(combinedLower)) {
      resolution = '1080p';
    } else if (RegExp(r'\b720p\b', caseSensitive: false).hasMatch(combinedLower)) {
      resolution = '720p';
    } else if (RegExp(r'\b(480p|576p|sd)\b', caseSensitive: false).hasMatch(combinedLower)) {
      resolution = '480p';
    }

    // 2. Codec real
    String? codec;
    if (RegExp(r'\bav1\b').hasMatch(combinedLower)) {
      codec = 'AV1';
    } else if (RegExp(r'\b(x265|h\.?265|hevc)\b').hasMatch(combinedLower)) {
      codec = 'HEVC / x265';
    } else if (RegExp(r'\b(x264|h\.?264|avc)\b').hasMatch(combinedLower)) {
      codec = 'H.264 / x264';
    } else if (RegExp(r'\bflac\b').hasMatch(combinedLower)) {
      codec = 'FLAC';
    } else if (RegExp(r'\bopus\b').hasMatch(combinedLower)) {
      codec = 'OPUS';
    } else if (RegExp(r'\bmp3\b').hasMatch(combinedLower)) {
      codec = 'MP3';
    }

    // 3. Qualidade / Fonte real
    String? quality;
    if (RegExp(r'\bremux\b').hasMatch(combinedLower)) {
      quality = 'REMUX';
    } else if (RegExp(r'\b(bluray|blu-ray|bdrip|brrip)\b').hasMatch(combinedLower)) {
      quality = 'BluRay';
    } else if (RegExp(r'\bweb-?dl\b').hasMatch(combinedLower)) {
      quality = 'WEB-DL';
    } else if (RegExp(r'\bwebrip\b').hasMatch(combinedLower)) {
      quality = 'WEBRip';
    } else if (RegExp(r'\bhdtv\b').hasMatch(combinedLower)) {
      quality = 'HDTV';
    } else if (RegExp(r'\bdvdrip\b').hasMatch(combinedLower)) {
      quality = 'DVDRip';
    } else if (RegExp(r'\bcbz\b').hasMatch(combinedLower)) {
      quality = 'CBZ';
    } else if (RegExp(r'\bepub\b').hasMatch(combinedLower)) {
      quality = 'EPUB';
    } else if (RegExp(r'\bpdf\b').hasMatch(combinedLower)) {
      quality = 'PDF';
    }

    // 4. HDR / Bit depth
    String? hdr;
    if (RegExp(r'\b(dv|dovi|dolby[\s._-]?vision)\b').hasMatch(combinedLower)) {
      hdr = 'Dolby Vision';
    } else if (RegExp(r'\bhdr10\+\b').hasMatch(combinedLower)) {
      hdr = 'HDR10+';
    } else if (RegExp(r'\bhdr\b').hasMatch(combinedLower)) {
      hdr = 'HDR';
    } else if (RegExp(r'\b10[\s._-]?bit\b').hasMatch(combinedLower)) {
      hdr = '10-bit';
    }

    // 5. Idiomas de Áudio (somente quando explicitamente presentes)
    final audio = <String>{};
    final recLang = record.language?.trim();
    if (recLang != null && recLang.isNotEmpty) {
      audio.add(_normalizeLangLabel(recLang));
    }
    if (RegExp(r'\b(dual[\s._-]?audio|dual)\b').hasMatch(combinedLower)) {
      audio.add('Dual Áudio');
    }
    if (RegExp(r'\b(multi[\s._-]?audio|multi)\b').hasMatch(combinedLower)) {
      audio.add('Multi-Áudio');
    }
    if (RegExp(r'\b(pt-?br|portugues|português|dublado|nacional)\b').hasMatch(combinedLower)) {
      audio.add('Português (PT-BR)');
    }
    if (RegExp(r'\b(eng|english|en-us|en-gb)\b').hasMatch(combinedLower)) {
      audio.add('Inglês');
    }
    if (RegExp(r'\b(jap|jpn|japanese)\b').hasMatch(combinedLower)) {
      audio.add('Japonês');
    }
    if (RegExp(r'\b(esp|spanish|latino|castellano)\b').hasMatch(combinedLower)) {
      audio.add('Espanhol');
    }
    if (RegExp(r'\b(fre|french|vf|vff)\b').hasMatch(combinedLower)) {
      audio.add('Francês');
    }

    // 6. Legendas (somente quando explicitamente presentes)
    final subs = <String>{};
    if (RegExp(r'\b(legendado|leg[\s._-]?pt|pt-?br[\s._-]?sub|ptsub)\b')
        .hasMatch(combinedLower)) {
      subs.add('Português (PT-BR)');
    }
    if (RegExp(r'\b(multi[\s._-]?sub|multisubs|msubs)\b').hasMatch(combinedLower)) {
      subs.add('Multi-Legendas');
    }
    if (RegExp(r'\b(esub|esubs|eng[\s._-]?sub|softsub|ass|srt)\b').hasMatch(combinedLower)) {
      subs.add('Inglês / Softsub');
    }

    // 7. Temporada e Episódio
    int? season;
    int? episode;
    bool isPack = false;

    final seMatch = _sxxExxRegex.firstMatch(raw);
    if (seMatch != null) {
      season = int.tryParse(seMatch.group(1) ?? '');
      episode = int.tryParse(seMatch.group(2) ?? '');
    } else {
      final altMatch = _altSxERegex.firstMatch(raw);
      if (altMatch != null) {
        season = int.tryParse(altMatch.group(1) ?? '');
        episode = int.tryParse(altMatch.group(2) ?? '');
      } else {
        final sOnly = _seasonOnlyRegex.firstMatch(raw);
        if (sOnly != null) {
          season = int.tryParse(
            sOnly.group(1) ?? sOnly.group(2) ?? sOnly.group(3) ?? '',
          );
          isPack = true;
        } else if (record.category == TorrentCategory.anime) {
          final epMatch = _animeDashEpRegex.firstMatch(raw);
          if (epMatch != null) {
            final epCandidate = int.tryParse(epMatch.group(1) ?? '');
            if (epCandidate != null && epCandidate < 1900) {
              season = 1;
              episode = epCandidate;
            }
          }
        }
      }
    }

    // 8. Ano e Título Canônico da Obra
    String working = raw;
    while (_leadingGroupBracket.hasMatch(working)) {
      working = working.replaceFirst(_leadingGroupBracket, '');
    }
    // Substitui separadores por espaço quando não há espaços normais ou quando usa pontos
    working = working.replaceAll('.', ' ').replaceAll('_', ' ');

    int? year;
    final yearMatches = _yearRegex.allMatches(working).toList();
    if (yearMatches.isNotEmpty) {
      // Usa o último ano plausível antes dos tokens técnicos
      final ym = yearMatches.first;
      final parsedY = int.tryParse(ym.group(1)!);
      if (parsedY != null) {
        year = parsedY;
        if (ym.start > 2) {
          working = working.substring(0, ym.start);
        }
      }
    }

    final stopMatch = _cutStopTokens.firstMatch(working);
    if (stopMatch != null && stopMatch.start > 1) {
      working = working.substring(0, stopMatch.start);
    }

    // Remove sufixos de episódio estilo "- 05"
    working = working.replaceAll(RegExp(r'\s+-\s+\d{1,4}.*$'), '');
    // Remove colchetes/parênteses residuais vazios ou técnicos no final
    working = working
        .replaceAll(RegExp(r'[\[\(\{][^\]\)\}]*[\]\)\}]'), ' ')
        .replaceAll(RegExp(r'[-–—:\(\[\{\s]+$'), '')
        .replaceAll(RegExp(r'\s{2,}'), ' ')
        .trim();

    final canonicalTitle = working.isNotEmpty ? working : raw;
    final key = normalizeKey(canonicalTitle);

    return ParsedTorrentRelease(
      record: record,
      canonicalWorkTitle: canonicalTitle,
      normalizedWorkKey: key.isNotEmpty ? key : normalizeKey(raw),
      releaseYear: year,
      seasonNumber: season,
      episodeNumber: episode,
      isSeasonPack: isPack,
      resolution: resolution,
      codec: codec,
      qualitySource: quality,
      hdrBadge: hdr,
      audioLanguages: audio.toList(),
      subtitleLanguages: subs.toList(),
    );
  }

  static String _normalizeLangLabel(String raw) {
    final l = raw.trim().toLowerCase();
    if (l == 'pt' || l == 'pt-br' || l == 'por' || l.contains('portug')) {
      return 'Português (PT-BR)';
    }
    if (l == 'en' || l == 'eng' || l.contains('english')) return 'Inglês';
    if (l == 'ja' || l == 'jpn' || l.contains('japan')) return 'Japonês';
    if (l == 'es' || l == 'spa' || l.contains('span')) return 'Espanhol';
    if (l == 'multi' || l == 'dual') return 'Multi-Áudio';
    return raw.trim();
  }

  static String normalizeKey(String text) {
    return text
        .toLowerCase()
        .replaceAll(RegExp(r'[áàâãä]'), 'a')
        .replaceAll(RegExp(r'[éèêë]'), 'e')
        .replaceAll(RegExp(r'[íìîï]'), 'i')
        .replaceAll(RegExp(r'[óòôõö]'), 'o')
        .replaceAll(RegExp(r'[úùûü]'), 'u')
        .replaceAll('ç', 'c')
        .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
        .trim();
  }

  /// Agrupa releases por obra canônica e cruza estritamente com metadados locais
  /// (`acervoItems` e `catalogWorks`) sem qualquer consulta automática externa.
  static List<TorlinkGroupedWork> groupRecords(
    List<TorrentIndexRecord> records, {
    List<CulturalItem> acervoItems = const [],
    List<CatalogWork> catalogWorks = const [],
  }) {
    final buckets = <String, List<ParsedTorrentRelease>>{};
    for (final rec in records) {
      final parsed = parseRelease(rec);
      final k = parsed.normalizedWorkKey.isNotEmpty
          ? parsed.normalizedWorkKey
          : rec.id;
      buckets.putIfAbsent(k, () => <ParsedTorrentRelease>[]).add(parsed);
    }

    final acervoByKey = <String, CulturalItem>{};
    for (final item in acervoItems) {
      final k1 = normalizeKey(item.title);
      if (k1.isNotEmpty) acervoByKey.putIfAbsent(k1, () => item);
      if (item.originalTitle != null && item.originalTitle!.trim().isNotEmpty) {
        final k2 = normalizeKey(item.originalTitle!);
        if (k2.isNotEmpty) acervoByKey.putIfAbsent(k2, () => item);
      }
    }

    final catalogByKey = <String, CatalogWork>{};
    for (final cw in catalogWorks) {
      final k1 = normalizeKey(cw.title);
      if (k1.isNotEmpty) catalogByKey.putIfAbsent(k1, () => cw);
      if (cw.originalTitle != null && cw.originalTitle!.trim().isNotEmpty) {
        final k2 = normalizeKey(cw.originalTitle!);
        if (k2.isNotEmpty) catalogByKey.putIfAbsent(k2, () => cw);
      }
    }

    final grouped = <TorlinkGroupedWork>[];
    for (final entry in buckets.entries) {
      final key = entry.key;
      final releases = entry.value;

      // Ordena releases internamente: mais seeds primeiro, depois maior resolução
      releases.sort((a, b) {
        final sa = a.record.seeders ?? -1;
        final sb = b.record.seeders ?? -1;
        if (sa != sb) return sb.compareTo(sa);
        return (b.record.sizeBytes ?? 0).compareTo(a.record.sizeBytes ?? 0);
      });

      CulturalItem? matchedAcervo = acervoByKey[key];
      if (matchedAcervo == null && key.length >= 4) {
        for (final e in acervoByKey.entries) {
          if (e.key.length >= 4 && (key.startsWith('${e.key} ') || e.key == key)) {
            matchedAcervo = e.value;
            break;
          }
        }
      }

      CatalogWork? matchedCatalog = catalogByKey[key];
      if (matchedCatalog == null && key.length >= 4) {
        for (final e in catalogByKey.entries) {
          if (e.key.length >= 4 && (key.startsWith('${e.key} ') || e.key == key)) {
            matchedCatalog = e.value;
            break;
          }
        }
      }

      final first = releases.first;
      final displayTitle = matchedAcervo?.title ??
          matchedCatalog?.title ??
          first.canonicalWorkTitle;

      final origTitle = matchedAcervo?.originalTitle ??
          matchedCatalog?.originalTitle;

      final year = matchedAcervo?.releaseYear ??
          matchedCatalog?.releaseYear ??
          releases.map((r) => r.releaseYear).whereType<int>().firstOrNull;

      int? durationMin;
      final rawRuntime = matchedAcervo?.externalIds['runtime_minutes'] ??
          matchedCatalog?.externalIds['runtime_minutes'] ??
          matchedAcervo?.comicInfo['DurationMinutes'];
      if (rawRuntime is int) {
        durationMin = rawRuntime;
      } else if (rawRuntime != null) {
        durationMin = int.tryParse('$rawRuntime');
      }

      String? rating;
      if (matchedAcervo != null && matchedAcervo.rating.trim().isNotEmpty) {
        rating = matchedAcervo.rating.trim();
      } else if (matchedCatalog?.externalIds['content_rating'] != null) {
        rating = '${matchedCatalog!.externalIds['content_rating']}';
      } else if (matchedCatalog?.externalIds['rating'] != null) {
        rating = '${matchedCatalog!.externalIds['rating']}';
      }

      final genres = <String>[
        if (matchedAcervo != null) ...matchedAcervo.genres,
        if (matchedAcervo == null &&
            matchedCatalog?.genres != null &&
            matchedCatalog!.genres!.trim().isNotEmpty)
          ...matchedCatalog.genres!
              .split(',')
              .map((g) => g.trim())
              .where((g) => g.isNotEmpty),
      ];

      final synopsis = (matchedAcervo?.synopsis?.trim().isNotEmpty == true)
          ? matchedAcervo!.synopsis!.trim()
          : (matchedCatalog?.summary?.trim().isNotEmpty == true)
              ? matchedCatalog!.summary!.trim()
              : releases
                  .map((r) => r.record.description?.trim())
                  .where((d) => d != null && d.isNotEmpty)
                  .firstOrNull;

      grouped.add(
        TorlinkGroupedWork(
          workKey: key,
          displayTitle: displayTitle,
          originalTitle:
              (origTitle != null && origTitle.trim().toLowerCase() != displayTitle.toLowerCase())
                  ? origTitle
                  : null,
          primaryCategory: first.record.category,
          year: year,
          durationMinutes: durationMin,
          classificationOrRating: rating,
          genres: genres,
          synopsis: synopsis,
          matchedAcervoItem: matchedAcervo,
          matchedCatalogWork: matchedCatalog,
          releases: releases,
        ),
      );
    }

    return grouped;
  }
}
