import 'dart:math';
import 'package:flutter/material.dart';

/// Efeito dinâmico de Chuva de Caracteres Matrix / Terminal Wallpaper.
/// Permite visualização imersiva AMOLED preta e verde/roxa no fundo da aplicação.
class MatrixRain extends StatefulWidget {
  final Color? color;
  final double opacity;

  const MatrixRain({
    super.key,
    this.color,
    this.opacity = 0.35,
  });

  @override
  State<MatrixRain> createState() => _MatrixRainState();
}

class _MatrixRainState extends State<MatrixRain>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  final List<_RainDrop> _drops = [];
  final Random _rand = Random();

  static const String _chars =
      '0123456789ABCDEFｦｱｳｴｵｶｷｹｺｻｼｽｾｿﾀﾂﾃﾅﾆﾇﾈﾊﾋﾎﾏﾐﾑﾒﾓﾔﾕﾗﾘﾜNIX';

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _initDrops(Size size) {
    if (_drops.isNotEmpty) return;
    final columns = (size.width / 16).ceil();
    for (int i = 0; i < columns; i++) {
      _drops.add(_RainDrop(
        x: i * 16.0,
        y: _rand.nextDouble() * size.height,
        speed: 2.0 + _rand.nextDouble() * 4.5,
        length: 8 + _rand.nextInt(16),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        _initDrops(size);

        return AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            for (final drop in _drops) {
              drop.y += drop.speed;
              if (drop.y > size.height + 150) {
                drop.y = -_rand.nextDouble() * 50;
                drop.speed = 2.0 + _rand.nextDouble() * 4.5;
              }
            }

            return Opacity(
              opacity: widget.opacity.clamp(0.0, 1.0),
              child: CustomPaint(
                size: size,
                painter: _MatrixRainPainter(
                  drops: _drops,
                  chars: _chars,
                  rand: _rand,
                  color: widget.color ?? const Color(0xFF50FA7B),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _RainDrop {
  final double x;
  double y;
  double speed;
  final int length;

  _RainDrop({
    required this.x,
    required this.y,
    required this.speed,
    required this.length,
  });
}

class _MatrixRainPainter extends CustomPainter {
  final List<_RainDrop> drops;
  final String chars;
  final Random rand;
  final Color color;

  _MatrixRainPainter({
    required this.drops,
    required this.chars,
    required this.rand,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const fontSize = 12.0;

    for (final drop in drops) {
      for (int i = 0; i < drop.length; i++) {
        final charY = drop.y - (i * fontSize);
        if (charY < 0 || charY > size.height) continue;

        final char = chars[rand.nextInt(chars.length)];
        final alpha = i == 0
            ? 0.95
            : (1.0 - (i / drop.length)) * 0.7;

        final textSpan = TextSpan(
          text: char,
          style: TextStyle(
            color: i == 0
                ? Colors.white.withValues(alpha: alpha)
                : color.withValues(alpha: alpha),
            fontFamily: 'monospace',
            fontSize: fontSize,
            fontWeight: i == 0 ? FontWeight.bold : FontWeight.normal,
          ),
        );

        final textPainter = TextPainter(
          text: textSpan,
          textDirection: TextDirection.ltr,
        )..layout();

        textPainter.paint(canvas, Offset(drop.x, charY));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _MatrixRainPainter oldDelegate) => true;
}
