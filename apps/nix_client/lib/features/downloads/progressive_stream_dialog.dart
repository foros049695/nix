import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/downloads/external_player_launcher.dart';
import '../../core/downloads/progressive_torrent_streamer.dart';
import '../../state/nix_state.dart';

/// Modal de Streaming Progressivo Opcional (BitTorrent P2P isolado ou HTTP/HLS/DASH).
///
/// Cumpre rigorosamente os requisitos de segurança da Seção 06:
/// - Desativado por padrão nas configurações; exige opt-in explícito.
/// - Tráfego BitTorrent NUNCA passa pelo Tor (`--all-proxy=""`), sem fallback silencioso.
/// - Suporta seleção de múltiplos arquivos, barra de buffer inicial, velocidade/peers em tempo real,
///   integração com VLC/MPV/Custom e opção de manter ou limpar o cache temporário ao encerrar.
class ProgressiveStreamDialog extends StatefulWidget {
  final String title;
  final String sourceUriOrPath;
  final bool isDirectHttpStream;
  final ExternalPlaybackOptions initialPlaybackOptions;

  const ProgressiveStreamDialog({
    super.key,
    required this.title,
    required this.sourceUriOrPath,
    this.isDirectHttpStream = false,
    this.initialPlaybackOptions = const ExternalPlaybackOptions(),
  });

  static Future<void> show(
    BuildContext context, {
    required String title,
    required String sourceUriOrPath,
    bool isDirectHttpStream = false,
    ExternalPlaybackOptions initialPlaybackOptions =
        const ExternalPlaybackOptions(),
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ProgressiveStreamDialog(
        title: title,
        sourceUriOrPath: sourceUriOrPath,
        isDirectHttpStream: isDirectHttpStream,
        initialPlaybackOptions: initialPlaybackOptions,
      ),
    );
  }

  @override
  State<ProgressiveStreamDialog> createState() =>
      _ProgressiveStreamDialogState();
}

class _ProgressiveStreamDialogState extends State<ProgressiveStreamDialog> {
  final ProgressiveTorrentStreamer _streamer = ProgressiveTorrentStreamer();
  bool _confirmedClearnetThisSession = false;
  late bool _keepFiles;
  late String _selectedPlayerId;
  String _customPlayerPath = '';
  String _externalSubPath = '';
  int? _audioTrackIndex;
  String? _engineSupportDetail;
  bool _engineSupported = true;

  @override
  void initState() {
    super.initState();
    final settings = context.read<NixState>().settings;
    _keepFiles = settings.keepStreamedTorrentFiles;
    _selectedPlayerId = widget.initialPlaybackOptions.preferredPlayerId != 'auto'
        ? widget.initialPlaybackOptions.preferredPlayerId
        : settings.preferredExternalPlayer;
    _customPlayerPath =
        widget.initialPlaybackOptions.customPlayerPath ??
        settings.customExternalPlayerPath ??
        '';
    _externalSubPath =
        widget.initialPlaybackOptions.externalSubtitlePath ?? '';
    _audioTrackIndex = widget.initialPlaybackOptions.audioTrackIndex;
    _streamer.addListener(_onStreamerUpdate);
    _checkCapabilities();
  }

  Future<void> _checkCapabilities() async {
    if (widget.isDirectHttpStream) return;
    final info = await ProgressiveTorrentStreamer.checkEngineSupport();
    if (!mounted) return;
    setState(() {
      _engineSupported = info.supported;
      _engineSupportDetail = info.detail;
    });
  }

  void _onStreamerUpdate() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _streamer.removeListener(_onStreamerUpdate);
    _streamer.dispose();
    super.dispose();
  }

  ExternalPlaybackOptions _currentPlaybackOptions() {
    return ExternalPlaybackOptions(
      preferredPlayerId: _selectedPlayerId,
      customPlayerPath: _customPlayerPath.trim().isNotEmpty
          ? _customPlayerPath.trim()
          : null,
      audioTrackIndex: _audioTrackIndex,
      externalSubtitlePath: _externalSubPath.trim().isNotEmpty
          ? _externalSubPath.trim()
          : null,
      mediaTitle: widget.title,
    );
  }

  Future<void> _startSession() async {
    final nixState = context.read<NixState>();
    final settings = nixState.settings;
    final opts = _currentPlaybackOptions();

    // Persiste preferências de player/cache
    nixState.updateSettings(
      settings.copyWith(
        keepStreamedTorrentFiles: _keepFiles,
        preferredExternalPlayer: _selectedPlayerId,
        customExternalPlayerPath: _customPlayerPath.trim().isNotEmpty
            ? _customPlayerPath.trim()
            : null,
      ),
    );

    if (widget.isDirectHttpStream) {
      try {
        await _streamer.startDirectHttpStream(
          streamUrl: widget.sourceUriOrPath,
          allowClearnet: _confirmedClearnetThisSession,
          playbackOptions: opts,
        );
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Erro ao abrir stream HTTP: $e')),
          );
        }
      }
      return;
    }

    await _streamer.startTorrentStream(
      magnetOrTorrentSource: widget.sourceUriOrPath,
      featureEnabledInSettings: nixState.settings.enableProgressiveTorrentStreaming,
      userConfirmedClearnetP2p: _confirmedClearnetThisSession,
      routeViaTorRequested: false,
      keepDownloadedFiles: _keepFiles,
      permanentDownloadDir: nixState.downloadController.downloadDir,
      autoLaunchPlayer: true,
      playbackOptions: opts,
    );
  }

  Future<void> _closeAndCleanup() async {
    final nixState = context.read<NixState>();
    final savedPath = await _streamer.stopSession(
      keepFiles: _keepFiles,
      destinationMoveDir: nixState.downloadController.downloadDir,
    );
    if (!mounted) return;
    if (savedPath != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Arquivo mantido em: $savedPath')),
      );
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final nixState = context.watch<NixState>();
    final settings = nixState.settings;
    final featureEnabled = settings.enableProgressiveTorrentStreaming;
    final players = ExternalPlayerLauncher.detectPlayers(
      customPlayerPath: _customPlayerPath,
    );
    final isRunning = _streamer.phase != ProgressiveStreamPhase.idle &&
        _streamer.phase != ProgressiveStreamPhase.stopped &&
        _streamer.phase != ProgressiveStreamPhase.error;

    return Dialog(
      backgroundColor: const Color(0xFF0D0C16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(settings.sharpBorders ? 2 : 12),
        side: const BorderSide(color: Color(0xFF6D28D9)),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680, maxHeight: 650),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Cabeçalho
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF7C3AED).withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: const Color(0xFF8B5CF6)),
                    ),
                    child: Text(
                      widget.isDirectHttpStream
                          ? 'STREAM HTTP / HLS'
                          : 'STREAMING PROGRESSIVO P2P',
                      style: const TextStyle(
                        color: Color(0xFFDDD6FE),
                        fontFamily: 'NixMono',
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      widget.title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: Color(0xFF94A3B8)),
                    tooltip: 'Encerrar sessão',
                    onPressed: _closeAndCleanup,
                  ),
                ],
              ),
              const SizedBox(height: 12),

              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Aviso de Política de Rede (Nunca via Tor)
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E132A),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: const Color(0xFFF59E0B).withValues(alpha: 0.5),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(
                                  Icons.security_rounded,
                                  size: 16,
                                  color: Color(0xFFFBBF24),
                                ),
                                SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    'POLÍTICA DE REDE EXPLÍCITA — SEM ROTEAMENTO TOR',
                                    style: TextStyle(
                                      color: Color(0xFFFBBF24),
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.bold,
                                      fontFamily: 'NixMono',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'O protocolo BitTorrent anuncia peers via UDP/DHT e NUNCA é enviado pela rede Tor no NIX. '
                              'O motor progressivo permanece isolado das conversas cifradas e desativado por padrão.',
                              style: TextStyle(
                                color: Color(0xFFCBD5E1),
                                fontSize: 11.5,
                              ),
                            ),
                            if (_engineSupportDetail != null) ...[
                              const SizedBox(height: 6),
                              Text(
                                'Motor: $_engineSupportDetail',
                                style: TextStyle(
                                  color: _engineSupported
                                      ? const Color(0xFF34D399)
                                      : const Color(0xFFF87171),
                                  fontSize: 11,
                                  fontFamily: 'NixMono',
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Opt-in global se estiver desativado nas configurações
                      if (!widget.isDirectHttpStream && !featureEnabled)
                        Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: const Color(0xFF141424),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFF7C3AED)),
                          ),
                          child: Row(
                            children: [
                              const Expanded(
                                child: Text(
                                  'O Streaming Progressivo está desativado por padrão. Deseja habilitar este recurso opcional?',
                                  style: TextStyle(color: Colors.white, fontSize: 12),
                                ),
                              ),
                              const SizedBox(width: 10),
                              ElevatedButton(
                                key: const Key('enable_progressive_streaming_btn'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF7C3AED),
                                  foregroundColor: Colors.white,
                                ),
                                onPressed: () {
                                  nixState.updateSettings(
                                    settings.copyWith(
                                      enableProgressiveTorrentStreaming: true,
                                    ),
                                  );
                                },
                                child: const Text(
                                  'Habilitar Recurso',
                                  style: TextStyle(fontSize: 11.5),
                                ),
                              ),
                            ],
                          ),
                        ),

                      // Confirmação explícita Clearnet desta sessão + Manter Arquivo
                      if (!isRunning) ...[
                        CheckboxListTile(
                          key: const Key('confirm_clearnet_stream_checkbox'),
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          activeColor: const Color(0xFF7C3AED),
                          value: _confirmedClearnetThisSession,
                          onChanged: (v) => setState(
                            () => _confirmedClearnetThisSession = v ?? false,
                          ),
                          title: const Text(
                            'Autorizo conexão direta Clearnet P2P para esta sessão de streaming',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        SwitchListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          activeColor: const Color(0xFF22D3EE),
                          value: _keepFiles,
                          onChanged: (v) => setState(() => _keepFiles = v),
                          title: const Text(
                            'Manter arquivo baixado em Downloads/Nix/Streams ao encerrar',
                            style: TextStyle(color: Color(0xFFE2E8F0), fontSize: 12),
                          ),
                          subtitle: const Text(
                            'Quando desmarcado, o cache temporário é apagado automaticamente ao fechar.',
                            style: TextStyle(color: Color(0xFF94A3B8), fontSize: 10.5),
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],

                      // Seletor de Player + Faixa de Áudio / Legenda Externa
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF131320),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFF2D2D44)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'REPRODUTOR EXTERNO & FAIXAS',
                              style: TextStyle(
                                color: Color(0xFFC4B5FD),
                                fontSize: 11,
                                fontFamily: 'NixMono',
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                ChoiceChip(
                                  label: const Text('Auto', style: TextStyle(fontSize: 11)),
                                  selected: _selectedPlayerId == 'auto',
                                  selectedColor: const Color(0xFF7C3AED),
                                  onSelected: (_) =>
                                      setState(() => _selectedPlayerId = 'auto'),
                                ),
                                for (final p in players)
                                  ChoiceChip(
                                    label: Text(
                                      p.label,
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: p.isInstalled
                                            ? Colors.white
                                            : const Color(0xFF64748B),
                                      ),
                                    ),
                                    selected: _selectedPlayerId == p.id,
                                    selectedColor: const Color(0xFF7C3AED),
                                    onSelected: p.isInstalled
                                        ? (_) =>
                                            setState(() => _selectedPlayerId = p.id)
                                        : null,
                                  ),
                                ChoiceChip(
                                  label: const Text(
                                    'Binário Custom',
                                    style: TextStyle(fontSize: 11),
                                  ),
                                  selected: _selectedPlayerId == 'custom',
                                  selectedColor: const Color(0xFF7C3AED),
                                  onSelected: (_) =>
                                      setState(() => _selectedPlayerId = 'custom'),
                                ),
                              ],
                            ),
                            if (_selectedPlayerId == 'custom') ...[
                              const SizedBox(height: 8),
                              TextField(
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontFamily: 'NixMono',
                                ),
                                decoration: const InputDecoration(
                                  labelText: 'Caminho do executável (ex: /usr/bin/mpv)',
                                  isDense: true,
                                  border: OutlineInputBorder(),
                                ),
                                onChanged: (v) => _customPlayerPath = v,
                              ),
                            ],
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11.5,
                                      fontFamily: 'NixMono',
                                    ),
                                    decoration: const InputDecoration(
                                      labelText: 'Legenda externa (.srt / .ass opcional)',
                                      isDense: true,
                                      border: OutlineInputBorder(),
                                    ),
                                    controller: TextEditingController(
                                      text: _externalSubPath,
                                    )..selection = TextSelection.collapsed(
                                        offset: _externalSubPath.length,
                                      ),
                                    onChanged: (v) => _externalSubPath = v,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                SizedBox(
                                  width: 215,
                                  child: DropdownButtonFormField<int?>(
                                    isExpanded: true,
                                    value: _audioTrackIndex,
                                    dropdownColor: const Color(0xFF1A1A2E),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11.5,
                                    ),
                                    decoration: const InputDecoration(
                                      labelText: 'Faixa de Áudio',
                                      isDense: true,
                                      border: OutlineInputBorder(),
                                    ),
                                    items: [
                                      const DropdownMenuItem(
                                        value: null,
                                        child: Text('Padrão do arquivo', overflow: TextOverflow.ellipsis),
                                      ),
                                      if (_streamer.detectedAudioTracks.isNotEmpty)
                                        for (final tr in _streamer.detectedAudioTracks)
                                          DropdownMenuItem(
                                            value: tr.trackIndex,
                                            child: Text(
                                              tr.displayLabel,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          )
                                      else ...const [
                                        DropdownMenuItem(
                                          value: 0,
                                          child: Text('Faixa #1 (Áudio Principal)', overflow: TextOverflow.ellipsis),
                                        ),
                                        DropdownMenuItem(
                                          value: 1,
                                          child: Text('Faixa #2 (Áudio Secundário / Dub)', overflow: TextOverflow.ellipsis),
                                        ),
                                        DropdownMenuItem(
                                          value: 2,
                                          child: Text('Faixa #3 (Áudio Alternativo)', overflow: TextOverflow.ellipsis),
                                        ),
                                      ],
                                    ],
                                    onChanged: (v) =>
                                        setState(() => _audioTrackIndex = v),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Visor de Progresso, Buffer, Velocidade e Peers
                      if (_streamer.phase != ProgressiveStreamPhase.idle) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0A0A12),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFF4C1D95)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.graphic_eq_rounded,
                                    size: 16,
                                    color: Color(0xFFA78BFA),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      'ESTADO: ${_streamer.phase.label}',
                                      style: const TextStyle(
                                        color: Color(0xFFDDD6FE),
                                        fontSize: 12,
                                        fontFamily: 'NixMono',
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    '⚡ ${_streamer.formattedSpeed}',
                                    style: const TextStyle(
                                      color: Color(0xFF34D399),
                                      fontSize: 11.5,
                                      fontFamily: 'NixMono',
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Buffer Inicial (${(_streamer.initialBufferFraction * 100).toStringAsFixed(0)}%)',
                                style: const TextStyle(
                                  color: Color(0xFF94A3B8),
                                  fontSize: 10.5,
                                  fontFamily: 'NixMono',
                                ),
                              ),
                              const SizedBox(height: 4),
                              LinearProgressIndicator(
                                value: _streamer.initialBufferFraction,
                                backgroundColor: const Color(0xFF1E1E30),
                                color: const Color(0xFF22D3EE),
                                minHeight: 6,
                              ),
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'Total em disco: ${(_streamer.overallProgressFraction * 100).toStringAsFixed(1)}%',
                                    style: const TextStyle(
                                      color: Color(0xFF94A3B8),
                                      fontSize: 10.5,
                                      fontFamily: 'NixMono',
                                    ),
                                  ),
                                  Text(
                                    'Peers ativos: ${_streamer.activePeers} · Seeders: ${_streamer.numSeeders}',
                                    style: const TextStyle(
                                      color: Color(0xFFC4B5FD),
                                      fontSize: 10.5,
                                      fontFamily: 'NixMono',
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              LinearProgressIndicator(
                                value: _streamer.overallProgressFraction,
                                backgroundColor: const Color(0xFF1E1E30),
                                color: const Color(0xFF8B5CF6),
                                minHeight: 5,
                              ),
                              if (_streamer.warningMessage != null) ...[
                                const SizedBox(height: 8),
                                Text(
                                  _streamer.warningMessage!,
                                  style: const TextStyle(
                                    color: Color(0xFFFBBF24),
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                              if (_streamer.errorMessage != null) ...[
                                const SizedBox(height: 8),
                                Text(
                                  _streamer.errorMessage!,
                                  style: const TextStyle(
                                    color: Color(0xFFF87171),
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],

                      // Seleção de Arquivo em Torrents Multi-Arquivo
                      if (_streamer.files.length > 1) ...[
                        const Text(
                          'ARQUIVOS DO TORRENT (SELECIONE O EPISÓDIO / MÍDIA)',
                          style: TextStyle(
                            color: Color(0xFFC4B5FD),
                            fontSize: 11,
                            fontFamily: 'NixMono',
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 6),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxHeight: 140),
                          child: ListView.builder(
                            shrinkWrap: true,
                            itemCount: _streamer.files.length,
                            itemBuilder: (_, i) {
                              final f = _streamer.files[i];
                              final selected = _streamer.selectedFile?.index == f.index;
                              return ListTile(
                                dense: true,
                                visualDensity: VisualDensity.compact,
                                selected: selected,
                                selectedTileColor:
                                    const Color(0xFF7C3AED).withValues(alpha: 0.2),
                                leading: Icon(
                                  f.isPlayableMedia
                                      ? Icons.play_circle_outline_rounded
                                      : Icons.description_outlined,
                                  size: 16,
                                  color: selected
                                      ? const Color(0xFF22D3EE)
                                      : const Color(0xFF94A3B8),
                                ),
                                title: Text(
                                  f.fileName,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11.5,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                trailing: Text(
                                  f.formattedSize,
                                  style: const TextStyle(
                                    color: Color(0xFF94A3B8),
                                    fontSize: 10.5,
                                    fontFamily: 'NixMono',
                                  ),
                                ),
                                onTap: () => _streamer.selectStreamFile(f.index),
                              );
                            },
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _closeAndCleanup,
                    child: Text(
                      isRunning ? 'Parar e Fechar' : 'Cancelar',
                      style: const TextStyle(color: Color(0xFF94A3B8)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (isRunning && _streamer.selectedFile != null)
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF22D3EE),
                        side: const BorderSide(color: Color(0xFF0891B2)),
                      ),
                      onPressed: () async {
                        try {
                          await _streamer.launchPlayerNow(
                            overrideOptions: _currentPlaybackOptions(),
                          );
                        } catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('$e')),
                            );
                          }
                        }
                      },
                      icon: const Icon(Icons.open_in_new_rounded, size: 15),
                      label: const Text('Abrir no Player Agora'),
                    ),
                  if (!isRunning) ...[
                    const SizedBox(width: 8),
                    ElevatedButton.icon(
                      key: const Key('start_progressive_stream_btn'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF7C3AED),
                        foregroundColor: Colors.white,
                      ),
                      onPressed: (widget.isDirectHttpStream ||
                                  (featureEnabled && _engineSupported)) &&
                              _confirmedClearnetThisSession
                          ? _startSession
                          : null,
                      icon: const Icon(Icons.play_arrow_rounded, size: 18),
                      label: const Text('Iniciar Streaming Progressivo'),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
