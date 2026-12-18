import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/motion/motion.dart';
import '../../core/theme/nagaw_colors.dart';

/// Bande de triangles (zigzag de tissage) qui défile lentement.
/// Toujours en filet, jamais derrière du texte.
class ZigzagStrip extends StatefulWidget {
  const ZigzagStrip({super.key, this.height = 12, this.color = NagawColors.mangue, this.animate = true});

  final double height;
  final Color color;
  final bool animate;

  @override
  State<ZigzagStrip> createState() => _ZigzagStripState();
}

class _ZigzagStripState extends State<ZigzagStrip> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.animate && !NagawMotion.reduced(context)) {
      if (!_c.isAnimating) _c.repeat();
    } else {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        height: widget.height,
        width: double.infinity,
        child: RepaintBoundary(
          child: CustomPaint(painter: _ZigzagPainter(_c, widget.color)),
        ),
      ),
    );
  }
}

class _ZigzagPainter extends CustomPainter {
  _ZigzagPainter(this.progress, this.color) : super(repaint: progress);

  final Animation<double> progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.height * 1.4; // largeur d'un triangle
    final shift = progress.value * w * 2;
    final paint = Paint()..color = color;
    final path = Path();
    for (var x = -w * 2 + shift; x < size.width + w; x += w) {
      path
        ..moveTo(x, 0)
        ..lineTo(x + w, 0)
        ..lineTo(x + w / 2, size.height)
        ..close();
    }
    canvas.clipRect(Offset.zero & size);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_ZigzagPainter old) => old.color != color;
}

/// Losange décoratif (contour ou plein) utilisé en fond de cartes.
class DiamondShape extends StatelessWidget {
  const DiamondShape({super.key, required this.size, required this.color, this.stroke});

  final double size;
  final Color color;

  /// Épaisseur du contour ; null = losange plein.
  final double? stroke;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: CustomPaint(size: Size.square(size), painter: _DiamondPainter(color, stroke)),
    );
  }
}

class _DiamondPainter extends CustomPainter {
  _DiamondPainter(this.color, this.stroke);

  final Color color;
  final double? stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final inset = (stroke ?? 0) / 2 * math.sqrt2;
    final c = size.width / 2;
    final r = c - inset;
    final path = Path()
      ..moveTo(c, c - r)
      ..lineTo(c + r, c)
      ..lineTo(c, c + r)
      ..lineTo(c - r, c)
      ..close();
    final paint = Paint()..color = color;
    if (stroke != null) {
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke!
        ..strokeJoin = StrokeJoin.round;
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_DiamondPainter old) => old.color != color || old.stroke != stroke;
}

/// Petit losange plein (puces de liste, points du code PIN).
class DiamondDot extends StatelessWidget {
  const DiamondDot({super.key, this.size = 10, required this.color, this.outline});

  final double size;
  final Color color;
  final Color? outline;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: math.pi / 4,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(size * 0.22),
          border: outline == null ? null : Border.all(color: outline!, width: 2),
        ),
      ),
    );
  }
}
