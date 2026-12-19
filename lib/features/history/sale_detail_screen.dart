import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../core/format/fcfa.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/nagaw_colors.dart';
import '../../core/theme/nagaw_theme.dart';
import '../../domain/business.dart';
import '../../domain/models.dart';
import '../../domain/permissions.dart';
import '../../domain/repositories.dart';
import '../../ui/brand/nagaw_icons.dart';
import '../../ui/widgets/buttons.dart';
import '../../ui/widgets/common.dart';
import '../invoices/invoice_share.dart';

/// Détail d'une vente : articles, paiement, facture PDF, annulation (gérant).
class SaleDetailScreen extends StatefulWidget {
  const SaleDetailScreen({super.key, required this.saleId, required this.number});

  final String saleId;
  final int number;

  @override
  State<SaleDetailScreen> createState() => _SaleDetailScreenState();
}

class _SaleDetailScreenState extends State<SaleDetailScreen> {
  Future<SaleDetail>? _detail;
  bool _working = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_detail == null) _reload();
  }

  void _reload() => setState(() {
      _detail = AppScope.of(context).sales.detail(widget.saleId);
    });

  Future<void> _cancel(SaleDetail sale) async {
    final reason = await askReason(
      context,
      title: 'Annuler la vente n° ${sale.number}',
      confirmLabel: 'Annuler la vente',
      message: 'Les articles reviennent en stock. L\'annulation est enregistrée avec votre nom et ne peut pas être défaite.',
    );
    if (reason == null || !mounted) return;
    setState(() => _working = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final updated = await AppScope.of(context).sales.cancel(sale.id, reason);
      if (!mounted) return;
      setState(() {
      _detail = Future.value(updated);
    });
      messenger.showSnackBar(const SnackBar(content: Text('Vente annulée. Les articles sont revenus en stock.')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(errorMessage(e))));
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _invoice(SaleDetail sale) async {
    final scope = AppScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    String? customerId;
    if (sale.customer == null) {
      final picked = await _pickCustomer();
      if (picked == null || !mounted) return;
      customerId = picked.id;
    }
    setState(() => _working = true);
    try {
      final invoice = await scope.invoices.invoiceSale(sale.id, customerId: customerId);
      await shareInvoicePdf(scope.invoices, invoice);
      messenger.showSnackBar(SnackBar(content: Text('Facture ${invoice.number ?? ''} prête.')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(errorMessage(e))));
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<Customer?> _pickCustomer() {
    return showFormSheet<Customer>(context, title: 'Facturer quel client ?', builder: (_) => const _CustomerPicker());
  }

  @override
  Widget build(BuildContext context) {
    final seller = AppScope.of(context).session.seller;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            ScreenHeader(title: 'Vente n° ${widget.number}'),
            Expanded(
              child: AsyncView<SaleDetail>(
                future: _detail,
                onRetry: _reload,
                builder: (context, sale) {
                  final canCancel = !sale.cancelled && (seller?.can(Perm.salesCancel) ?? false);
                  final canInvoice = !sale.cancelled && !sale.isCredit && (seller?.can(Perm.documentsManage) ?? false);
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                    children: [
                      if (sale.cancelled)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Tile(
                            color: const Color(0xFFFDE7E7),
                            child: Text('Vente annulée : ${sale.cancelReason}', style: NagawText.body(color: const Color(0xFFC62828))),
                          ),
                        ),
                      FadeUp(
                        child: HeroFigure(
                          label: 'Total',
                          amount: sale.total,
                          caption: [
                            '${dayLabel(sale.occurredAt)} à ${timeOf(sale.occurredAt)}',
                            if (sale.seller != null) sale.seller!,
                          ].join(' · '),
                        ),
                      ),
                      const SectionTitle('Articles'),
                      Tile(
                        child: Column(
                          children: [
                            for (final l in sale.lines)
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 6),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(l.label, style: NagawText.bodyStrong()),
                                          Text(l.quantityText, style: NagawText.small()),
                                        ],
                                      ),
                                    ),
                                    Text(formatFcfa(l.total), style: NagawText.bodyStrong()),
                                  ],
                                ),
                              ),
                            if (sale.discount > 0) _kv('Remise', '−${formatFcfa(sale.discount)}'),
                          ],
                        ),
                      ),
                      const SectionTitle('Paiement'),
                      Tile(
                        child: Column(
                          children: [
                            for (final (label, amount) in sale.payments) _kv(label, formatFcfa(amount)),
                            if (sale.cashReceived != null) _kv('Reçu', formatFcfa(sale.cashReceived!)),
                            if (sale.changeGiven != null) _kv('Rendu', formatFcfa(sale.changeGiven!)),
                            if (sale.customer != null) _kv('Client', sale.customer!.name),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (canInvoice)
                        ActionButton(
                          label: 'Facture PDF',
                          color: NagawColors.indigo,
                          textColor: NagawColors.blanc,
                          busy: _working,
                          leading: const NagawIcon(NagawGlyph.fleche, size: 20, color: NagawColors.blanc),
                          onPressed: () => _invoice(sale),
                        ),
                      if (!sale.cancelled && sale.isCredit && (seller?.can(Perm.documentsManage) ?? false))
                        Text('Une vente à crédit se facture depuis le site Nagaw.', style: NagawText.small()),
                      if (canCancel) ...[
                        const SizedBox(height: 10),
                        TextButton(
                          onPressed: _working ? null : () => _cancel(sale),
                          style: TextButton.styleFrom(minimumSize: const Size(44, 48)),
                          child: Text('Annuler la vente', style: NagawText.bodyStrong(color: const Color(0xFFC62828))),
                        ),
                      ],
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Widget _kv(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            Expanded(child: Text(k, style: NagawText.body(color: NagawColors.texteDoux))),
            Text(v, style: NagawText.bodyStrong()),
          ],
        ),
      );
}

class _CustomerPicker extends StatefulWidget {
  const _CustomerPicker();

  @override
  State<_CustomerPicker> createState() => _CustomerPickerState();
}

class _CustomerPickerState extends State<_CustomerPicker> {
  final _q = TextEditingController();
  List<Customer> _results = const [];
  String? _message;

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    if (_q.text.trim().isEmpty) return;
    try {
      final r = await AppScope.of(context).customers.search(_q.text);
      if (mounted) setState(() {
        _results = r;
        _message = r.isEmpty ? 'Aucun client trouvé. Créez-le depuis « Crédits ».' : null;
      });
    } on BusinessException catch (e) {
      if (mounted) setState(() => _message = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('La vente n\'a pas de client. La facture doit être à son nom.', style: NagawText.small()),
        const SizedBox(height: 12),
        TextField(
          controller: _q,
          autofocus: true,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _search(),
          decoration: InputDecoration(
            labelText: 'Nom ou téléphone',
            suffixIcon: IconButton(
              tooltip: 'Chercher',
              onPressed: _search,
              icon: const NagawIcon(NagawGlyph.recherche, size: 20, color: NagawColors.indigo),
            ),
          ),
        ),
        if (_message != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_message!, style: NagawText.small())),
        for (final c in _results.take(6))
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Tile(
              onTap: () => Navigator.of(context).pop(c),
              child: Row(
                children: [
                  Expanded(child: Text(c.name, style: NagawText.bodyStrong())),
                  Text(c.phone, style: NagawText.small()),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
