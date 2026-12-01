import 'workspace_banner.dart';

/// Os 8 modos oficiais de fundo da interface do NIX (Seção 10).
enum NixWallpaperEffectMode {
  amoledNone('amoledNone', 'AMOLED Puro (Sem Animação)'),
  matrixRain('matrixRain', 'Matrix Rain'),
  crtScanlines('crtScanlines', 'CRT / Scanlines'),
  cyberGrid('cyberGrid', 'CyberGrid'),
  starfield('starfield', 'Starfield'),
  staticNoise('staticNoise', 'Static Noise'),
  pixelRain('pixelRain', 'Pixel Rain'),
  customStatic('customStatic', 'Wallpaper Estático Personalizado');

  final String slug;
  final String label;
  const NixWallpaperEffectMode(this.slug, this.label);

  bool get isProceduralAnimated =>
      this != NixWallpaperEffectMode.amoledNone &&
      this != NixWallpaperEffectMode.customStatic;

  static NixWallpaperEffectMode fromRaw(Object? raw, {bool hasImage = false}) {
    if (raw is String) {
      for (final m in NixWallpaperEffectMode.values) {
        if (m.slug == raw || m.name == raw) return m;
      }
    }
    return hasImage
        ? NixWallpaperEffectMode.customStatic
        : NixWallpaperEffectMode.amoledNone;
  }
}

class InterfaceWallpaper {
  const InterfaceWallpaper({
    this.image,
    this.opacity = .26,
    this.shade = 0,
    this.blur = 0,
    this.animated = false,
    this.translucentPanels = true,
    this.panelOpacity = .28,
    this.effectMode = NixWallpaperEffectMode.amoledNone,
    this.fpsCap = 24,
    this.effectIntensity = 0.55,
    this.effectSpeed = 1.0,
    this.effectDensity = 0.55,
    this.pauseWhenUnfocused = true,
  });

  final WorkspaceBanner? image;
  final double opacity;
  final double shade;
  final double blur;
  final bool animated;
  final bool translucentPanels;
  final double panelOpacity;
  final NixWallpaperEffectMode effectMode;
  final int fpsCap; // 15, 24, 30, 60
  final double effectIntensity; // 0.1..1.0
  final double effectSpeed; // 0.2..2.0
  final double effectDensity; // 0.2..1.0
  final bool pauseWhenUnfocused;

  static InterfaceWallpaper fromJson(Object? value) {
    if (value is! Map) return const InterfaceWallpaper();
    double number(String key, double fallback, double min, double max) {
      final raw = value[key];
      return raw is num && raw.isFinite
          ? raw.clamp(min, max).toDouble()
          : fallback;
    }

    final img = WorkspaceBanner.fromJson(value['image']);
    final rawFps = value['fpsCap'];
    final fps = rawFps is int ? rawFps.clamp(10, 60) : 24;

    return InterfaceWallpaper(
      image: img,
      opacity: number('opacity', .26, 0, .85),
      shade: number('shade', 0, 0, .85),
      blur: number('blur', 0, 0, 12),
      animated: value['animated'] == true,
      translucentPanels: value['translucentPanels'] != false,
      panelOpacity: number('panelOpacity', .28, .05, .95),
      effectMode: NixWallpaperEffectMode.fromRaw(
        value['effectMode'],
        hasImage: img != null,
      ),
      fpsCap: fps,
      effectIntensity: number('effectIntensity', 0.55, 0.1, 1.0),
      effectSpeed: number('effectSpeed', 1.0, 0.2, 2.0),
      effectDensity: number('effectDensity', 0.55, 0.2, 1.0),
      pauseWhenUnfocused: value['pauseWhenUnfocused'] != false,
    );
  }

  Map<String, Object?> toJson() => {
        'image': image?.toJson(),
        'opacity': opacity,
        'shade': shade,
        'blur': blur,
        'animated': animated,
        'translucentPanels': translucentPanels,
        'panelOpacity': panelOpacity,
        'effectMode': effectMode.slug,
        'fpsCap': fpsCap,
        'effectIntensity': effectIntensity,
        'effectSpeed': effectSpeed,
        'effectDensity': effectDensity,
        'pauseWhenUnfocused': pauseWhenUnfocused,
      };

  InterfaceWallpaper copyWith({
    WorkspaceBanner? image,
    bool clearImage = false,
    double? opacity,
    double? shade,
    double? blur,
    bool? animated,
    bool? translucentPanels,
    double? panelOpacity,
    NixWallpaperEffectMode? effectMode,
    int? fpsCap,
    double? effectIntensity,
    double? effectSpeed,
    double? effectDensity,
    bool? pauseWhenUnfocused,
  }) =>
      InterfaceWallpaper(
        image: clearImage ? null : (image ?? this.image),
        opacity: opacity ?? this.opacity,
        shade: shade ?? this.shade,
        blur: blur ?? this.blur,
        animated: animated ?? this.animated,
        translucentPanels: translucentPanels ?? this.translucentPanels,
        panelOpacity: panelOpacity ?? this.panelOpacity,
        effectMode: effectMode ?? this.effectMode,
        fpsCap: fpsCap ?? this.fpsCap,
        effectIntensity: effectIntensity ?? this.effectIntensity,
        effectSpeed: effectSpeed ?? this.effectSpeed,
        effectDensity: effectDensity ?? this.effectDensity,
        pauseWhenUnfocused: pauseWhenUnfocused ?? this.pauseWhenUnfocused,
      );
}
