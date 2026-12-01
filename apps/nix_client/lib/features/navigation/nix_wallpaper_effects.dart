import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import '../../core/models/interface_wallpaper.dart';
import 'matrix_rain.dart';

/// Renderizador procedural unificado e leve para todos os modos de wallpaper do NIX:
/// - Matrix Rain (delegado ao `MatrixRain` pré-cacheado)
/// - CRT / Scanlines
/// - CyberGrid
/// - Starfield
/// - Static Noise
/// - Pixel Rain
///
/// Todos os efeitos operam dentro de `RepaintBoundary`, respeitam `fpsCap` e pausam
/// automaticamente quando sem foco/minimizados ou em modo de economia de recursos.
class NixProceduralWallpaper extends StatefulWidget {
  final NixWallpaperEffectMode mode;
  final Color accentColor;
  final double opacity;
  final double intensity;
  final double speed;
  final double density;
  final int fpsCap;
  final bool pauseWhenUnfocused;
  final bool paused;

  const NixProceduralWallpaper({
    super.key,
    required this.mode,
    required this.accentColor,
    required this.opacity,
    required this.intensity,
    required this.speed,
    required this.density,
    required this.fpsCap,
    required this.pauseWhenUnfocused,
    required this.paused,
  });

  @override
  State<NixProceduralWallpaper> createState() => _NixProceduralWallpaperState();
}

class _NixProceduralWallpaperState extends State<NixProceduralWallpaper>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late Ticker _ticker;
  final ValueNotifier<double> _phase = ValueNotifier<double>(0.0);
  Duration _lastStep = Duration.zero;
  bool _appFocused = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final lc = WidgetsBinding.instance.lifecycleState;
    _appFocused = lc == null || lc == AppLifecycleState.resumed;
    _ticker = createTicker(_onTick);
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant NixProceduralWallpaper oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncTicker();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appFocused = state == AppLifecycleState.resumed;
    _syncTicker();
  }

  void _syncTicker() {
    final isMatrixOrStatic =
        widget.mode == NixWallpaperEffectMode.matrixRain ||
        !widget.mode.isProceduralAnimated;
    final shouldRun = !isMatrixOrStatic &&
        !widget.paused &&
        (!widget.pauseWhenUnfocused || _appFocused);
    if (shouldRun && !_ticker.isActive) {
      _lastStep = Duration.zero;
      _ticker.start();
    } else if (!shouldRun && _ticker.isActive) {
      _ticker.stop();
    }
  }

  void _onTick(Duration elapsed) {
    final fps = widget.fpsCap.clamp(10, 60);
    final minMs = 1000 ~/ fps;
    if (_lastStep != Duration.zero &&
        (elapsed - _lastStep).inMilliseconds < minMs) {
      return;
    }
    final dtSec = _lastStep == Duration.zero
        ? (1.0 / fps)
        : ((elapsed - _lastStep).inMilliseconds / 1000.0).clamp(0.005, 0.2);
    _lastStep = elapsed;
    _phase.value = (_phase.value + dtSec * widget.speed.clamp(0.2, 2.5)) % 10000.0;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    _phase.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.mode.isProceduralAnimated || widget.opacity <= 0.01) {
      return const SizedBox.shrink();
    }

    if (widget.mode == NixWallpaperEffectMode.matrixRain) {
      return MatrixRain(
        color: widget.accentColor,
        opacity: (widget.opacity * (0.5 + widget.intensity * 0.5)).clamp(0.05, 0.85),
        speed: widget.speed,
        density: widget.density,
        fpsCap: widget.fpsCap,
        pauseWhenUnfocused: widget.pauseWhenUnfocused,
        paused: widget.paused,
      );
    }

    return RepaintBoundary(
      child: IgnorePointer(
        child: CustomPaint(
          painter: _ProceduralEffectPainter(
            repaint: _phase,
            phase: _phase,
            mode: widget.mode,
            color: widget.accentColor,
            opacity: widget.opacity.clamp(0.04, 0.85),
            intensity: widget.intensity.clamp(0.1, 1.0),
            density: widget.density.clamp(0.2, 1.0),
          ),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _ProceduralEffectPainter extends CustomPainter {
  final ValueNotifier<double> phase;
  final NixWallpaperEffectMode mode;
  final Color color;
  final double opacity;
  final double intensity;
  final double density;

  _ProceduralEffectPainter({
    required Listenable repaint,
    required this.phase,
    required this.mode,
    required this.color,
    required this.opacity,
    required this.intensity,
    required this.density,
  }) : super(repaint: repaint);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final t = phase.value;
    final masterAlpha = (opacity * (0.45 + intensity * 0.55)).clamp(0.03, 0.85);

    switch (mode) {
      case NixWallpaperEffectMode.crtScanlines:
        _paintCrtScanlines(canvas, size, t, masterAlpha);
        break;
      case NixWallpaperEffectMode.cyberGrid:
        _paintCyberGrid(canvas, size, t, masterAlpha);
        break;
      case NixWallpaperEffectMode.starfield:
        _paintStarfield(canvas, size, t, masterAlpha);
        break;
      case NixWallpaperEffectMode.staticNoise:
        _paintStaticNoise(canvas, size, t, masterAlpha);
        break;
      case NixWallpaperEffectMode.pixelRain:
        _paintPixelRain(canvas, size, t, masterAlpha);
        break;
      case NixWallpaperEffectMode.amoledNone:
      case NixWallpaperEffectMode.customStatic:
      case NixWallpaperEffectMode.matrixRain:
        break;
    }
  }

  void _paintCrtScanlines(Canvas canvas, Size size, double t, double alpha) {
    final step = (6.0 - density * 3.0).clamp(3.0, 6.0);
    final linePaint = Paint()
      ..color = color.withValues(alpha: (alpha * 0.35).clamp(0.02, 0.4))
      ..strokeWidth = 1.0;

    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), linePaint);
    }

    // Feixe de varredura vertical suave estilo monitor fósforo CRT
    final beamY = ((t * 95.0) % (size.height + 160.0)) - 80.0;
    final beamRect = Rect.fromLTWH(0, beamY - 40, size.width, 80);
    final beamPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          color.withValues(alpha: 0.0),
          color.withValues(alpha: (alpha * 0.26).clamp(0.02, 0.35)),
          color.withValues(alpha: 0.0),
        ],
      ).createShader(beamRect);
    canvas.drawRect(beamRect, beamPaint);
  }

  void _paintCyberGrid(Canvas canvas, Size size, double t, double alpha) {
    final horizonY = size.height * 0.42;
    final gridPaint = Paint()
      ..color = color.withValues(alpha: (alpha * 0.55).clamp(0.04, 0.6))
      ..strokeWidth = 1.1;
    final glowPaint = Paint()
      ..color = color.withValues(alpha: (alpha * 0.22).clamp(0.02, 0.3))
      ..strokeWidth = 2.4;

    // Linha do horizonte retrofuturista
    canvas.drawLine(
      Offset(0, horizonY),
      Offset(size.width, horizonY),
      glowPaint,
    );

    final numPerspectiveCols = (8 + (density * 14).round()).clamp(8, 24);
    final centerX = size.width * 0.5;
    for (int i = -numPerspectiveCols; i <= numPerspectiveCols; i++) {
      final norm = i / numPerspectiveCols;
      final topX = centerX + norm * (size.width * 0.12);
      final bottomX = centerX + norm * (size.width * 1.35);
      canvas.drawLine(
        Offset(topX, horizonY),
        Offset(bottomX, size.height),
        gridPaint,
      );
    }

    // Linhas horizontais em movimento progressivo de profundidade
    const rows = 11;
    final scroll = (t * 0.65) % 1.0;
    for (int r = 0; r < rows; r++) {
      final frac = ((r + scroll) / rows).clamp(0.0, 1.0);
      final persp = frac * frac;
      final y = horizonY + persp * (size.height - horizonY);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
  }

  void _paintStarfield(Canvas canvas, Size size, double t, double alpha) {
    final count = (45 + (density * 95).round()).clamp(40, 150);
    final cx = size.width * 0.5;
    final cy = size.height * 0.5;
    final maxR = math.sqrt(cx * cx + cy * cy);
    final starPaint = Paint()..style = PaintingStyle.fill;

    for (int i = 0; i < count; i++) {
      final angle = (i * 2.3999632) % (math.pi * 2); // Ângulo áureo uniforme
      final baseDist = ((i * 0.073 + t * 0.14) % 1.0);
      final dist = baseDist * baseDist * maxR;
      final sx = cx + math.cos(angle) * dist;
      final sy = cy + math.sin(angle) * dist;
      if (sx < 0 || sx > size.width || sy < 0 || sy > size.height) continue;

      final radius = (0.7 + baseDist * 1.9);
      final starAlpha = (alpha * (0.25 + baseDist * 0.75)).clamp(0.03, 0.9);
      starPaint.color = (i % 5 == 0 ? Colors.white : color)
          .withValues(alpha: starAlpha);
      canvas.drawCircle(Offset(sx, sy), radius, starPaint);
    }
  }

  void _paintStaticNoise(Canvas canvas, Size size, double t, double alpha) {
    final grainCount = (160 + (density * 320).round()).clamp(150, 500);
    final seedBase = (t * 37.0).floor();
    final paint = Paint()..style = PaintingStyle.fill;

    for (int i = 0; i < grainCount; i++) {
      final h1 = ((seedBase + i * 73856093) ^ (i * 19349663)) & 0x7FFFFFFF;
      final h2 = ((seedBase * 3 + i * 83492791) ^ 0x5A5A5A5A) & 0x7FFFFFFF;
      final gx = (h1 % size.width.toInt().clamp(1, 10000)).toDouble();
      final gy = (h2 % size.height.toInt().clamp(1, 10000)).toDouble();
      final bright = ((h1 >> 8) & 0xFF) / 255.0;
      paint.color = color.withValues(
        alpha: (alpha * 0.35 * bright).clamp(0.02, 0.45),
      );
      canvas.drawRect(Rect.fromLTWH(gx, gy, 3.0, 2.0), paint);
    }
  }

  void _paintPixelRain(Canvas canvas, Size size, double t, double alpha) {
    const pixelSize = 5.0;
    final cols = (18 + (density * 42).round()).clamp(16, 64);
    final colStep = size.width / cols;
    final headPaint = Paint()
      ..color = Colors.white.withValues(alpha: (alpha * 0.85).clamp(0.05, 0.9));
    final bodyPaint = Paint()
      ..color = color.withValues(alpha: (alpha * 0.55).clamp(0.04, 0.7));
    final tailPaint = Paint()
      ..color = color.withValues(alpha: (alpha * 0.22).clamp(0.02, 0.35));

    for (int c = 0; c < cols; c++) {
      final speedVar = 95.0 + (c * 29 % 85);
      final offsetVar = (c * 173.0) % size.height;
      final headY = ((t * speedVar + offsetVar) % (size.height + 90.0)) - 45.0;
      final x = (c * colStep / pixelSize).floor() * pixelSize;

      canvas.drawRect(Rect.fromLTWH(x, headY, pixelSize, pixelSize), headPaint);
      canvas.drawRect(
        Rect.fromLTWH(x, headY - pixelSize * 1.5, pixelSize, pixelSize * 2),
        bodyPaint,
      );
      canvas.drawRect(
        Rect.fromLTWH(x, headY - pixelSize * 4.5, pixelSize, pixelSize * 2.5),
        tailPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ProceduralEffectPainter oldDelegate) =>
      oldDelegate.mode != mode ||
      oldDelegate.color != color ||
      oldDelegate.opacity != opacity ||
      oldDelegate.intensity != intensity ||
      oldDelegate.density != density;
}
