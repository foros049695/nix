import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import '../database/repositories/preferences_repository.dart';
import '../models/cultural_item.dart';
import '../models/cultural_tracking.dart';
import '../security/fail_closed_http_overrides.dart';
import '../security/platform_runtime.dart';

enum BookServerKind {
  kavita('kavita', 'Kavita', 5000),
  komga('komga', 'Komga', 25600);

  final String slug;
  final String label;
  final int defaultPort;
  const BookServerKind(this.slug, this.label, this.defaultPort);
}

/// Estados reais de conexão exigidos pela Seção 09 (zero estados simulados).
enum BookServerConnectionStatus {
  disconnected('desconectado', 'Desconectado'),
  configuring('configurando', 'Configurando'),
  connected('conectado', 'Conectado'),
  syncing('sincronizando', 'Sincronizando'),
  error('erro', 'Erro');

  final String code;
  final String label;
  const BookServerConnectionStatus(this.code, this.label);
}

class RemoteBookLibrary {
  final String id;
  final String name;
  final String? mediaType;

  const RemoteBookLibrary({
    required this.id,
    required this.name,
    this.mediaType,
  });
}

class RemoteBookSeries {
  final String id;
  final String libraryId;
  final String title;
  final String? originalTitle;
  final String? creator;
  final String? publisher;
  final String? synopsis;
  final List<String> genres;
  final int totalItems;
  final int readItems;
  final String? readingDirection;
  final String? format;

  const RemoteBookSeries({
    required this.id,
    required this.libraryId,
    required this.title,
    this.originalTitle,
    this.creator,
    this.publisher,
    this.synopsis,
    this.genres = const [],
    this.totalItems = 0,
    this.readItems = 0,
    this.readingDirection,
    this.format,
  });
}

class BookServerProfile {
  final BookServerKind kind;
  final String baseUrl;
  final String apiKey;
  final String username;
  final String password;
  final String? selectedLibraryId;

  const BookServerProfile({
    required this.kind,
    this.baseUrl = '',
    this.apiKey = '',
    this.username = '',
    this.password = '',
    this.selectedLibraryId,
  });

  bool get isConfigured =>
      baseUrl.trim().isNotEmpty &&
      (apiKey.trim().isNotEmpty ||
          (username.trim().isNotEmpty && password.isNotEmpty));

  String get normalizedBaseUrl {
    var u = baseUrl.trim();
    while (u.endsWith('/')) {
      u = u.substring(0, u.length - 1);
    }
    return u;
  }

  BookServerProfile copyWith({
    String? baseUrl,
    String? apiKey,
    String? username,
    String? password,
    String? selectedLibraryId,
    bool clearSelectedLibrary = false,
  }) {
    return BookServerProfile(
      kind: kind,
      baseUrl: baseUrl ?? this.baseUrl,
      apiKey: apiKey ?? this.apiKey,
      username: username ?? this.username,
      password: password ?? this.password,
      selectedLibraryId: clearSelectedLibrary
          ? null
          : (selectedLibraryId ?? this.selectedLibraryId),
    );
  }

  Map<String, dynamic> toMap() => {
        'kind': kind.slug,
        'baseUrl': baseUrl,
        'apiKey': apiKey,
        'username': username,
        'password': password,
        if (selectedLibraryId != null) 'selectedLibraryId': selectedLibraryId,
      };

  factory BookServerProfile.fromMap(
    BookServerKind fallbackKind,
    Map<String, dynamic>? map,
  ) {
    if (map == null) return BookServerProfile(kind: fallbackKind);
    return BookServerProfile(
      kind: fallbackKind,
      baseUrl: map['baseUrl'] as String? ?? '',
      apiKey: map['apiKey'] as String? ?? '',
      username: map['username'] as String? ?? '',
      password: map['password'] as String? ?? '',
      selectedLibraryId: map['selectedLibraryId'] as String?,
    );
  }
}

/// Gerenciador e cliente HTTP real para servidores auto-hospedados **Kavita** e **Komga**.
///
/// - Armazena credenciais e chaves de API dentro do `PreferencesRepository` cifrado por SQLCipher.
/// - Respeita `NixFailClosedHttpOverrides`, autorizando explicitamente apenas o host configurado pelo usuário.
/// - Jamais exibe conexão ativa sem validação HTTP real.
class KavitaKomgaManager extends ChangeNotifier {
  static final KavitaKomgaManager instance = KavitaKomgaManager();
  static const String _prefsKey = 'nix_kavita_komga_profiles_v1';

  final Map<BookServerKind, BookServerProfile> _profiles = {
    BookServerKind.kavita: const BookServerProfile(
      kind: BookServerKind.kavita,
      baseUrl: 'http://127.0.0.1:5000',
    ),
    BookServerKind.komga: const BookServerProfile(
      kind: BookServerKind.komga,
      baseUrl: 'http://127.0.0.1:25600',
    ),
  };

  final Map<BookServerKind, BookServerConnectionStatus> _statuses = {
    BookServerKind.kavita: BookServerConnectionStatus.disconnected,
    BookServerKind.komga: BookServerConnectionStatus.disconnected,
  };

  final Map<BookServerKind, String?> _statusMessages = {
    BookServerKind.kavita: null,
    BookServerKind.komga: null,
  };

  final Map<BookServerKind, List<RemoteBookLibrary>> _libraries = {
    BookServerKind.kavita: const [],
    BookServerKind.komga: const [],
  };

  final Map<BookServerKind, String> _kavitaJwtTokens = {};
  bool _loadedFromVault = false;

  BookServerProfile profileFor(BookServerKind kind) => _profiles[kind]!;
  BookServerConnectionStatus statusFor(BookServerKind kind) => _statuses[kind]!;
  String? messageFor(BookServerKind kind) => _statusMessages[kind];
  List<RemoteBookLibrary> librariesFor(BookServerKind kind) =>
      List.unmodifiable(_libraries[kind] ?? const []);

  /// Carrega perfis salvos no banco SQLCipher (`PreferencesRepository`).
  Future<void> loadFromRepository(PreferencesRepository? repo) async {
    if (repo == null || _loadedFromVault) return;
    try {
      final raw = await repo.getOption(_prefsKey);
      if (raw is Map) {
        if (raw['kavita'] is Map) {
          _profiles[BookServerKind.kavita] = BookServerProfile.fromMap(
            BookServerKind.kavita,
            Map<String, dynamic>.from(raw['kavita'] as Map),
          );
        }
        if (raw['komga'] is Map) {
          _profiles[BookServerKind.komga] = BookServerProfile.fromMap(
            BookServerKind.komga,
            Map<String, dynamic>.from(raw['komga'] as Map),
          );
        }
      }
      _loadedFromVault = true;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> saveProfile(
    BookServerProfile profile, {
    PreferencesRepository? repo,
  }) async {
    _profiles[profile.kind] = profile;
    _statuses[profile.kind] = profile.isConfigured
        ? BookServerConnectionStatus.configuring
        : BookServerConnectionStatus.disconnected;
    _statusMessages[profile.kind] = profile.isConfigured
        ? 'Credenciais salvas localmente no cofre cifrado. Clique em "Testar Conexão" para validar.'
        : 'Servidor desconectado.';
    if (repo != null) {
      await repo.setOption(_prefsKey, {
        'kavita': _profiles[BookServerKind.kavita]!.toMap(),
        'komga': _profiles[BookServerKind.komga]!.toMap(),
      });
    }
    notifyListeners();
  }

  Future<T> _runAuthorizedHttp<T>(Uri uri, Future<T> Function() fn) {
    final host = uri.host.trim().toLowerCase();
    if (host == '127.0.0.1' || host == 'localhost' || host == '::1') {
      return fn();
    }
    return NixFailClosedHttpOverrides.runWithExplicitOfflineLanPeer(
      allowedLanHost: host,
      action: fn,
    );
  }

  Future<({int statusCode, Uint8List bodyBytes})> _httpRequest({
    required String method,
    required Uri uri,
    Map<String, String> headers = const {},
    Object? jsonBody,
  }) async {
    return _runAuthorizedHttp(uri, () async {
      final client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 6);
      try {
        final req = await client.openUrl(method, uri);
        headers.forEach((k, v) => req.headers.set(k, v));
        if (jsonBody != null) {
          final encoded = utf8.encode(jsonEncode(jsonBody));
          req.headers.contentType = ContentType.json;
          req.contentLength = encoded.length;
          req.add(encoded);
        }
        final res = await req.close().timeout(const Duration(seconds: 10));
        final builder = BytesBuilder(copy: false);
        await for (final chunk in res) {
          builder.add(chunk);
        }
        return (statusCode: res.statusCode, bodyBytes: builder.takeBytes());
      } finally {
        client.close(force: true);
      }
    });
  }

  Future<String> _authenticateKavita(BookServerProfile profile) async {
    final base = profile.normalizedBaseUrl;
    if (profile.apiKey.trim().isNotEmpty) {
      final uri = Uri.parse(
        '$base/api/Plugin/authenticate?apiKey=${Uri.encodeQueryComponent(profile.apiKey.trim())}&pluginName=NixSovereignClient',
      );
      final res = await _httpRequest(method: 'POST', uri: uri);
      if (res.statusCode >= 200 && res.statusCode < 300) {
        final decoded = jsonDecode(utf8.decode(res.bodyBytes));
        if (decoded is Map && decoded['token'] is String) {
          final jwt = decoded['token'] as String;
          _kavitaJwtTokens[BookServerKind.kavita] = jwt;
          return jwt;
        }
      }
      throw StateError(
        'Falha na autenticação Kavita via API Key (HTTP ${res.statusCode}).',
      );
    }

    if (profile.username.trim().isNotEmpty && profile.password.isNotEmpty) {
      final uri = Uri.parse('$base/api/Account/login');
      final res = await _httpRequest(
        method: 'POST',
        uri: uri,
        jsonBody: {
          'username': profile.username.trim(),
          'password': profile.password,
        },
      );
      if (res.statusCode >= 200 && res.statusCode < 300) {
        final decoded = jsonDecode(utf8.decode(res.bodyBytes));
        if (decoded is Map && decoded['token'] is String) {
          final jwt = decoded['token'] as String;
          _kavitaJwtTokens[BookServerKind.kavita] = jwt;
          return jwt;
        }
      }
      throw StateError(
        'Credenciais recusadas pelo servidor Kavita (HTTP ${res.statusCode}).',
      );
    }

    throw StateError('Informe uma API Key (OPDS/Plugin) ou Usuário e Senha.');
  }

  Map<String, String> _komgaHeaders(BookServerProfile profile) {
    if (profile.apiKey.trim().isNotEmpty) {
      return {'X-API-Key': profile.apiKey.trim(), 'Accept': 'application/json'};
    }
    if (profile.username.trim().isNotEmpty) {
      final raw = '${profile.username.trim()}:${profile.password}';
      return {
        'Authorization': 'Basic ${base64Encode(utf8.encode(raw))}',
        'Accept': 'application/json',
      };
    }
    throw StateError('Informe X-API-Key ou Usuário e Senha para o Komga.');
  }

  /// Testa a conexão real e carrega a lista real de bibliotecas do servidor.
  Future<bool> testConnectionAndLoadLibraries(BookServerKind kind) async {
    final profile = _profiles[kind]!;
    if (profile.normalizedBaseUrl.isEmpty) {
      _statuses[kind] = BookServerConnectionStatus.error;
      _statusMessages[kind] = 'URL do servidor não informada.';
      notifyListeners();
      return false;
    }

    final parsedUri = Uri.tryParse(profile.normalizedBaseUrl);
    if (parsedUri == null ||
        (!parsedUri.isScheme('http') && !parsedUri.isScheme('https')) ||
        parsedUri.host.isEmpty) {
      _statuses[kind] = BookServerConnectionStatus.error;
      _statusMessages[kind] =
          'URL inválida. Use formato http://127.0.0.1:${kind.defaultPort} ou https://seu-servidor.';
      notifyListeners();
      return false;
    }

    _statuses[kind] = BookServerConnectionStatus.configuring;
    _statusMessages[kind] = 'Autenticando e listando bibliotecas em ${parsedUri.host}...';
    notifyListeners();

    try {
      if (kind == BookServerKind.kavita) {
        final jwt = await _authenticateKavita(profile);
        final res = await _httpRequest(
          method: 'GET',
          uri: Uri.parse('${profile.normalizedBaseUrl}/api/Library/libraries'),
          headers: {
            'Authorization': 'Bearer $jwt',
            'Accept': 'application/json',
          },
        );
        if (res.statusCode < 200 || res.statusCode >= 300) {
          throw StateError('HTTP ${res.statusCode} ao consultar /api/Library/libraries');
        }
        final list = jsonDecode(utf8.decode(res.bodyBytes));
        final libs = <RemoteBookLibrary>[];
        if (list is List) {
          for (final item in list.whereType<Map>()) {
            libs.add(
              RemoteBookLibrary(
                id: '${item['id']}',
                name: '${item['name'] ?? 'Biblioteca'}',
                mediaType: item['type']?.toString(),
              ),
            );
          }
        }
        _libraries[kind] = libs;
      } else {
        final headers = _komgaHeaders(profile);
        final res = await _httpRequest(
          method: 'GET',
          uri: Uri.parse('${profile.normalizedBaseUrl}/api/v1/libraries'),
          headers: headers,
        );
        if (res.statusCode < 200 || res.statusCode >= 300) {
          throw StateError('HTTP ${res.statusCode} ao consultar /api/v1/libraries');
        }
        final list = jsonDecode(utf8.decode(res.bodyBytes));
        final libs = <RemoteBookLibrary>[];
        if (list is List) {
          for (final item in list.whereType<Map>()) {
            libs.add(
              RemoteBookLibrary(
                id: '${item['id']}',
                name: '${item['name'] ?? 'Biblioteca'}',
              ),
            );
          }
        }
        _libraries[kind] = libs;
      }

      _statuses[kind] = BookServerConnectionStatus.connected;
      _statusMessages[kind] =
          'Conectado! ${_libraries[kind]!.length} biblioteca(s) disponível(is).';
      notifyListeners();
      return true;
    } catch (e) {
      _statuses[kind] = BookServerConnectionStatus.error;
      _statusMessages[kind] = 'Falha na conexão: $e';
      notifyListeners();
      return false;
    }
  }

  /// Dispara escaneamento real de arquivos no servidor Kavita ou Komga.
  Future<bool> triggerServerLibraryScan(
    BookServerKind kind, {
    String? libraryId,
  }) async {
    final profile = _profiles[kind]!;
    final targetLib = libraryId ??
        profile.selectedLibraryId ??
        _libraries[kind]?.firstOrNull?.id;
    if (targetLib == null) {
      _statusMessages[kind] = 'Selecione uma biblioteca antes de solicitar scan.';
      notifyListeners();
      return false;
    }

    try {
      if (kind == BookServerKind.kavita) {
        final jwt = _kavitaJwtTokens[kind] ?? await _authenticateKavita(profile);
        final res = await _httpRequest(
          method: 'POST',
          uri: Uri.parse(
            '${profile.normalizedBaseUrl}/api/Library/scan?libraryId=${Uri.encodeQueryComponent(targetLib)}&force=false',
          ),
          headers: {'Authorization': 'Bearer $jwt'},
        );
        if (res.statusCode >= 200 && res.statusCode < 300) {
          _statusMessages[kind] =
              'Scan da biblioteca #$targetLib disparado no Kavita com sucesso!';
          notifyListeners();
          return true;
        }
        throw StateError('HTTP ${res.statusCode}');
      } else {
        final res = await _httpRequest(
          method: 'POST',
          uri: Uri.parse(
            '${profile.normalizedBaseUrl}/api/v1/libraries/${Uri.encodeComponent(targetLib)}/scan',
          ),
          headers: _komgaHeaders(profile),
        );
        if (res.statusCode >= 200 && res.statusCode < 300) {
          _statusMessages[kind] =
              'Scan da biblioteca "$targetLib" disparado no Komga com sucesso!';
          notifyListeners();
          return true;
        }
        throw StateError('HTTP ${res.statusCode}');
      }
    } catch (e) {
      _statuses[kind] = BookServerConnectionStatus.error;
      _statusMessages[kind] = 'Erro ao solicitar scan: $e';
      notifyListeners();
      return false;
    }
  }

  /// Sincroniza séries, capas, metadados e progresso reais do servidor para o Acervo/Library do NIX.
  Future<List<CulturalItem>> syncLibrarySeries(
    BookServerKind kind, {
    String? libraryId,
  }) async {
    final profile = _profiles[kind]!;
    _statuses[kind] = BookServerConnectionStatus.syncing;
    _statusMessages[kind] = 'Sincronizando séries, capas e progresso...';
    notifyListeners();

    try {
      final seriesList = kind == BookServerKind.kavita
          ? await _fetchKavitaSeries(profile, libraryId: libraryId)
          : await _fetchKomgaSeries(profile, libraryId: libraryId);

      final coversDir = Directory(NixPlatformPaths.coversDirectory);
      await coversDir.create(recursive: true);

      final syncedItems = <CulturalItem>[];
      for (final s in seriesList) {
        final itemId = '${kind.slug}_${s.id}';
        final safeId = itemId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');

        // Baixa a capa real do servidor quando disponível
        String? localCoverPath;
        try {
          final coverBytes = await _downloadSeriesCover(kind, profile, s.id);
          if (coverBytes != null && coverBytes.length > 32) {
            localCoverPath = '${coversDir.path}${Platform.pathSeparator}$safeId.jpg';
            await File(localCoverPath).writeAsBytes(coverBytes, flush: true);
          }
        } catch (_) {}

        final isManga = (s.readingDirection?.toLowerCase() == 'rtl') ||
            (s.format?.toLowerCase() == 'cbz') ||
            s.genres.any((g) => g.toLowerCase().contains('manga'));

        final stage = s.totalItems > 0 && s.readItems >= s.totalItems
            ? CulturalStage.finished
            : (s.readItems > 0 ? CulturalStage.active : CulturalStage.planned);

        syncedItems.add(
          CulturalItem(
            id: itemId,
            title: s.title,
            originalTitle: s.originalTitle,
            creator: s.creator,
            creatorOrYear: s.creator ?? s.publisher ?? kind.label,
            category: isManga ? CulturalCategory.manga : CulturalCategory.books,
            monogram: s.title.trim().length >= 2
                ? s.title.trim().substring(0, 2).toUpperCase()
                : 'BK',
            localImagePath: localCoverPath,
            synopsis: s.synopsis,
            genres: s.genres,
            source: kind.slug,
            format: s.format ?? (isManga ? 'cbz' : 'epub'),
            totalVolumes: s.totalItems > 0 ? s.totalItems : null,
            currentVolume: s.readItems > 0 ? s.readItems : null,
            ownedVolumes: s.totalItems > 0
                ? List.generate(s.totalItems, (i) => i + 1)
                : const [],
            kavitaSeriesId: kind == BookServerKind.kavita ? s.id : null,
            komgaSeriesId: kind == BookServerKind.komga ? s.id : null,
            readingDirection: s.readingDirection ?? (isManga ? 'rtl' : 'ltr'),
            comicInfo: {
              if (s.publisher != null) 'publisher': s.publisher,
              if (s.creator != null) 'writer': s.creator,
              'series': s.title,
              'serverUrl': webUrlForSeries(kind, s.id),
            },
            tracking: CulturalTracking(
              stage: stage,
              current: s.readItems,
              total: s.totalItems > 0 ? s.totalItems : null,
            ),
            isPublicInCardId: false,
          ),
        );
      }

      _statuses[kind] = BookServerConnectionStatus.connected;
      _statusMessages[kind] =
          'Sincronização concluída: ${syncedItems.length} série(s) importada(s)/atualizada(s).';
      notifyListeners();
      return syncedItems;
    } catch (e) {
      _statuses[kind] = BookServerConnectionStatus.error;
      _statusMessages[kind] = 'Erro durante sincronização: $e';
      notifyListeners();
      rethrow;
    }
  }

  Future<List<RemoteBookSeries>> _fetchKavitaSeries(
    BookServerProfile profile, {
    String? libraryId,
  }) async {
    final jwt =
        _kavitaJwtTokens[BookServerKind.kavita] ?? await _authenticateKavita(profile);
    final filterLibId = int.tryParse(libraryId ?? profile.selectedLibraryId ?? '');
    final res = await _httpRequest(
      method: 'POST',
      uri: Uri.parse(
        '${profile.normalizedBaseUrl}/api/Series/v2?pageNumber=1&pageSize=100',
      ),
      headers: {
        'Authorization': 'Bearer $jwt',
        'Accept': 'application/json',
      },
      jsonBody: {
        if (filterLibId != null) 'libraries': [filterLibId],
      },
    );
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw StateError('HTTP ${res.statusCode} ao buscar séries no Kavita.');
    }
    final decoded = jsonDecode(utf8.decode(res.bodyBytes));
    final rawList = decoded is List
        ? decoded
        : (decoded is Map && decoded['result'] is List
            ? decoded['result'] as List
            : const []);
    final out = <RemoteBookSeries>[];
    for (final m in rawList.whereType<Map>()) {
      final fmtInt = m['format'];
      final fmt = switch (fmtInt) {
        1 => 'cbz',
        3 => 'epub',
        4 => 'pdf',
        _ => null,
      };
      out.add(
        RemoteBookSeries(
          id: '${m['id']}',
          libraryId: '${m['libraryId'] ?? ''}',
          title: '${m['name'] ?? 'Série Kavita'}',
          originalTitle: (m['originalName'] as String?)?.trim().isNotEmpty == true
              ? m['originalName'] as String
              : null,
          synopsis: m['summary'] as String?,
          totalItems: int.tryParse('${m['pages'] ?? m['volumesCount'] ?? 0}') ?? 0,
          readItems: int.tryParse('${m['pagesRead'] ?? 0}') ?? 0,
          format: fmt,
        ),
      );
    }
    return out;
  }

  Future<List<RemoteBookSeries>> _fetchKomgaSeries(
    BookServerProfile profile, {
    String? libraryId,
  }) async {
    final targetLib = libraryId ?? profile.selectedLibraryId;
    final query = targetLib != null && targetLib.isNotEmpty
        ? '?library_id=${Uri.encodeQueryComponent(targetLib)}&size=100'
        : '?size=100';
    final res = await _httpRequest(
      method: 'GET',
      uri: Uri.parse('${profile.normalizedBaseUrl}/api/v1/series$query'),
      headers: _komgaHeaders(profile),
    );
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw StateError('HTTP ${res.statusCode} ao buscar séries no Komga.');
    }
    final decoded = jsonDecode(utf8.decode(res.bodyBytes));
    final content = (decoded is Map && decoded['content'] is List)
        ? decoded['content'] as List
        : (decoded is List ? decoded : const []);

    final out = <RemoteBookSeries>[];
    for (final m in content.whereType<Map>()) {
      final meta = (m['metadata'] is Map)
          ? Map<String, dynamic>.from(m['metadata'] as Map)
          : const <String, dynamic>{};
      final booksMeta = (m['booksMetadata'] is Map)
          ? Map<String, dynamic>.from(m['booksMetadata'] as Map)
          : const <String, dynamic>{};

      String? author;
      if (booksMeta['authors'] is List && (booksMeta['authors'] as List).isNotEmpty) {
        final firstAuth = (booksMeta['authors'] as List).first;
        if (firstAuth is Map && firstAuth['name'] is String) {
          author = firstAuth['name'] as String;
        }
      }
      final genres = (meta['genres'] is List)
          ? (meta['genres'] as List).map((e) => '$e').toList()
          : const <String>[];
      final rawDir = '${meta['readingDirection'] ?? ''}'.toUpperCase();
      final dir = rawDir.contains('RIGHT_TO_LEFT')
          ? 'rtl'
          : (rawDir.contains('LEFT_TO_RIGHT') ? 'ltr' : null);

      out.add(
        RemoteBookSeries(
          id: '${m['id']}',
          libraryId: '${m['libraryId'] ?? ''}',
          title: '${meta['title'] ?? m['name'] ?? 'Série Komga'}',
          creator: author,
          publisher: meta['publisher'] as String?,
          synopsis: (meta['summary'] as String?)?.trim().isNotEmpty == true
              ? meta['summary'] as String
              : (booksMeta['summary'] as String?),
          genres: genres,
          totalItems: int.tryParse('${m['booksCount'] ?? 0}') ?? 0,
          readItems: int.tryParse('${m['booksReadCount'] ?? 0}') ?? 0,
          readingDirection: dir,
        ),
      );
    }
    return out;
  }

  Future<Uint8List?> _downloadSeriesCover(
    BookServerKind kind,
    BookServerProfile profile,
    String seriesId,
  ) async {
    if (kind == BookServerKind.kavita) {
      final jwt =
          _kavitaJwtTokens[BookServerKind.kavita] ?? await _authenticateKavita(profile);
      final apiParam = profile.apiKey.trim().isNotEmpty
          ? '&apiKey=${Uri.encodeQueryComponent(profile.apiKey.trim())}'
          : '';
      final res = await _httpRequest(
        method: 'GET',
        uri: Uri.parse(
          '${profile.normalizedBaseUrl}/api/Image/series-cover?seriesId=${Uri.encodeQueryComponent(seriesId)}$apiParam',
        ),
        headers: {'Authorization': 'Bearer $jwt'},
      );
      return (res.statusCode >= 200 && res.statusCode < 300) ? res.bodyBytes : null;
    } else {
      final res = await _httpRequest(
        method: 'GET',
        uri: Uri.parse(
          '${profile.normalizedBaseUrl}/api/v1/series/${Uri.encodeComponent(seriesId)}/thumbnail',
        ),
        headers: _komgaHeaders(profile),
      );
      return (res.statusCode >= 200 && res.statusCode < 300) ? res.bodyBytes : null;
    }
  }

  String webUrlForSeries(BookServerKind kind, String seriesId) {
    final base = _profiles[kind]!.normalizedBaseUrl;
    if (kind == BookServerKind.kavita) {
      return '$base/library/1/series/$seriesId';
    }
    return '$base/series/$seriesId';
  }
}
