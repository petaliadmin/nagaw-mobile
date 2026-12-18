import 'package:flutter/material.dart';

import '../../core/motion/motion.dart';
import '../../core/theme/nagaw_colors.dart';
import '../../core/theme/nagaw_theme.dart';

/// Le logo Nagaw : un N blanc sur une tuile, avec une perle losange mangue
/// sur la diagonale (motif de tissage). Animé à l'apparition si [animate].
class NagawLogo extends StatefulWidget {
  const NagawLogo({
    super.key,
    this.size = 40,
    this.tile = NagawColors.indigo,
    this.animate = false,
  });

  final double size;
  final Color tile;
  final bool animate;

  @override
  State<NagawLogo> createState() => _NagawLogoState();
}

class _NagawLogoState extends State<NagawLogo> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!widget.animate || NagawMotion.reduced(context)) {
      _c.value = 1;
    } else if (!_c.isAnimating && _c.value == 0) {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Nagaw',
      image: true,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => CustomPaint(
          size: Size.square(widget.size),
          painter: _LogoPainter(
            tile: widget.tile,
            // 0 → 0,65 : la diagonale se trace ; 0,6 → 1 : la perle apparaît.
            diagonal: Curves.easeOut.transform((_c.value / 0.65).clamp(0.0, 1.0).toDouble()),
            bead: NagawMotion.springy.transform(((_c.value - 0.6) / 0.4).clamp(0.0, 1.0).toDouble()),
          ),
        ),
      ),
    );
  }
}

class _LogoPainter extends CustomPainter {
  _LogoPainter({required this.tile, required this.diagonal, required this.bead});

  final Color tile;
  final double diagonal;
  final double bead;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 48; // dessiné sur une grille de 48
    canvas.scale(s);

    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(0, 0, 48, 48), const Radius.circular(14)),
      Paint()..color = tile,
    );

    final stroke = Paint()
      ..color = NagawColors.blanc
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawLine(const Offset(14, 34), const Offset(14, 14), stroke);
    canvas.drawLine(const Offset(34, 34), const Offset(34, 14), stroke);
    if (diagonal > 0) {
      canvas.drawLine(const Offset(14, 14), Offset(14 + 20 * diagonal, 14 + 20 * diagonal), stroke);
    }

    if (bead > 0) {
      canvas.save();
      canvas.translate(24, 24);
      canvas.rotate((1 - bead) * -1.57);
      canvas.scale(bead);
      final diamond = Path()
        ..moveTo(0, -6.5)
        ..lineTo(6.5, 0)
        ..lineTo(0, 6.5)
        ..lineTo(-6.5, 0)
        ..close();
      canvas.drawPath(diamond, Paint()..color = NagawColors.mangue);
      canvas.drawPath(
        diamond,
        Paint()
          ..color = tile
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_LogoPainter old) => old.diagonal != diagonal || old.bead != bead || old.tile != tile;
}

/// Logo + nom « nagaw ».
class NagawWordmark extends StatelessWidget {
  const NagawWordmark({super.key, this.size = 40, this.color = NagawColors.nuit, this.animate = false});

  final double size;
  final Color color;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        NagawLogo(size: size, animate: animate),
        SizedBox(width: size * 0.25),
        ExcludeSemantics(child: Text('nagaw', style: NagawText.display(size * 0.55, color: color))),
      ],
    );
  }
}
