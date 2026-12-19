import 'package:flutter/material.dart';

import '../../core/motion/motion.dart';
import '../../core/theme/nagaw_colors.dart';
import '../../core/theme/nagaw_theme.dart';
import '../brand/nagaw_icons.dart';

/// Gros bouton d'action (un seul par écran). Mangue par défaut, texte nuit.
class ActionButton extends StatelessWidget {
  const ActionButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.color = NagawColors.mangue,
    this.textColor = NagawColors.nuit,
    this.leading,
    this.trailing,
    this.height = 62,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final Color color;
  final Color textColor;
  final Widget? leading;
  final Widget? trailing;
  final double height;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !busy;
    return PressScale(
      child: AnimatedOpacity(
        opacity: enabled || busy ? 1 : 0.45,
        duration: NagawMotion.press,
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              boxShadow: enabled
                  ? [BoxShadow(color: color.withValues(alpha: 0.45), blurRadius: 24, offset: const Offset(0, 10), spreadRadius: -10)]
                  : null,
            ),
            child: Material(
              color: color,
              borderRadius: BorderRadius.circular(20),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: enabled ? onPressed : null,
                child: Center(
                  child: busy
                      ? SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(strokeWidth: 3, color: textColor),
                        )
                      : Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (leading != null) ...[leading!, const SizedBox(width: 10)],
                            Flexible(
                              child: Text(
                                label,
                                style: NagawText.button(color: textColor),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (trailing != null) ...[const SizedBox(width: 10), trailing!],
                          ],
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Bouton carré 44 × 44 (retour, recherche…), toujours avec un libellé lu
/// par le lecteur d'écran.
class SquareIconButton extends StatelessWidget {
  const SquareIconButton({
    super.key,
    required this.glyph,
    required this.label,
    required this.onPressed,
    this.background = NagawColors.blanc,
    this.ink = NagawColors.nuit,
  });

  final NagawGlyph glyph;
  final String label;
  final VoidCallback? onPressed;
  final Color background;
  final Color ink;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      child: Semantics(
        button: true,
        label: label,
        child: Material(
          color: background,
          borderRadius: NagawRadius.chip,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            child: SizedBox(width: 44, height: 44, child: Center(child: NagawIcon(glyph, size: 22, color: ink))),
          ),
        ),
      ),
    );
  }
}

/// En-tête des écrans secondaires : retour + titre (+ action optionnelle).
class ScreenHeader extends StatelessWidget {
  const ScreenHeader({super.key, required this.title, this.action, this.onBack});

  final String title;
  final Widget? action;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Row(
        children: [
          SquareIconButton(
            glyph: NagawGlyph.retour,
            label: 'Retour',
            onPressed: onBack ?? () => Navigator.of(context).maybePop(),
          ),
          const SizedBox(width: 12),
          Expanded(child: Semantics(header: true, child: Text(title, style: NagawText.h2))),
          if (action != null) action!,
        ],
      ),
    );
  }
}
