import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/models/interface_wallpaper.dart';
import '../../core/theme.dart';
import '../../core/theme/nix_colors.dart';
import 'nix_wallpaper_effects.dart';

class InterfaceWallpaperLayer extends StatefulWidget {
  const InterfaceWallpaperLayer({
    super.key,
    required this.wallpaper,
    required this.reducedMotion,
    this.resourceSaverMode = false,
    required this.child,
  });

  final InterfaceWallpaper wallpaper;
  final bool reducedMotion;
  final bool resourceSaverMode;
  final Widget child;

  static bool visibleOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_WallpaperScope>()?.visible ??
      false;

  static bool translucentPanelsOf(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_WallpaperScope>();
    return scope?.wallpaper.translucentPanels ?? true;
  }

  static double panelOpacityOf(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_WallpaperScope>();
    return (scope?.wallpaper.panelOpacity ?? 0.28).clamp(0.05, 0.95);
  }

  static bool resourceSaverOf(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<_WallpaperScope>()
          ?.resourceSaverMode ??
      false;

  @override
  State<InterfaceWallpaperLayer> createState() =>
      _InterfaceWallpaperLayerState();
}

class _InterfaceWallpaperLayerState extends State<InterfaceWallpaperLayer>
    with WidgetsBindingObserver {
  bool get _foreground {
    final state = WidgetsBinding.instance.lifecycleState;
    return state == null || state == AppLifecycleState.resumed;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => setState(() {});

  @override
  Widget build(BuildContext context) {
    final wallpaper = widget.wallpaper;
    final mode = wallpaper.effectMode;
    final banner = wallpaper.image;

    final showCustomImage =
        mode == NixWallpaperEffectMode.customStatic &&
        banner != null &&
        wallpaper.opacity > 0;
    final showProcedural =
        mode.isProceduralAnimated && wallpaper.opacity > 0;
    final visible = showCustomImage || showProcedural;

    final path = banner?.path.toLowerCase() ?? '';
    final isAnimatedMedia = wallpaper.animated ||
        path.endsWith('.webp') ||
        path.endsWith('.gif') ||
        path.endsWith('.mp4') ||
        path.endsWith('.webm');
    final animateImage = isAnimatedMedia &&
        _foreground &&
        !widget.reducedMotion &&
        !widget.resourceSaverMode &&
        !MediaQuery.disableAnimationsOf(context);
    final alignment = Alignment(banner?.x ?? 0, banner?.y ?? 0);
    final file = banner == null ? null : File(banner.path);
    final image = file == null
        ? const SizedBox.shrink()
        : animateImage
            ? Image.file(
                file,
                fit: BoxFit.cover,
                alignment: alignment,
                cacheWidth: 1600,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              )
            : _WallpaperStill(
                key: ValueKey(file.path),
                file: file,
                alignment: alignment,
              );

    // Em Modo AMOLED Puro (amoledNone), fundo #000000 estrito nas superfícies escuras
    final bgColor = mode == NixWallpaperEffectMode.amoledNone && !NixColors.isLight
        ? Colors.black
        : context.bgColor;

    final effectiveFps = widget.resourceSaverMode
        ? wallpaper.fpsCap.clamp(10, 15)
        : wallpaper.fpsCap;
    final effectiveDensity = widget.resourceSaverMode
        ? (wallpaper.effectDensity * 0.55).clamp(0.2, 0.5)
        : wallpaper.effectDensity;
    final pausedProcedural = widget.reducedMotion ||
        MediaQuery.disableAnimationsOf(context) ||
        (!_foreground && wallpaper.pauseWhenUnfocused);

    return _WallpaperScope(
      visible: visible,
      wallpaper: wallpaper,
      resourceSaverMode: widget.resourceSaverMode,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(color: bgColor),
          if (showCustomImage && _foreground)
            RepaintBoundary(
              child: IgnorePointer(
                child: Opacity(
                  opacity: wallpaper.opacity.clamp(0.0, 1.0),
                  child: ImageFiltered(
                    enabled: wallpaper.blur > 0 && !widget.resourceSaverMode,
                    imageFilter: ui.ImageFilter.blur(
                      sigmaX: wallpaper.blur,
                      sigmaY: wallpaper.blur,
                    ),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        image,
                        if (wallpaper.shade > 0)
                          ColoredBox(
                            color: Colors.black.withValues(alpha: wallpaper.shade),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          if (showProcedural)
            Positioned.fill(
              child: NixProceduralWallpaper(
                mode: mode,
                accentColor: NixColors.accentPrimary,
                opacity: wallpaper.opacity,
                intensity: wallpaper.effectIntensity,
                speed: wallpaper.effectSpeed,
                density: effectiveDensity,
                fpsCap: effectiveFps,
                pauseWhenUnfocused: wallpaper.pauseWhenUnfocused,
                paused: pausedProcedural,
              ),
            ),
          widget.child,
        ],
      ),
    );
  }
}

class _WallpaperScope extends InheritedWidget {
  const _WallpaperScope({
    required this.visible,
    required this.wallpaper,
    required this.resourceSaverMode,
    required super.child,
  });

  final bool visible;
  final InterfaceWallpaper wallpaper;
  final bool resourceSaverMode;

  @override
  bool updateShouldNotify(_WallpaperScope oldWidget) =>
      visible != oldWidget.visible ||
      resourceSaverMode != oldWidget.resourceSaverMode ||
      wallpaper.effectMode != oldWidget.wallpaper.effectMode ||
      wallpaper.translucentPanels != oldWidget.wallpaper.translucentPanels ||
      wallpaper.panelOpacity != oldWidget.wallpaper.panelOpacity;
}

class _WallpaperStill extends StatefulWidget {
  const _WallpaperStill({
    super.key,
    required this.file,
    required this.alignment,
  });

  final File file;
  final Alignment alignment;

  @override
  State<_WallpaperStill> createState() => _WallpaperStillState();
}

class _WallpaperStillState extends State<_WallpaperStill> {
  ui.Image? _image;

  @override
  void initState() {
    super.initState();
    _decode();
  }

  Future<void> _decode() async {
    try {
      final buffer = await ui.ImmutableBuffer.fromFilePath(widget.file.path);
      final codec = await ui.instantiateImageCodecWithSize(
        buffer,
        getTargetSize: (width, height) =>
            ui.TargetImageSize(width: width > 1600 ? 1600 : width),
      );
      try {
        final frame = await codec.getNextFrame();
        if (mounted) {
          setState(() => _image = frame.image);
        } else {
          frame.image.dispose();
        }
      } finally {
        codec.dispose();
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final image = _image;
    if (image == null) return const SizedBox.shrink();
    return RawImage(
      image: image,
      fit: BoxFit.cover,
      alignment: widget.alignment,
      filterQuality: FilterQuality.low,
    );
  }
}
