import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../core/theme/nagaw_colors.dart';

/// Jeu d'icônes Nagaw, dessiné sur mesure (grille 24 px, trait 2 px arrondi).
/// Les métaphores viennent du quotidien ouest-africain : la case, le panier
/// tressé, le sac, le baobab, le cauri.
enum NagawGlyph {
  accueil('M2 11 12 3l10 8ZM5 11v9h14v-9M10 20v-3a2 2 0 0 1 4 0v3'),
  vendre('M3.5 10h17l-1.7 9.2a2 2 0 0 1-2 1.6H7.2a2 2 0 0 1-2-1.6ZM8 10a4 4 0 0 1 8 0M10 10v10.5M14 10v10.5M5 14.5h14'),
  stock('M8 3.5h8l-1.5 3c3 1.5 4.5 4.5 4.5 8 0 4-3 6-7 6s-7-2-7-6c0-3.5 1.5-6.5 4.5-8ZM12 11l2.2 2.2L12 15.4l-2.2-2.2Z'),
  rapports(
    'M10.5 21c.4-3 .4-6.5 0-9.5h3c-.4 3-.4 6.5 0 9.5M10.5 11.5 7 8M13.5 11.5 17 8M12 11.5V6.5'
    'M4 6.5a2 2 0 1 0 4 0 2 2 0 1 0-4 0M10 4.5a2 2 0 1 0 4 0 2 2 0 1 0-4 0M16 6.5a2 2 0 1 0 4 0 2 2 0 1 0-4 0',
  ),
  credits('M12 3c3.6 0 6.5 4 6.5 9s-2.9 9-6.5 9-6.5-4-6.5-9 2.9-9 6.5-9ZM12 5.5c-.8 3-.8 10 0 13M9.8 8.5h1.4M9.6 12h1.6M9.8 15.5h1.4'),
  scanner('M3 7V5a2 2 0 0 1 2-2h2M17 3h2a2 2 0 0 1 2 2v2M21 17v2a2 2 0 0 1-2 2h-2M7 21H5a2 2 0 0 1-2-2v-2M6 13l3-3 3 3 3-3 3 3'),
  especes('M3 7h18v10H3ZM12 9.5l2.5 2.5-2.5 2.5L9.5 12ZM6 10v4M18 10v4'),
  mobileMoney('M7 2.5h10v19H7ZM10.5 18.5h3M9.5 9l2.5 2.5L14.5 9'),
  alerte('M12 3 2.5 20h19ZM8.5 15h7M12 9.5v2.5'),
  clients('M5 8a3 3 0 1 0 6 0 3 3 0 1 0-6 0M13 8a3 3 0 1 0 6 0 3 3 0 1 0-6 0M2.5 20c0-3 2.5-5 5.5-5s5.5 2 5.5 5M13 15.5c.9-.3 1.9-.5 3-.5 3 0 5.5 2 5.5 5'),
  plus('M5 9.5 7.5 12 5 14.5 2.5 12ZM12 9.5l2.5 2.5-2.5 2.5L9.5 12ZM19 9.5l2.5 2.5-2.5 2.5-2.5-2.5Z', filled: true),
  retour('M15 6l-6 6 6 6'),
  suivant('M9 6l6 6-6 6'),
  fleche('M5 12h14M13 6l6 6-6 6'),
  recherche('M4 11a7 7 0 1 0 14 0 7 7 0 1 0-14 0M20 20l-4-4'),
  valider('M5 12.5l4.5 4.5L19 7.5'),
  effacer('M9 5h11a1 1 0 0 1 1 1v12a1 1 0 0 1-1 1H9l-6-7ZM12 9l5 6M17 9l-5 6');

  const NagawGlyph(this.path, {this.filled = false});

  final String path;
  final bool filled;
}

class NagawIcon extends StatelessWidget {
  const NagawIcon(
    this.glyph, {
    super.key,
    this.size = 24,
    this.color = NagawColors.nuit,
    this.strokeWidth = 2,
    this.semanticLabel,
  });

  final NagawGlyph glyph;
  final double size;
  final Color color;
  final double strokeWidth;

  /// Laisser null pour une icône décorative (à côté d'un texte).
  final String? semanticLabel;

  static String _hex(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

  @override
  Widget build(BuildContext context) {
    final hex = _hex(color);
    final paint = glyph.filled
        ? 'fill="$hex"'
        : 'fill="none" stroke="$hex" stroke-width="$strokeWidth" stroke-linecap="round" stroke-linejoin="round"';
    final svg = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><path d="${glyph.path}" $paint/></svg>';
    final icon = SvgPicture.string(svg, width: size, height: size);
    if (semanticLabel == null) return ExcludeSemantics(child: icon);
    return Semantics(label: semanticLabel, image: true, child: icon);
  }
}

/// Icône posée sur une pastille teintée (raccourcis, lignes du panier).
class IconChip extends StatelessWidget {
  const IconChip({
    super.key,
    required this.glyph,
    required this.background,
    required this.ink,
    this.size = 44,
    this.iconSize = 24,
  });

  final NagawGlyph glyph;
  final Color background;
  final Color ink;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(size * 0.32)),
      alignment: Alignment.center,
      child: NagawIcon(glyph, size: iconSize, color: ink),
    );
  }
}
