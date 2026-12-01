import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nix_client/core/media/ebook_archive_inspector.dart';
import 'package:nix_client/core/media/kavita_komga_client.dart';
import 'package:nix_client/core/models/cultural_item.dart';
import 'package:nix_client/core/models/cultural_tracking.dart';
import 'package:nix_client/features/library/kavita_komga_sheet.dart';
import 'package:nix_client/features/library/library_view.dart';
import 'package:nix_client/features/library/nix_ebook_reader_dialog.dart';
import 'package:nix_client/features/profile/cultural_cover_art.dart';
import 'package:nix_client/state/nix_state.dart';
import 'package:provider/provider.dart';

/// Construtor mínimo de arquivo PKZIP armazenado (método 0) para testes reais de `.cbz` / `.epub`.
Uint8List _buildStoredZip(Map<String, Uint8List> files) {
  final localParts = BytesBuilder();
  final centralParts = BytesBuilder();
  int offset = 0;

  for (final entry in files.entries) {
    final nameBytes = utf8.encode(entry.key);
    final content = entry.value;

    // Local file header (30 bytes + name + data)
    final lh = ByteData(30);
    lh.setUint32(0, 0x04034b50, Endian.little);
    lh.setUint16(4, 20, Endian.little);
    lh.setUint16(8, 0, Endian.little); // stored
    lh.setUint32(18, content.length, Endian.little);
    lh.setUint32(22, content.length, Endian.little);
    lh.setUint16(26, nameBytes.length, Endian.little);

    localParts.add(lh.buffer.asUint8List());
    localParts.add(nameBytes);
    localParts.add(content);

    // Central directory header (46 bytes + name)
    final cd = ByteData(46);
    cd.setUint32(0, 0x02014b50, Endian.little);
    cd.setUint16(4, 20, Endian.little);
    cd.setUint16(6, 20, Endian.little);
    cd.setUint16(10, 0, Endian.little); // stored
    cd.setUint32(20, content.length, Endian.little);
    cd.setUint32(24, content.length, Endian.little);
    cd.setUint16(28, nameBytes.length, Endian.little);
    cd.setUint32(42, offset, Endian.little);

    centralParts.add(cd.buffer.asUint8List());
    centralParts.add(nameBytes);

    offset += 30 + nameBytes.length + content.length;
  }

  final cdBytes = centralParts.takeBytes();
  final eocd = ByteData(22);
  eocd.setUint32(0, 0x06054b50, Endian.little);
  eocd.setUint16(8, files.length, Endian.little);
  eocd.setUint16(10, files.length, Endian.little);
  eocd.setUint32(12, cdBytes.length, Endian.little);
  eocd.setUint32(16, offset, Endian.little);

  final full = BytesBuilder()
    ..add(localParts.takeBytes())
    ..add(cdBytes)
    ..add(eocd.buffer.asUint8List());
  return full.takeBytes();
}

/// PNG válido 1x1 roxo para páginas e capas reais de teste.
final Uint8List _validPng1x1 = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

void main() {
  group('Steps 08 & 09: Unified Library, CBZ/EPUB Inspector, RTL Reader & Kavita/Komga APIs', () {
    test('EbookArchiveInspector extracts ComicInfo.xml, cover image and pages from real .cbz', () async {
      final tmp = await Directory.systemTemp.createTemp('nix_cbz_test_');
      addTearDown(() async {
        if (tmp.existsSync()) await tmp.delete(recursive: true);
      });

      final comicXml = utf8.encode('''<?xml version="1.0" encoding="utf-8"?>
<ComicInfo>
  <Series>Akira</Series>
  <Volume>1</Volume>
  <Count>6</Count>
  <Writer>Katsuhiro Otomo</Writer>
  <Year>1982</Year>
  <Summary>Neo-Tokyo 2019 cyberpunk classic.</Summary>
  <Genre>Cyberpunk, Sci-Fi</Genre>
  <Manga>YesAndRightToLeft</Manga>
</ComicInfo>''');

      final cbzBytes = _buildStoredZip({
        'ComicInfo.xml': Uint8List.fromList(comicXml),
        '001_cover.png': _validPng1x1,
        '002.png': _validPng1x1,
        '003.png': _validPng1x1,
      });

      final cbzFile = File('${tmp.path}/Akira_v01.cbz');
      await cbzFile.writeAsBytes(cbzBytes, flush: true);

      final meta = await EbookArchiveInspector.inspectLocalFile(
        filePath: cbzFile.path,
        itemId: 'test_akira_cbz',
      );
      expect(meta.title, 'Akira Vol. 1');
      expect(meta.creator, 'Katsuhiro Otomo');
      expect(meta.releaseYear, 1982);
      expect(meta.volumeNumber, 1);
      expect(meta.totalVolumes, 6);
      expect(meta.pageOrChapterCount, 3);
      expect(meta.readingDirection, 'rtl');
      expect(meta.cachedCoverPath, isNotNull);
      expect(File(meta.cachedCoverPath!).existsSync(), isTrue);

      final pages = await EbookArchiveInspector.extractCbzPages(cbzFile.path);
      expect(pages.length, 3);
    });

    test('KavitaKomgaManager authenticates, scans and syncs series/covers from real HTTP Kavita & Komga servers', () async {
      final prevOverrides = HttpOverrides.current;
      HttpOverrides.global = null;
      bool scanCalled = false;
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() async {
        HttpOverrides.global = prevOverrides;
        await server.close(force: true);
      });

      server.listen((HttpRequest req) async {
        final path = req.uri.path;
        // Kavita endpoints
        if (path == '/api/Plugin/authenticate') {
          if (req.uri.queryParameters['apiKey'] != 'valid-kavita-key') {
            req.response.statusCode = 401;
            await req.response.close();
            return;
          }
          req.response.headers.contentType = ContentType.json;
          req.response.write(jsonEncode({'token': 'jwt_test_token_123'}));
          await req.response.close();
          return;
        }
        if (path == '/api/Library/libraries') {
          req.response.headers.contentType = ContentType.json;
          req.response.write(jsonEncode([
            {'id': 1, 'name': 'Mangás Soberanos', 'type': 0},
          ]));
          await req.response.close();
          return;
        }
        if (path == '/api/Library/scan') {
          scanCalled = true;
          req.response.statusCode = 200;
          await req.response.close();
          return;
        }
        if (path == '/api/Series/v2') {
          req.response.headers.contentType = ContentType.json;
          req.response.write(jsonEncode([
            {
              'id': 42,
              'libraryId': 1,
              'name': 'Ghost in the Shell',
              'originalName': '攻殻機動隊',
              'summary': 'Major Motoko Kusanagi Section 9.',
              'pages': 12,
              'pagesRead': 4,
              'format': 1,
            },
          ]));
          await req.response.close();
          return;
        }
        if (path == '/api/Image/series-cover') {
          req.response.headers.contentType = ContentType('image', 'png');
          req.response.add(_validPng1x1);
          await req.response.close();
          return;
        }

        // Komga endpoints
        if (path == '/api/v1/libraries') {
          if (req.headers.value('X-API-Key') != 'valid-komga-key') {
            req.response.statusCode = 401;
            await req.response.close();
            return;
          }
          req.response.headers.contentType = ContentType.json;
          req.response.write(jsonEncode([
            {'id': 'lib_komga_1', 'name': 'HQs & Livros'},
          ]));
          await req.response.close();
          return;
        }
        if (path == '/api/v1/series') {
          req.response.headers.contentType = ContentType.json;
          req.response.write(jsonEncode({
            'content': [
              {
                'id': 'ser_komga_99',
                'libraryId': 'lib_komga_1',
                'booksCount': 10,
                'booksReadCount': 10,
                'metadata': {
                  'title': 'Blame!',
                  'publisher': 'Kodansha',
                  'summary': 'Megastructure exploration.',
                  'genres': ['Manga', 'Sci-Fi'],
                  'readingDirection': 'RIGHT_TO_LEFT',
                },
                'booksMetadata': {
                  'authors': [
                    {'name': 'Tsutomu Nihei'},
                  ],
                },
              },
            ],
          }));
          await req.response.close();
          return;
        }
        if (path.endsWith('/thumbnail')) {
          req.response.headers.contentType = ContentType('image', 'png');
          req.response.add(_validPng1x1);
          await req.response.close();
          return;
        }

        req.response.statusCode = 404;
        await req.response.close();
      });

      final baseUrl = 'http://127.0.0.1:${server.port}';
      final mgr = KavitaKomgaManager.instance;

      // 1. Falha honesta com API key incorreta
      await mgr.saveProfile(
        BookServerProfile(
          kind: BookServerKind.kavita,
          baseUrl: baseUrl,
          apiKey: 'wrong-key',
        ),
      );
      final badOk = await mgr.testConnectionAndLoadLibraries(BookServerKind.kavita);
      expect(badOk, isFalse);
      expect(mgr.statusFor(BookServerKind.kavita), BookServerConnectionStatus.error);

      // 2. Sucesso Kavita + Scan + Sync
      await mgr.saveProfile(
        BookServerProfile(
          kind: BookServerKind.kavita,
          baseUrl: baseUrl,
          apiKey: 'valid-kavita-key',
        ),
      );
      final kavitaOk = await mgr.testConnectionAndLoadLibraries(BookServerKind.kavita);
      expect(kavitaOk, isTrue);
      expect(mgr.statusFor(BookServerKind.kavita), BookServerConnectionStatus.connected);
      expect(mgr.librariesFor(BookServerKind.kavita).single.name, 'Mangás Soberanos');

      final scanOk = await mgr.triggerServerLibraryScan(BookServerKind.kavita, libraryId: '1');
      expect(scanOk, isTrue);
      expect(scanCalled, isTrue);

      final kavitaItems = await mgr.syncLibrarySeries(BookServerKind.kavita);
      expect(kavitaItems.single.title, 'Ghost in the Shell');
      expect(kavitaItems.single.localImagePath, isNotNull);

      // 3. Sucesso Komga + Sync
      await mgr.saveProfile(
        BookServerProfile(
          kind: BookServerKind.komga,
          baseUrl: baseUrl,
          apiKey: 'valid-komga-key',
        ),
      );
      final komgaOk = await mgr.testConnectionAndLoadLibraries(BookServerKind.komga);
      expect(komgaOk, isTrue);
      final komgaItems = await mgr.syncLibrarySeries(BookServerKind.komga);
      expect(komgaItems.single.title, 'Blame!');
      expect(komgaItems.single.creator, 'Tsutomu Nihei');
      expect(komgaItems.single.tracking.stage, CulturalStage.finished);
    });

    testWidgets('NixLibraryView shares unified Acervo with Media, renders CulturalCoverArt, opens RTL CBZ reader and 7-section Kavita/Komga guide', (tester) async {
      tester.view.physicalSize = const Size(1366, 768);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      late NixState nixState;
      late Directory tmpDir;
      late File cbzFile;

      await tester.runAsync(() async {
        nixState = NixState();
        tmpDir = await Directory.systemTemp.createTemp('nix_lib_reader_test_');
        final cbzBytes = _buildStoredZip({
          '001.png': _validPng1x1,
          '002.png': _validPng1x1,
        });
        cbzFile = File('${tmpDir.path}/Naruto_v01.cbz');
        await cbzFile.writeAsBytes(cbzBytes, flush: true);

        nixState.addCulturalItem(
          CulturalItem(
            id: 'manga_naruto_1',
            title: 'NARUTO',
            creator: 'Masashi Kishimoto',
            creatorOrYear: 'Masashi Kishimoto · 1999',
            category: CulturalCategory.manga,
            monogram: 'NA',
            format: 'cbz',
            readingDirection: 'rtl',
            externalIds: {'local_file_path': cbzFile.path},
            tracking: const CulturalTracking(
              stage: CulturalStage.active,
              current: 1,
              total: 2,
            ),
          ),
        );
      });

      addTearDown(() async {
        await tester.runAsync(() async {
          nixState.dispose();
          if (tmpDir.existsSync()) await tmpDir.delete(recursive: true);
        });
      });

      await tester.pumpWidget(
        ChangeNotifierProvider<NixState>.value(
          value: nixState,
          child: const MaterialApp(home: Scaffold(body: NixLibraryView())),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      // Verifica renderização unificada com CulturalCoverArt
      expect(find.byKey(const Key('library_card_manga_naruto_1')), findsOneWidget);
      expect(find.byType(CulturalCoverArt), findsWidgets);

      // Abre leitor CBZ embutido
      await tester.tap(find.byKey(const Key('library_read_btn_manga_naruto_1')));
      await tester.pump();
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byType(NixEbookReaderDialog), findsOneWidget);
      expect(find.text('Mangá (RTL ←)'), findsOneWidget);
      expect(find.text('Pág. 1 / 2'), findsOneWidget);

      // Avança página e verifica persistência no NixState
      await tester.tap(find.byKey(const Key('reader_next_btn')));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Pág. 2 / 2'), findsOneWidget);
      final persisted = nixState.userProfile.culturalItems
          .firstWhere((i) => i.id == 'manga_naruto_1');
      expect(persisted.tracking.current, 2);
      expect(persisted.tracking.stage, CulturalStage.finished);

      // Alterna RTL -> LTR
      await tester.tap(find.byKey(const Key('reader_toggle_rtl_btn')));
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.text('Ocidental (LTR →)'), findsOneWidget);

      // Fecha leitor e abre ficha Kavita & Komga com as 7 seções educativas
      await tester.tap(find.byKey(const Key('reader_close_btn')));
      await tester.pump(const Duration(milliseconds: 200));

      await tester.tap(find.byKey(const Key('library_kavita_komga_btn')));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.byType(KavitaKomgaIntegrationSheet), findsOneWidget);

      await tester.tap(find.byKey(const Key('kavita_komga_tab_guide')));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('1. O que é Kavita e Komga'), findsOneWidget);
      expect(find.text('2. Como instalar localmente'), findsOneWidget);
    });
  });
}
