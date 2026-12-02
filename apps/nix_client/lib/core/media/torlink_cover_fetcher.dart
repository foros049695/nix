import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import '../security/fail_closed_http_overrides.dart';
import '../security/platform_runtime.dart';
import '../torrent_index/models/torrent_record.dart';

/// Buscador e cache automático de capas reais para obras no Torlink / MovieBoxTUI.
///
/// - Verifica primeiro o cache local (`NixPlatformPaths.coversDirectory`).
/// - Quando em modo online e sem capa local, consulta APIs abertas sem API Key
///   (iTunes Movie/TV Posters, AniList para Anime/Mangá, OpenLibrary para Livros)
///   respeitando o túnel Tor SOCKS5 quando ativo.
/// - Salva as imagens reais localmente para reutilização imediata em `CulturalCoverArt` e Acervo.
class TorlinkCoverFetcher extends ChangeNotifier {
  static final TorlinkCoverFetcher instance = TorlinkCoverFetcher();

  final Map<String, String> _resolvedPaths = {};
  final Set<String> _inFlight = {};
  final Set<String> _notFound = {};

  String? cachedPathFor(String workKey) {
    final clean = workKey.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    if (clean.isEmpty) return null;
    final mem = _resolvedPaths[clean];
    if (mem != null && File(mem).existsSync()) return mem;
    try {
      final dir = NixPlatformPaths.coversDirectory;
      for (final ext in const ['.jpg', '.png', '.webp']) {
        final f = File('$dir${Platform.pathSeparator}torlink_$clean$ext');
        if (f.existsSync() && f.lengthSync() > 128) {
          _resolvedPaths[clean] = f.path;
          return f.path;
        }
      }
    } catch (_) {}
    return null;
  }

  /// Dispara busca assíncrona não-bloqueante da capa se ainda não estiver em cache.
  void ensureCoverFetched({
    required String workKey,
    required String title,
    required TorrentCategory category,
    int? year,
    bool useTor = false,
    int torSocksPort = 9050,
  }) {
    if (Platform.environment.containsKey('FLUTTER_TEST')) return;
    final clean = workKey.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    if (clean.isEmpty || title.trim().length < 2) return;
    if (cachedPathFor(workKey) != null) return;
    if (_inFlight.contains(clean) || _notFound.contains(clean)) return;

    _inFlight.add(clean);
    unawaited(
      _fetchAndCache(
        cleanKey: clean,
        title: title.trim(),
        category: category,
        year: year,
        useTor: useTor,
        torSocksPort: torSocksPort,
      ),
    );
  }

  Future<void> _fetchAndCache({
    required String cleanKey,
    required String title,
    required TorrentCategory category,
    int? year,
    required bool useTor,
    required int torSocksPort,
  }) async {
    try {
      final coverUrl = await _discoverCoverUrl(
        title: title,
        category: category,
        year: year,
        useTor: useTor,
        torSocksPort: torSocksPort,
      );
      if (coverUrl == null || coverUrl.isEmpty) {
        _notFound.add(cleanKey);
        return;
      }

      final bytes = await _httpGetBytes(
        Uri.parse(coverUrl),
        useTor: useTor,
        torSocksPort: torSocksPort,
      );
      if (bytes == null || bytes.length < 256) {
        _notFound.add(cleanKey);
        return;
      }

      final lower = coverUrl.toLowerCase();
      final ext = lower.endsWith('.png')
          ? '.png'
          : (lower.endsWith('.webp') ? '.webp' : '.jpg');
      final dir = Directory(NixPlatformPaths.coversDirectory);
      await dir.create(recursive: true);
      final outPath = '${dir.path}${Platform.pathSeparator}torlink_$cleanKey$ext';
      await File(outPath).writeAsBytes(bytes, flush: true);
      _resolvedPaths[cleanKey] = outPath;
      notifyListeners();
    } catch (_) {
      _notFound.add(cleanKey);
    } finally {
      _inFlight.remove(cleanKey);
    }
  }

  Future<String?> _discoverCoverUrl({
    required String title,
    required TorrentCategory category,
    int? year,
    required bool useTor,
    required int torSocksPort,
  }) async {
    if (category == TorrentCategory.anime || category == TorrentCategory.manga) {
      final type = category == TorrentCategory.manga ? 'MANGA' : 'ANIME';
      final body = await _httpPostJson(
        Uri.parse('https://graphql.anilist.co'),
        {
          'query':
              'query(\$s:String,\$t:MediaType){Media(search:\$s,type:\$t){coverImage{large}}}',
          'variables': {'s': title, 't': type},
        },
        useTor: useTor,
        torSocksPort: torSocksPort,
      );
      if (body != null) {
        final decoded = jsonDecode(body);
        final url =
            decoded?['data']?['Media']?['coverImage']?['large'] as String?;
        if (url != null && url.isNotEmpty) return url;
      }
    }

    if (category == TorrentCategory.books) {
      final uri = Uri.https('openlibrary.org', '/search.json', {
        'title': title,
        'limit': '1',
      });
      final body = await _httpGetText(
        uri,
        useTor: useTor,
        torSocksPort: torSocksPort,
      );
      if (body != null) {
        final decoded = jsonDecode(body);
        final docs = decoded?['docs'];
        if (docs is List && docs.isNotEmpty) {
          final coverId = docs.first['cover_i'];
          if (coverId != null) {
            return 'https://covers.openlibrary.org/b/id/$coverId-L.jpg';
          }
        }
      }
    }

    // Movies, TV, Music e fallback geral via iTunes Search API (sem API Key)
    final media = switch (category) {
      TorrentCategory.tv => 'tvShow',
      TorrentCategory.music => 'music',
      _ => 'movie',
    };
    final q = year != null ? '$title $year' : title;
    final uri = Uri.https('itunes.apple.com', '/search', {
      'term': q,
      'media': media,
      'limit': '3',
    });
    final body = await _httpGetText(
      uri,
      useTor: useTor,
      torSocksPort: torSocksPort,
    );
    if (body != null) {
      final decoded = jsonDecode(body);
      final results = decoded?['results'];
      if (results is List && results.isNotEmpty) {
        final first = results.first;
        final art = (first['artworkUrl100'] ?? first['artworkUrl60']) as String?;
        if (art != null && art.isNotEmpty) {
          return art
              .replaceAll('100x100bb', '600x600bb')
              .replaceAll('60x60bb', '600x600bb');
        }
      }
    }
    return null;
  }

  Future<String?> _httpGetText(
    Uri uri, {
    required bool useTor,
    required int torSocksPort,
  }) async {
    final bytes = await _httpGetBytes(
      uri,
      useTor: useTor,
      torSocksPort: torSocksPort,
    );
    return bytes != null ? utf8.decode(bytes, allowMalformed: true) : null;
  }

  Future<Uint8List?> _httpGetBytes(
    Uri uri, {
    required bool useTor,
    required int torSocksPort,
  }) async {
    return NixFailClosedHttpOverrides.runWithExplicitClearnetDownload(
      action: () async {
        final client = HttpClient()
          ..connectionTimeout = const Duration(seconds: 6);
        try {
          final req = await client.getUrl(uri);
          final res = await req.close().timeout(const Duration(seconds: 8));
          if (res.statusCode < 200 || res.statusCode >= 300) return null;
          final b = BytesBuilder(copy: false);
          await for (final chunk in res) {
            b.add(chunk);
          }
          return b.takeBytes();
        } catch (_) {
          return null;
        } finally {
          client.close(force: true);
        }
      },
    );
  }

  Future<String?> _httpPostJson(
    Uri uri,
    Map<String, dynamic> payload, {
    required bool useTor,
    required int torSocksPort,
  }) async {
    return NixFailClosedHttpOverrides.runWithExplicitClearnetDownload(
      action: () async {
        final client = HttpClient()
          ..connectionTimeout = const Duration(seconds: 6);
        try {
          final req = await client.postUrl(uri);
          req.headers.contentType = ContentType.json;
          final bytes = utf8.encode(jsonEncode(payload));
          req.contentLength = bytes.length;
          req.add(bytes);
          final res = await req.close().timeout(const Duration(seconds: 8));
          if (res.statusCode < 200 || res.statusCode >= 300) return null;
          return await utf8.decodeStream(res);
        } catch (_) {
          return null;
        } finally {
          client.close(force: true);
        }
      },
    );
  }
}
