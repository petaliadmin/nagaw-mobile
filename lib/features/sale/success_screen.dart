import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../core/format/fcfa.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/nagaw_colors.dart';
import '../../core/theme/nagaw_theme.dart';
import '../../domain/models.dart';
import '../../ui/brand/nagaw_icons.dart';
import '../../ui/widgets/buttons.dart';

/// Écran 5 — vente validée : coche qui se trace, losanges qui éclatent.
class SuccessScreen extends StatefulWidget {
  const SuccessScreen({super.key, required this.sale, required this.receiptSent});

  final Sale sale;
  final bool receiptSent;

  @override
  State<SuccessScreen> createState() => _SuccessScreenState();
}

class _SuccessScreenState extends State<SuccessScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (NagawMotion.reduced(context)) {
      _c.value = 1;
    } else if (_c.value == 0 && !_c.isAnimating) {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  /// Sous cet écran se trouve la caisse, panier déjà vidé : on y revient.
  void _newSale() {
    AppScope.of(context).cart.clear();
    Navigator.of(context).pop();
  }

  void _home() => Navigator.of(context).popUntil((r) => r.isFirst);

  @override
  Widget build(BuildContext context) {
    final sale = widget.sale;
    return Scaffold(
      backgroundColor: NagawColors.nuit,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Column(
                      children: [
                        SizedBox(
                          width: 240,
                          height: 240,
                          child: AnimatedBuilder(
                            animation: _c,
                            builder: (context, _) => CustomPaint(painter: _BurstPainter(_c.value)),
                          ),
                        ),
                        FadeUp(
                          index: 4,
                          child: Column(
                            children: [
                              Semantics(
                                header: true,
                                liveRegion: true,
                                child: Text('Vente enregistrée', style: NagawText.display(32, color: NagawColors.blanc)),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                widget.receiptSent
                                    ? 'Vente n° ${sale.id}. Le reçu est prêt dans WhatsApp.'
                                    : 'Vente n° ${sale.id}. Jërëjëf !',
                                textAlign: TextAlign.center,
                                style: NagawText.body(color: NagawColors.texteDoux2),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 22),
                        FadeUp(index: 6, child: _SummaryCard(sale: sale)),
                      ],
                    ),
                  ),
                ),
              ),
              FadeUp(
                index: 8,
                child: Column(
                  children: [
                    ActionButton(
                      label: 'Nouvelle vente',
                      leading: const NagawIcon(NagawGlyph.scanner, size: 22),
                      onPressed: _newSale,
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      height: 56,
                      child: OutlinedButton(
                        onPressed: _home,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: NagawColors.blanc,
                          side: const BorderSide(color: NagawColors.nuitClaire, width: 2),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                          textStyle: NagawText.bodyStrong().copyWith(fontSize: 16),
                        ),
                        child: const Text('Retour à l\'accueil'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.sale});

  final Sale sale;

  @override
  Widget build(BuildContext context) {
    Widget row(String k, String v) => Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Row(
            children: [
              Expanded(child: Text(k, style: NagawText.small(color: NagawColors.texteDoux2).copyWith(fontSize: 14))),
              Text(v, style: NagawText.bodyStrong(color: NagawColors.blanc).copyWith(fontSize: 14)),
            ],
          ),
        );
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: BoxDecoration(color: NagawColors.nuitCarte, borderRadius: BorderRadius.circular(22)),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(child: Text('Montant', style: NagawText.small(color: NagawColors.texteDoux2).copyWith(fontSize: 14))),
              Text(formatFcfa(sale.total, unit: 'F CFA'), style: NagawText.display(24, color: NagawColors.blanc)),
            ],
          ),
          const SizedBox(height: 10),
          const Divider(height: 1, color: NagawColors.nuitClaire),
          row('Paiement', sale.method.label),
          row('Articles', '${sale.itemCount}'),
          if (sale.method == PaymentMethod.especes && sale.cashReceived != null) row('Rendu', formatFcfa(sale.change)),
          if (sale.customer != null) row('Client', sale.customer!.name),
        ],
      ),
    );
  }
}

/// Coche menthe + halo + 10 losanges qui s'écartent. [t] de 0 à 1.
class _BurstPainter extends CustomPainter {
  _BurstPainter(this.t);

  final double t;

  static const _colors = [NagawColors.mangue, NagawColors.indigo, NagawColors.blanc, NagawColors.menthe];

  double _seg(double a, double b, Curve curve) => curve.transform(((t - a) / (b - a)).clamp(0.0, 1.0).toDouble());

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);

    // Disque + halo (0 → 0,45)
    final pop = _seg(0, 0.45, NagawMotion.springy);
    canvas.drawCircle(c, 64 * pop + 14 * pop, Paint()..color = const Color(0xFF183D3B));
    canvas.drawCircle(c, 64 * pop, Paint()..color = NagawColors.menthe);

    // Coche qui se trace (0,3 → 0,6)
    final draw = _seg(0.3, 0.6, Curves.easeOut);
    if (draw > 0) {
      final check = Path()
        ..moveTo(c.dx - 24, c.dy + 2)
        ..lineTo(c.dx - 8, c.dy + 18)
        ..lineTo(c.dx + 26, c.dy - 16);
      final metric = check.computeMetrics().first;
      canvas.drawPath(
        metric.extractPath(0, metric.length * draw),
        Paint()
          ..color = NagawColors.nuit
          ..style = PaintingStyle.stroke
          ..strokeWidth = 9
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }

    // Losanges (0,2 → 0,9)
    final burst = _seg(0.2, 0.9, NagawMotion.curve);
    if (burst > 0) {
      for (var i = 0; i < 10; i++) {
        final a = i / 10 * 2 * math.pi;
        final r = (i.isOdd ? 108.0 : 92.0) * burst;
        final s = (i.isOdd ? 10.0 : 14.0) * (0.2 + 0.8 * burst);
        final p = c + Offset(math.cos(a) * r, math.sin(a) * r);
        canvas.save();
        canvas.translate(p.dx, p.dy);
        canvas.rotate(math.pi / 4);
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: s, height: s), const Radius.circular(3)),
          Paint()..color = _colors[i % _colors.length].withValues(alpha: burst),
        );
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) => old.t != t;
}
