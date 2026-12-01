import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// Efeito otimizado de Chuva de Caracteres Matrix / Terminal Wallpaper.
///
/// Otimizações críticas de CPU/GPU para máquinas modestas (6 GB RAM / iGPU):
/// - Pré-aloca e reutiliza `TextPainter`s já medidos (`layout()`) em tabela quantizada,
///   reduzindo alocações por quadro de ~2.000 `TextPainter`s para **ZERO**.
/// - Elimina `Opacity` widget (evitando `saveLayer` offscreen a cada quadro), aplicando
///   o alfa diretamente nas cores pré-cacheadas.
/// - Isolado em `RepaintBoundary` dedicado.
/// - Respeita teto configurável de FPS (`fpsCap`: 15/24/30/60) e pausa 100% do `Ticker`
///   quando a janela perde foco, é minimizada ou entra em modo de economia de recursos.
class MatrixRain extends StatefulWidget {
  final Color? color;
  final double opacity;
  final double speed;
  final double density;
  final int fpsCap;
  final bool pauseWhenUnfocused;
  final bool paused;

  const MatrixRain({
    super.key,
    this.color,
    this.opacity = 0.28,
    this.speed = 1.0,
    this.density = 0.55,
    this.fpsCap = 24,
    this.pauseWhenUnfocused = true,
    this.paused = false,
  });

  @override
  State<MatrixRain> createState() => _MatrixRainState();
}

class _MatrixRainState extends State<MatrixRain>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const String _chars = '0123456789ABCDEFNIX+-=*<>:#';
  static const int _alphaBuckets = 5;
  static const double _fontSize = 12.0;

  late Ticker _ticker;
  final ValueNotifier<int> _frameNotifier = ValueNotifier<int>(0);
  final List<_RainDrop> _drops = [];
  final Random _rand = Random(42);

  Size _lastSize = Size.zero;
  double _lastDensity = -1;
  Duration _lastStep = Duration.zero;
  bool _appFocused = true;

  Color? _cachedBaseColor;
  double _cachedOpacity = -1;
  List<TextPainter> _headPainters = const [];
  List<List<TextPainter>> _trailPainters = const []; // [bucket][charIndex]

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final lc = WidgetsBinding.instance.lifecycleState;
    _appFocused = lc == null || lc == AppLifecycleState.resumed;
    _ticker = createTicker(_onTick);
    _syncTickerState();
  }

  @override
  void didUpdateWidget(covariant MatrixRain oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncTickerState();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final nowFocused = state == AppLifecycleState.resumed;
    if (_appFocused != nowFocused) {
      _appFocused = nowFocused;
      _syncTickerState();
    }
  }

  void _syncTickerState() {
    final shouldRun =
        !widget.paused && (!widget.pauseWhenUnfocused || _appFocused);
    if (shouldRun && !_ticker.isActive) {
      _lastStep = Duration.zero;
      _ticker.start();
    } else if (!shouldRun && _ticker.isActive) {
      _ticker.stop();
    }
  }

  void _onTick(Duration elapsed) {
    final fps = widget.fpsCap.clamp(10, 60);
    final minDeltaMs = 1000 ~/ fps;
    if (_lastStep != Duration.zero &&
        (elapsed - _lastStep).inMilliseconds < minDeltaMs) {
      return;
    }
    final dtFactor = _lastStep == Duration.zero
        ? 1.0
        : ((elapsed - _lastStep).inMilliseconds / 33.3).clamp(0.5, 2.5);
    _lastStep = elapsed;

    if (_lastSize.width <= 0 || _lastSize.height <= 0) return;

    final mult = widget.speed.clamp(0.2, 2.5) * dtFactor;
    for (final drop in _drops) {
      drop.y += drop.speed * mult;
      if (drop.y - (drop.length * _fontSize) > _lastSize.height) {
        drop.y = -_rand.nextDouble() * 80;
        drop.speed = 3.2 + _rand.nextDouble() * 4.8;
        drop.seed = _rand.nextInt(10000);
      } else {
        drop.seed = (drop.seed + 1) & 0x7FFF;
      }
    }
    _frameNotifier.value++;
  }

  void _ensureGlyphCache(Color baseColor, double masterOpacity) {
    final clampedOp = masterOpacity.clamp(0.04, 1.0);
    if (_cachedBaseColor == baseColor &&
        (_cachedOpacity - clampedOp).abs() < 0.01 &&
        _headPainters.isNotEmpty) {
      return;
    }
    _disposeGlyphCache();
    _cachedBaseColor = baseColor;
    _cachedOpacity = clampedOp;

    final heads = <TextPainter>[];
    final headColor = Colors.white.withValues(alpha: (0.92 * clampedOp).clamp(0.05, 1.0));
    for (int c = 0; c < _chars.length; c++) {
      final tp = TextPainter(
        text: TextSpan(
          text: _chars[c],
          style: TextStyle(
            color: headColor,
            fontFamily: 'NixMono',
            fontSize: _fontSize,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      heads.add(tp);
    }

    final trails = <List<TextPainter>>[];
    for (int b = 0; b < _alphaBuckets; b++) {
      final bucketFactor = 1.0 - (b / _alphaBuckets);
      final alpha = (bucketFactor * 0.72 * clampedOp).clamp(0.03, 1.0);
      final col = baseColor.withValues(alpha: alpha);
      final row = <TextPainter>[];
      for (int c = 0; c < _chars.length; c++) {
        final tp = TextPainter(
          text: TextSpan(
            text: _chars[c],
            style: TextStyle(
              color: col,
              fontFamily: 'NixMono',
              fontSize: _fontSize,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        row.add(tp);
      }
      trails.add(row);
    }

    _headPainters = heads;
    _trailPainters = trails;
  }

  void _disposeGlyphCache() {
    for (final tp in _headPainters) {
      tp.dispose();
    }
    for (final row in _trailPainters) {
      for (final tp in row) {
        tp.dispose();
      }
    }
    _headPainters = const [];
    _trailPainters = const [];
  }

  void _ensureDrops(Size size, double density) {
    if (size.width <= 0 || size.height <= 0) return;
    if ((size.width - _lastSize.width).abs() < 8 &&
        (size.height - _lastSize.height).abs() < 8 &&
        (density - _lastDensity).abs() < 0.05 &&
        _drops.isNotEmpty) {
      return;
    }
    _lastSize = size;
    _lastDensity = density;
    _drops.clear();

    // Espaçamento adaptativo conforme densidade (menos colunas = menor uso de CPU)
    final colStep = (34.0 - (density.clamp(0.2, 1.0) * 18.0)).clamp(15.0, 36.0);
    final columns = (size.width / colStep).ceil().clamp(4, 140);
    final trailMax = (6 + (density * 10).round()).clamp(6, 16);

    for (int i = 0; i < columns; i++) {
      _drops.add(
        _RainDrop(
          x: i * colStep,
          y: _rand.nextDouble() * size.height,
          speed: 3.2 + _rand.nextDouble() * 4.8,
          length: 5 + _rand.nextInt(trailMax),
          seed: _rand.nextInt(10000),
        ),
      );
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    _frameNotifier.dispose();
    _disposeGlyphCache();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.opacity <= 0.01) return const SizedBox.shrink();
    final baseColor = widget.color ?? const Color(0xFF50FA7B);
    _ensureGlyphCache(baseColor, widget.opacity);

    return RepaintBoundary(
      child: IgnorePointer(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final size = Size(constraints.maxWidth, constraints.maxHeight);
            _ensureDrops(size, widget.density);
            return CustomPaint(
              size: size,
              painter: _CachedMatrixPainter(
                repaint: _frameNotifier,
                drops: _drops,
                headPainters: _headPainters,
                trailPainters: _trailPainters,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _RainDrop {
  final double x;
  double y;
  double speed;
  final int length;
  int seed;

  _RainDrop({
    required this.x,
    required this.y,
    required this.speed,
    required this.length,
    required this.seed,
  });
}

class _CachedMatrixPainter extends CustomPainter {
  final List<_RainDrop> drops;
  final List<TextPainter> headPainters;
  final List<List<TextPainter>> trailPainters;

  _CachedMatrixPainter({
    required Listenable repaint,
    required this.drops,
    required this.headPainters,
    required this.trailPainters,
  }) : super(repaint: repaint);

  @override
  void paint(Canvas canvas, Size size) {
    if (headPainters.isEmpty || trailPainters.isEmpty) return;
    final charCount = headPainters.length;
    final bucketCount = trailPainters.length;
    const fontSize = 12.0;

    for (int d = 0; d < drops.length; d++) {
      final drop = drops[d];
      for (int i = 0; i < drop.length; i++) {
        final charY = drop.y - (i * fontSize);
        if (charY < -fontSize || charY > size.height) continue;

        final charIdx = ((drop.seed + i * 7 + d * 13) & 0x7FFFFFFF) % charCount;
        if (i == 0) {
          headPainters[charIdx].paint(canvas, Offset(drop.x, charY));
        } else {
          final bucket = ((i * bucketCount) ~/ drop.length).clamp(0, bucketCount - 1);
          trailPainters[bucket][charIdx].paint(canvas, Offset(drop.x, charY));
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _CachedMatrixPainter oldDelegate) =>
      oldDelegate.headPainters != headPainters;
}
