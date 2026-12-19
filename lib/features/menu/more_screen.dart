import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/nagaw_colors.dart';
import '../../core/theme/nagaw_theme.dart';
import '../../domain/permissions.dart';
import '../../ui/brand/nagaw_icons.dart';
import '../../ui/widgets/buttons.dart';
import '../../ui/widgets/common.dart';
import '../customers/credits_screen.dart';
import '../history/sales_history_screen.dart';
import '../invoices/invoices_screen.dart';
import '../reports/cash_screen.dart';
import '../reports/reports_screen.dart';
import '../stock/stock_screen.dart';

/// « Plus » : tous les modules, selon les droits de la personne.
class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key, required this.onSignOut});

  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final seller = AppScope.of(context).session.seller;
    bool can(Perm p) => seller?.can(p) ?? false;
    final entries = <(NagawGlyph, Color, Color, String, String, Widget)>[
      (NagawGlyph.vendre, NagawColors.mangueTeinte, NagawColors.mangueEncre, 'Ventes', 'Historique, détail, annulation', const SalesHistoryScreen()),
      (NagawGlyph.stock, NagawColors.indigoTeinte, NagawColors.indigo, 'Stock', 'Niveaux, arrivages, inventaires', const StockScreen()),
      (NagawGlyph.credits, NagawColors.mangueTeinte, NagawColors.mangueEncre, 'Crédits', 'Ce que les clients doivent', const CreditsScreen()),
      (
        NagawGlyph.rapports,
        NagawColors.mentheTeinte,
        NagawColors.mentheEncre,
        can(Perm.statsRead) ? 'Rapports' : 'Mes chiffres',
        can(Perm.statsRead) ? 'Chiffre d\'affaires, marge, meilleurs produits' : 'Mes ventes du jour et de la semaine',
        const ReportsScreen(),
      ),
      if (can(Perm.treasuryRead))
        (NagawGlyph.especes, NagawColors.mentheTeinte, NagawColors.mentheEncre, 'Caisse du jour', 'Clôture et dépenses', const CashScreen()),
      if (can(Perm.documentsRead))
        (NagawGlyph.fleche, NagawColors.indigoTeinte, NagawColors.indigo, 'Factures', 'PDF à partager', const InvoicesScreen()),
    ];
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const ScreenHeader(title: 'Plus'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                children: [
                  for (final (i, (glyph, bg, ink, title, subtitle, screen)) in entries.indexed)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: FadeUp(
                        index: i,
                        child: PressScale(
                          child: Tile(
                            onTap: () => push<void>(context, screen),
                            child: Row(
                              children: [
                                IconChip(glyph: glyph, background: bg, ink: ink),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(title, style: NagawText.bodyStrong()),
                                      Text(subtitle, style: NagawText.small()),
                                    ],
                                  ),
                                ),
                                const NagawIcon(NagawGlyph.suivant, size: 20),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 16),
                  TextButton(
                    onPressed: onSignOut,
                    style: TextButton.styleFrom(minimumSize: const Size(44, 48)),
                    child: Text('Se déconnecter', style: NagawText.bodyStrong(color: const Color(0xFFC62828))),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
