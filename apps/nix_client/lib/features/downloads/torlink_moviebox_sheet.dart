import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/downloads/external_player_launcher.dart';
import '../../core/media/catalog_cultural_item.dart';
import '../../core/media/torlink_cover_fetcher.dart';
import '../../core/models/cultural_item.dart';
import '../../core/security/file_picker_adapter.dart';
import '../../core/torrent_index/models/torrent_record.dart';
import '../../state/nix_state.dart';
import '../profile/cultural_cover_art.dart';
import 'progressive_stream_dialog.dart';
import 'torlink_work_grouper.dart';

/// Ficha interativa estilo MovieBoxTUI adaptada à GUI Flutter AMOLED do NIX.
///
/// Apresenta capa/poster, título e título original, ano/duração/classificação/gêneros/sinopse,
/// filtros de Temporadas e Episódios, Áudio (N), Legendas, Resolução, seleção de Player Externo
/// (VLC/MPV/Custom), tabela interativa de Streams/Releases e ações reais:
/// - Streaming Progressivo (opcional, sem Tor)
/// - Baixar / Abrir Magnet
/// - Copiar Magnet
/// - Adicionar ao Acervo
/// - Reproduzir Localmente
/// - Selecionar Player e Áudio/Legendas
class TorlinkMovieBoxSheet extends StatefulWidget {
  final TorlinkGroupedWork work;
  final Future<void> Function(String url, String? fileName)? onQueueHttpDownload;

  const TorlinkMovieBoxSheet({
    super.key,
    required this.work,
    this.onQueueHttpDownload,
  });

  static Future<void> show(
    BuildContext context, {
    required TorlinkGroupedWork work,
    Future<void> Function(String url, String? fileName)? onQueueHttpDownload,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => TorlinkMovieBoxSheet(
        work: work,
        onQueueHttpDownload: onQueueHttpDownload,
      ),
    );
  }

  @override
  State<TorlinkMovieBoxSheet> createState() => _TorlinkMovieBoxSheetState();
}

class _TorlinkMovieBoxSheetState extends State<TorlinkMovieBoxSheet> {
  int? _selectedSeason;
  int? _selectedEpisode;
  String? _selectedResolution;
  String? _selectedAudioFilter;
  String? _selectedSubtitleFilter;
  int _selectedReleaseIndex = 0;

  late String _selectedPlayerId;
  String _customPlayerPath = '';
  int? _audioTrackIndex;
  String? _externalSubtitlePath;

  @override
  void initState() {
    super.initState();
    final settings = context.read<NixState>().settings;
    _selectedPlayerId = settings.preferredExternalPlayer;
    _customPlayerPath = settings.customExternalPlayerPath ?? '';
    final seasons = widget.work.seasons;
    if (seasons.length == 1) {
      _selectedSeason = seasons.first;
    }
  }

  List<ParsedTorrentRelease> get _filteredReleases {
    return widget.work.releases.where((r) {
      if (_selectedSeason != null &&
          r.seasonNumber != null &&
          r.seasonNumber != _selectedSeason) {
        return false;
      }
      if (_selectedEpisode != null &&
          !r.isSeasonPack &&
          r.episodeNumber != _selectedEpisode) {
        return false;
      }
      if (_selectedResolution != null && r.resolution != _selectedResolution) {
        return false;
      }
      if (_selectedAudioFilter != null &&
          !r.audioLanguages.contains(_selectedAudioFilter)) {
        return false;
      }
      if (_selectedSubtitleFilter != null &&
          !r.subtitleLanguages.contains(_selectedSubtitleFilter)) {
        return false;
      }
      return true;
    }).toList();
  }

  ExternalPlaybackOptions _playbackOptions(String title) {
    return ExternalPlaybackOptions(
      preferredPlayerId: _selectedPlayerId,
      customPlayerPath:
          _customPlayerPath.trim().isNotEmpty ? _customPlayerPath.trim() : null,
      audioTrackIndex: _audioTrackIndex,
      externalSubtitlePath: _externalSubtitlePath,
      mediaTitle: title,
    );
  }

  CulturalItem _buildPreviewCulturalItem() {
    var base = widget.work.matchedAcervoItem ??
        (widget.work.matchedCatalogWork != null
            ? culturalItemFromCatalog(widget.work.matchedCatalogWork!)
            : CulturalItem(
                id: 'torlink_${widget.work.workKey.replaceAll(' ', '_')}',
                title: widget.work.displayTitle,
                originalTitle: widget.work.originalTitle,
                creatorOrYear: widget.work.year != null
                    ? '${widget.work.year}'
                    : switch (widget.work.primaryCategory) {
                        TorrentCategory.movies => CulturalCategory.movies.label,
                        TorrentCategory.tv => CulturalCategory.series.label,
                        TorrentCategory.anime => CulturalCategory.anime.label,
                        TorrentCategory.manga => CulturalCategory.manga.label,
                        TorrentCategory.books => CulturalCategory.books.label,
                        TorrentCategory.music => CulturalCategory.music.label,
                        _ => CulturalCategory.movies.label,
                      },
                releaseYear: widget.work.year,
                category: switch (widget.work.primaryCategory) {
                  TorrentCategory.movies => CulturalCategory.movies,
                  TorrentCategory.tv => CulturalCategory.series,
                  TorrentCategory.anime => CulturalCategory.anime,
                  TorrentCategory.manga => CulturalCategory.manga,
                  TorrentCategory.books => CulturalCategory.books,
                  TorrentCategory.music => CulturalCategory.music,
                  _ => CulturalCategory.movies,
                },
                monogram: widget.work.monogram,
                genres: widget.work.genres,
                synopsis: widget.work.synopsis,
                source: 'manual',
                isPublicInCardId: false,
              ));
    if (base.localImagePath == null || base.localImagePath!.isEmpty) {
      final fetched = TorlinkCoverFetcher.instance.cachedPathFor(widget.work.workKey);
      if (fetched != null) {
        base = base.copyWith(localImagePath: fetched);
      }
    }
    return base;
  }

  Future<void> _addWorkToAcervo(NixState nixState) async {
    final item = _buildPreviewCulturalItem();
    nixState.addCulturalItem(item);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('"${item.title}" adicionado ao Acervo Cultural!'),
        backgroundColor: const Color(0xFF7C3AED),
      ),
    );
    setState(() {});
  }

  Future<void> _downloadOrOpenRelease(ParsedTorrentRelease rel) async {
    final rec = rel.record;
    if (rec.torrentFileUrl != null &&
        (rec.torrentFileUrl!.startsWith('http://') ||
            rec.torrentFileUrl!.startsWith('https://')) &&
        widget.onQueueHttpDownload != null) {
      await widget.onQueueHttpDownload!(rec.torrentFileUrl!, '${rec.title}.torrent');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Arquivo .torrent enviado para a fila Nix Downloads (aria2)!'),
        ),
      );
      return;
    }

    if (rec.magnetUri != null && rec.magnetUri!.isNotEmpty) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: const Color(0xFF12111E),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: const BorderSide(color: Color(0xFF7C3AED)),
          ),
          title: const Text(
            'Abrir Magnet em Cliente BitTorrent Externo',
            style: TextStyle(color: Colors.white, fontSize: 15),
          ),
          content: const Text(
            'O link Magnet será encaminhado ao cliente BitTorrent instalado (ex: qBittorrent / Transmission). '
            'Lembre-se: clientes BitTorrent operam fora da rede Tor do NIX.',
            style: TextStyle(color: Color(0xFFCBD5E1), fontSize: 12.5),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF7C3AED),
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Abrir Cliente Externo'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
      try {
        final app = await ExternalPlayerLauncher.openMagnetExternally(rec.magnetUri!);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Magnet aberto em $app.')),
        );
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível abrir cliente externo: $e')),
        );
      }
    }
  }

  Future<void> _playLocalMedia(NixState nixState, ParsedTorrentRelease? rel) async {
    // Procura arquivo local correspondente em Downloads/Nix ou permite escolher manualmente
    final dlDir = Directory(nixState.downloadController.downloadDir);
    String? candidatePath;
    if (dlDir.existsSync()) {
      final normWork = TorlinkWorkGrouper.normalizeKey(widget.work.displayTitle);
      try {
        for (final entity in dlDir.listSync(recursive: true)) {
          if (entity is! File) continue;
          final name = entity.path.split(Platform.pathSeparator).last.toLowerCase();
          final isVideoOrAudio = name.endsWith('.mp4') ||
              name.endsWith('.mkv') ||
              name.endsWith('.webm') ||
              name.endsWith('.avi') ||
              name.endsWith('.mp3') ||
              name.endsWith('.flac');
          if (!isVideoOrAudio) continue;
          if (normWork.length >= 3 &&
              TorlinkWorkGrouper.normalizeKey(name).contains(normWork)) {
            candidatePath = entity.path;
            break;
          }
        }
      } catch (_) {}
    }

    if (candidatePath == null) {
      const picker = CrossPlatformFilePickerAdapter();
      final picked = await picker.pickAttachments(
        allowedExtensions: const [
          'mp4',
          'mkv',
          'webm',
          'avi',
          'mov',
          'mp3',
          'flac',
          'opus',
          'm4a',
        ],
        allowMultiple: false,
      );
      if (picked.isNotEmpty) {
        candidatePath = picked.first;
      }
    }

    if (candidatePath == null || !mounted) return;

    try {
      await ExternalPlayerLauncher.launchMedia(
        candidatePath,
        options: _playbackOptions(rel?.record.title ?? widget.work.displayTitle),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Reproduzindo localmente: ${candidatePath.split(Platform.pathSeparator).last}',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Falha ao iniciar player: $e')),
      );
    }
  }

  Future<void> _pickExternalSubtitle() async {
    const picker = CrossPlatformFilePickerAdapter();
    final files = await picker.pickAttachments(
      allowedExtensions: const ['srt', 'ass', 'ssa', 'vtt'],
      allowMultiple: false,
    );
    if (files.isNotEmpty && mounted) {
      setState(() => _externalSubtitlePath = files.first);
    }
  }

  void _showPlayerAndTracksSelector(NixState nixState) {
    final players = ExternalPlayerLauncher.detectPlayers(
      customPlayerPath: _customPlayerPath,
    );
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDlgState) {
          return AlertDialog(
            backgroundColor: const Color(0xFF11101C),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
              side: const BorderSide(color: Color(0xFF6D28D9)),
            ),
            title: const Row(
              children: [
                Icon(Icons.ondemand_video_rounded,
                    color: Color(0xFFA78BFA), size: 20),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Selecionar Player, Áudio & Legendas',
                    style: TextStyle(color: Colors.white, fontSize: 15),
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: 460,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'REPRODUTOR DE MÍDIA',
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
                          label: const Text('Automático', style: TextStyle(fontSize: 11)),
                          selected: _selectedPlayerId == 'auto',
                          selectedColor: const Color(0xFF7C3AED),
                          onSelected: (_) {
                            setDlgState(() => _selectedPlayerId = 'auto');
                            setState(() {});
                          },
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
                                ? (_) {
                                    setDlgState(() => _selectedPlayerId = p.id);
                                    setState(() {});
                                  }
                                : null,
                          ),
                        ChoiceChip(
                          label: const Text('Custom...', style: TextStyle(fontSize: 11)),
                          selected: _selectedPlayerId == 'custom',
                          selectedColor: const Color(0xFF7C3AED),
                          onSelected: (_) {
                            setDlgState(() => _selectedPlayerId = 'custom');
                            setState(() {});
                          },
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
                          labelText: 'Executável do player (ex: /usr/bin/mpv)',
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                        onChanged: (v) {
                          _customPlayerPath = v;
                          setState(() {});
                        },
                      ),
                    ],
                    const SizedBox(height: 14),
                    const Text(
                      'FAIXA DE ÁUDIO PREFERENCIAL',
                      style: TextStyle(
                        color: Color(0xFFC4B5FD),
                        fontSize: 11,
                        fontFamily: 'NixMono',
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      children: [
                        for (final item in const [
                          (null, 'Padrão do Container'),
                          (0, 'Faixa #1'),
                          (1, 'Faixa #2'),
                          (2, 'Faixa #3'),
                        ])
                          ChoiceChip(
                            label: Text(item.$2, style: const TextStyle(fontSize: 11)),
                            selected: _audioTrackIndex == item.$1,
                            selectedColor: const Color(0xFF0891B2),
                            onSelected: (_) {
                              setDlgState(() => _audioTrackIndex = item.$1);
                              setState(() {});
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'ARQUIVO DE LEGENDA EXTERNA (.SRT / .ASS)',
                      style: TextStyle(
                        color: Color(0xFFC4B5FD),
                        fontSize: 11,
                        fontFamily: 'NixMono',
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _externalSubtitlePath != null
                                ? _externalSubtitlePath!
                                    .split(Platform.pathSeparator)
                                    .last
                                : 'Nenhuma legenda externa selecionada',
                            style: const TextStyle(
                              color: Color(0xFF94A3B8),
                              fontSize: 11.5,
                              fontFamily: 'NixMono',
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (_externalSubtitlePath != null)
                          IconButton(
                            icon: const Icon(Icons.clear_rounded,
                                size: 16, color: Colors.redAccent),
                            onPressed: () {
                              setDlgState(() => _externalSubtitlePath = null);
                              setState(() {});
                            },
                          ),
                        OutlinedButton.icon(
                          onPressed: () async {
                            await _pickExternalSubtitle();
                            setDlgState(() {});
                          },
                          icon: const Icon(Icons.subtitles_outlined, size: 15),
                          label: const Text('Escolher .SRT',
                              style: TextStyle(fontSize: 11)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF7C3AED),
                  foregroundColor: Colors.white,
                ),
                onPressed: () {
                  nixState.updateSettings(
                    nixState.settings.copyWith(
                      preferredExternalPlayer: _selectedPlayerId,
                      customExternalPlayerPath:
                          _customPlayerPath.trim().isNotEmpty
                              ? _customPlayerPath.trim()
                              : null,
                    ),
                  );
                  Navigator.of(ctx).pop();
                },
                child: const Text('Concluir'),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final nixState = context.watch<NixState>();
    final work = widget.work;
    final releases = _filteredReleases;
    final safeIdx = releases.isEmpty
        ? -1
        : _selectedReleaseIndex.clamp(0, releases.length - 1);
    final selectedRel = safeIdx >= 0 ? releases[safeIdx] : null;
    final previewItem = _buildPreviewCulturalItem();

    final inAcervo = nixState.userProfile.culturalItems.any(
      (it) =>
          it.id == previewItem.id ||
          TorlinkWorkGrouper.normalizeKey(it.title) == work.workKey,
    );

    final seasons = work.seasons;
    final episodes = work.episodesForSeason(_selectedSeason);
    final resolutions = work.availableResolutions;
    final audioTracks = work.availableAudioTracks;
    final subtitleTracks = work.availableSubtitleTracks;

    return Dialog(
      backgroundColor: const Color(0xFF0A0912),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      shape: RoundedRectangleBorder(
        borderRadius:
            BorderRadius.circular(nixState.settings.sharpBorders ? 2 : 12),
        side: const BorderSide(color: Color(0xFF6D28D9), width: 1.2),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1020, maxHeight: 740),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Barra superior MovieBoxTUI // TORLINK
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: const BoxDecoration(
                color: Color(0xFF121020),
                border: Border(bottom: BorderSide(color: Color(0xFF2E2248))),
              ),
              child: Row(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFF7C3AED).withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: const Color(0xFF8B5CF6)),
                    ),
                    child: const Text(
                      'TORLINK // FICHA DE OBRA',
                      style: TextStyle(
                        color: Color(0xFFDDD6FE),
                        fontSize: 11,
                        fontFamily: 'NixMono',
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '${work.primaryCategory.label.toUpperCase()} · ${work.totalReleases} release(s) indexados',
                      style: const TextStyle(
                        color: Color(0xFF94A3B8),
                        fontSize: 11.5,
                        fontFamily: 'NixMono',
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  OutlinedButton.icon(
                    key: const Key('moviebox_player_config_btn'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF22D3EE),
                      side: const BorderSide(color: Color(0xFF0891B2)),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                    ),
                    onPressed: () => _showPlayerAndTracksSelector(nixState),
                    icon: const Icon(Icons.tune_rounded, size: 14),
                    label: Text(
                      'Player (${_selectedPlayerId.toUpperCase()})${_externalSubtitlePath != null ? " + SUB" : ""}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontFamily: 'NixMono',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(
                      Icons.close_rounded,
                      color: Color(0xFF94A3B8),
                    ),
                    tooltip: 'Fechar (Esc)',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),

            // Cabeçalho rico da obra (Capa + Metadados + Sinopse)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                color: Color(0xFF0E0D18),
                border: Border(bottom: BorderSide(color: Color(0xFF231D38))),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Capa / Poster
                  ClipRRect(
                    borderRadius: BorderRadius.circular(
                      nixState.settings.sharpBorders ? 2 : 8,
                    ),
                    child: CulturalCoverArt(
                      item: previewItem,
                      width: 92,
                      forceFlat: true,
                    ),
                  ),
                  const SizedBox(width: 16),

                  // Metadados reais
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                work.displayTitle,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            if (inAcervo)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF06B6D4)
                                      .withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(
                                    color: const Color(0xFF22D3EE),
                                  ),
                                ),
                                child: const Text(
                                  'NO ACERVO',
                                  style: TextStyle(
                                    color: Color(0xFF22D3EE),
                                    fontSize: 10,
                                    fontFamily: 'NixMono',
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              )
                            else
                              OutlinedButton.icon(
                                key: const Key('moviebox_add_acervo_btn'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: const Color(0xFF22D3EE),
                                  side: const BorderSide(
                                    color: Color(0xFF0891B2),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                ),
                                onPressed: () => _addWorkToAcervo(nixState),
                                icon: const Icon(
                                  Icons.bookmark_add_outlined,
                                  size: 14,
                                ),
                                label: const Text(
                                  'Adicionar ao Acervo',
                                  style: TextStyle(fontSize: 11),
                                ),
                              ),
                          ],
                        ),
                        if (work.originalTitle != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            'Título original: ${work.originalTitle}',
                            style: const TextStyle(
                              color: Color(0xFF94A3B8),
                              fontSize: 12,
                              fontStyle: FontStyle.italic,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                        const SizedBox(height: 6),

                        // Badges reais: Ano, Duração, Classificação, Seeds máx, Provedores
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            if (work.year != null)
                              _headerBadge(
                                Icons.calendar_today_rounded,
                                '${work.year}',
                                const Color(0xFFC4B5FD),
                              ),
                            if (work.durationMinutes != null &&
                                work.durationMinutes! > 0)
                              _headerBadge(
                                Icons.schedule_rounded,
                                '${work.durationMinutes} min',
                                const Color(0xFF94A3B8),
                              ),
                            if (work.classificationOrRating != null &&
                                work.classificationOrRating!.isNotEmpty)
                              _headerBadge(
                                Icons.star_outline_rounded,
                                work.classificationOrRating!,
                                const Color(0xFFFBBF24),
                              ),
                            if (work.maxSeeders != null)
                              _headerBadge(
                                Icons.arrow_upward_rounded,
                                'Máx Seeds: ${work.maxSeeders}',
                                const Color(0xFF34D399),
                              ),
                            for (final g in work.genres.take(4))
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.06),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  g,
                                  style: const TextStyle(
                                    color: Color(0xFFCBD5E1),
                                    fontSize: 10.5,
                                  ),
                                ),
                              ),
                          ],
                        ),

                        if (work.synopsis != null &&
                            work.synopsis!.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            work.synopsis!,
                            style: const TextStyle(
                              color: Color(0xFFCBD5E1),
                              fontSize: 12,
                              height: 1.35,
                            ),
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Barra de Filtros estilo MovieBoxTUI (Temporadas, Episódios, Áudio, Legendas, Resolução)
            if (seasons.isNotEmpty ||
                resolutions.length > 1 ||
                audioTracks.isNotEmpty ||
                subtitleTracks.isNotEmpty)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: const BoxDecoration(
                  color: Color(0xFF12111F),
                  border: Border(bottom: BorderSide(color: Color(0xFF231D38))),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (seasons.isNotEmpty)
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            const Text(
                              'TEMPORADA: ',
                              style: TextStyle(
                                color: Color(0xFFA78BFA),
                                fontSize: 10.5,
                                fontFamily: 'NixMono',
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            _miniFilterChip(
                              label: 'Todas',
                              selected: _selectedSeason == null,
                              onTap: () => setState(() {
                                _selectedSeason = null;
                                _selectedEpisode = null;
                                _selectedReleaseIndex = 0;
                              }),
                            ),
                            for (final s in seasons)
                              _miniFilterChip(
                                label: 'T${s.toString().padLeft(2, '0')}',
                                selected: _selectedSeason == s,
                                onTap: () => setState(() {
                                  _selectedSeason = s;
                                  _selectedEpisode = null;
                                  _selectedReleaseIndex = 0;
                                }),
                              ),
                            if (episodes.isNotEmpty) ...[
                              const SizedBox(width: 12),
                              const Text(
                                'EPISÓDIO: ',
                                style: TextStyle(
                                  color: Color(0xFF22D3EE),
                                  fontSize: 10.5,
                                  fontFamily: 'NixMono',
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              _miniFilterChip(
                                label: 'Todos',
                                selected: _selectedEpisode == null,
                                onTap: () => setState(() {
                                  _selectedEpisode = null;
                                  _selectedReleaseIndex = 0;
                                }),
                              ),
                              for (final ep in episodes)
                                _miniFilterChip(
                                  label: 'E${ep.toString().padLeft(2, '0')}',
                                  selected: _selectedEpisode == ep,
                                  onTap: () => setState(() {
                                    _selectedEpisode = ep;
                                    _selectedReleaseIndex = 0;
                                  }),
                                ),
                            ],
                          ],
                        ),
                      ),
                    if (resolutions.isNotEmpty ||
                        audioTracks.isNotEmpty ||
                        subtitleTracks.isNotEmpty) ...[
                      if (seasons.isNotEmpty) const SizedBox(height: 6),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            if (resolutions.isNotEmpty) ...[
                              const Text(
                                'RES: ',
                                style: TextStyle(
                                  color: Color(0xFFA78BFA),
                                  fontSize: 10.5,
                                  fontFamily: 'NixMono',
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              _miniFilterChip(
                                label: 'Todas',
                                selected: _selectedResolution == null,
                                onTap: () => setState(() {
                                  _selectedResolution = null;
                                  _selectedReleaseIndex = 0;
                                }),
                              ),
                              for (final res in resolutions)
                                _miniFilterChip(
                                  label: res,
                                  selected: _selectedResolution == res,
                                  onTap: () => setState(() {
                                    _selectedResolution = res;
                                    _selectedReleaseIndex = 0;
                                  }),
                                ),
                              const SizedBox(width: 10),
                            ],
                            if (audioTracks.isNotEmpty) ...[
                              Text(
                                'ÁUDIO (${audioTracks.length}): ',
                                style: const TextStyle(
                                  color: Color(0xFF34D399),
                                  fontSize: 10.5,
                                  fontFamily: 'NixMono',
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              _miniFilterChip(
                                label: 'Todos',
                                selected: _selectedAudioFilter == null,
                                onTap: () => setState(() {
                                  _selectedAudioFilter = null;
                                  _selectedReleaseIndex = 0;
                                }),
                              ),
                              for (final aud in audioTracks)
                                _miniFilterChip(
                                  label: aud,
                                  selected: _selectedAudioFilter == aud,
                                  onTap: () => setState(() {
                                    _selectedAudioFilter = aud;
                                    _selectedReleaseIndex = 0;
                                  }),
                                ),
                              const SizedBox(width: 10),
                            ],
                            if (subtitleTracks.isNotEmpty) ...[
                              const Text(
                                'LEGENDAS: ',
                                style: TextStyle(
                                  color: Color(0xFFFBBF24),
                                  fontSize: 10.5,
                                  fontFamily: 'NixMono',
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              _miniFilterChip(
                                label: 'Todas',
                                selected: _selectedSubtitleFilter == null,
                                onTap: () => setState(() {
                                  _selectedSubtitleFilter = null;
                                  _selectedReleaseIndex = 0;
                                }),
                              ),
                              for (final sub in subtitleTracks)
                                _miniFilterChip(
                                  label: sub,
                                  selected: _selectedSubtitleFilter == sub,
                                  onTap: () => setState(() {
                                    _selectedSubtitleFilter = sub;
                                    _selectedReleaseIndex = 0;
                                  }),
                                ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),

            // Tabela de Releases / Streams (MovieBoxTUI style)
            Expanded(
              child: releases.isEmpty
                  ? const Center(
                      child: Text(
                        'Nenhum release corresponde aos filtros selecionados.',
                        style: TextStyle(
                          color: Color(0xFF94A3B8),
                          fontFamily: 'NixMono',
                          fontSize: 12.5,
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(12),
                      itemCount: releases.length,
                      itemBuilder: (context, idx) {
                        final rel = releases[idx];
                        final rec = rel.record;
                        final isSelected = idx == safeIdx;

                        return InkWell(
                          onTap: () =>
                              setState(() => _selectedReleaseIndex = idx),
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? const Color(0xFF21173B)
                                  : const Color(0xFF11111C),
                              borderRadius: BorderRadius.circular(
                                nixState.settings.sharpBorders ? 2 : 8,
                              ),
                              border: Border.all(
                                color: isSelected
                                    ? const Color(0xFF8B5CF6)
                                    : const Color(0xFF26263A),
                                width: isSelected ? 1.4 : 1.0,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    if (isSelected)
                                      const Padding(
                                        padding: EdgeInsets.only(right: 6),
                                        child: Text(
                                          '▸',
                                          style: TextStyle(
                                            color: Color(0xFF22D3EE),
                                            fontWeight: FontWeight.bold,
                                            fontSize: 14,
                                          ),
                                        ),
                                      ),
                                    if (rel.episodeTag != null) ...[
                                      _techPill(
                                        rel.episodeTag!,
                                        const Color(0xFF22D3EE),
                                      ),
                                      const SizedBox(width: 6),
                                    ],
                                    if (rel.resolution != null) ...[
                                      _techPill(
                                        rel.resolution!,
                                        const Color(0xFFA78BFA),
                                      ),
                                      const SizedBox(width: 6),
                                    ],
                                    if (rel.qualitySource != null) ...[
                                      _techPill(
                                        rel.qualitySource!,
                                        const Color(0xFF38BDF8),
                                      ),
                                      const SizedBox(width: 6),
                                    ],
                                    if (rel.codec != null) ...[
                                      _techPill(
                                        rel.codec!,
                                        const Color(0xFFC084FC),
                                      ),
                                      const SizedBox(width: 6),
                                    ],
                                    if (rel.hdrBadge != null) ...[
                                      _techPill(
                                        rel.hdrBadge!,
                                        const Color(0xFFFBBF24),
                                      ),
                                      const SizedBox(width: 6),
                                    ],
                                    Expanded(
                                      child: Text(
                                        rec.title,
                                        style: TextStyle(
                                          color: isSelected
                                              ? Colors.white
                                              : const Color(0xFFE2E8F0),
                                          fontSize: 12.5,
                                          fontWeight: isSelected
                                              ? FontWeight.bold
                                              : FontWeight.w500,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 12,
                                  runSpacing: 4,
                                  children: [
                                    Text(
                                      'TAM: ${rec.formattedSize}',
                                      style: const TextStyle(
                                        color: Color(0xFF94A3B8),
                                        fontSize: 11,
                                        fontFamily: 'NixMono',
                                      ),
                                    ),
                                    if (rec.seeders != null)
                                      Text(
                                        '▲ SEEDS: ${rec.seeders}',
                                        style: const TextStyle(
                                          color: Color(0xFF34D399),
                                          fontSize: 11,
                                          fontFamily: 'NixMono',
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    if (rec.leechers != null)
                                      Text(
                                        '▼ PEERS: ${rec.leechers}',
                                        style: const TextStyle(
                                          color: Color(0xFFF87171),
                                          fontSize: 11,
                                          fontFamily: 'NixMono',
                                        ),
                                      ),
                                    for (final aud in rel.audioLanguages)
                                      Text(
                                        '🔊 $aud',
                                        style: const TextStyle(
                                          color: Color(0xFF67E8F9),
                                          fontSize: 10.5,
                                          fontFamily: 'NixMono',
                                        ),
                                      ),
                                    for (final sub in rel.subtitleLanguages)
                                      Text(
                                        '💬 Leg: $sub',
                                        style: const TextStyle(
                                          color: Color(0xFFFDE68A),
                                          fontSize: 10.5,
                                          fontFamily: 'NixMono',
                                        ),
                                      ),
                                    for (final prov in rel.providerNames)
                                      Text(
                                        '[$prov]',
                                        style: const TextStyle(
                                          color: Color(0xFFA78BFA),
                                          fontSize: 10.5,
                                          fontFamily: 'NixMono',
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),

            // Rodapé de ações reais do release selecionado
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: const BoxDecoration(
                color: Color(0xFF110F1D),
                border: Border(top: BorderSide(color: Color(0xFF2E2248))),
              ),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.end,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  // Reproduzir Arquivo Local
                  OutlinedButton.icon(
                    key: const Key('moviebox_play_local_btn'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFCBD5E1),
                      side: const BorderSide(color: Color(0xFF475569)),
                    ),
                    onPressed: () => _playLocalMedia(nixState, selectedRel),
                    icon: const Icon(Icons.folder_open_rounded, size: 15),
                    label: const Text(
                      'Reproduzir Localmente',
                      style: TextStyle(fontSize: 11.5),
                    ),
                  ),

                  // Copiar Magnet
                  if (selectedRel?.record.magnetUri != null)
                    OutlinedButton.icon(
                      key: const Key('moviebox_copy_magnet_btn'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFC4B5FD),
                        side: const BorderSide(color: Color(0xFF7C3AED)),
                      ),
                      onPressed: () {
                        Clipboard.setData(
                          ClipboardData(text: selectedRel!.record.magnetUri!),
                        );
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Magnet copiado para a área de transferência!'),
                          ),
                        );
                      },
                      icon: const Icon(Icons.link_rounded, size: 15),
                      label: const Text(
                        'Copiar Magnet',
                        style: TextStyle(fontSize: 11.5),
                      ),
                    ),

                  // Baixar / Abrir Magnet
                  if (selectedRel != null &&
                      selectedRel.hasPlayableOrDownloadableLink)
                    OutlinedButton.icon(
                      key: const Key('moviebox_download_btn'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF34D399),
                        side: const BorderSide(color: Color(0xFF059669)),
                      ),
                      onPressed: () => _downloadOrOpenRelease(selectedRel),
                      icon: const Icon(Icons.download_rounded, size: 15),
                      label: const Text(
                        'Baixar',
                        style: TextStyle(fontSize: 11.5),
                      ),
                    ),

                  // Streaming Progressivo Opcional
                  if (selectedRel != null &&
                      selectedRel.hasPlayableOrDownloadableLink)
                    ElevatedButton.icon(
                      key: const Key('moviebox_progressive_stream_btn'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF7C3AED),
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () {
                        final src = selectedRel.record.magnetUri ??
                            selectedRel.record.torrentFileUrl!;
                        ProgressiveStreamDialog.show(
                          context,
                          title: selectedRel.record.title,
                          sourceUriOrPath: src,
                          isDirectHttpStream: !src.startsWith('magnet:?') &&
                              !src.toLowerCase().endsWith('.torrent'),
                          initialPlaybackOptions:
                              _playbackOptions(selectedRel.record.title),
                        );
                      },
                      icon: const Icon(Icons.play_circle_fill_rounded, size: 16),
                      label: const Text(
                        'Streaming Progressivo',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _headerBadge(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 10.5,
              fontFamily: 'NixMono',
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _miniFilterChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 5),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(4),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: selected
                ? const Color(0xFF7C3AED)
                : const Color(0xFF1B1A2E),
            borderRadius: BorderRadius.circular(4),
            border: Border.all(
              color: selected
                  ? const Color(0xFFA78BFA)
                  : const Color(0xFF334155),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : const Color(0xFF94A3B8),
              fontSize: 10.5,
              fontFamily: 'NixMono',
              fontWeight: selected ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ),
      ),
    );
  }

  Widget _techPill(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(3),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontFamily: 'NixMono',
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
