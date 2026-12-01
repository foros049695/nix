import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/downloads/external_player_launcher.dart';
import '../../core/downloads/media_cli_download_manager.dart';

/// Modal de Diagnóstico dos Utilitários CLI (aria2c, yt-dlp, spotdl, ffmpeg, mpd, players).
class CliToolsDiagnosticsDialog extends StatefulWidget {
  const CliToolsDiagnosticsDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (_) => const CliToolsDiagnosticsDialog(),
    );
  }

  @override
  State<CliToolsDiagnosticsDialog> createState() =>
      _CliToolsDiagnosticsDialogState();
}

class _CliToolsDiagnosticsDialogState extends State<CliToolsDiagnosticsDialog> {
  List<CliToolDiagnostic>? _tools;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() => _loading = true);
    final res = await MediaCliDownloadManager.instance.diagnoseTools();
    if (!mounted) return;
    setState(() {
      _tools = res;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final players = ExternalPlayerLauncher.detectPlayers();
    return AlertDialog(
      backgroundColor: const Color(0xFF0E0D18),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Color(0xFF6D28D9)),
      ),
      title: Row(
        children: [
          const Icon(Icons.terminal_rounded, color: Color(0xFFA78BFA), size: 20),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              'Motores & Utilitários CLI Detectados',
              style: TextStyle(color: Colors.white, fontSize: 15),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded, size: 18, color: Color(0xFF94A3B8)),
            tooltip: 'Reverificar binários',
            onPressed: _refresh,
          ),
        ],
      ),
      content: SizedBox(
        width: 580,
        height: 460,
        child: _loading
            ? const Center(
                child: CircularProgressIndicator(color: Color(0xFF8B5CF6)),
              )
            : ListView(
                children: [
                  const Text(
                    'MOTORES DE DOWNLOAD & CONVERSÃO',
                    style: TextStyle(
                      color: Color(0xFFC4B5FD),
                      fontSize: 11,
                      fontFamily: 'NixMono',
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final t in _tools ?? const <CliToolDiagnostic>[])
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF151424),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: t.isInstalled
                              ? const Color(0xFF10B981).withValues(alpha: 0.4)
                              : const Color(0xFFEF4444).withValues(alpha: 0.4),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                t.isInstalled
                                    ? Icons.check_circle_rounded
                                    : Icons.error_outline_rounded,
                                size: 16,
                                color: t.isInstalled
                                    ? const Color(0xFF34D399)
                                    : const Color(0xFFF87171),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  t.displayName,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: t.isInstalled
                                      ? const Color(0xFF10B981)
                                          .withValues(alpha: 0.15)
                                      : const Color(0xFFEF4444)
                                          .withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  t.isInstalled ? 'DISPONÍVEL' : 'AUSENTE',
                                  style: TextStyle(
                                    color: t.isInstalled
                                        ? const Color(0xFF34D399)
                                        : const Color(0xFFF87171),
                                    fontSize: 9.5,
                                    fontFamily: 'NixMono',
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          if (t.isInstalled)
                            Text(
                              'Binário: ${t.resolvedPath}\nVersão: ${t.version ?? "OK"}',
                              style: const TextStyle(
                                color: Color(0xFF94A3B8),
                                fontSize: 11,
                                fontFamily: 'NixMono',
                              ),
                            )
                          else
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'Instalação sugerida: ${t.installHint}',
                                    style: const TextStyle(
                                      color: Color(0xFFFBBF24),
                                      fontSize: 11,
                                      fontFamily: 'NixMono',
                                    ),
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(
                                    Icons.copy_rounded,
                                    size: 14,
                                    color: Color(0xFFC4B5FD),
                                  ),
                                  tooltip: 'Copiar comando',
                                  onPressed: () {
                                    Clipboard.setData(
                                      ClipboardData(text: t.installHint),
                                    );
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('Comando copiado!'),
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 12),
                  const Text(
                    'REPRODUTORES DE MÍDIA DETECTADOS',
                    style: TextStyle(
                      color: Color(0xFFC4B5FD),
                      fontSize: 11,
                      fontFamily: 'NixMono',
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final p in players)
                    ListTile(
                      dense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                      leading: Icon(
                        p.isInstalled
                            ? Icons.play_circle_fill_rounded
                            : Icons.remove_circle_outline_rounded,
                        size: 16,
                        color: p.isInstalled
                            ? const Color(0xFF22D3EE)
                            : const Color(0xFF64748B),
                      ),
                      title: Text(
                        p.label,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                        ),
                      ),
                      subtitle: Text(
                        p.binaryPath ?? 'Não instalado (sudo apt install ${p.id})',
                        style: const TextStyle(
                          color: Color(0xFF94A3B8),
                          fontSize: 10.5,
                          fontFamily: 'NixMono',
                        ),
                      ),
                    ),
                ],
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Fechar'),
        ),
      ],
    );
  }
}

/// Modal unificado para adicionar downloads com `yt-dlp` ou `spotDL`.
class AddCliMediaDownloadDialog extends StatefulWidget {
  final MediaCliEngineType initialEngine;
  final String defaultDestinationDir;
  final int torSocksPort;

  const AddCliMediaDownloadDialog({
    super.key,
    required this.initialEngine,
    required this.defaultDestinationDir,
    this.torSocksPort = 9050,
  });

  static Future<void> show(
    BuildContext context, {
    required MediaCliEngineType initialEngine,
    required String defaultDestinationDir,
    int torSocksPort = 9050,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => AddCliMediaDownloadDialog(
        initialEngine: initialEngine,
        defaultDestinationDir: defaultDestinationDir,
        torSocksPort: torSocksPort,
      ),
    );
  }

  @override
  State<AddCliMediaDownloadDialog> createState() =>
      _AddCliMediaDownloadDialogState();
}

class _AddCliMediaDownloadDialogState extends State<AddCliMediaDownloadDialog> {
  late MediaCliEngineType _engine;
  final TextEditingController _urlCtrl = TextEditingController();
  late TextEditingController _destCtrl;

  bool _audioOnly = false;
  String _videoFormat = 'mp4';
  String _audioFormat = 'mp3';
  String _videoQuality = '1080p';
  String _audioBitrate = '320k';
  bool _allowPlaylist = false;
  bool _embedMetadataAndCover = true;
  bool _importToMusicLibrary = true;
  bool _routeViaTor = false;

  @override
  void initState() {
    super.initState();
    _engine = widget.initialEngine;
    if (_engine == MediaCliEngineType.spotDl) {
      _audioOnly = true;
    }
    _destCtrl = TextEditingController(text: widget.defaultDestinationDir);
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    _destCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isSpot = _engine == MediaCliEngineType.spotDl;
    final effectiveAudioOnly = isSpot || _audioOnly;

    return AlertDialog(
      backgroundColor: const Color(0xFF100F1C),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Color(0xFF7C3AED)),
      ),
      title: Row(
        children: [
          Icon(
            isSpot ? Icons.library_music_rounded : Icons.smart_display_rounded,
            color: isSpot ? const Color(0xFF34D399) : const Color(0xFFA78BFA),
            size: 20,
          ),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              'Download de Mídia & Playlists (yt-dlp / spotDL)',
              style: TextStyle(color: Colors.white, fontSize: 15),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 540,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Seleção de adaptador independente
              Row(
                children: [
                  Expanded(
                    child: ChoiceChip(
                      key: const Key('cli_engine_ytdlp_chip'),
                      label: const Text('yt-dlp (Vídeo / Áudio)'),
                      selected: _engine == MediaCliEngineType.ytDlp,
                      selectedColor: const Color(0xFF7C3AED),
                      onSelected: (_) => setState(() {
                        _engine = MediaCliEngineType.ytDlp;
                      }),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ChoiceChip(
                      key: const Key('cli_engine_spotdl_chip'),
                      label: const Text('spotDL (Metadados & Áudio)'),
                      selected: _engine == MediaCliEngineType.spotDl,
                      selectedColor: const Color(0xFF059669),
                      onSelected: (_) => setState(() {
                        _engine = MediaCliEngineType.spotDl;
                        _audioOnly = true;
                      }),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Descrição arquitetural honesta (especialmente para spotDL)
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF181728),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: isSpot
                        ? const Color(0xFF10B981).withValues(alpha: 0.45)
                        : const Color(0xFF6D28D9).withValues(alpha: 0.45),
                  ),
                ),
                child: Text(
                  _engine.honestDescription,
                  style: const TextStyle(
                    color: Color(0xFFCBD5E1),
                    fontSize: 11.5,
                    height: 1.35,
                  ),
                ),
              ),
              const SizedBox(height: 12),

              TextField(
                key: const Key('cli_media_url_input'),
                controller: _urlCtrl,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12.5,
                  fontFamily: 'NixMono',
                ),
                decoration: InputDecoration(
                  labelText: isSpot
                      ? 'URL de Faixa, Álbum ou Playlist Pública / Termo de Busca'
                      : 'URL de Vídeo, Áudio ou Playlist (YouTube, PeerTube, Vimeo...)',
                  labelStyle: const TextStyle(color: Color(0xFF94A3B8)),
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),

              if (!isSpot) ...[
                Row(
                  children: [
                    ChoiceChip(
                      label: const Text('Vídeo + Áudio', style: TextStyle(fontSize: 11.5)),
                      selected: !_audioOnly,
                      selectedColor: const Color(0xFF7C3AED),
                      onSelected: (_) => setState(() => _audioOnly = false),
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: const Text('Somente Áudio', style: TextStyle(fontSize: 11.5)),
                      selected: _audioOnly,
                      selectedColor: const Color(0xFF0891B2),
                      onSelected: (_) => setState(() => _audioOnly = true),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
              ],

              // Formato e Qualidade / Resolução
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value:
                          effectiveAudioOnly ? _audioFormat : _videoFormat,
                      dropdownColor: const Color(0xFF1A192B),
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                      decoration: const InputDecoration(
                        labelText: 'Formato / Container',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: (effectiveAudioOnly
                              ? const ['mp3', 'flac', 'm4a', 'opus']
                              : const ['mp4', 'mkv', 'webm'])
                          .map(
                            (f) => DropdownMenuItem(
                              value: f,
                              child: Text(f.toUpperCase()),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v == null) return;
                        setState(() {
                          if (effectiveAudioOnly) {
                            _audioFormat = v;
                          } else {
                            _videoFormat = v;
                          }
                        });
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value:
                          effectiveAudioOnly ? _audioBitrate : _videoQuality,
                      dropdownColor: const Color(0xFF1A192B),
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                      decoration: InputDecoration(
                        labelText: effectiveAudioOnly
                            ? 'Qualidade de Áudio'
                            : 'Resolução Máxima',
                        border: const OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: (effectiveAudioOnly
                              ? const ['320k', '256k', '192k', '128k']
                              : const ['2160p', '1440p', '1080p', '720p', '480p'])
                          .map(
                            (q) => DropdownMenuItem(
                              value: q,
                              child: Text(q),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v == null) return;
                        setState(() {
                          if (effectiveAudioOnly) {
                            _audioBitrate = v;
                          } else {
                            _videoQuality = v;
                          }
                        });
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              TextField(
                controller: _destCtrl,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11.5,
                  fontFamily: 'NixMono',
                ),
                decoration: const InputDecoration(
                  labelText: 'Diretório de Destino Configurável',
                  labelStyle: TextStyle(color: Color(0xFF94A3B8)),
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),

              if (!isSpot)
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  activeColor: const Color(0xFF7C3AED),
                  value: _allowPlaylist,
                  onChanged: (v) => setState(() => _allowPlaylist = v ?? false),
                  title: const Text(
                    'Baixar playlist completa caso a URL pertença a uma lista',
                    style: TextStyle(color: Colors.white, fontSize: 12),
                  ),
                ),

              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                activeColor: const Color(0xFF7C3AED),
                value: _embedMetadataAndCover,
                onChanged: (v) =>
                    setState(() => _embedMetadataAndCover = v ?? true),
                title: const Text(
                  'Incorporar metadados e capa do álbum/vídeo (via FFmpeg)',
                  style: TextStyle(color: Colors.white, fontSize: 12),
                ),
              ),

              if (effectiveAudioOnly)
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  activeColor: const Color(0xFF22D3EE),
                  value: _importToMusicLibrary,
                  onChanged: (v) =>
                      setState(() => _importToMusicLibrary = v ?? false),
                  title: const Text(
                    'Integrar faixas baixadas à Biblioteca Musical Local & MPD',
                    style: TextStyle(color: Colors.white, fontSize: 12),
                  ),
                ),

              if (!isSpot)
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  activeColor: const Color(0xFFA855F7),
                  value: _routeViaTor,
                  onChanged: (v) => setState(() => _routeViaTor = v ?? false),
                  title: const Text(
                    'Rotear via proxy SOCKS5 Tor local (mais lento; pode sofrer bloqueio anti-bot)',
                    style: TextStyle(color: Color(0xFFCBD5E1), fontSize: 11.5),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        ElevatedButton.icon(
          key: const Key('start_cli_download_btn'),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF7C3AED),
            foregroundColor: Colors.white,
          ),
          onPressed: _urlCtrl.text.trim().isEmpty
              ? null
              : () async {
                  await MediaCliDownloadManager.instance.enqueueJob(
                    engine: _engine,
                    url: _urlCtrl.text.trim(),
                    audioOnly: effectiveAudioOnly,
                    containerFormat:
                        effectiveAudioOnly ? _audioFormat : _videoFormat,
                    qualityPreset:
                        effectiveAudioOnly ? _audioBitrate : _videoQuality,
                    allowPlaylist: _allowPlaylist,
                    embedMetadataAndCover: _embedMetadataAndCover,
                    importToMusicLibrary:
                        effectiveAudioOnly && _importToMusicLibrary,
                    routeViaTor: !isSpot && _routeViaTor,
                    torSocksPort: widget.torSocksPort,
                    customDestinationDir: _destCtrl.text.trim(),
                  );
                  if (context.mounted) Navigator.of(context).pop();
                },
          icon: const Icon(Icons.download_rounded, size: 16),
          label: const Text('Adicionar à Fila'),
        ),
      ],
    );
  }
}

/// Cartão de tarefa CLI (`yt-dlp` / `spotDL`) na fila unificada do Nix Downloads.
class MediaCliJobCard extends StatelessWidget {
  final MediaCliDownloadJob job;

  const MediaCliJobCard({super.key, required this.job});

  Color _statusColor(MediaCliJobStatus s) => switch (s) {
        MediaCliJobStatus.running => const Color(0xFF34D399),
        MediaCliJobStatus.completed => const Color(0xFFA78BFA),
        MediaCliJobStatus.failed => const Color(0xFFEF4444),
        MediaCliJobStatus.cancelled => const Color(0xFFF59E0B),
        MediaCliJobStatus.queued => const Color(0xFF38BDF8),
      };

  void _showLogsDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF0A0A12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: const BorderSide(color: Color(0xFF4C1D95)),
        ),
        title: Text(
          'Logs de Execução — ${job.engine.badge}',
          style: const TextStyle(color: Colors.white, fontSize: 14),
        ),
        content: SizedBox(
          width: 620,
          height: 360,
          child: SelectableText(
            job.logs.isEmpty
                ? 'Nenhuma saída registrada ainda.'
                : job.logs.join('\n'),
            style: const TextStyle(
              color: Color(0xFFCBD5E1),
              fontSize: 11,
              fontFamily: 'NixMono',
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Fechar'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(job.status);
    final manager = MediaCliDownloadManager.instance;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF0E0E18),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: job.engine == MediaCliEngineType.spotDl
              ? const Color(0xFF059669).withValues(alpha: 0.55)
              : const Color(0xFF6D28D9).withValues(alpha: 0.55),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                job.audioOnly
                    ? Icons.audiotrack_rounded
                    : Icons.movie_creation_outlined,
                color: const Color(0xFFC4B5FD),
                size: 19,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  job.displayTitle,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                margin: const EdgeInsets.only(right: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFF7C3AED).withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: const Color(0xFF8B5CF6)),
                ),
                child: Text(
                  '${job.engine.badge.toUpperCase()} · ${job.containerFormat.toUpperCase()} ${job.qualityPreset}',
                  style: const TextStyle(
                    color: Color(0xFFDDD6FE),
                    fontSize: 9.5,
                    fontFamily: 'NixMono',
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: color.withValues(alpha: 0.5)),
                ),
                child: Text(
                  job.status.label,
                  style: TextStyle(
                    color: color,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: job.progressFraction.clamp(0.0, 1.0),
            backgroundColor: const Color(0xFF1E1E30),
            color: job.engine == MediaCliEngineType.spotDl
                ? const Color(0xFF34D399)
                : const Color(0xFFA78BFA),
            minHeight: 6,
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Text(
                '${(job.progressFraction * 100).toStringAsFixed(0)}%',
                style: const TextStyle(
                  color: Color(0xFFDDD6FE),
                  fontSize: 11,
                  fontFamily: 'NixMono',
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '⚡ ${job.speedLabel}',
                style: const TextStyle(
                  color: Color(0xFF34D399),
                  fontSize: 11,
                  fontFamily: 'NixMono',
                ),
              ),
              const SizedBox(width: 12),
              Text(
                'ETA: ${job.etaLabel}',
                style: const TextStyle(
                  color: Color(0xFF94A3B8),
                  fontSize: 11,
                  fontFamily: 'NixMono',
                ),
              ),
              const Spacer(),
              Text(
                job.destinationDir,
                style: const TextStyle(
                  color: Color(0xFF64748B),
                  fontSize: 10,
                  fontFamily: 'NixMono',
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
          if (job.errorMessage != null) ...[
            const SizedBox(height: 6),
            Text(
              job.errorMessage!,
              style: const TextStyle(color: Color(0xFFF87171), fontSize: 11),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton.icon(
                onPressed: () => _showLogsDialog(context),
                icon: const Icon(Icons.receipt_long_rounded, size: 14),
                label: const Text('Logs', style: TextStyle(fontSize: 11)),
              ),
              if (job.status == MediaCliJobStatus.running ||
                  job.status == MediaCliJobStatus.queued)
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFFBBF24),
                    side: const BorderSide(color: Color(0xFFD97706)),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  ),
                  onPressed: () => manager.cancelJob(job.id),
                  icon: const Icon(Icons.stop_rounded, size: 14),
                  label: const Text('Cancelar', style: TextStyle(fontSize: 11)),
                ),
              if (job.status == MediaCliJobStatus.failed ||
                  job.status == MediaCliJobStatus.cancelled)
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF34D399),
                    side: const BorderSide(color: Color(0xFF059669)),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  ),
                  onPressed: () => manager.retryJob(job.id),
                  icon: const Icon(Icons.refresh_rounded, size: 14),
                  label: const Text('Tentar Novamente', style: TextStyle(fontSize: 11)),
                ),
              if (job.status == MediaCliJobStatus.completed &&
                  job.outputFiles.isNotEmpty) ...[
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF7C3AED),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  ),
                  onPressed: () async {
                    try {
                      await ExternalPlayerLauncher.launchMedia(
                        job.outputFiles.first,
                      );
                    } catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('$e')),
                        );
                      }
                    }
                  },
                  icon: const Icon(Icons.play_arrow_rounded, size: 15),
                  label: const Text('Reproduzir', style: TextStyle(fontSize: 11)),
                ),
                const SizedBox(width: 6),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFDDD6FE),
                    side: const BorderSide(color: Color(0xFF4C1D95)),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  ),
                  onPressed: () async {
                    if (Platform.isLinux) {
                      try {
                        await Process.run('xdg-open', [job.destinationDir]);
                      } catch (_) {}
                    }
                  },
                  icon: const Icon(Icons.folder_open_rounded, size: 14),
                  label: const Text('Pasta', style: TextStyle(fontSize: 11)),
                ),
              ],
              const SizedBox(width: 4),
              IconButton(
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  size: 17,
                  color: Color(0xFF94A3B8),
                ),
                tooltip: 'Remover da fila',
                onPressed: () => manager.removeJob(job.id),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
