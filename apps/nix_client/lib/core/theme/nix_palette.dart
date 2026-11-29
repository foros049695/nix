import 'package:flutter/material.dart';

/// Modos oficiais de tema e superfície do Projeto Nix (V4).
enum NixThemeMode {
  darkYellow,  // Grafite e violeta. Identificador mantido para preferências existentes.
  lightYellow, // Tema 2: #FFFFFF bg, #F6F7F9 surface, #E9EBEF elevated, #FFC928 accent
  amoled,      // Variação AMOLED Puro: #000000 bg, #0A0A0E surface, #14141A elevated
  system,      // Segue o brilho do sistema operacional (Light Yellow / Dark Yellow)
}

/// Paletas de cor de destaque personalizáveis.
enum NixPaletteType {
  yellow,   // Padrão V4: Amarelo Nix (#FFC928)
  original, // Prata / Monocromático
  violet,   // Violeta profundo
  terminal, // Verde LCD sobre superfícies roxas
  blue,     // Azul ciber / Sky
  crimson,  // Carmesim / Red
  amber,    // Âmbar tático
  rose,     // Rosa suave
  custom,   // Personalizado livre
}

/// Esquema completo de superfícies e tipografia para o modo ativo.
@immutable
class NixSurfaceScheme {
  final Brightness brightness;
  final String label;
  final Color background;
  final Color surfaceDock;
  final Color surfaceSidebar;
  final Color surfaceCard;
  final Color surfaceCardHover;
  final Color surfaceElevated;
  final Color surfaceElevatedHigh;
  final Color surfaceActive;
  final Color surfaceInput;
  final Color surfaceBorder;
  final Color surfaceBorderStrong;
  final Color surfaceDivider;
  final Color messageReceived;
  final Color messageSent;
  final Color messageHighlight;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color textDim;
  final Color textDisabled;
  final Color iconPrimary;
  final Color iconSecondary;
  final Color iconMuted;

  const NixSurfaceScheme({
    required this.brightness,
    required this.label,
    required this.background,
    required this.surfaceDock,
    required this.surfaceSidebar,
    required this.surfaceCard,
    required this.surfaceCardHover,
    required this.surfaceElevated,
    required this.surfaceElevatedHigh,
    required this.surfaceActive,
    required this.surfaceInput,
    required this.surfaceBorder,
    required this.surfaceBorderStrong,
    required this.surfaceDivider,
    required this.messageReceived,
    required this.messageSent,
    required this.messageHighlight,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.textDim,
    required this.textDisabled,
    required this.iconPrimary,
    required this.iconSecondary,
    required this.iconMuted,
  });

  bool get isLight => brightness == Brightness.light;

  /// Superfícies escuras de grafite e violeta (Nix Violet Next Generation).
  static const NixSurfaceScheme darkYellow = NixSurfaceScheme(
    brightness: Brightness.dark,
    label: 'Nix Violet',
    background: Color(0xFF09070F),
    surfaceDock: Color(0xFF13101C),
    surfaceSidebar: Color(0xFF13101C),
    surfaceCard: Color(0xFF1D1628),
    surfaceCardHover: Color(0xFF281E38),
    surfaceElevated: Color(0xFF1D1628),
    surfaceElevatedHigh: Color(0xFF281E38),
    surfaceActive: Color(0xFF322346),
    surfaceInput: Color(0xFF13101C),
    surfaceBorder: Color(0xFF443158),
    surfaceBorderStrong: Color(0xFF675682),
    surfaceDivider: Color(0x33443158),
    messageReceived: Color(0xFF1D1628),
    messageSent: Color(0xFF281E38),
    messageHighlight: Color(0xFF443158),
    textPrimary: Color(0xFFF0EBF7),
    textSecondary: Color(0xFFDBD0E9),
    textMuted: Color(0xFF91879F),
    textDim: Color(0xFF756A85),
    textDisabled: Color(0x45B7BAC4),
    iconPrimary: Color(0xFFF0EBF7),
    iconSecondary: Color(0xFFDBD0E9),
    iconMuted: Color(0xFF91879F),
  );

  /// Tema 2 — Nix Light Yellow (Especificação V4 Oficial)
  static const NixSurfaceScheme lightYellow = NixSurfaceScheme(
    brightness: Brightness.light,
    label: 'Nix Light Yellow',
    background: Color(0xFFFFFFFF),
    surfaceDock: Color(0xFFE9EBEF),
    surfaceSidebar: Color(0xFFF6F7F9),
    surfaceCard: Color(0xFFF6F7F9),
    surfaceCardHover: Color(0xFFE9EBEF),
    surfaceElevated: Color(0xFFE9EBEF),
    surfaceElevatedHigh: Color(0xFFDCDFE5),
    surfaceActive: Color(0xFFE9EBEF),
    surfaceInput: Color(0xFFF6F7F9),
    surfaceBorder: Color(0x1F17191E),
    surfaceBorderStrong: Color(0x3317191E),
    surfaceDivider: Color(0x1617191E),
    messageReceived: Color(0xFFF6F7F9),
    messageSent: Color(0xFFE9EBEF),
    messageHighlight: Color(0xFFFFF4CC),
    textPrimary: Color(0xFF17191E),
    textSecondary: Color(0xFF4D515A),
    textMuted: Color(0xFF525761),
    textDim: Color(0xFF555965),
    textDisabled: Color(0x5560646C),
    iconPrimary: Color(0xFF17191E),
    iconSecondary: Color(0xFF4D515A),
    iconMuted: Color(0xFF555965),
  );

  /// Variação AMOLED Puro (#000000)
  static const NixSurfaceScheme amoled = NixSurfaceScheme(
    brightness: Brightness.dark,
    label: 'Nix AMOLED',
    background: Color(0xFF000000),
    surfaceDock: Color(0xFF050507),
    surfaceSidebar: Color(0xFF0A0A0E),
    surfaceCard: Color(0xFF101014),
    surfaceCardHover: Color(0xFF1C1C24),
    surfaceElevated: Color(0xFF19191F),
    surfaceElevatedHigh: Color(0xFF22222A),
    surfaceActive: Color(0xFF24242E),
    surfaceInput: Color(0xFF0D0D11),
    surfaceBorder: Color(0x1FFFFFFF),
    surfaceBorderStrong: Color(0x33FFFFFF),
    surfaceDivider: Color(0x14FFFFFF),
    messageReceived: Color(0xFF101015),
    messageSent: Color(0xFF1C1C24),
    messageHighlight: Color(0xFF282833),
    textPrimary: Color(0xFFFFFFFF),
    textSecondary: Color(0xFFB7BAC4),
    textMuted: Color(0xFFADADBE),
    textDim: Color(0xFF9999AD),
    textDisabled: Color(0x38FFFFFF),
    iconPrimary: Color(0xFFFFFFFF),
    iconSecondary: Color(0xFFB7BAC4),
    iconMuted: Color(0xFFA4A4B3),
  );

  static NixSurfaceScheme resolve(NixThemeMode mode, [Brightness systemBrightness = Brightness.dark]) {
    switch (mode) {
      case NixThemeMode.darkYellow:
        return darkYellow;
      case NixThemeMode.lightYellow:
        return lightYellow;
      case NixThemeMode.amoled:
        return amoled;
      case NixThemeMode.system:
        return systemBrightness == Brightness.light ? lightYellow : darkYellow;
    }
  }
}

class NixPalette {
  final NixPaletteType type;
  final String name;
  final Color primaryAccent;
  final Color secondaryAccent;
  final Color subtleAccent;
  final Color glowColor;

  const NixPalette({
    required this.type,
    required this.name,
    required this.primaryAccent,
    required this.secondaryAccent,
    required this.subtleAccent,
    required this.glowColor,
  });

  /// Padrão Oficial V4: Amarelo Nix (#FFC928)
  static const NixPalette yellow = NixPalette(
    type: NixPaletteType.yellow,
    name: 'Nix Yellow',
    primaryAccent: Color(0xFFFFC928),
    secondaryAccent: Color(0xFFFFD859),
    subtleAccent: Color(0xFFD9A300),
    glowColor: Color(0x38FFC928),
  );

  static const NixPalette original = NixPalette(
    type: NixPaletteType.original,
    name: 'Nix Platinum',
    primaryAccent: Color(0xFFFFFFFF),
    secondaryAccent: Color(0xFFE5E7EB),
    subtleAccent: Color(0xFF9CA3AF),
    glowColor: Color(0x33FFFFFF),
  );

  static const NixPalette violet = NixPalette(
    type: NixPaletteType.violet,
    name: 'Nix Violet',
    primaryAccent: Color(0xFFA786F5),
    secondaryAccent: Color(0xFFC5AAFF),
    subtleAccent: Color(0xFF8B5CF6),
    glowColor: Color(0x38A786F5),
  );

  static const NixPalette terminal = NixPalette(
    type: NixPaletteType.terminal,
    name: 'Nix CRT Green',
    primaryAccent: Color(0xFF79D8A4),
    secondaryAccent: Color(0xFF69E6AF),
    subtleAccent: Color(0xFF46AE80),
    glowColor: Color(0x3879D8A4),
  );

  static const NixPalette blue = NixPalette(
    type: NixPaletteType.blue,
    name: 'Nix Blue',
    primaryAccent: Color(0xFF0EA5E9),
    secondaryAccent: Color(0xFF38BDF8),
    subtleAccent: Color(0xFF0284C7),
    glowColor: Color(0x330EA5E9),
  );

  static const NixPalette crimson = NixPalette(
    type: NixPaletteType.crimson,
    name: 'Nix Crimson',
    primaryAccent: Color(0xFFF16A73),
    secondaryAccent: Color(0xFFF87171),
    subtleAccent: Color(0xFFDC2626),
    glowColor: Color(0x33F16A73),
  );

  static const NixPalette amber = NixPalette(
    type: NixPaletteType.amber,
    name: 'Nix Amber',
    primaryAccent: Color(0xFFEAC16A),
    secondaryAccent: Color(0xFFFBBF24),
    subtleAccent: Color(0xFFD97706),
    glowColor: Color(0x33EAC16A),
  );

  static const NixPalette rose = NixPalette(
    type: NixPaletteType.rose,
    name: 'Nix Rose',
    primaryAccent: Color(0xFFF43F5E),
    secondaryAccent: Color(0xFFFB7185),
    subtleAccent: Color(0xFFE11D48),
    glowColor: Color(0x33F43F5E),
  );

  static NixPalette fromType(NixPaletteType type, [Color? customColor]) {
    switch (type) {
      case NixPaletteType.yellow:
        return yellow;
      case NixPaletteType.original:
        return original;
      case NixPaletteType.violet:
        return violet;
      case NixPaletteType.terminal:
        return terminal;
      case NixPaletteType.blue:
        return blue;
      case NixPaletteType.crimson:
        return crimson;
      case NixPaletteType.amber:
        return amber;
      case NixPaletteType.rose:
        return rose;
      case NixPaletteType.custom:
        final c = (customColor ?? const Color(0xFFFFC928)).withAlpha(255);
        return NixPalette(
          type: NixPaletteType.custom,
          name: 'Personalizado',
          primaryAccent: c,
          secondaryAccent: Color.lerp(c, Colors.white, 0.3) ?? c,
          subtleAccent: Color.lerp(c, Colors.black, 0.3) ?? c,
          glowColor: c.withValues(alpha: 0.25),
        );
    }
  }

  static double contrastRatio(Color foreground, Color background) {
    final a = foreground.computeLuminance() + 0.05;
    final b = background.computeLuminance() + 0.05;
    return a > b ? a / b : b / a;
  }

  static Color foregroundOn(Color background) =>
      contrastRatio(Colors.black, background) >=
              contrastRatio(Colors.white, background)
          ? Colors.black
          : Colors.white;

  Color get onAccentColor => foregroundOn(primaryAccent);

  /// Ajusta a cor de destaque para preservar a leitura nas superfícies ativas.
  Color readableAccentOn(NixSurfaceScheme scheme) {
    final surface = scheme.surfaceElevatedHigh;
    if (contrastRatio(primaryAccent, surface) >= 4.5) return primaryAccent;

    var low = 0.0;
    var high = 1.0;
    for (var step = 0; step < 10; step++) {
      final middle = (low + high) / 2;
      final candidate = Color.lerp(primaryAccent, scheme.textPrimary, middle)!;
      if (contrastRatio(candidate, surface) >= 4.5) {
        high = middle;
      } else {
        low = middle;
      }
    }
    return Color.lerp(primaryAccent, scheme.textPrimary, high)!;
  }

  static const List<NixPalette> standardPalettes = [
    yellow,
    original,
    violet,
    terminal,
    blue,
    crimson,
    amber,
    rose,
  ];
}
