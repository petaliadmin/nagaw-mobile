import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../core/motion/motion.dart';
import '../../core/theme/nagaw_colors.dart';
import '../../core/theme/nagaw_theme.dart';
import '../../ui/brand/motifs.dart';

/// Zone de scan : caméra + cadre mangue + ligne menthe qui balaie.
/// Un même code n'est pris en compte qu'une fois toutes les [cooldown]
/// (on peut rescanner le même produit pour augmenter la quantité).
class ScannerView extends StatefulWidget {
  const ScannerView({super.key, required this.onCode, this.cooldown = const Duration(milliseconds: 1200)});

  final ValueChanged<String> onCode;
  final Duration cooldown;

  @override
  State<ScannerView> createState() => _ScannerViewState();
}

class _ScannerViewState extends State<ScannerView> with SingleTickerProviderStateMixin {
  final MobileScannerController _camera = MobileScannerController(
    formats: const [BarcodeFormat.ean13, BarcodeFormat.ean8, BarcodeFormat.upcA, BarcodeFormat.code128],
  );
  late final AnimationController _sweep = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200));

  String? _lastCode;
  DateTime _lastAt = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (NagawMotion.reduced(context)) {
      _sweep.value = 0.5;
    } else if (!_sweep.isAnimating) {
      _sweep.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _sweep.dispose();
    _camera.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    final raw = capture.barcodes.isEmpty ? null : capture.barcodes.first.rawValue;
    if (raw == null || raw.isEmpty) return;
    final now = DateTime.now();
    if (raw == _lastCode && now.difference(_lastAt) < widget.cooldown) return;
    _lastCode = raw;
    _lastAt = now;
    widget.onCode(raw);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Caméra : visez le code-barres du produit',
      child: ClipRRect(
        borderRadius: NagawRadius.card,
        child: SizedBox(
          height: 196,
          child: Stack(
            fit: StackFit.expand,
            children: [
              const ColoredBox(color: NagawColors.nuit),
              MobileScanner(controller: _camera, onDetect: _onDetect),
              // Voile léger pour faire ressortir le cadre.
              const ColoredBox(color: Color(0x5914122B)),
              const Positioned(left: -40, bottom: -50, child: DiamondShape(size: 140, color: NagawColors.nuitClaire, stroke: 10)),
              Center(
                child: SizedBox(
                  width: 224,
                  height: 100,
                  child: Stack(
                    children: [
                      const Positioned.fill(child: CustomPaint(painter: _CornersPainter())),
                      AnimatedBuilder(
                        animation: _sweep,
                        builder: (context, _) => Positioned(
                          left: 14,
                          right: 14,
                          top: 10 + _sweep.value * 77,
                          child: Container(
                            height: 3,
                            decoration: BoxDecoration(
                              color: NagawColors.menthe,
                              borderRadius: BorderRadius.circular(2),
                              boxShadow: const [BoxShadow(color: NagawColors.menthe, blurRadius: 14, spreadRadius: 2)],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 16,
                child: Text(
                  'Visez le code-barres',
                  textAlign: TextAlign.center,
                  style: NagawText.body(color: NagawColors.blanc),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CornersPainter extends CustomPainter {
  const _CornersPainter();

  @override
  void paint(Canvas canvas, Size size) {
    const l = 30.0;
    const r = 12.0;
    final p = Paint()
      ..color = NagawColors.mangue
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    final w = size.width;
    final h = size.height;
    final path = Path()
      // haut gauche
      ..moveTo(0, l)
      ..lineTo(0, r)
      ..arcToPoint(const Offset(r, 0), radius: const Radius.circular(r))
      ..lineTo(l, 0)
      // haut droit
      ..moveTo(w - l, 0)
      ..lineTo(w - r, 0)
      ..arcToPoint(Offset(w, r), radius: const Radius.circular(r))
      ..lineTo(w, l)
      // bas droit
      ..moveTo(w, h - l)
      ..lineTo(w, h - r)
      ..arcToPoint(Offset(w - r, h), radius: const Radius.circular(r))
      ..lineTo(w - l, h)
      // bas gauche
      ..moveTo(l, h)
      ..lineTo(r, h)
      ..arcToPoint(Offset(0, h - r), radius: const Radius.circular(r))
      ..lineTo(0, h - l);
    canvas.drawPath(path, p);
  }

  @override
  bool shouldRepaint(_CornersPainter oldDelegate) => false;
}
