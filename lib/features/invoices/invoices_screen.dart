import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../core/format/fcfa.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/nagaw_colors.dart';
import '../../core/theme/nagaw_theme.dart';
import '../../domain/business.dart';
import '../../ui/brand/nagaw_icons.dart';
import '../../ui/widgets/buttons.dart';
import '../../ui/widgets/common.dart';
import 'invoice_share.dart';

/// Factures de la boutique ; un toucher partage le PDF.
class InvoicesScreen extends StatefulWidget {
  const InvoicesScreen({super.key});

  @override
  State<InvoicesScreen> createState() => _InvoicesScreenState();
}

class _InvoicesScreenState extends State<InvoicesScreen> {
  Future<List<InvoiceItem>>? _list;
  String? _sharing;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_list == null) _reload();
  }

  void _reload() => setState(() {
      _list = AppScope.of(context).invoices.list();
    });

  Future<void> _share(InvoiceItem invoice) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _sharing = invoice.id);
    try {
      await shareInvoicePdf(AppScope.of(context).invoices, invoice);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(errorMessage(e))));
    } finally {
      if (mounted) setState(() => _sharing = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const ScreenHeader(title: 'Factures'),
            Expanded(
              child: RefreshIndicator(
                color: NagawColors.indigo,
                onRefresh: () async => _reload(),
                child: AsyncView<List<InvoiceItem>>(
                  future: _list,
                  onRetry: _reload,
                  builder: (context, invoices) {
                    if (invoices.isEmpty) {
                      return ListView(
                        children: const [
                          EmptyState(
                            glyph: NagawGlyph.especes,
                            title: 'Aucune facture',
                            message: 'Ouvrez une vente (menu Plus › Ventes) puis touchez « Facture PDF ».',
                          ),
                        ],
                      );
                    }
                    return ListView(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                      children: [
                        for (final (i, inv) in invoices.indexed)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: FadeUp(
                              index: i.clamp(0, 8).toInt(),
                              child: Tile(
                                onTap: _sharing == null ? () => _share(inv) : null,
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(inv.number ?? 'Brouillon', style: NagawText.bodyStrong()),
                                          Text(
                                            '${inv.customerName} · ${shortDate(inv.date)}',
                                            style: NagawText.small(),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        Text(formatFcfa(inv.total), style: NagawText.bodyStrong()),
                                        StatusBadge(
                                          inv.stateLabel,
                                          background: inv.overdue ? NagawColors.mangueTeinte : NagawColors.indigoTeinte,
                                          foreground: inv.overdue ? NagawColors.mangueEncre : NagawColors.indigo,
                                        ),
                                      ],
                                    ),
                                    const SizedBox(width: 8),
                                    _sharing == inv.id
                                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5, color: NagawColors.indigo))
                                        : const NagawIcon(NagawGlyph.fleche, size: 20, color: NagawColors.indigo, semanticLabel: 'Partager le PDF'),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
