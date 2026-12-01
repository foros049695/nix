import 'package:flutter/material.dart';

/// Fontes de fallback globais do NIX para cobertura completa Unicode Color Emoji + CJK.
const List<String> nixGlobalFontFallback = <String>[
  'NixEmoji',
  'Noto Color Emoji',
  'NixJapanese',
];

const String nixSansFont = 'NixSans';
const String nixMonoFont = 'NixMono';

/// Verifica se um cluster de grafemas Unicode representa um emoji (incluindo
/// sequências ZWJ, bandeiras regionais, modificadores Fitzpatrick e VS16).
bool isEmojiGrapheme(String cluster) {
  if (cluster.isEmpty) return false;
  // Sequências com VS16 (U+FE0F), ZWJ (U+200D) ou Keycap (U+20E3)
  if (cluster.contains('\uFE0F') ||
      cluster.contains('\u200D') ||
      cluster.contains('\u20E3')) {
    return true;
  }
  for (final rune in cluster.runes) {
    // Suplementares pictográficos, emoticons, transporte, símbolos, bandeiras e tons de pele
    if ((rune >= 0x1F000 && rune <= 0x1FAFF) ||
        (rune >= 0x2600 && rune <= 0x27BF) ||
        (rune >= 0x2300 && rune <= 0x23FF) ||
        (rune >= 0x2B50 && rune <= 0x2B55) ||
        rune == 0x203C ||
        rune == 0x2049 ||
        rune == 0x3030 ||
        rune == 0x303D ||
        rune == 0x3297 ||
        rune == 0x3299) {
      return true;
    }
  }
  return false;
}

/// Segmenta [text] em [TextSpan]s preservando 100% os offsets UTF-16 originais,
/// aplicando `fontFamily: 'NixEmoji'` diretamente aos clusters de emoji para evitar
/// glifos monocromáticos de fontes do sistema no Linux Desktop.
List<TextSpan> splitEmojiSpans(String text, TextStyle? baseStyle) {
  if (text.isEmpty) return <TextSpan>[TextSpan(text: '', style: baseStyle)];

  // Caminho rápido O(N) sem alocação para strings puramente ASCII / Latinas (< U+2000)
  var hasCandidate = false;
  for (var i = 0; i < text.length; i++) {
    if (text.codeUnitAt(i) >= 0x2000) {
      hasCandidate = true;
      break;
    }
  }
  if (!hasCandidate) {
    return <TextSpan>[TextSpan(text: text, style: baseStyle)];
  }

  final emojiStyle = (baseStyle ?? const TextStyle()).copyWith(
    fontFamily: 'NixEmoji',
    fontFamilyFallback: nixGlobalFontFallback,
  );
  final normalStyle = baseStyle?.copyWith(
    fontFamilyFallback: baseStyle.fontFamilyFallback ?? nixGlobalFontFallback,
  );

  final spans = <TextSpan>[];
  final buffer = StringBuffer();
  bool? currentIsEmoji;

  for (final cluster in text.characters) {
    final emoji = isEmojiGrapheme(cluster);
    if (currentIsEmoji != null && currentIsEmoji != emoji) {
      spans.add(TextSpan(
        text: buffer.toString(),
        style: currentIsEmoji ? emojiStyle : normalStyle,
      ));
      buffer.clear();
    }
    currentIsEmoji = emoji;
    buffer.write(cluster);
  }
  if (buffer.isNotEmpty && currentIsEmoji != null) {
    spans.add(TextSpan(
      text: buffer.toString(),
      style: currentIsEmoji ? emojiStyle : normalStyle,
    ));
  }
  return spans;
}

/// Widget leve substituto de [Text] que garante renderização colorida de emojis
/// em prévias de conversas, cabeçalhos, notificações e listas.
class EmojiText extends StatelessWidget {
  final String text;
  final TextStyle? style;
  final int? maxLines;
  final TextOverflow? overflow;
  final TextAlign? textAlign;
  final bool softWrap;

  const EmojiText(
    this.text, {
    super.key,
    this.style,
    this.maxLines,
    this.overflow,
    this.textAlign,
    this.softWrap = true,
  });

  @override
  Widget build(BuildContext context) {
    final effective = DefaultTextStyle.of(context).style.merge(style);
    final spans = splitEmojiSpans(text, effective);
    if (spans.length == 1) {
      return Text(
        text,
        style: spans.first.style,
        maxLines: maxLines,
        overflow: overflow,
        textAlign: textAlign,
        softWrap: softWrap,
      );
    }
    return Text.rich(
      TextSpan(children: spans),
      maxLines: maxLines,
      overflow: overflow ?? (maxLines != null ? TextOverflow.ellipsis : TextOverflow.clip),
      textAlign: textAlign,
      softWrap: softWrap,
    );
  }
}
