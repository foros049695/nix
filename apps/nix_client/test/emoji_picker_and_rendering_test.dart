import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nix_client/core/theme/nix_emoji_text.dart';
import 'package:nix_client/features/emoji/nix_emoji_picker.dart';

void main() {
  group('Emoji rendering, ZWJ, flags, skin tones & persistence', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('nix_emoji_test_');
      NixEmojiPrefs.pathResolver = () => '${tempDir.path}/emoji_prefs.json';
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('splitEmojiSpans preserves exact UTF-16 code units for ZWJ, flags, VS16, and skin tones', () {
      const sample =
          'Olá 😀! Família 👨‍👩‍👧‍👦, Brasil 🇧🇷, coração ❤️, sorriso ☺️, escudo 🛡️ e joinha 👍🏽!';
      final spans = splitEmojiSpans(sample, const TextStyle(fontSize: 14));
      final reconstructed = spans.map((s) => s.text ?? '').join();
      expect(reconstructed, equals(sample));
      expect(reconstructed.length, equals(sample.length));

      // Garante que emojis recebem explicitamente a família NixEmoji
      final emojiSpans = spans.where((s) => s.style?.fontFamily == 'NixEmoji').toList();
      expect(emojiSpans.length, greaterThanOrEqualTo(7));
    });

    test('applySkinTone applies Fitzpatrick modifiers to gestures and ZWJ professions', () {
      expect(applySkinTone('👍', 0), equals('👍'));
      expect(applySkinTone('👍', 3), equals('👍🏽'));
      expect(applySkinTone('🧑‍💻', 4), equals('🧑🏾‍💻'));
      // Bandeiras e símbolos não sofrem alteração
      expect(applySkinTone('🇧🇷', 3), equals('🇧🇷'));
      expect(applySkinTone('🔥', 5), equals('🔥'));
    });

    test('NixEmojiPrefs persists recents, favorites and skinTone to disk across reload', () async {
      final prefs = NixEmojiPrefs.instance;
      await prefs.reload();
      await prefs.setSkinTone(2);
      await prefs.recordUse('🇧🇷');
      await prefs.recordUse('👨‍👩‍👧‍👦');
      await prefs.toggleFavorite('❤️‍🔥');

      final file = File('${tempDir.path}/emoji_prefs.json');
      expect(await file.exists(), isTrue);
      final raw = await file.readAsString();
      expect(raw, contains('🇧🇷'));
      expect(raw, contains('👨‍👩‍👧‍👦'));
      expect(raw, contains('❤️‍🔥'));

      await prefs.reload();
      expect(prefs.skinTone, equals(2));
      expect(prefs.recents.first, equals('👨‍👩‍👧‍👦'));
      expect(prefs.isFavorite('❤️‍🔥'), isTrue);
    });

    testWidgets('NixEmojiPicker renders compact grid, searches pt/en and selects emoji', (tester) async {
      String? picked;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 380,
              height: 320,
              child: NixEmojiPicker(
                title: 'Emojis',
                showQuickRow: true,
                onSelected: (e) => picked = e,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('emoji_search_input')), 'brasil');
      await tester.pumpAndSettle();

      expect(find.text('🇧🇷'), findsOneWidget);
      await tester.tap(find.text('🇧🇷'));
      await tester.pumpAndSettle();
      expect(picked, equals('🇧🇷'));
    });
  });
}
