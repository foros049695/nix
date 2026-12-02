import 'dart:convert';
import 'dart:io';

/// Metadado real de uma faixa de áudio detectada via `ffprobe`.
class AudioTrackInfo {
  final int trackIndex; // 0-based entre streams de áudio
  final String language;
  final String? title;
  final String codec;
  final int channels;

  const AudioTrackInfo({
    required this.trackIndex,
    required this.language,
    this.title,
    required this.codec,
    required this.channels,
  });

  String get displayLabel {
    final parts = <String>['Faixa #${trackIndex + 1}'];
    if (title != null && title!.trim().isNotEmpty) {
      parts.add(title!.trim());
    }
    if (language.isNotEmpty && language.toLowerCase() != 'und') {
      parts.add(language.toUpperCase());
    }
    final ch = channels >= 6
        ? '5.1'
        : (channels == 2 ? 'Estéreo' : (channels == 1 ? 'Mono' : '${channels}ch'));
    parts.add('${codec.toUpperCase()} $ch');
    return parts.join(' · ');
  }
}

/// Descritor de um reprodutor externo de mídia ou cliente BitTorrent instalado no sistema.
class DetectedMediaTool {
  final String id; // 'vlc', 'mpv', 'celluloid', 'system', 'custom', 'qbittorrent'
  final String label;
  final String? binaryPath;
  final bool isInstalled;

  const DetectedMediaTool({
    required this.id,
    required this.label,
    required this.binaryPath,
    required this.isInstalled,
  });
}

/// Opções de reprodução externa (faixa de áudio e arquivo de legenda externo).
class ExternalPlaybackOptions {
  final String preferredPlayerId; // 'auto', 'vlc', 'mpv', 'celluloid', 'system', 'custom'
  final String? customPlayerPath;
  final int? audioTrackIndex;
  final String? externalSubtitlePath;
  final String? mediaTitle;

  const ExternalPlaybackOptions({
    this.preferredPlayerId = 'auto',
    this.customPlayerPath,
    this.audioTrackIndex,
    this.externalSubtitlePath,
    this.mediaTitle,
  });
}

/// Resolvedor dinâmico e lançador seguro de players de mídia (VLC, MPV, Custom)
/// sem qualquer caminho hardcoded de usuário.
class ExternalPlayerLauncher {
  ExternalPlayerLauncher._();

  static List<String> _candidateSearchDirs() {
    final dirs = <String>[];
    // 1. Binários embutidos nativamente no bundle do NIX (<exe_dir>/tools)
    try {
      final exeDir = File(Platform.resolvedExecutable).parent.path;
      dirs.add('$exeDir${Platform.pathSeparator}tools');
      dirs.add(exeDir);
    } catch (_) {}
    final envPath = Platform.environment['PATH'] ?? '';
    final sep = Platform.isWindows ? ';' : ':';
    for (final part in envPath.split(sep)) {
      final clean = part.trim();
      if (clean.isNotEmpty) dirs.add(clean);
    }
    final home = Platform.environment['HOME'];
    if (home != null && home.isNotEmpty) {
      dirs.add('$home/.local/bin');
    }
    if (Platform.isLinux || Platform.isMacOS) {
      dirs.addAll(const ['/usr/bin', '/usr/local/bin', '/snap/bin', '/bin']);
    }
    return dirs.toSet().toList();
  }

  /// Detecta as faixas de áudio reais (idioma, título, codec, canais) via `ffprobe`.
  static Future<List<AudioTrackInfo>> probeAudioTracks(
    String filePathOrUrl,
  ) async {
    final ffprobe = resolveBinary('ffprobe');
    if (ffprobe == null || filePathOrUrl.trim().isEmpty) return const [];
    try {
      final res = await Process.run(ffprobe, [
        '-v',
        'quiet',
        '-print_format',
        'json',
        '-show_streams',
        '-select_streams',
        'a',
        filePathOrUrl,
      ]).timeout(const Duration(seconds: 4));
      if (res.exitCode != 0) return const [];
      final decoded = jsonDecode('${res.stdout}');
      if (decoded is! Map || decoded['streams'] is! List) return const [];
      final streams = decoded['streams'] as List;
      final out = <AudioTrackInfo>[];
      for (int i = 0; i < streams.length; i++) {
        final s = streams[i];
        if (s is! Map) continue;
        final tags = s['tags'] is Map ? s['tags'] as Map : const {};
        final lang = '${tags['language'] ?? tags['LANGUAGE'] ?? ''}'.trim();
        final title = '${tags['title'] ?? tags['TITLE'] ?? ''}'.trim();
        final codec = '${s['codec_name'] ?? 'audio'}'.trim();
        final channels = int.tryParse('${s['channels'] ?? 2}') ?? 2;
        out.add(
          AudioTrackInfo(
            trackIndex: i,
            language: lang,
            title: title.isNotEmpty ? title : null,
            codec: codec,
            channels: channels,
          ),
        );
      }
      return out;
    } catch (_) {
      return const [];
    }
  }

  /// Localiza um executável dinamicamente nos diretórios do sistema e PATH do usuário.
  static String? resolveBinary(String executableName) {
    if (executableName.trim().isEmpty) return null;
    final clean = executableName.trim();
    if (clean.contains('/') || clean.contains('\\')) {
      final f = File(clean);
      return f.existsSync() ? f.path : null;
    }
    final names = Platform.isWindows && !clean.toLowerCase().endsWith('.exe')
        ? ['$clean.exe', clean]
        : [clean];
    for (final dir in _candidateSearchDirs()) {
      for (final name in names) {
        final candidate = File('$dir${Platform.pathSeparator}$name');
        if (candidate.existsSync()) {
          return candidate.path;
        }
      }
    }
    return null;
  }

  /// Lista todos os players externos suportados com seu estado real de instalação.
  static List<DetectedMediaTool> detectPlayers({String? customPlayerPath}) {
    final vlcPath = resolveBinary('vlc');
    final mpvPath = resolveBinary('mpv');
    final celluloidPath = resolveBinary('celluloid');
    final xdgPath = Platform.isLinux ? resolveBinary('xdg-open') : null;
    final customResolved =
        (customPlayerPath != null && customPlayerPath.trim().isNotEmpty)
            ? resolveBinary(customPlayerPath.trim())
            : null;

    return [
      DetectedMediaTool(
        id: 'vlc',
        label: vlcPath != null ? 'VLC Media Player' : 'VLC (não instalado)',
        binaryPath: vlcPath,
        isInstalled: vlcPath != null,
      ),
      DetectedMediaTool(
        id: 'mpv',
        label: mpvPath != null ? 'MPV Player' : 'MPV (não instalado)',
        binaryPath: mpvPath,
        isInstalled: mpvPath != null,
      ),
      if (celluloidPath != null)
        DetectedMediaTool(
          id: 'celluloid',
          label: 'Celluloid (GTK MPV)',
          binaryPath: celluloidPath,
          isInstalled: true,
        ),
      DetectedMediaTool(
        id: 'system',
        label: 'Player Padrão do Sistema',
        binaryPath: xdgPath ?? (Platform.isMacOS ? '/usr/bin/open' : null),
        isInstalled: Platform.isWindows || Platform.isMacOS || xdgPath != null,
      ),
      if (customPlayerPath != null && customPlayerPath.trim().isNotEmpty)
        DetectedMediaTool(
          id: 'custom',
          label: customResolved != null
              ? 'Custom (${customResolved.split(Platform.pathSeparator).last})'
              : 'Custom (caminho inválido)',
          binaryPath: customResolved,
          isInstalled: customResolved != null,
        ),
    ];
  }

  /// Resolve qual player efetivo será utilizado para `'auto'` ou preferência explícita.
  static DetectedMediaTool? resolvePreferredPlayer(ExternalPlaybackOptions options) {
    final all = detectPlayers(customPlayerPath: options.customPlayerPath);
    if (options.preferredPlayerId != 'auto') {
      final explicit = all
          .where((p) => p.id == options.preferredPlayerId && p.isInstalled)
          .firstOrNull;
      if (explicit != null) return explicit;
    }
    // Ordem de preferência automática: MPV -> VLC -> Celluloid -> Sistema
    for (final preferredId in const ['mpv', 'vlc', 'celluloid', 'system']) {
      final found = all.where((p) => p.id == preferredId && p.isInstalled).firstOrNull;
      if (found != null) return found;
    }
    return null;
  }

  /// Abre um arquivo local ou stream HTTP/HLS/DASH no player selecionado.
  static Future<Process> launchMedia(
    String targetPathOrUrl, {
    ExternalPlaybackOptions options = const ExternalPlaybackOptions(),
  }) async {
    final chosen = resolvePreferredPlayer(options);
    if (chosen == null || !chosen.isInstalled) {
      throw StateError(
        'Nenhum player externo compatível (VLC, MPV ou xdg-open) foi detectado no sistema.',
      );
    }

    final subPath = options.externalSubtitlePath?.trim();
    final hasSub = subPath != null && subPath.isNotEmpty && File(subPath).existsSync();
    final title = options.mediaTitle?.trim();

    if (chosen.id == 'vlc' && chosen.binaryPath != null) {
      final args = <String>[
        '--no-video-title-show',
        if (title != null && title.isNotEmpty) '--meta-title=$title',
        if (options.audioTrackIndex != null)
          '--audio-track=${options.audioTrackIndex}',
        if (hasSub) '--sub-file=$subPath',
        targetPathOrUrl,
      ];
      return Process.start(chosen.binaryPath!, args, mode: ProcessStartMode.detached);
    }

    if ((chosen.id == 'mpv' || chosen.id == 'celluloid') && chosen.binaryPath != null) {
      final args = <String>[
        if (title != null && title.isNotEmpty) '--force-media-title=$title',
        if (options.audioTrackIndex != null)
          '--aid=${options.audioTrackIndex! + 1}',
        if (hasSub) '--sub-file=$subPath',
        targetPathOrUrl,
      ];
      return Process.start(chosen.binaryPath!, args, mode: ProcessStartMode.detached);
    }

    if (chosen.id == 'custom' && chosen.binaryPath != null) {
      return Process.start(
        chosen.binaryPath!,
        [targetPathOrUrl],
        mode: ProcessStartMode.detached,
      );
    }

    if (Platform.isLinux && chosen.binaryPath != null) {
      return Process.start(
        chosen.binaryPath!,
        [targetPathOrUrl],
        mode: ProcessStartMode.detached,
      );
    }
    if (Platform.isMacOS) {
      return Process.start('open', [targetPathOrUrl], mode: ProcessStartMode.detached);
    }
    if (Platform.isWindows) {
      return Process.start(
        'cmd',
        ['/c', 'start', '', targetPathOrUrl],
        mode: ProcessStartMode.detached,
      );
    }

    throw UnsupportedError('Plataforma sem lançador de mídia configurado.');
  }

  /// Abre um link Magnet no cliente BitTorrent externo do sistema (ex: qBittorrent / xdg-open).
  static Future<String> openMagnetExternally(String magnetUri) async {
    if (!magnetUri.trim().toLowerCase().startsWith('magnet:?')) {
      throw ArgumentError('URI Magnet inválida.');
    }
    final qb = resolveBinary('qbittorrent');
    if (qb != null) {
      await Process.start(qb, [magnetUri.trim()], mode: ProcessStartMode.detached);
      return 'qBittorrent';
    }
    final transmission = resolveBinary('transmission-gtk') ?? resolveBinary('transmission-qt');
    if (transmission != null) {
      await Process.start(transmission, [magnetUri.trim()], mode: ProcessStartMode.detached);
      return 'Transmission';
    }
    final xdg = Platform.isLinux ? resolveBinary('xdg-open') : null;
    if (xdg != null) {
      await Process.start(xdg, [magnetUri.trim()], mode: ProcessStartMode.detached);
      return 'Cliente padrão do sistema';
    }
    throw StateError(
      'Nenhum cliente BitTorrent externo (qBittorrent, Transmission) encontrado no sistema.',
    );
  }
}
