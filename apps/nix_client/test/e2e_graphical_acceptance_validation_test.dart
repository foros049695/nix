import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nix_client/core/downloads/aria2_download_controller.dart';
import 'package:nix_client/core/downloads/media_cli_download_manager.dart';
import 'package:nix_client/core/downloads/models/download_task.dart';
import 'package:nix_client/core/downloads/progressive_torrent_streamer.dart';
import 'package:nix_client/core/models/cultural_item.dart';
import 'package:nix_client/core/models/cultural_tracking.dart';
import 'package:nix_client/core/models/interface_wallpaper.dart';
import 'package:nix_client/core/models/user_settings.dart';
import 'package:nix_client/core/theme/nix_palette.dart';
import 'package:nix_client/core/torrent_index/adapters/indexer_sources_manager.dart';
import 'package:nix_client/core/torrent_index/database/torrent_index_database.dart';
import 'package:nix_client/core/torrent_index/models/torrent_record.dart';
import 'package:nix_client/features/downloads/torlink_moviebox_sheet.dart';
import 'package:nix_client/features/downloads/torrent_downloads_stage.dart';
import 'package:nix_client/features/emoji/nix_emoji_picker.dart';
import 'package:nix_client/features/library/kavita_komga_sheet.dart';
import 'package:nix_client/features/library/nix_ebook_reader_dialog.dart';
import 'package:nix_client/main.dart';
import 'package:nix_client/state/nix_state.dart';
import 'package:provider/provider.dart';

/// Codificador Bencode mínimo para gerar um arquivo `.torrent` real com webseed local (`url-list`)
/// permitindo validar o motor real `ProgressiveTorrentStreamer` ponta a ponta.
Uint8List _bencode(Object value) {
  final out = BytesBuilder();
  void writeObj(Object v) {
    if (v is int) {
      out.add(ascii.encode('i${v}e'));
    } else if (v is Uint8List) {
      out.add(ascii.encode('${v.length}:'));
      out.add(v);
    } else if (v is String) {
      final b = utf8.encode(v);
      out.add(ascii.encode('${b.length}:'));
      out.add(b);
    } else if (v is List) {
      out.addByte(0x6C); // 'l'
      for (final item in v) {
        writeObj(item as Object);
      }
      out.addByte(0x65); // 'e'
    } else if (v is Map<String, Object>) {
      out.addByte(0x64); // 'd'
      final keys = v.keys.toList()..sort();
      for (final k in keys) {
        writeObj(k);
        writeObj(v[k]!);
      }
      out.addByte(0x65); // 'e'
    }
  }

  writeObj(value);
  return out.takeBytes();
}

Uint8List _buildSingleFileTorrent({
  required String fileName,
  required Uint8List fileBytes,
  required String webSeedBaseUrl,
}) {
  const pieceLen = 32768;
  final piecesBuilder = BytesBuilder();
  for (int offset = 0; offset < fileBytes.length; offset += pieceLen) {
    final end = (offset + pieceLen < fileBytes.length)
        ? offset + pieceLen
        : fileBytes.length;
    final digest = crypto.sha1.convert(fileBytes.sublist(offset, end));
    piecesBuilder.add(digest.bytes);
  }
  return _bencode(<String, Object>{
    'announce': '$webSeedBaseUrl/announce',
    'url-list': [webSeedBaseUrl],
    'info': <String, Object>{
      'name': fileName,
      'piece length': pieceLen,
      'length': fileBytes.length,
      'pieces': piecesBuilder.takeBytes(),
    },
  });
}

Future<void> _loadRealAppFonts() async {
  Future<void> reg(String family, List<String> assetFiles) async {
    final loader = FontLoader(family);
    for (final rel in assetFiles) {
      final f = File(rel);
      if (f.existsSync()) {
        final bytes = await f.readAsBytes();
        loader.addFont(Future.value(ByteData.sublistView(bytes)));
      }
    }
    await loader.load();
  }

  await reg('NixSans', [
    'assets/fonts/Roboto-Regular.ttf',
    'assets/fonts/Roboto-Medium.ttf',
    'assets/fonts/Roboto-Bold.ttf',
    'assets/fonts/Roboto-Italic.ttf',
  ]);
  await reg('NixMono', [
    'assets/fonts/NotoSansMono-Regular.ttf',
    'assets/fonts/NotoSansMono-Bold.ttf',
  ]);
  await reg('monospace', [
    'assets/fonts/NotoSansMono-Regular.ttf',
    'assets/fonts/NotoSansMono-Bold.ttf',
  ]);
  await reg('PixelifySans', ['assets/fonts/PixelifySans-Regular.ttf']);
  await reg('NixEmoji', ['assets/fonts/NixEmoji.ttf']);
  await reg('MaterialIcons', [
    'build/linux/x64/release/bundle/data/flutter_assets/fonts/MaterialIcons-Regular.otf',
  ]);
}

Future<void> _capturePng(
  WidgetTester tester,
  GlobalKey boundaryKey,
  String outPath,
) async {
  final boundary =
      boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await boundary.toImage(pixelRatio: 1.0);
  final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  if (byteData != null) {
    final outFile = File(outPath);
    await outFile.parent.create(recursive: true);
    await outFile.writeAsBytes(byteData.buffer.asUint8List(), flush: true);
  }
}

Uint8List _buildTestPng(int width, int height, int r, int g, int b) {
  int crc32(List<int> data) {
    var crc = 0xFFFFFFFF;
    for (final byte in data) {
      crc ^= byte;
      for (var i = 0; i < 8; i++) {
        crc = (crc & 1) != 0 ? (crc >> 1) ^ 0xEDB88320 : (crc >> 1);
      }
    }
    return crc ^ 0xFFFFFFFF;
  }

  Uint8List chunk(String type, List<int> data) {
    final len = ByteData(4)..setUint32(0, data.length, Endian.big);
    final typeBytes = ascii.encode(type);
    final crcBytes = ByteData(4)
      ..setUint32(0, crc32([...typeBytes, ...data]), Endian.big);
    return (BytesBuilder()
          ..add(len.buffer.asUint8List())
          ..add(typeBytes)
          ..add(data)
          ..add(crcBytes.buffer.asUint8List()))
        .takeBytes();
  }

  final ihdr = ByteData(13)
    ..setUint32(0, width, Endian.big)
    ..setUint32(4, height, Endian.big)
    ..setUint8(8, 8) // bit depth
    ..setUint8(9, 2) // RGB
    ..setUint8(10, 0)
    ..setUint8(11, 0)
    ..setUint8(12, 0);

  final raw = BytesBuilder();
  for (var y = 0; y < height; y++) {
    raw.addByte(0); // filter type None
    for (var x = 0; x < width; x++) {
      raw.addByte((r + (x % 32)) & 0xFF);
      raw.addByte((g + (y % 32)) & 0xFF);
      raw.addByte(b & 0xFF);
    }
  }
  final idat = zlib.encode(raw.takeBytes());
  return (BytesBuilder()
        ..add([137, 80, 78, 71, 13, 10, 26, 10])
        ..add(chunk('IHDR', ihdr.buffer.asUint8List()))
        ..add(chunk('IDAT', idat))
        ..add(chunk('IEND', const [])))
      .takeBytes();
}

Uint8List _buildStoredZip(Map<String, Uint8List> files) {
  final localParts = BytesBuilder();
  final centralParts = BytesBuilder();
  int offset = 0;
  for (final entry in files.entries) {
    final nameBytes = utf8.encode(entry.key);
    final content = entry.value;
    final lh = ByteData(30)
      ..setUint32(0, 0x04034b50, Endian.little)
      ..setUint16(4, 20, Endian.little)
      ..setUint16(8, 0, Endian.little)
      ..setUint32(18, content.length, Endian.little)
      ..setUint32(22, content.length, Endian.little)
      ..setUint16(26, nameBytes.length, Endian.little);
    localParts
      ..add(lh.buffer.asUint8List())
      ..add(nameBytes)
      ..add(content);

    final cd = ByteData(46)
      ..setUint32(0, 0x02014b50, Endian.little)
      ..setUint16(4, 20, Endian.little)
      ..setUint16(6, 20, Endian.little)
      ..setUint16(10, 0, Endian.little)
      ..setUint32(20, content.length, Endian.little)
      ..setUint32(24, content.length, Endian.little)
      ..setUint16(28, nameBytes.length, Endian.little)
      ..setUint32(42, offset, Endian.little);
    centralParts
      ..add(cd.buffer.asUint8List())
      ..add(nameBytes);
    offset += 30 + nameBytes.length + content.length;
  }
  final cdBytes = centralParts.takeBytes();
  final eocd = ByteData(22)
    ..setUint32(0, 0x06054b50, Endian.little)
    ..setUint16(8, files.length, Endian.little)
    ..setUint16(10, files.length, Endian.little)
    ..setUint32(12, cdBytes.length, Endian.little)
    ..setUint32(16, offset, Endian.little);
  return (BytesBuilder()
        ..add(localParts.takeBytes())
        ..add(cdBytes)
        ..add(eocd.buffer.asUint8List()))
      .takeBytes();
}

void main() {
  const localOutDir =
      '/home/cristoforos/.gemini/antigravity/brain/edb6fb4b-fc91-4406-9d68-483a4c1daf04';
  final outDir = Directory(localOutDir).existsSync()
      ? localOutDir
      : Directory.systemTemp.createTempSync('nix_e2e_out_').path;

  setUpAll(() async {
    await _loadRealAppFonts();
  });

  group('Section 12 Mandatory End-to-End Real Execution & Multi-Resolution Validation', () {
    test('Real CLI downloads (aria2 + yt-dlp + spotdl diagnostics) and real Progressive BitTorrent Streaming buffer + cache cleanup', () async {
      final cliMgr = MediaCliDownloadManager.instance;
      final preDiag = await cliMgr.diagnoseTools();
      final hasAllTools = ['aria2c', 'yt-dlp', 'spotdl', 'ffmpeg'].every(
        (b) => preDiag.any((d) => d.binaryName == b && d.isInstalled),
      );
      if (!hasAllTools) {
        markTestSkipped(
          'Requer aria2c, yt-dlp, spotdl e ffmpeg instalados no ambiente.',
        );
        return;
      }

      final prevOverrides = HttpOverrides.current;
      HttpOverrides.global = null;
      final tmp = await Directory.systemTemp.createTemp('nix_e2e_dl_stream_');
      HttpServer? mediaServer;

      addTearDown(() async {
        HttpOverrides.global = prevOverrides;
        await mediaServer?.close(force: true);
        if (tmp.existsSync()) await tmp.delete(recursive: true);
      });

      // 1. Gera vídeo MP4 público/sintético real via FFmpeg
      final sampleMp4 = File('${tmp.path}/public_domain_sample.mp4');
      final ffRes = await Process.run('/usr/bin/ffmpeg', [
        '-y',
        '-f',
        'lavfi',
        '-i',
        'color=c=purple:s=320x180:d=1.5',
        '-f',
        'lavfi',
        '-i',
        'sine=frequency=440:duration=1.5',
        '-c:v',
        'libx264',
        '-pix_fmt',
        'yuv420p',
        '-c:a',
        'aac',
        sampleMp4.path,
      ]);
      expect(ffRes.exitCode, 0);
      final mp4Bytes = await sampleMp4.readAsBytes();
      expect(mp4Bytes.length, greaterThan(1000));

      // 2. Servidor HTTP local servindo o vídeo para aria2, yt-dlp e webseed do .torrent
      mediaServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      mediaServer.listen((HttpRequest req) async {
        if (req.uri.path.endsWith('.mp4')) {
          req.response.statusCode = 200;
          req.response.headers.contentType = ContentType('video', 'mp4');
          req.response.contentLength = mp4Bytes.length;
          req.response.add(mp4Bytes);
          await req.response.close();
          return;
        }
        if (req.uri.path == '/announce') {
          // Resposta tracker bencoded vazia válida (interval 60, peers '')
          req.response.statusCode = 200;
          req.response.add(_bencode(<String, Object>{'interval': 60, 'peers': ''}));
          await req.response.close();
          return;
        }
        req.response.statusCode = 404;
        await req.response.close();
      });

      final baseUrl = 'http://127.0.0.1:${mediaServer.port}';

      // 3. Diagnóstico real dos binários (aria2c, yt-dlp, spotdl, ffmpeg)
      final diag = preDiag;
      expect(diag.firstWhere((d) => d.binaryName == 'aria2c').isInstalled, isTrue);
      expect(diag.firstWhere((d) => d.binaryName == 'yt-dlp').isInstalled, isTrue);
      expect(diag.firstWhere((d) => d.binaryName == 'spotdl').isInstalled, isTrue);
      expect(diag.firstWhere((d) => d.binaryName == 'ffmpeg').isInstalled, isTrue);

      // 4. Download real via yt-dlp extraindo áudio MP3 e metadados
      final ytOutDir = Directory('${tmp.path}/ytdlp_out')..createSync();
      final job = await cliMgr.enqueueJob(
        engine: MediaCliEngineType.ytDlp,
        url: '$baseUrl/public_domain_sample.mp4',
        audioOnly: true,
        containerFormat: 'mp3',
        qualityPreset: '192k',
        embedMetadataAndCover: true,
        routeViaTor: false,
        customDestinationDir: ytOutDir.path,
      );

      for (int i = 0; i < 60 && job.status == MediaCliJobStatus.running || job.status == MediaCliJobStatus.queued; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
      expect(job.status, MediaCliJobStatus.completed);
      expect(job.outputFiles, isNotEmpty);
      expect(File(job.outputFiles.first).existsSync(), isTrue);

      // 5. Download HTTP direto real via aria2 com verificação SHA-256
      final ariaDir = Directory('${tmp.path}/aria_out')..createSync();
      final ariaCtrl = Aria2DownloadController(
        downloadDir: ariaDir.path,
        rpcPort: 16845,
      );
      await ariaCtrl.startDaemon();
      final expectedSha = crypto.sha256.convert(mp4Bytes).toString();
      final task = await ariaCtrl.addDownload(
        url: '$baseUrl/public_domain_sample.mp4',
        customFileName: 'verified_aria2.mp4',
        sha256Expected: expectedSha,
        allowClearnet: true,
        transportProfile: 'direct_https',
      );
      for (int i = 0; i < 40; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 250));
        final cur = ariaCtrl.tasks.firstWhere((t) => t.id == task.id);
        if (cur.status == DownloadStatus.completed ||
            cur.status == DownloadStatus.failed) {
          break;
        }
      }
      final finishedTask = ariaCtrl.tasks.firstWhere((t) => t.id == task.id);
      expect(finishedTask.status, DownloadStatus.completed);
      expect(File(finishedTask.destinationPath).existsSync(), isTrue);
      await ariaCtrl.stopDaemon();

      // 6. Streaming Progressivo BitTorrent real via .torrent isolado (autoLaunchPlayer: false em teste headless)
      final torrentBytes = _buildSingleFileTorrent(
        fileName: 'public_domain_sample.mp4',
        fileBytes: mp4Bytes,
        webSeedBaseUrl: '$baseUrl/',
      );
      final torrentFile = File('${tmp.path}/sample.torrent');
      await torrentFile.writeAsBytes(torrentBytes, flush: true);

      final streamer = ProgressiveTorrentStreamer();
      await streamer.startTorrentStream(
        magnetOrTorrentSource: torrentFile.path,
        featureEnabledInSettings: true,
        userConfirmedClearnetP2p: true,
        routeViaTorRequested: false,
        keepDownloadedFiles: false,
        autoLaunchPlayer: false,
      );

      for (int i = 0; i < 45; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 300));
        if (streamer.phase == ProgressiveStreamPhase.readyToPlay ||
            streamer.phase == ProgressiveStreamPhase.completed ||
            streamer.phase == ProgressiveStreamPhase.error) {
          break;
        }
      }

      expect(streamer.errorMessage, isNull);
      expect(streamer.initialBufferFraction, closeTo(1.0, 0.01));
      expect(streamer.selectedFile, isNotNull);
      final streamedFilePath = streamer.selectedFile!.path;
      expect(File(streamedFilePath).existsSync(), isTrue);

      // Ao encerrar com keepFiles: false, o cache temporário é apagado!
      await streamer.stopSession(keepFiles: false);
      expect(File(streamedFilePath).existsSync(), isFalse);
      streamer.dispose();
    });

    testWidgets('Captures real multi-resolution graphical evidence (1920x1080, 1366x768, 1024x768) across all redesigned workspaces', (tester) async {
      late NixState state;
      late Directory tmpDir;
      late TorrentIndexDatabase torDb;
      late Aria2DownloadController dlCtrl;
      late File cbzFile;

      await tester.runAsync(() async {
        tmpDir = await Directory.systemTemp.createTemp('nix_screenshots_');
        // Gera páginas PNG reais coloridas em Dart puro para a capa e leitor do mangá CBZ
        final page1 = File('${tmpDir.path}/p1.png');
        final page2 = File('${tmpDir.path}/p2.png');
        final p1Bytes = _buildTestPng(420, 600, 90, 40, 180);
        final p2Bytes = _buildTestPng(420, 600, 30, 140, 200);
        await page1.writeAsBytes(p1Bytes, flush: true);
        await page2.writeAsBytes(p2Bytes, flush: true);
        cbzFile = File('${tmpDir.path}/Akira_Vol1.cbz');
        await cbzFile.writeAsBytes(
          _buildStoredZip({'001_cover.png': p1Bytes, '002_page.png': p2Bytes}),
          flush: true,
        );

        state = NixState();
        // Envia mensagem real com emojis compostos, ZWJ, bandeira e tom de pele
        state.selectDirectMessage(state.savedMessagesThread);
        state.sendMessage(
          'Teste Unicode Real: 😀 🔥 🛡️ 🇧🇷 🇯🇵 👨‍👩‍👧‍👦 👍🏽 ❤️ ⚡',
        );
        state.returnToHomeDashboard();

        // Cria 32 grupos para evidência visual da rolagem horizontal
        for (int i = 1; i <= 32; i++) {
          state.createSpace(
            name: 'Grupo #${i.toString().padLeft(2, "0")}',
            emoji: '🛡️',
            description: 'Grupo de validação #$i',
          );
        }

        // Adiciona obra com capa real compartilhada entre Media e Library
        state.addCulturalItem(
          CulturalItem(
            id: 'akira_manga_v1',
            title: 'AKIRA — Vol. 01',
            originalTitle: 'アキラ',
            creator: 'Katsuhiro Otomo',
            creatorOrYear: 'Katsuhiro Otomo · 1982',
            releaseYear: 1982,
            category: CulturalCategory.manga,
            monogram: 'AK',
            localImagePath: page1.path,
            format: 'cbz',
            readingDirection: 'rtl',
            totalVolumes: 6,
            currentVolume: 1,
            ownedVolumes: const [1, 2, 3],
            externalIds: {'local_file_path': cbzFile.path},
            tracking: const CulturalTracking(
              stage: CulturalStage.active,
              current: 1,
              total: 2,
            ),
          ),
        );

        torDb = await TorrentIndexDatabase.open(inMemory: true);
        final now = DateTime(2026, 11, 30);
        await torDb.upsertRecords([
          TorrentIndexRecord(
            id: 'notld_1080p',
            sourceId: 'yts',
            sourceName: 'YTS.mx',
            title: 'Night of the Living Dead (1968) 1080p BluRay HEVC Dual Audio PT-BR Legendado',
            normalizedTitle: 'night of the living dead 1968',
            category: TorrentCategory.movies,
            sizeBytes: 1950 * 1024 * 1024,
            seeders: 68,
            leechers: 5,
            magnetUri: 'magnet:?xt=urn:btih:4444444444444444444444444444444444444444',
            indexedAt: now,
            lastSeenAt: now,
          ),
          TorrentIndexRecord(
            id: 'notld_720p',
            sourceId: 'torrents_csv',
            sourceName: 'Torrents-CSV',
            title: 'Night of the Living Dead (1968) 720p WEB-DL x264 ENG',
            normalizedTitle: 'night of the living dead 1968',
            category: TorrentCategory.movies,
            sizeBytes: 890 * 1024 * 1024,
            seeders: 31,
            leechers: 2,
            magnetUri: 'magnet:?xt=urn:btih:5555555555555555555555555555555555555555',
            indexedAt: now,
            lastSeenAt: now,
          ),
        ]);
        dlCtrl = Aria2DownloadController(
          downloadDir: tmpDir.path,
          customBinaryPath: '/nonexistent_fast_screenshot_test',
        );
      });

      addTearDown(() async {
        tester.view.resetPhysicalSize();
        await tester.runAsync(() async {
          state.dispose();
          await torDb.close();
          await dlCtrl.stopDaemon();
          if (tmpDir.existsSync()) await tmpDir.delete(recursive: true);
        });
      });

      final capKey = GlobalKey();
      Widget wrapApp() => RepaintBoundary(
            key: capKey,
            child: ChangeNotifierProvider<NixState>.value(
              value: state,
              child: const NixApp(skipSplash: true),
            ),
          );

      // 1. 1920x1080 — Home Unificada + Conversas + Pager Interativo Embutido + CyberGrid Wallpaper
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      state.setWallpaperEffectMode(NixWallpaperEffectMode.cyberGrid);
      state.openHomePrivateArea();
      state.returnToHomeDashboard();

      await tester.pumpWidget(wrapApp());
      await tester.pump(const Duration(milliseconds: 350));
      await tester.runAsync(
        () => _capturePng(
          tester,
          capKey,
          '$outDir/val_01_home_unified_pager_1920x1080.png',
        ),
      );

      // 2. 1920x1080 — Conversa aberta em Home com Emojis Coloridos Compostos + Seletor Compacto Telegram
      state.selectDirectMessage(state.savedMessagesThread);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byKey(const Key('emoji_picker_toggle_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(NixEmojiPicker), findsOneWidget);
      await tester.tap(find.text('Sorrisos'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.runAsync(
        () => _capturePng(
          tester,
          capKey,
          '$outDir/val_02_emojis_and_compact_picker_1920x1080.png',
        ),
      );

      // 3. 1366x768 — 32+ Grupos com Rolagem Horizontal & Canais
      tester.view.physicalSize = const Size(1366, 768);
      state.openSpacesArea();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.runAsync(
        () => _capturePng(
          tester,
          capKey,
          '$outDir/val_03_groups_32_horizontal_scroll_1366x768.png',
        ),
      );

      // 4. 1920x1080 — Library Unificada com Capa Real + Leitor CBZ Mangá RTL + Guia Kavita/Komga
      tester.view.physicalSize = const Size(1920, 1080);
      state.openLibraryArea();
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.runAsync(
        () => _capturePng(
          tester,
          capKey,
          '$outDir/val_04_library_unified_covers_1920x1080.png',
        ),
      );

      await tester.tap(find.byKey(const Key('library_read_btn_akira_manga_v1')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(NixEbookReaderDialog), findsOneWidget);
      await tester.runAsync(
        () => _capturePng(
          tester,
          capKey,
          '$outDir/val_05_cbz_manga_rtl_reader_1920x1080.png',
        ),
      );
      await tester.tap(find.byKey(const Key('reader_close_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      await tester.tap(find.byKey(const Key('library_kavita_komga_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.byType(KavitaKomgaIntegrationSheet), findsOneWidget);
      await tester.tap(find.byKey(const Key('kavita_komga_tab_guide')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      await tester.runAsync(
        () => _capturePng(
          tester,
          capKey,
          '$outDir/val_06_kavita_komga_guide_1920x1080.png',
        ),
      );
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // 5. 1024x768 — Settings Desktop em Duas Colunas + 8 Modos de Wallpaper + Economia de Recursos
      tester.view.physicalSize = const Size(1024, 768);
      state.updatePalette(NixPaletteType.violet);
      state.openSettingsArea();
      state.selectSettingsCategory(SettingsCategory.appearance);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.runAsync(
        () => _capturePng(
          tester,
          capKey,
          '$outDir/val_07_settings_8_wallpapers_1024x768.png',
        ),
      );

      // 6. 1366x768 — Torlink MovieBoxTUI Ficha de Obra & Streams
      tester.view.physicalSize = const Size(1366, 768);
      final dlCapKey = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: dlCapKey,
          child: ChangeNotifierProvider<NixState>.value(
            value: state,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: ThemeData.dark(useMaterial3: true),
              home: Scaffold(
                backgroundColor: const Color(0xFF090812),
                body: TorrentDownloadsStage(
                  database: torDb,
                  sourcesManager: IndexerSourcesManager(),
                  downloadController: dlCtrl,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      await tester.tap(find.text('Modo Local'));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pump(const Duration(milliseconds: 250));
      await tester.tap(find.text('Ficha & Streams'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(TorlinkMovieBoxSheet), findsOneWidget);
      await tester.runAsync(
        () => _capturePng(
          tester,
          dlCapKey,
          '$outDir/val_08_torlink_moviebox_sheet_1366x768.png',
        ),
      );
    });
  });
}
