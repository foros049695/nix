import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import '../media/pager_playlist.dart';
import 'aria2_download_controller.dart';
import 'external_player_launcher.dart';

enum MediaCliEngineType {
  ytDlp(
    'yt-dlp',
    'yt-dlp (Vídeo, Áudio & Playlists)',
    'Extrator universal de mídia pública (YouTube, Vimeo, SoundCloud, PeerTube, etc.).',
  ),
  spotDl(
    'spotDL',
    'spotDL (Metadados & Correspondência Musical)',
    'Lê metadados públicos de faixas/playlists e busca correspondência de áudio em fontes públicas '
    '(ex: YouTube Music), aplicando tags ID3 e capa — NÃO contorna DRM nem extrai áudio cifrado do Spotify.',
  );

  final String badge;
  final String label;
  final String honestDescription;
  const MediaCliEngineType(this.badge, this.label, this.honestDescription);
}

enum MediaCliJobStatus {
  queued('Na fila'),
  running('Baixando'),
  completed('Concluído'),
  cancelled('Cancelado'),
  failed('Falhou');

  final String label;
  const MediaCliJobStatus(this.label);
}

/// Diagnóstico real de cada utilitário CLI usado pelo Nix Downloads.
class CliToolDiagnostic {
  final String binaryName;
  final String displayName;
  final bool isInstalled;
  final String? resolvedPath;
  final String? version;
  final String installHint;

  const CliToolDiagnostic({
    required this.binaryName,
    required this.displayName,
    required this.isInstalled,
    this.resolvedPath,
    this.version,
    required this.installHint,
  });
}

/// Tarefa gerenciada na fila centralizada dos adaptadores `yt-dlp` e `spotDL`.
class MediaCliDownloadJob {
  final String id;
  final MediaCliEngineType engine;
  final String url;
  final bool audioOnly;
  final String containerFormat; // 'mp4', 'mkv', 'webm', 'mp3', 'm4a', 'flac', 'opus'
  final String qualityPreset; // '2160p', '1080p', '720p', '480p', '320k', '256k', '192k', '128k'
  final bool allowPlaylist;
  final bool embedMetadataAndCover;
  final bool importToMusicLibrary;
  final bool routeViaTor;
  final int torSocksPort;
  final String destinationDir;
  final DateTime createdAt;

  MediaCliJobStatus status;
  double progressFraction;
  String speedLabel;
  String etaLabel;
  String displayTitle;
  String? errorMessage;
  final List<String> outputFiles;
  final List<String> logs;

  MediaCliDownloadJob({
    required this.id,
    required this.engine,
    required this.url,
    required this.audioOnly,
    required this.containerFormat,
    required this.qualityPreset,
    required this.allowPlaylist,
    required this.embedMetadataAndCover,
    required this.importToMusicLibrary,
    required this.routeViaTor,
    this.torSocksPort = 9050,
    required this.destinationDir,
    DateTime? createdAt,
    this.status = MediaCliJobStatus.queued,
    this.progressFraction = 0.0,
    this.speedLabel = '--',
    this.etaLabel = '--',
    String? displayTitle,
    this.errorMessage,
    List<String>? outputFiles,
    List<String>? logs,
  })  : createdAt = createdAt ?? DateTime.now(),
        displayTitle = displayTitle ?? url,
        outputFiles = outputFiles ?? [],
        logs = logs ?? [];

  void appendLog(String line) {
    final clean = line.trim();
    if (clean.isEmpty) return;
    logs.add(clean);
    if (logs.length > 150) {
      logs.removeAt(0);
    }
  }
}

/// Adaptador independente para `yt-dlp`.
class YtDlpDownloadAdapter {
  const YtDlpDownloadAdapter();

  List<String> buildArguments(
    MediaCliDownloadJob job, {
    String? ffmpegPath,
  }) {
    final outTemplate = job.allowPlaylist
        ? '${job.destinationDir}${Platform.pathSeparator}%(playlist_title&{}/|)s%(title).140s.%(ext)s'
        : '${job.destinationDir}${Platform.pathSeparator}%(title).140s.%(ext)s';

    final args = <String>[
      '--ignore-config',
      '--no-write-subs',
      '--newline',
      '--progress',
      '--no-mtime',
      job.allowPlaylist ? '--yes-playlist' : '--no-playlist',
      '-o',
      outTemplate,
    ];

    if (ffmpegPath != null && ffmpegPath.isNotEmpty) {
      args.addAll(['--ffmpeg-location', ffmpegPath]);
    }

    if (job.routeViaTor) {
      args.addAll(['--proxy', 'socks5://127.0.0.1:${job.torSocksPort}']);
    } else {
      args.addAll(['--proxy', '']);
    }

    if (job.audioOnly) {
      args.addAll([
        '-x',
        '--audio-format',
        job.containerFormat,
        '--audio-quality',
        job.qualityPreset.endsWith('k') ? job.qualityPreset : '0',
      ]);
    } else {
      final height = switch (job.qualityPreset) {
        '2160p' => '2160',
        '1440p' => '1440',
        '1080p' => '1080',
        '720p' => '720',
        '480p' => '480',
        _ => null,
      };
      if (height != null) {
        args.addAll([
          '-f',
          'bestvideo[height<=$height]+bestaudio/best[height<=$height]/best',
        ]);
      } else {
        args.addAll(['-f', 'bestvideo+bestaudio/best']);
      }
      args.addAll(['--merge-output-format', job.containerFormat]);
    }

    if (job.embedMetadataAndCover && ffmpegPath != null) {
      args.add('--embed-metadata');
      // Embed-thumbnail é suportado nativamente em mp3, m4a, mp4, mkv, flac, opus
      if (const {'mp3', 'm4a', 'mp4', 'mkv', 'flac', 'opus'}
          .contains(job.containerFormat)) {
        args.addAll(['--embed-thumbnail', '--convert-thumbnails', 'jpg']);
      }
    }

    args.add(job.url.trim());
    return args;
  }
}

/// Adaptador independente para `spotDL` (correspondência de metadados + fontes públicas de áudio).
class SpotDlDownloadAdapter {
  const SpotDlDownloadAdapter();

  List<String> buildArguments(
    MediaCliDownloadJob job, {
    String? ffmpegPath,
  }) {
    final validFormat = const {'mp3', 'flac', 'm4a', 'opus', 'ogg', 'wav'}
            .contains(job.containerFormat)
        ? job.containerFormat
        : 'mp3';
    final bitrate = const {'320k', '256k', '192k', '128k'}
            .contains(job.qualityPreset)
        ? job.qualityPreset
        : '320k';

    final outTemplate =
        '${job.destinationDir}${Platform.pathSeparator}{artists} - {title}.{output-ext}';

    final args = <String>[
      'download',
      job.url.trim(),
      '--format',
      validFormat,
      '--bitrate',
      bitrate,
      '--threads',
      '8',
      '--preload',
      '--simple-tui',
      '--lyrics',
      'synced',
      '--output',
      outTemplate,
    ];

    if (ffmpegPath != null && ffmpegPath.isNotEmpty) {
      args.addAll(['--ffmpeg', ffmpegPath]);
    }

    if (!job.embedMetadataAndCover) {
      args.add('--skip-album-art');
    }

    return args;
  }
}

/// Gerenciador centralizado de downloads CLI (`yt-dlp` e `spotDL`), mantendo fila,
/// concorrência controlada, progresso em tempo real, cancelamento, retry, logs e
/// integração opcional com a Biblioteca Musical Local e MPD.
class MediaCliDownloadManager extends ChangeNotifier {
  static final MediaCliDownloadManager instance = MediaCliDownloadManager();

  final YtDlpDownloadAdapter _ytDlpAdapter = const YtDlpDownloadAdapter();
  final SpotDlDownloadAdapter _spotDlAdapter = const SpotDlDownloadAdapter();

  final List<MediaCliDownloadJob> _jobs = [];
  List<MediaCliDownloadJob> get jobs => List.unmodifiable(_jobs);

  final Map<String, Process> _runningProcesses = {};
  int _seq = 0;

  String _destinationDir = Aria2DownloadController.defaultDownloadDirectory();
  String get destinationDir => _destinationDir;

  Future<void> Function(List<PagerTrack> tracks)? onImportAudioTracks;

  void setDestinationDir(String path) {
    final clean = path.trim();
    if (clean.isEmpty) return;
    _destinationDir = clean;
    try {
      Directory(_destinationDir).createSync(recursive: true);
    } catch (_) {}
    notifyListeners();
  }

  int get activeJobsCount => _jobs
      .where(
        (j) =>
            j.status == MediaCliJobStatus.running ||
            j.status == MediaCliJobStatus.queued,
      )
      .length;

  /// Executa diagnóstico real dos binários `aria2c`, `yt-dlp`, `spotdl`, `ffmpeg` e `mpc`.
  Future<List<CliToolDiagnostic>> diagnoseTools() async {
    Future<CliToolDiagnostic> check(
      String bin,
      String title,
      List<String> verArgs,
      String hint,
    ) async {
      final resolved = ExternalPlayerLauncher.resolveBinary(bin);
      if (resolved == null) {
        return CliToolDiagnostic(
          binaryName: bin,
          displayName: title,
          isInstalled: false,
          installHint: hint,
        );
      }
      String? ver;
      try {
        final res = await Process.run(resolved, verArgs)
            .timeout(const Duration(seconds: 4));
        final firstLine = '${res.stdout}\n${res.stderr}'
            .split('\n')
            .map((s) => s.trim())
            .firstWhere((s) => s.isNotEmpty, orElse: () => 'Instalado');
        ver = firstLine.length > 64 ? firstLine.substring(0, 64) : firstLine;
      } catch (_) {
        ver = 'Instalado';
      }
      return CliToolDiagnostic(
        binaryName: bin,
        displayName: title,
        isInstalled: true,
        resolvedPath: resolved,
        version: ver,
        installHint: hint,
      );
    }

    return Future.wait([
      check(
        'aria2c',
        'aria2c (HTTP/HTTPS & Motor Progressivo)',
        ['--version'],
        'sudo apt install aria2',
      ),
      check(
        'yt-dlp',
        'yt-dlp (Vídeo, Áudio & Playlists)',
        ['--version'],
        'pipx install yt-dlp  ou  python3 -m pip install -U yt-dlp',
      ),
      check(
        'spotdl',
        'spotDL (Metadados & Correspondência Musical)',
        ['--version'],
        'pipx install spotdl  ou  python3 -m pip install -U spotdl',
      ),
      check(
        'ffmpeg',
        'FFmpeg (Muxing, Conversão & Capas)',
        ['-version'],
        'sudo apt install ffmpeg',
      ),
      check(
        'mpd',
        'MPD (Music Player Daemon Opcional)',
        ['--version'],
        'sudo apt install mpd mpc',
      ),
    ]);
  }

  /// Enfileira e inicia uma tarefa `yt-dlp` ou `spotDL`.
  Future<MediaCliDownloadJob> enqueueJob({
    required MediaCliEngineType engine,
    required String url,
    required bool audioOnly,
    required String containerFormat,
    required String qualityPreset,
    bool allowPlaylist = false,
    bool embedMetadataAndCover = true,
    bool importToMusicLibrary = false,
    bool routeViaTor = false,
    int torSocksPort = 9050,
    String? customDestinationDir,
  }) async {
    final dest = (customDestinationDir?.trim().isNotEmpty == true)
        ? customDestinationDir!.trim()
        : _destinationDir;
    await Directory(dest).create(recursive: true);

    final job = MediaCliDownloadJob(
      id: 'cli_${DateTime.now().millisecondsSinceEpoch}_${++_seq}',
      engine: engine,
      url: url.trim(),
      audioOnly: engine == MediaCliEngineType.spotDl ? true : audioOnly,
      containerFormat: containerFormat,
      qualityPreset: qualityPreset,
      allowPlaylist: allowPlaylist,
      embedMetadataAndCover: embedMetadataAndCover,
      importToMusicLibrary: importToMusicLibrary,
      routeViaTor: routeViaTor,
      torSocksPort: torSocksPort,
      destinationDir: dest,
    );

    _jobs.insert(0, job);
    notifyListeners();
    unawaited(_runJob(job));
    return job;
  }

  static final RegExp _ytProgressRe = RegExp(
    r'\[download\]\s+(\d+(?:\.\d+)?)%(?:.*?at\s+([^\s]+))?(?:.*?ETA\s+([^\s]+))?',
  );
  static final RegExp _ytDestRe = RegExp(
    r'\[(?:download|ExtractAudio|Merger)\]\s+(?:Destination:|Merging formats into)\s+"?([^"\r\n]+)"?',
  );
  static final RegExp _spotDownloadedRe = RegExp(
    r'(?:Downloaded|Skipping)\s+"([^"]+)"',
  );

  Future<void> _runJob(MediaCliDownloadJob job) async {
    final binName = job.engine == MediaCliEngineType.ytDlp ? 'yt-dlp' : 'spotdl';
    final binPath = ExternalPlayerLauncher.resolveBinary(binName);
    final ffmpegPath = ExternalPlayerLauncher.resolveBinary('ffmpeg');

    if (binPath == null) {
      job.status = MediaCliJobStatus.failed;
      job.errorMessage =
          'Utilitário "$binName" não encontrado no sistema. Verifique o painel de Diagnóstico CLI para instruções de instalação.';
      job.appendLog('ERRO: $binName ausente.');
      notifyListeners();
      return;
    }

    final beforeSnapshot = _snapshotFiles(job.destinationDir);
    job.status = MediaCliJobStatus.running;
    job.errorMessage = null;
    job.progressFraction = 0.02;
    job.speedLabel = 'Iniciando...';
    job.etaLabel = '--';

    final args = job.engine == MediaCliEngineType.ytDlp
        ? _ytDlpAdapter.buildArguments(job, ffmpegPath: ffmpegPath)
        : _spotDlAdapter.buildArguments(job, ffmpegPath: ffmpegPath);

    job.appendLog('\$ $binPath ${args.join(' ')}');
    notifyListeners();

    try {
      final env = Map<String, String>.from(Platform.environment);
      final home = env['HOME'] ?? '';
      if (home.isNotEmpty) {
        env['PATH'] = '$home/.local/bin:${env['PATH'] ?? '/usr/bin:/bin'}';
      }

      final proc = await Process.start(
        binPath,
        args,
        workingDirectory: job.destinationDir,
        environment: env,
      );
      _runningProcesses[job.id] = proc;

      void handleLine(String rawLine) {
        final line = rawLine.trim();
        if (line.isEmpty) return;
        job.appendLog(line);

        final prog = _ytProgressRe.firstMatch(line);
        if (prog != null) {
          final pct = double.tryParse(prog.group(1) ?? '');
          if (pct != null) {
            job.progressFraction = (pct / 100.0).clamp(0.0, 1.0);
          }
          if (prog.group(2) != null) job.speedLabel = prog.group(2)!;
          if (prog.group(3) != null) job.etaLabel = prog.group(3)!;
        }

        final destMatch = _ytDestRe.firstMatch(line);
        if (destMatch != null) {
          final filePath = destMatch.group(1)!.trim();
          final base = filePath.split(Platform.pathSeparator).last;
          job.displayTitle = base;
          if (!job.outputFiles.contains(filePath)) {
            job.outputFiles.add(filePath);
          }
        }

        final spotMatch = _spotDownloadedRe.firstMatch(line);
        if (spotMatch != null) {
          job.displayTitle = spotMatch.group(1)!.trim();
          job.progressFraction = (job.progressFraction + 0.35).clamp(0.1, 0.95);
        }

        notifyListeners();
      }

      proc.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen(handleLine);
      proc.stderr
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen(handleLine);

      final code = await proc.exitCode;
      _runningProcesses.remove(job.id);

      if (job.status == MediaCliJobStatus.cancelled) {
        notifyListeners();
        return;
      }

      // Descobre arquivos novos criados no diretório
      final afterSnapshot = _snapshotFiles(job.destinationDir);
      for (final f in afterSnapshot.difference(beforeSnapshot)) {
        if (!f.endsWith('.part') &&
            !f.endsWith('.ytdl') &&
            !f.endsWith('.webp') &&
            !job.outputFiles.contains(f)) {
          job.outputFiles.add(f);
        }
      }
      // Remove referências intermediárias apagadas após merge do ffmpeg
      job.outputFiles.removeWhere((p) => !File(p).existsSync());

      if (code == 0) {
        job.status = MediaCliJobStatus.completed;
        job.progressFraction = 1.0;
        job.speedLabel = 'Concluído';
        job.etaLabel = '00:00';
        if (job.outputFiles.isNotEmpty) {
          job.displayTitle =
              job.outputFiles.first.split(Platform.pathSeparator).last;
        }
        if (job.importToMusicLibrary) {
          await _importCompletedAudio(job);
        }
      } else {
        job.status = MediaCliJobStatus.failed;
        job.errorMessage = job.logs.isNotEmpty
            ? 'Código $code — ${job.logs.last}'
            : 'Processo encerrado com código $code.';
      }
      notifyListeners();
    } catch (e) {
      _runningProcesses.remove(job.id);
      if (job.status != MediaCliJobStatus.cancelled) {
        job.status = MediaCliJobStatus.failed;
        job.errorMessage = 'Erro de execução: $e';
      }
      notifyListeners();
    }
  }

  Set<String> _snapshotFiles(String dirPath) {
    final out = <String>{};
    try {
      final d = Directory(dirPath);
      if (!d.existsSync()) return out;
      for (final e in d.listSync(recursive: true)) {
        if (e is File) out.add(e.path);
      }
    } catch (_) {}
    return out;
  }

  Future<void> _importCompletedAudio(MediaCliDownloadJob job) async {
    final audioExts = const {'.mp3', '.flac', '.m4a', '.ogg', '.opus', '.wav'};
    final tracks = <PagerTrack>[];

    for (final path in job.outputFiles) {
      final lower = path.toLowerCase();
      if (!audioExts.any(lower.endsWith)) continue;
      if (!File(path).existsSync()) continue;
      final fileName = path.split(Platform.pathSeparator).last;
      final dot = fileName.lastIndexOf('.');
      final stem = dot > 0 ? fileName.substring(0, dot) : fileName;
      final ext = dot > 0 ? fileName.substring(dot + 1).toUpperCase() : 'Áudio';

      String artist = 'Nix Downloads';
      String title = stem;
      if (stem.contains(' - ')) {
        final parts = stem.split(' - ');
        artist = parts.first.trim();
        title = parts.sublist(1).join(' - ').trim();
      }

      tracks.add(
        PagerTrack(
          uri: Uri.file(path).toString(),
          name: title.length > 150 ? title.substring(0, 150) : title,
          artist: artist,
          album: job.engine.badge,
          audioFormat: ext,
        ),
      );
    }

    if (tracks.isNotEmpty && onImportAudioTracks != null) {
      try {
        await onImportAudioTracks!(tracks);
        job.appendLog(
          'Importadas ${tracks.length} faixa(s) na Biblioteca Musical do NIX.',
        );
      } catch (e) {
        job.appendLog('Aviso ao importar na Biblioteca Musical: $e');
      }
    }

    // Dispara atualização opcional do banco MPD local se mpc estiver instalado
    final mpc = ExternalPlayerLauncher.resolveBinary('mpc');
    if (mpc != null) {
      try {
        await Process.run(mpc, ['update']).timeout(const Duration(seconds: 3));
        job.appendLog('Índice MPD local atualizado (mpc update).');
      } catch (_) {}
    }
  }

  /// Cancela uma tarefa em execução enviando SIGTERM ao processo filho.
  Future<void> cancelJob(String jobId) async {
    final idx = _jobs.indexWhere((j) => j.id == jobId);
    if (idx < 0) return;
    final job = _jobs[idx];
    job.status = MediaCliJobStatus.cancelled;
    job.speedLabel = 'Cancelado';
    job.appendLog('Cancelado pelo usuário.');
    final proc = _runningProcesses.remove(jobId);
    proc?.kill(ProcessSignal.sigterm);
    notifyListeners();
  }

  /// Reexecuta uma tarefa falha ou cancelada.
  Future<void> retryJob(String jobId) async {
    final idx = _jobs.indexWhere((j) => j.id == jobId);
    if (idx < 0) return;
    final job = _jobs[idx];
    if (_runningProcesses.containsKey(jobId)) return;
    job.outputFiles.clear();
    job.errorMessage = null;
    unawaited(_runJob(job));
  }

  void removeJob(String jobId) {
    final proc = _runningProcesses.remove(jobId);
    proc?.kill(ProcessSignal.sigterm);
    _jobs.removeWhere((j) => j.id == jobId);
    notifyListeners();
  }
}
