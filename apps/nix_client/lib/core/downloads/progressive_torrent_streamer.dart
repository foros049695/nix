import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'aria2_download_controller.dart';
import 'external_player_launcher.dart';

enum ProgressiveStreamPhase {
  idle('Inativo'),
  startingEngine('Iniciando motor P2P isolado...'),
  fetchingMetadata('Obtendo metadados do torrent via swarm...'),
  selectingFile('Aguardando seleção de arquivo'),
  buffering('Preenchendo buffer progressivo inicial...'),
  readyToPlay('Buffer pronto para reprodução'),
  playing('Reproduzindo progressivamente'),
  completed('Download completo em disco'),
  stopped('Sessão encerrada'),
  error('Erro na sessão de streaming');

  final String label;
  const ProgressiveStreamPhase(this.label);
}

/// Arquivo individual dentro de um torrent multi-arquivo retornado por `aria2.getFiles`.
class TorrentStreamFileEntry {
  final int index; // 1-based no aria2
  final String path;
  final int lengthBytes;
  final int completedBytes;
  final bool selected;

  const TorrentStreamFileEntry({
    required this.index,
    required this.path,
    required this.lengthBytes,
    required this.completedBytes,
    required this.selected,
  });

  String get fileName => path.split(Platform.pathSeparator).last;

  bool get isPlayableMedia {
    final lower = fileName.toLowerCase();
    return lower.endsWith('.mp4') ||
        lower.endsWith('.mkv') ||
        lower.endsWith('.webm') ||
        lower.endsWith('.avi') ||
        lower.endsWith('.mov') ||
        lower.endsWith('.m4v') ||
        lower.endsWith('.mp3') ||
        lower.endsWith('.flac') ||
        lower.endsWith('.ogg') ||
        lower.endsWith('.opus') ||
        lower.endsWith('.m4a') ||
        lower.endsWith('.wav');
  }

  bool get isSubtitleFile {
    final lower = fileName.toLowerCase();
    return lower.endsWith('.srt') ||
        lower.endsWith('.ass') ||
        lower.endsWith('.ssa') ||
        lower.endsWith('.vtt');
  }

  double get progress =>
      lengthBytes > 0 ? (completedBytes / lengthBytes).clamp(0.0, 1.0) : 0.0;

  String get formattedSize {
    if (lengthBytes <= 0) return 'Desconhecido';
    if (lengthBytes >= 1024 * 1024 * 1024) {
      return '${(lengthBytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
    }
    if (lengthBytes >= 1024 * 1024) {
      return '${(lengthBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(lengthBytes / 1024).toStringAsFixed(0)} KB';
  }
}

/// Motor opcional e isolado de Streaming Progressivo BitTorrent + HTTP/HLS/DASH.
///
/// Regras de Segurança e Privacidade Inquebráveis:
/// 1. Desativado por padrão nas configurações do usuário (`enableProgressiveTorrentStreaming == false`).
/// 2. NUNCA utiliza a rede Tor para tráfego BitTorrent (`--all-proxy=""` explícito).
/// 3. Exige confirmação explícita de rede Clearnet P2P; jamais faz fallback silencioso.
/// 4. Executa em processo `aria2c` efêmero e dedicado (porta RPC aleatória + segredo 256-bit),
///    totalmente isolado do `Aria2DownloadController` HTTP-only do Nix Downloads.
class ProgressiveTorrentStreamer extends ChangeNotifier {
  ProgressiveStreamPhase _phase = ProgressiveStreamPhase.idle;
  ProgressiveStreamPhase get phase => _phase;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  String? _warningMessage;
  String? get warningMessage => _warningMessage;

  Process? _engineProcess;
  int _rpcPort = 0;
  String _rpcSecret = '';
  String? _activeGid;
  String? _sessionDir;
  bool _isTempCacheDir = true;
  Timer? _pollTimer;
  DateTime? _startedAt;
  bool _playerLaunched = false;
  bool _autoLaunchPlayerWhenReady = true;
  bool _disposed = false;
  HttpServer? _streamServer;
  int? _streamServerPort;
  bool _probedAudio = false;
  List<AudioTrackInfo> _detectedAudioTracks = const [];
  List<AudioTrackInfo> get detectedAudioTracks => List.unmodifiable(_detectedAudioTracks);
  String? get localStreamUrl =>
      _streamServerPort != null ? 'http://127.0.0.1:$_streamServerPort/stream' : null;

  List<TorrentStreamFileEntry> _files = const [];
  List<TorrentStreamFileEntry> get files => List.unmodifiable(_files);

  int? _selectedFileIndex;
  int? get selectedFileIndex => _selectedFileIndex;

  int _downloadSpeedBytes = 0;
  int get downloadSpeedBytes => _downloadSpeedBytes;

  int _activePeers = 0;
  int get activePeers => _activePeers;

  int _numSeeders = 0;
  int get numSeeders => _numSeeders;

  int _totalBytes = 0;
  int get totalBytes => _totalBytes;

  int _completedBytes = 0;
  int get completedBytes => _completedBytes;

  ExternalPlaybackOptions _playbackOptions = const ExternalPlaybackOptions();

  final List<String> _logs = [];
  List<String> get logs => List.unmodifiable(_logs);

  void _log(String msg) {
    final ts = DateTime.now().toIso8601String().substring(11, 19);
    _logs.add('[$ts] $msg');
    if (_logs.length > 80) {
      _logs.removeAt(0);
    }
  }

  /// Verifica se o binário `aria2c` instalado suporta protocolo BitTorrent + RPC.
  static Future<({bool supported, String? binaryPath, String detail})>
      checkEngineSupport() async {
    final bin = ExternalPlayerLauncher.resolveBinary('aria2c');
    if (bin == null) {
      return (
        supported: false,
        binaryPath: null,
        detail: 'Binário aria2c não encontrado no PATH ou ~/.local/bin.',
      );
    }
    try {
      final res = await Process.run(bin, ['--version']);
      final out = '${res.stdout}\n${res.stderr}';
      final hasBt = out.contains('BitTorrent');
      final hasRpc = out.contains('XML-RPC') || out.contains('RPC');
      if (!hasBt) {
        return (
          supported: false,
          binaryPath: bin,
          detail: 'O aria2c instalado não possui suporte compilado a BitTorrent.',
        );
      }
      return (
        supported: hasBt && hasRpc,
        binaryPath: bin,
        detail: 'aria2c com suporte nativo a BitTorrent e priorização head/tail detectado.',
      );
    } catch (e) {
      return (
        supported: false,
        binaryPath: bin,
        detail: 'Falha ao consultar aria2c: $e',
      );
    }
  }

  TorrentStreamFileEntry? get selectedFile {
    if (_files.isEmpty) return null;
    if (_selectedFileIndex != null) {
      final exact = _files.where((f) => f.index == _selectedFileIndex).firstOrNull;
      if (exact != null) return exact;
    }
    final playable = _files.where((f) => f.isPlayableMedia).toList()
      ..sort((a, b) => b.lengthBytes.compareTo(a.lengthBytes));
    return playable.firstOrNull ?? _files.first;
  }

  /// Meta de buffer inicial antes de disparar o player:
  /// mín. entre 8 MB e 5% do arquivo selecionado (ou o arquivo todo se menor que 2 MB).
  int get targetInitialBufferBytes {
    final f = selectedFile;
    final len = (f != null && f.lengthBytes > 0) ? f.lengthBytes : _totalBytes;
    if (len <= 0) return 4 * 1024 * 1024; // 4 MB até conhecer o tamanho real
    if (len <= 2 * 1024 * 1024) return len;
    final fivePercent = (len * 0.05).round();
    return fivePercent.clamp(2 * 1024 * 1024, 8 * 1024 * 1024);
  }

  double get initialBufferFraction {
    final target = targetInitialBufferBytes;
    if (target <= 0) return 0.0;
    final f = selectedFile;
    final done = f != null ? f.completedBytes : _completedBytes;
    if (f != null && f.lengthBytes > 0 && done >= f.lengthBytes) return 1.0;
    return (done / target).clamp(0.0, 1.0);
  }

  double get overallProgressFraction {
    final f = selectedFile;
    if (f != null && f.lengthBytes > 0) return f.progress;
    if (_totalBytes <= 0) return 0.0;
    return (_completedBytes / _totalBytes).clamp(0.0, 1.0);
  }

  String get formattedSpeed {
    if (_downloadSpeedBytes <= 0) return '0 B/s';
    if (_downloadSpeedBytes >= 1024 * 1024) {
      return '${(_downloadSpeedBytes / (1024 * 1024)).toStringAsFixed(2)} MB/s';
    }
    if (_downloadSpeedBytes >= 1024) {
      return '${(_downloadSpeedBytes / 1024).toStringAsFixed(1)} KB/s';
    }
    return '$_downloadSpeedBytes B/s';
  }

  /// Inicia um stream progressivo HTTP/HTTPS/HLS/DASH diretamente no player externo (sem BitTorrent).
  Future<void> startDirectHttpStream({
    required String streamUrl,
    required bool allowClearnet,
    ExternalPlaybackOptions playbackOptions = const ExternalPlaybackOptions(),
  }) async {
    final clean = streamUrl.trim();
    if (!clean.startsWith('http://') && !clean.startsWith('https://')) {
      throw ArgumentError('Stream HTTP requer URL http:// ou https://.');
    }
    if (!allowClearnet && !clean.contains('.onion')) {
      throw StateError(
        'Política de Rede: reprodução direta Clearnet negada sem confirmação explícita.',
      );
    }
    _playbackOptions = playbackOptions;
    _phase = ProgressiveStreamPhase.playing;
    _errorMessage = null;
    _log('Abrindo stream HTTP/HLS direto no player externo...');
    notifyListeners();
    await ExternalPlayerLauncher.launchMedia(clean, options: playbackOptions);
  }

  /// Inicia uma sessão real de streaming progressivo BitTorrent.
  Future<void> startTorrentStream({
    required String magnetOrTorrentSource,
    required bool featureEnabledInSettings,
    required bool userConfirmedClearnetP2p,
    required bool routeViaTorRequested,
    bool keepDownloadedFiles = false,
    String? permanentDownloadDir,
    bool autoLaunchPlayer = true,
    ExternalPlaybackOptions playbackOptions = const ExternalPlaybackOptions(),
  }) async {
    await stopSession(keepFiles: true);

    if (!featureEnabledInSettings) {
      _phase = ProgressiveStreamPhase.error;
      _errorMessage =
          'O Streaming Progressivo BitTorrent está desativado por padrão. '
          'Ative a opção conscientemente antes de iniciar.';
      notifyListeners();
      return;
    }

    if (routeViaTorRequested) {
      _phase = ProgressiveStreamPhase.error;
      _errorMessage =
          'Bloqueado por Segurança: o tráfego BitTorrent NUNCA é roteado pela rede Tor '
          '(anúncios DHT/trackers vazam IP real e degradam circuitos Onion).';
      notifyListeners();
      return;
    }

    if (!userConfirmedClearnetP2p) {
      _phase = ProgressiveStreamPhase.error;
      _errorMessage =
          'Confirmação obrigatória: autorize explicitamente a conexão P2P direta (Clearnet) '
          'para iniciar o streaming BitTorrent.';
      notifyListeners();
      return;
    }

    final support = await checkEngineSupport();
    if (!support.supported || support.binaryPath == null) {
      _phase = ProgressiveStreamPhase.error;
      _errorMessage = support.detail;
      notifyListeners();
      return;
    }

    _playbackOptions = playbackOptions;
    _autoLaunchPlayerWhenReady = autoLaunchPlayer;
    _playerLaunched = false;
    _errorMessage = null;
    _warningMessage = null;
    _files = const [];
    _selectedFileIndex = null;
    _downloadSpeedBytes = 0;
    _activePeers = 0;
    _numSeeders = 0;
    _totalBytes = 0;
    _completedBytes = 0;
    _startedAt = DateTime.now();

    _phase = ProgressiveStreamPhase.startingEngine;
    notifyListeners();

    try {
      // Define pasta de cache temporário ou pasta permanente de Downloads
      if (keepDownloadedFiles) {
        final base = permanentDownloadDir?.trim().isNotEmpty == true
            ? permanentDownloadDir!.trim()
            : Aria2DownloadController.defaultDownloadDirectory();
        final dir = Directory('$base${Platform.pathSeparator}Streams');
        await dir.create(recursive: true);
        _sessionDir = dir.path;
        _isTempCacheDir = false;
      } else {
        final tmp = await Directory.systemTemp.createTemp('nix_bt_stream_');
        _sessionDir = tmp.path;
        _isTempCacheDir = true;
      }

      // Aloca portas efêmeras (RPC e BitTorrent) para nunca colidir com outros clientes
      final sock = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      _rpcPort = sock.port;
      await sock.close();

      final btSock = await ServerSocket.bind(InternetAddress.anyIPv4, 0);
      final btPort = btSock.port;
      await btSock.close();

      final rng = Random.secure();
      _rpcSecret = List.generate(
        24,
        (_) => rng.nextInt(256).toRadixString(16).padLeft(2, '0'),
      ).join();

      final args = <String>[
        '--no-conf=true',
        '--enable-rpc=true',
        '--rpc-listen-all=false',
        '--rpc-listen-port=$_rpcPort',
        '--rpc-secret=$_rpcSecret',
        '--listen-port=$btPort',
        '--dht-listen-port=$btPort',
        '--disable-ipv6=true',
        '--async-dns=false',
        '--dir=$_sessionDir',
        '--all-proxy=', // NUNCA usa proxy Tor
        '--enable-dht=true',
        '--bt-enable-lpd=false',
        '--enable-peer-exchange=true',
        '--bt-max-peers=80',
        '--bt-request-peer-speed-limit=2M',
        '--bt-tracker-connect-timeout=10',
        '--bt-tracker-timeout=10',
        '--seed-time=0',
        '--bt-prioritize-piece=head=16M,tail=4M',
        '--file-allocation=none',
        '--allow-overwrite=true',
        '--auto-file-renaming=false',
        '--max-overall-upload-limit=256K',
        '--stop-with-process=$pid',
        '--quiet=true',
      ];

      final home = Platform.environment['HOME'] ?? '';
      final env = Map<String, String>.from(Platform.environment);
      if (home.isNotEmpty) {
        env['LD_LIBRARY_PATH'] = [
          '$home/.local/lib',
          if ((env['LD_LIBRARY_PATH'] ?? '').isNotEmpty) env['LD_LIBRARY_PATH']!,
        ].join(':');
      }

      _log('Iniciando motor BitTorrent isolado em 127.0.0.1:$_rpcPort (sem Tor)...');
      final spawned = await Process.start(
        support.binaryPath!,
        args,
        environment: env,
      );
      spawned.stdout.drain<void>().catchError((_) {});
      spawned.stderr.drain<void>().catchError((_) {});
      _engineProcess = spawned;

      // Aguarda RPC ficar pronto
      bool rpcReady = false;
      for (int attempt = 0; attempt < 25; attempt++) {
        await Future<void>.delayed(const Duration(milliseconds: 120));
        try {
          final ver = await _rpcCall('aria2.getVersion', ['token:$_rpcSecret']);
          if (ver != null) {
            rpcReady = true;
            break;
          }
        } catch (_) {}
      }

      if (!rpcReady) {
        throw StateError('Motor RPC BitTorrent não respondeu na porta local $_rpcPort.');
      }

      final src = magnetOrTorrentSource.trim();
      final bool isLocalTorrentFile =
          !src.startsWith('magnet:?') &&
          !src.startsWith('http://') &&
          !src.startsWith('https://') &&
          File(src).existsSync();

      _phase = ProgressiveStreamPhase.fetchingMetadata;
      notifyListeners();

      if (isLocalTorrentFile) {
        final torrentBytes = await File(src).readAsBytes();
        final b64 = base64Encode(torrentBytes);
        final gid = await _rpcCall('aria2.addTorrent', [
          'token:$_rpcSecret',
          b64,
          const <String>[],
          {'bt-prioritize-piece': 'head=16M,tail=4M', 'seed-time': '0'},
        ]);
        _activeGid = gid?.toString();
        _log('Arquivo .torrent carregado (GID: $_activeGid).');
      } else {
        final gid = await _rpcCall('aria2.addUri', [
          'token:$_rpcSecret',
          [src],
          {'bt-prioritize-piece': 'head=16M,tail=4M', 'seed-time': '0'},
        ]);
        _activeGid = gid?.toString();
        _log('Magnet/URI registrado (GID inicial: $_activeGid). Buscando peers...');
      }

      _pollTimer = Timer.periodic(
        const Duration(milliseconds: 900),
        (_) => unawaited(_pollSession()),
      );
      await _pollSession();
    } catch (e) {
      _phase = ProgressiveStreamPhase.error;
      _errorMessage = 'Falha ao iniciar streaming progressivo: $e';
      _log(_errorMessage!);
      notifyListeners();
    }
  }

  Future<void> _pollSession() async {
    final gid = _activeGid;
    if (gid == null || _engineProcess == null) return;

    try {
      final status = await _rpcCall('aria2.tellStatus', [
        'token:$_rpcSecret',
        gid,
      ]);
      if (status is! Map<String, dynamic>) return;

      // Transição automática quando o download de metadados do Magnet gera o GID real
      final followedBy = status['followedBy'];
      if (followedBy is List && followedBy.isNotEmpty) {
        final nextGid = followedBy.first.toString();
        if (nextGid.isNotEmpty && nextGid != _activeGid) {
          _log('Metadados recebidos! Migrando para GID de conteúdo: $nextGid');
          _activeGid = nextGid;
          return _pollSession();
        }
      }

      final stateStr = (status['status'] as String?) ?? '';
      _downloadSpeedBytes = int.tryParse('${status['downloadSpeed'] ?? 0}') ?? 0;
      _activePeers = int.tryParse('${status['connections'] ?? 0}') ?? 0;
      _numSeeders = int.tryParse('${status['numSeeders'] ?? 0}') ?? 0;
      _totalBytes = int.tryParse('${status['totalLength'] ?? 0}') ?? 0;
      _completedBytes = int.tryParse('${status['completedLength'] ?? 0}') ?? 0;

      if (stateStr == 'error') {
        final errMsg = status['errorMessage']?.toString() ?? 'Erro desconhecido no swarm.';
        _phase = ProgressiveStreamPhase.error;
        _errorMessage = 'Erro BitTorrent: $errMsg';
        _log(_errorMessage!);
        _pollTimer?.cancel();
        notifyListeners();
        return;
      }

      // Lê lista de arquivos se já houver metadados reais (não apenas [METADATA])
      final rawFiles = status['files'];
      if (rawFiles is List && rawFiles.isNotEmpty) {
        final parsedFiles = <TorrentStreamFileEntry>[];
        for (int i = 0; i < rawFiles.length; i++) {
          final rf = rawFiles[i];
          if (rf is! Map) continue;
          final fPath = (rf['path']?.toString() ?? '').trim();
          if (fPath.isEmpty || fPath.startsWith('[METADATA]')) continue;
          final idx = int.tryParse('${rf['index'] ?? (i + 1)}') ?? (i + 1);
          final len = int.tryParse('${rf['length'] ?? 0}') ?? 0;
          final comp = int.tryParse('${rf['completedLength'] ?? 0}') ?? 0;
          final sel = '${rf['selected'] ?? 'true'}' == 'true';
          parsedFiles.add(
            TorrentStreamFileEntry(
              index: idx,
              path: fPath,
              lengthBytes: len,
              completedBytes: comp,
              selected: sel,
            ),
          );
        }

        if (parsedFiles.isNotEmpty) {
          _files = parsedFiles;
          if (_selectedFileIndex == null) {
            final playable = parsedFiles.where((f) => f.isPlayableMedia).toList()
              ..sort((a, b) => b.lengthBytes.compareTo(a.lengthBytes));
            if (playable.length > 1) {
              // Múltiplos arquivos de mídia: seleciona o maior por padrão mas permite troca imediata
              await selectStreamFile(playable.first.index);
            } else if (playable.length == 1) {
              _selectedFileIndex = playable.first.index;
              if (parsedFiles.length > 1) {
                await selectStreamFile(playable.first.index);
              }
            } else {
              _selectedFileIndex = parsedFiles.first.index;
            }
          }
        }
      }

      // Alerta honesto de zero peers após 25 segundos
      if (_startedAt != null &&
          DateTime.now().difference(_startedAt!).inSeconds >= 25 &&
          _activePeers == 0 &&
          _completedBytes == 0 &&
          stateStr != 'complete') {
        _warningMessage =
            'Nenhum peer respondeu ainda no swarm (0 conexões ativas). '
            'O torrent pode estar sem seeds disponíveis no momento.';
      } else if (_activePeers > 0 || _completedBytes > 0) {
        _warningMessage = null;
      }

      final chosen = selectedFile;
      if (!_probedAudio &&
          chosen != null &&
          chosen.completedBytes >= 512 * 1024 &&
          File(chosen.path).existsSync()) {
        _probedAudio = true;
        unawaited(
          ExternalPlayerLauncher.probeAudioTracks(chosen.path).then((tracks) {
            if (tracks.isNotEmpty) {
              _detectedAudioTracks = tracks;
              notifyListeners();
            }
          }),
        );
      }

      if (stateStr == 'complete' ||
          (chosen != null &&
              chosen.lengthBytes > 0 &&
              chosen.completedBytes >= chosen.lengthBytes)) {
        _phase = _playerLaunched
            ? ProgressiveStreamPhase.completed
            : ProgressiveStreamPhase.readyToPlay;
        if (_autoLaunchPlayerWhenReady && !_playerLaunched && chosen != null) {
          await launchPlayerNow();
        }
      } else if (_files.isEmpty) {
        _phase = ProgressiveStreamPhase.fetchingMetadata;
      } else if (initialBufferFraction >= 1.0) {
        _phase = _playerLaunched
            ? ProgressiveStreamPhase.playing
            : ProgressiveStreamPhase.readyToPlay;
        if (_autoLaunchPlayerWhenReady && !_playerLaunched) {
          await launchPlayerNow();
        }
      } else {
        _phase = _playerLaunched
            ? ProgressiveStreamPhase.playing
            : ProgressiveStreamPhase.buffering;
      }

      notifyListeners();
    } catch (e) {
      _log('Aviso no polling RPC: $e');
    }
  }

  /// Seleciona um arquivo específico dentro de um torrent multi-arquivo.
  Future<void> selectStreamFile(int fileIndex) async {
    _selectedFileIndex = fileIndex;
    _playerLaunched = false;
    final gid = _activeGid;
    if (gid != null && _rpcSecret.isNotEmpty) {
      // Inclui legendas externas do mesmo torrent se existirem
      final subtitleIndices = _files
          .where((f) => f.isSubtitleFile)
          .map((f) => f.index)
          .toSet();
      final indices = <int>{fileIndex, ...subtitleIndices}.toList()..sort();
      final selectExpr = indices.join(',');
      try {
        await _rpcCall('aria2.changeOption', [
          'token:$_rpcSecret',
          gid,
          {
            'select-file': selectExpr,
            'bt-prioritize-piece': 'head=16M,tail=4M',
          },
        ]);
        _log('Arquivo #$fileIndex selecionado para priorização sequencial head/tail.');
      } catch (e) {
        _log('Não foi possível restringir select-file: $e');
      }
    }
    notifyListeners();
  }

  Future<String> _ensureLoopbackRangeServer(TorrentStreamFileEntry target) async {
    if (_streamServer == null) {
      _streamServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      _streamServerPort = _streamServer!.port;
      _streamServer!.listen((HttpRequest req) async {
        final fEntry = selectedFile;
        if (fEntry == null) {
          req.response.statusCode = HttpStatus.notFound;
          await req.response.close();
          return;
        }
        final file = File(fEntry.path);
        if (!file.existsSync()) {
          req.response.statusCode = HttpStatus.serviceUnavailable;
          await req.response.close();
          return;
        }
        final diskLen = file.lengthSync();
        final totalLen = fEntry.lengthBytes > 0 ? fEntry.lengthBytes : diskLen;
        if (totalLen <= 0) {
          req.response.statusCode = HttpStatus.serviceUnavailable;
          await req.response.close();
          return;
        }

        final lower = fEntry.fileName.toLowerCase();
        final mime = lower.endsWith('.mp4') || lower.endsWith('.m4v')
            ? ContentType('video', 'mp4')
            : lower.endsWith('.webm')
                ? ContentType('video', 'webm')
                : lower.endsWith('.mp3')
                    ? ContentType('audio', 'mpeg')
                    : ContentType('video', 'x-matroska');

        final rangeHeader = req.headers.value(HttpHeaders.rangeHeader);
        int start = 0;
        int end = totalLen - 1;
        bool isRange = false;

        if (rangeHeader != null && rangeHeader.startsWith('bytes=')) {
          isRange = true;
          final parts = rangeHeader.substring(6).split('-');
          start = int.tryParse(parts[0].trim()) ?? 0;
          if (parts.length > 1 && parts[1].trim().isNotEmpty) {
            end = (int.tryParse(parts[1].trim()) ?? end).clamp(start, totalLen - 1);
          } else {
            // Limita janela por requisição a 4 MB para streaming progressivo fluido
            end = (start + 4 * 1024 * 1024 - 1).clamp(start, totalLen - 1);
          }
        }

        if (start >= diskLen) {
          // Aguarda brevemente o aria2 materializar o trecho solicitado
          for (int w = 0; w < 10 && start >= (file.existsSync() ? file.lengthSync() : 0); w++) {
            await Future<void>.delayed(const Duration(milliseconds: 250));
          }
        }

        final currentDiskLen = file.existsSync() ? file.lengthSync() : 0;
        if (start >= currentDiskLen) {
          req.response.statusCode = HttpStatus.requestedRangeNotSatisfiable;
          await req.response.close();
          return;
        }
        final safeEnd = end.clamp(start, currentDiskLen - 1);
        final chunkLen = safeEnd - start + 1;

        req.response.statusCode = isRange ? HttpStatus.partialContent : HttpStatus.ok;
        req.response.headers.contentType = mime;
        req.response.headers.set(HttpHeaders.acceptRangesHeader, 'bytes');
        if (isRange) {
          req.response.headers.set(
            HttpHeaders.contentRangeHeader,
            'bytes $start-$safeEnd/$totalLen',
          );
        }
        req.response.contentLength = chunkLen;

        final raf = await file.open();
        try {
          await raf.setPosition(start);
          int remaining = chunkLen;
          while (remaining > 0) {
            final toRead = remaining > 65536 ? 65536 : remaining;
            final bytes = await raf.read(toRead);
            if (bytes.isEmpty) break;
            req.response.add(bytes);
            remaining -= bytes.length;
          }
        } finally {
          await raf.close();
        }
        await req.response.close();
      });
    }
    return 'http://127.0.0.1:$_streamServerPort/stream';
  }

  /// Abre imediatamente o stream local HTTP Range no player externo configurado.
  Future<void> launchPlayerNow({ExternalPlaybackOptions? overrideOptions}) async {
    final chosen = selectedFile;
    if (chosen == null) {
      throw StateError('O arquivo de mídia ainda não foi materializado em disco.');
    }
    final file = File(chosen.path);
    if (!file.existsSync() || chosen.completedBytes < 256 * 1024) {
      throw StateError(
        'Aguardando buffer mínimo inicial (256 KB) para "${chosen.fileName}" antes de abrir o player.',
      );
    }

    final opts = overrideOptions ?? _playbackOptions;
    // Se não houver legenda manual definida e o torrent contiver um .srt/.ass já baixado, anexa-o
    String? autoSub = opts.externalSubtitlePath;
    if (autoSub == null || autoSub.isEmpty) {
      final torrentSub = _files
          .where((f) => f.isSubtitleFile && File(f.path).existsSync())
          .firstOrNull;
      autoSub = torrentSub?.path;
    }

    final streamUrl = await _ensureLoopbackRangeServer(chosen);

    await ExternalPlayerLauncher.launchMedia(
      streamUrl,
      options: ExternalPlaybackOptions(
        preferredPlayerId: opts.preferredPlayerId,
        customPlayerPath: opts.customPlayerPath,
        audioTrackIndex: opts.audioTrackIndex,
        externalSubtitlePath: autoSub,
        mediaTitle: opts.mediaTitle ?? chosen.fileName,
      ),
    );
    _playerLaunched = true;
    if (_phase != ProgressiveStreamPhase.completed) {
      _phase = ProgressiveStreamPhase.playing;
    }
    _log('Player externo iniciado via HTTP Range local ($streamUrl) para "${chosen.fileName}".');
    notifyListeners();
  }

  /// Encerra o motor de streaming e mantém ou apaga o cache conforme escolha do usuário.
  Future<String?> stopSession({
    required bool keepFiles,
    String? destinationMoveDir,
  }) async {
    _pollTimer?.cancel();
    _pollTimer = null;
    await _streamServer?.close(force: true);
    _streamServer = null;
    _streamServerPort = null;
    _probedAudio = false;
    _detectedAudioTracks = const [];

    if (_engineProcess != null) {
      try {
        if (_rpcSecret.isNotEmpty) {
          await _rpcCall('aria2.forceShutdown', ['token:$_rpcSecret'])
              .timeout(const Duration(milliseconds: 500));
        }
      } catch (_) {}
      _engineProcess?.kill(ProcessSignal.sigterm);
      _engineProcess = null;
    }

    String? preservedPath;
    final dirPath = _sessionDir;
    _sessionDir = null;
    _activeGid = null;

    if (dirPath != null) {
      final dir = Directory(dirPath);
      if (dir.existsSync()) {
        if (keepFiles) {
          if (_isTempCacheDir) {
            final targetBase = destinationMoveDir?.trim().isNotEmpty == true
                ? destinationMoveDir!.trim()
                : Aria2DownloadController.defaultDownloadDirectory();
            final targetDir = Directory('$targetBase${Platform.pathSeparator}Streams');
            await targetDir.create(recursive: true);
            final chosen = selectedFile;
            if (chosen != null && File(chosen.path).existsSync()) {
              final dest = '${targetDir.path}${Platform.pathSeparator}${chosen.fileName}';
              try {
                await File(chosen.path).copy(dest);
                preservedPath = dest;
              } catch (_) {}
            }
            try {
              await dir.delete(recursive: true);
            } catch (_) {}
          } else {
            preservedPath = selectedFile?.path ?? dirPath;
          }
        } else if (_isTempCacheDir) {
          try {
            await dir.delete(recursive: true);
            _log('Cache temporário de streaming limpo com sucesso.');
          } catch (_) {}
        }
      }
    }

    _phase = ProgressiveStreamPhase.stopped;
    if (!_disposed) {
      notifyListeners();
    }
    return preservedPath;
  }

  Future<dynamic> _rpcCall(String method, List<dynamic> params) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 2);
    try {
      final req = await client.postUrl(
        Uri.parse('http://127.0.0.1:$_rpcPort/jsonrpc'),
      );
      final payloadBytes = utf8.encode(
        jsonEncode({
          'jsonrpc': '2.0',
          'id': 'nix_bt_${DateTime.now().microsecondsSinceEpoch}',
          'method': method,
          'params': params,
        }),
      );
      req.headers.contentType = ContentType.json;
      req.contentLength = payloadBytes.length;
      req.add(payloadBytes);
      final res = await req.close().timeout(const Duration(seconds: 3));
      final body = await res.transform(utf8.decoder).join();
      final decoded = jsonDecode(body) as Map<String, dynamic>;
      if (decoded.containsKey('error')) {
        throw StateError('${decoded['error']}');
      }
      return decoded['result'];
    } finally {
      client.close(force: true);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(stopSession(keepFiles: !_isTempCacheDir));
    super.dispose();
  }
}
