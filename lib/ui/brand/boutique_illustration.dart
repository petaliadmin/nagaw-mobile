import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../core/motion/motion.dart';

/// Illustration de l'écran de connexion : une boutique sous un baobab, au soleil.
/// Vectorielle (≈ 3 Ko), découpée en calques animés : le soleil tourne, le baobab,
/// l'étal et la marchandise apparaissent en cascade.
class BoutiqueIllustration extends StatefulWidget {
  const BoutiqueIllustration({super.key});

  static const _w = 390.0;
  static const _h = 170.0;

  @override
  State<BoutiqueIllustration> createState() => _BoutiqueIllustrationState();
}

class _BoutiqueIllustrationState extends State<BoutiqueIllustration> with TickerProviderStateMixin {
  late final AnimationController _sun = AnimationController(vsync: this, duration: const Duration(seconds: 18));
  late final AnimationController _enter = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (NagawMotion.reduced(context)) {
      _enter.value = 1;
      _sun.stop();
    } else {
      if (_enter.value == 0) _enter.forward();
      if (!_sun.isAnimating) _sun.repeat();
    }
  }

  @override
  void dispose() {
    _sun.dispose();
    _enter.dispose();
    super.dispose();
  }

  /// Calque qui « pousse » depuis sa base, entre [start] et [start]+0,5 de l'entrée.
  Widget _pop(double start, Widget child) {
    final t = CurvedAnimation(
      parent: _enter,
      curve: Interval(start, (start + 0.5).clamp(0.0, 1.0).toDouble(), curve: NagawMotion.springy),
    );
    return FadeTransition(
      opacity: CurvedAnimation(parent: _enter, curve: Interval(start, (start + 0.3).clamp(0.0, 1.0).toDouble())),
      child: ScaleTransition(scale: t, alignment: Alignment.bottomCenter, child: child),
    );
  }

  static Widget _svg(String viewBox, String body) =>
      SvgPicture.string('<svg xmlns="http://www.w3.org/2000/svg" viewBox="$viewBox">$body</svg>');

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Illustration : une boutique sous un baobab, au soleil',
      image: true,
      child: AspectRatio(
        aspectRatio: BoutiqueIllustration._w / BoutiqueIllustration._h,
        child: FittedBox(
          child: SizedBox(
            width: BoutiqueIllustration._w,
            height: BoutiqueIllustration._h,
            child: Stack(
              children: [
                // Rayons du soleil (tournent autour du disque)
                Positioned(
                  left: 282,
                  top: 10,
                  width: 72,
                  height: 72,
                  child: RotationTransition(
                    turns: _sun,
                    child: _svg('282 10 72 72', _rays),
                  ),
                ),
                Positioned(left: 300, top: 28, width: 36, height: 36, child: _svg('300 28 36 36', _sunDisc)),
                Positioned(left: 18, top: 70, width: 96, height: 98, child: _pop(0.05, _svg('18 70 96 98', _baobab))),
                Positioned(left: 150, top: 64, width: 150, height: 104, child: _pop(0.2, _svg('150 64 150 104', _stall))),
                Positioned(left: 176, top: 104, width: 104, height: 26, child: _pop(0.4, _svg('176 104 104 26', _goods))),
                const Positioned(
                  left: 0,
                  right: 0,
                  top: 166.5,
                  height: 3,
                  child: ColoredBox(color: Color(0xFF2D2861)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static const _rays =
      '<path d="M318 10v10M318 72v10M282 46h10M344 46h10M293 21l7 7M336 64l7 7M343 21l-7 7M300 64l-7 7" '
      'stroke="#FF7A1A" stroke-width="3" stroke-linecap="round"/>';

  static const _sunDisc = '<circle cx="318" cy="46" r="18" fill="#FF7A1A"/>';

  static const _baobab = '<path d="M52 168c4-24 3-42-4-56h34c-7 14-8 32-4 56Z" fill="#4B3FE0"/>'
      '<path d="M52 114 36 94M65 112V86M78 114l16-20" stroke="#4B3FE0" stroke-width="6" stroke-linecap="round"/>'
      '<ellipse cx="34" cy="88" rx="16" ry="9" fill="#4B3FE0"/>'
      '<ellipse cx="65" cy="80" rx="18" ry="10" fill="#4B3FE0"/>'
      '<ellipse cx="97" cy="88" rx="16" ry="9" fill="#4B3FE0"/>';

  static const _stall = '<rect x="150" y="64" width="150" height="16" rx="4" fill="#FF7A1A"/>'
      '<path d="M150 80l10.7 12 10.7-12 10.7 12 10.7-12 10.7 12 10.7-12 10.7 12 10.7-12 10.7 12 10.7-12 10.7 12 10.7-12 10.7 12 10.7-12Z" fill="#FFFFFF"/>'
      '<rect x="156" y="80" width="6" height="88" fill="#2D2861"/>'
      '<rect x="288" y="80" width="6" height="88" fill="#2D2861"/>'
      '<rect x="166" y="128" width="118" height="40" rx="6" fill="#FFFFFF"/>'
      '<path d="M178 148l5-5 5 5-5 5ZM198 148l5-5 5 5-5 5ZM218 148l5-5 5 5-5 5ZM238 148l5-5 5 5-5 5ZM258 148l5-5 5 5-5 5Z" fill="#4B3FE0"/>';

  static const _goods = '<path d="M180 104h14l-2 4c5 3 7 8 7 13v7h-24v-7c0-5 2-10 7-13Z" fill="#12B886"/>'
      '<circle cx="222" cy="117" r="11" fill="#FF7A1A"/>'
      '<rect x="240" y="106" width="22" height="22" rx="3" fill="#4B3FE0"/>'
      '<path d="M266 112h12v16h-12Z" fill="#12B886"/>';
}
