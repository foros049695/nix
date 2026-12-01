import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nix_client/core/downloads/aria2_download_controller.dart';
import 'package:nix_client/core/downloads/media_cli_download_manager.dart';
import 'package:nix_client/core/downloads/progressive_torrent_streamer.dart';
import 'package:nix_client/core/models/cultural_item.dart';
import 'package:nix_client/core/torrent_index/adapters/indexer_sources_manager.dart';
import 'package:nix_client/core/torrent_index/database/torrent_index_database.dart';
import 'package:nix_client/core/torrent_index/models/torrent_record.dart';
import 'package:nix_client/features/downloads/torlink_moviebox_sheet.dart';
import 'package:nix_client/features/downloads/torlink_work_grouper.dart';
import 'package:nix_client/features/downloads/torrent_downloads_stage.dart';
import 'package:nix_client/features/media/media_index_view.dart';
import 'package:nix_client/state/nix_state.dart';
import 'package:provider/provider.dart';

void main() {
  group('Steps 04–07: Media/Downloads Separation, MovieBoxTUI, Streaming & CLI Adapters', () {
    test('TorlinkWorkGrouper parses real release metadata without inventing missing fields', () {
      final now = DateTime(2026, 5, 1);
      final r1 = TorrentIndexRecord(
        id: 'rec_1',
        sourceId: 'nyaa',
        sourceName: 'Nyaa.si',
        title: '[SubsPlease] Cyberpunk Edgerunners S01E01 1080p WEB-DL HEVC Dual Audio PT-BR Legendado',
        normalizedTitle: 'cyberpunk edgerunners s01e01',
        category: TorrentCategory.anime,
        sizeBytes: 1450 * 1024 * 1024,
        seeders: 84,
        leechers: 6,
        magnetUri: 'magnet:?xt=urn:btih:1111111111111111111111111111111111111111',
        indexedAt: now,
        lastSeenAt: now,
      );
      final r2 = TorrentIndexRecord(
        id: 'rec_2',
        sourceId: '1337x',
        sourceName: '1337x',
        title: 'Cyberpunk.Edgerunners.S01E02.2160p.BluRay.x265.HDR.ENG',
        normalizedTitle: 'cyberpunk edgerunners s01e02',
        category: TorrentCategory.anime,
        // Sem seeders/leechers informados -> jamais deve inventar números!
        seeders: null,
        leechers: null,
        magnetUri: 'magnet:?xt=urn:btih:2222222222222222222222222222222222222222',
        indexedAt: now,
        lastSeenAt: now,
      );

      final parsed1 = TorlinkWorkGrouper.parseRelease(r1);
      expect(parsed1.seasonNumber, 1);
      expect(parsed1.episodeNumber, 1);
      expect(parsed1.resolution, '1080p');
      expect(parsed1.codec, 'HEVC / x265');
      expect(parsed1.qualitySource, 'WEB-DL');
      expect(parsed1.audioLanguages, containsAll(['Dual Áudio', 'Português (PT-BR)']));
      expect(parsed1.subtitleLanguages, contains('Português (PT-BR)'));

      final parsed2 = TorlinkWorkGrouper.parseRelease(r2);
      expect(parsed2.seasonNumber, 1);
      expect(parsed2.episodeNumber, 2);
      expect(parsed2.resolution, '2160p');
      expect(parsed2.qualitySource, 'BluRay');
      expect(parsed2.hdrBadge, 'HDR');
      expect(parsed2.record.seeders, isNull);

      final acervo = [
        const CulturalItem(
          id: 'ac_cyberpunk',
          title: 'Cyberpunk: Edgerunners',
          originalTitle: 'サイバーパンク エッジランナーズ',
          creatorOrYear: '2022',
          releaseYear: 2022,
          category: CulturalCategory.anime,
          rating: '9.4/10',
          monogram: 'CE',
          genres: ['Sci-Fi', 'Cyberpunk'],
          synopsis: 'Um garoto de rua tenta sobreviver em Night City.',
        ),
      ];

      final grouped = TorlinkWorkGrouper.groupRecords([r1, r2], acervoItems: acervo);
      expect(grouped.length, 1);
      final work = grouped.first;
      expect(work.displayTitle, 'Cyberpunk: Edgerunners');
      expect(work.originalTitle, 'サイバーパンク エッジランナーズ');
      expect(work.year, 2022);
      expect(work.maxSeeders, 84);
      expect(work.seasons, [1]);
      expect(work.episodesForSeason(1), [1, 2]);
      expect(work.availableResolutions, ['2160p', '1080p']);
    });

    test('ProgressiveTorrentStreamer is disabled by default and blocks Tor routing or unconfirmed Clearnet', () async {
      final state = NixState();
      addTearDown(state.dispose);
      expect(state.settings.enableProgressiveTorrentStreaming, isFalse);

      final streamer = ProgressiveTorrentStreamer();
      addTearDown(streamer.dispose);

      // 1. Bloqueado quando desativado nas configurações
      await streamer.startTorrentStream(
        magnetOrTorrentSource: 'magnet:?xt=urn:btih:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
        featureEnabledInSettings: false,
        userConfirmedClearnetP2p: true,
        routeViaTorRequested: false,
      );
      expect(streamer.phase, ProgressiveStreamPhase.error);
      expect(streamer.errorMessage, contains('desativado por padrão'));

      // 2. Bloqueado quando tentam rotear BitTorrent pelo Tor
      await streamer.startTorrentStream(
        magnetOrTorrentSource: 'magnet:?xt=urn:btih:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
        featureEnabledInSettings: true,
        userConfirmedClearnetP2p: true,
        routeViaTorRequested: true,
      );
      expect(streamer.phase, ProgressiveStreamPhase.error);
      expect(streamer.errorMessage, contains('NUNCA é roteado pela rede Tor'));

      // 3. Bloqueado sem confirmação explícita Clearnet P2P
      await streamer.startTorrentStream(
        magnetOrTorrentSource: 'magnet:?xt=urn:btih:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
        featureEnabledInSettings: true,
        userConfirmedClearnetP2p: false,
        routeViaTorRequested: false,
      );
      expect(streamer.phase, ProgressiveStreamPhase.error);
      expect(streamer.errorMessage, contains('Confirmação obrigatória'));
    });

    test('YtDlpDownloadAdapter and SpotDlDownloadAdapter build clean arguments and present spotDL honestly', () {
      const yt = YtDlpDownloadAdapter();
      const spot = SpotDlDownloadAdapter();

      expect(
        MediaCliEngineType.spotDl.honestDescription,
        contains('NÃO contorna DRM'),
      );

      final ytJob = MediaCliDownloadJob(
        id: 'j1',
        engine: MediaCliEngineType.ytDlp,
        url: 'https://example.org/video',
        audioOnly: false,
        containerFormat: 'mkv',
        qualityPreset: '1080p',
        allowPlaylist: true,
        embedMetadataAndCover: true,
        importToMusicLibrary: false,
        routeViaTor: true,
        torSocksPort: 9150,
        destinationDir: '/tmp/nix_dl_test',
      );
      final ytArgs = yt.buildArguments(ytJob, ffmpegPath: '/usr/bin/ffmpeg');
      expect(ytArgs, contains('--yes-playlist'));
      expect(ytArgs, contains('socks5://127.0.0.1:9150'));
      expect(ytArgs, contains('mkv'));
      expect(ytArgs, contains('--embed-metadata'));
      expect(ytArgs, contains('--embed-thumbnail'));

      final spotJob = MediaCliDownloadJob(
        id: 'j2',
        engine: MediaCliEngineType.spotDl,
        url: 'https://open.spotify.com/track/example',
        audioOnly: true,
        containerFormat: 'flac',
        qualityPreset: '320k',
        allowPlaylist: false,
        embedMetadataAndCover: true,
        importToMusicLibrary: true,
        routeViaTor: false,
        destinationDir: '/tmp/nix_dl_test',
      );
      final spotArgs = spot.buildArguments(spotJob, ffmpegPath: '/usr/bin/ffmpeg');
      expect(spotArgs.first, 'download');
      expect(spotArgs, contains('flac'));
      expect(spotArgs, contains('320k'));
    });

    testWidgets('Media removes torrent providers while Downloads exposes providers, MovieBox sheet and CLI buttons', (tester) async {
      tester.view.physicalSize = const Size(1366, 768);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      late NixState nixState;
      late TorrentIndexDatabase db;
      late Directory tempDir;
      late Aria2DownloadController dlCtrl;

      await tester.runAsync(() async {
        nixState = NixState();
        db = await TorrentIndexDatabase.open(inMemory: true);
        tempDir = await Directory.systemTemp.createTemp('nix_step47_test_');
        dlCtrl = Aria2DownloadController(
          downloadDir: tempDir.path,
          customBinaryPath: '/nonexistent_aria2c_for_fast_widget_test',
        );
        final now = DateTime.now();
        await db.upsertRecords([
          TorrentIndexRecord(
            id: 'night_living_dead_1080p',
            sourceId: 'yts',
            sourceName: 'YTS.mx',
            title: 'Night of the Living Dead (1968) 1080p BluRay x264 Dual Audio PT-BR',
            normalizedTitle: 'night of the living dead 1968',
            category: TorrentCategory.movies,
            sizeBytes: 1800 * 1024 * 1024,
            seeders: 42,
            leechers: 3,
            magnetUri: 'magnet:?xt=urn:btih:3333333333333333333333333333333333333333',
            indexedAt: now,
            lastSeenAt: now,
          ),
        ]);
      });

      addTearDown(() async {
        await tester.runAsync(() async {
          nixState.dispose();
          await db.close();
          await dlCtrl.stopDaemon();
          if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
        });
      });

      // 1. Verifica que Media NÃO exibe mais a barra PROVEDOR: de torrents
      await tester.pumpWidget(
        ChangeNotifierProvider<NixState>.value(
          value: nixState,
          child: const MaterialApp(home: Scaffold(body: NixMediaIndexView())),
        ),
      );
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.text('PROVEDOR:'), findsNothing);
      expect(find.text('1337x'), findsNothing);

      // 2. Verifica que Downloads exibe PROVEDOR:, Obras (MovieBox), Ficha MovieBox e botões yt-dlp / spotDL
      await tester.pumpWidget(
        ChangeNotifierProvider<NixState>.value(
          value: nixState,
          child: MaterialApp(
            home: Scaffold(
              body: TorrentDownloadsStage(
                database: db,
                sourcesManager: IndexerSourcesManager(),
                downloadController: dlCtrl,
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('PROVEDOR:'), findsOneWidget);
      expect(find.byKey(const Key('torlink_view_grouped_chip')), findsOneWidget);

      // Seleciona Modo Local para listar o registro inserido no SQLite in-memory
      await tester.tap(find.text('Modo Local'));
      await tester.pump();
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.textContaining('Night of the Living Dead'), findsWidgets);

      // Abre a Ficha MovieBoxTUI clicando em "Ficha & Streams"
      await tester.tap(find.text('Ficha & Streams'));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(TorlinkMovieBoxSheet), findsOneWidget);
      expect(find.text('TORLINK // FICHA DE OBRA'), findsOneWidget);

      // Adiciona ao Acervo a partir da ficha MovieBoxTUI
      await tester.tap(find.byKey(const Key('moviebox_add_acervo_btn')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        nixState.userProfile.culturalItems.any(
          (i) => i.title.contains('Night of the Living Dead'),
        ),
        isTrue,
      );

      // Fecha a ficha e verifica a aba Nix Downloads com yt-dlp e spotDL
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pump(const Duration(milliseconds: 300));

      await tester.tap(find.text('Nix Downloads (aria2)'));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byKey(const Key('open_ytdlp_dialog_btn')), findsOneWidget);
      expect(find.byKey(const Key('open_spotdl_dialog_btn')), findsOneWidget);
      expect(find.byKey(const Key('open_cli_diagnostics_btn')), findsOneWidget);
    });
  });
}
