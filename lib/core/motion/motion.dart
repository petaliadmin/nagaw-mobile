import 'package:flutter/material.dart';

/// Durées et courbes partagées : tout le mouvement de l'app passe par ici.
abstract final class NagawMotion {
  static const enter = Duration(milliseconds: 520);
  static const press = Duration(milliseconds: 120);
  static const stagger = Duration(milliseconds: 60);
  static const curve = Cubic(0.2, 0.8, 0.2, 1);
  static const springy = Cubic(0.3, 1.5, 0.5, 1);

  /// Vrai quand le téléphone demande moins d'animations (accessibilité).
  static bool reduced(BuildContext context) => MediaQuery.maybeDisableAnimationsOf(context) ?? false;
}

/// Entrée douce : le bloc monte de 14 px en apparaissant.
/// [index] décale l'entrée pour obtenir une cascade.
class FadeUp extends StatefulWidget {
  const FadeUp({super.key, required this.child, this.index = 0, this.offset = 14});

  final Widget child;
  final int index;
  final double offset;

  @override
  State<FadeUp> createState() => _FadeUpState();
}

class _FadeUpState extends State<FadeUp> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: NagawMotion.enter);
  late final Animation<double> _t = CurvedAnimation(parent: _controller, curve: NagawMotion.curve);
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (NagawMotion.reduced(context)) {
      _controller.value = 1;
      return;
    }
    Future<void>.delayed(NagawMotion.stagger * widget.index, () {
      if (mounted) _controller.forward();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _t,
      child: widget.child,
      builder: (context, child) => Opacity(
        opacity: _t.value,
        child: Transform.translate(offset: Offset(0, (1 - _t.value) * widget.offset), child: child),
      ),
    );
  }
}

/// Retour au toucher : l'enfant s'enfonce légèrement (×0,96) pendant l'appui.
/// N'intercepte pas le tap : l'enfant garde son bouton et sa sémantique.
class PressScale extends StatefulWidget {
  const PressScale({super.key, required this.child, this.scale = 0.96});

  final Widget child;
  final double scale;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;

  void _set(bool value) {
    if (_down != value) setState(() => _down = value);
  }

  @override
  Widget build(BuildContext context) {
    final reduced = NagawMotion.reduced(context);
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _down && !reduced ? widget.scale : 1,
        duration: NagawMotion.press,
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}
