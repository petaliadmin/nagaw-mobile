import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../core/format/fcfa.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/nagaw_colors.dart';
import '../../core/theme/nagaw_theme.dart';
import '../../domain/business.dart';
import '../../domain/permissions.dart';
import '../../ui/brand/nagaw_icons.dart';
import '../../ui/widgets/buttons.dart';
import '../../ui/widgets/common.dart';

/// Fiche client : ce qu'il doit, son historique, encaisser un remboursement.
class CustomerScreen extends StatefulWidget {
  const CustomerScreen({super.key, required this.customerId, required this.name});

  final String customerId;
  final String name;

  @override
  State<CustomerScreen> createState() => _CustomerScreenState();
}

class _CustomerScreenState extends State<CustomerScreen> {
  Future<CustomerDetail>? _detail;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_detail == null) _reload();
  }

  void _reload() => setState(() {
      _detail = AppScope.of(context).customers.detail(widget.customerId);
    });

  Future<void> _repay(CustomerDetail d) async {
    final updated = await showFormSheet<CustomerDetail>(
      context,
      title: 'Encaisser un remboursement',
      builder: (_) => _RepayForm(detail: d),
    );
    if (updated != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Remboursement enregistré. Reste dû : ${formatFcfa(updated.customer.balance)}.')),
      );
      setState(() {
      _detail = Future.value(updated);
    });
    }
  }

  @override
  Widget build(BuildContext context) {
    final canManage = AppScope.of(context).session.seller?.can(Perm.customersManage) ?? false;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            ScreenHeader(title: widget.name),
            Expanded(
              child: AsyncView<CustomerDetail>(
                future: _detail,
                onRetry: _reload,
                builder: (context, d) => ListView(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  children: [
                    FadeUp(
                      child: HeroFigure(
                        label: d.customer.balance > 0 ? 'Doit' : 'Rien à payer',
                        amount: d.customer.balance,
                        caption: [
                          if (d.customer.phone.isNotEmpty) d.customer.phone,
                          if (d.creditLimit != null) 'plafond ${formatFcfa(d.creditLimit!)}',
                        ].join(' · '),
                      ),
                    ),
                    if (canManage && d.customer.balance > 0) ...[
                      const SizedBox(height: 14),
                      FadeUp(
                        index: 1,
                        child: ActionButton(
                          label: 'Encaisser un remboursement',
                          color: NagawColors.menthe,
                          leading: const NagawIcon(NagawGlyph.especes, size: 22),
                          onPressed: () => _repay(d),
                        ),
                      ),
                    ],
                    const SectionTitle('Historique'),
                    if (d.activity.isEmpty)
                      const EmptyState(glyph: NagawGlyph.credits, title: 'Aucune opération')
                    else
                      for (final a in d.activity)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Tile(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        a.isRepayment
                                            ? 'Remboursement${a.methodLabel == null ? '' : ' · ${a.methodLabel}'}'
                                            : (a.saleNumber == null || a.saleNumber == 0 ? 'Achat à crédit' : 'Achat à crédit · vente n° ${a.saleNumber}'),
                                        style: NagawText.bodyStrong(),
                                      ),
                                      Text('${dayLabel(a.at)} ${timeOf(a.at)}', style: NagawText.small()),
                                    ],
                                  ),
                                ),
                                Text(
                                  '${a.isRepayment ? '−' : '+'}${formatFcfa(a.amount)}',
                                  style: NagawText.bodyStrong(color: a.isRepayment ? NagawColors.mentheTexte : NagawColors.mangueEncre),
                                ),
                              ],
                            ),
                          ),
                        ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RepayForm extends StatefulWidget {
  const _RepayForm({required this.detail});

  final CustomerDetail detail;

  @override
  State<_RepayForm> createState() => _RepayFormState();
}

class _RepayFormState extends State<_RepayForm> {
  final _form = GlobalKey<FormState>();
  late final _amount = TextEditingController(text: '${widget.detail.customer.balance}');
  RepaymentMethod _method = RepaymentMethod.especes;
  bool _saving = false;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final d = await AppScope.of(context).customers.repay(
            widget.detail.customer.id,
            amount: int.parse(_amount.text),
            method: _method,
          );
      navigator.pop(d);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(errorMessage(e))));
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final balance = widget.detail.customer.balance;
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('${widget.detail.customer.name} doit ${formatFcfa(balance)}.', style: NagawText.small()),
          const SizedBox(height: 12),
          AmountField(
            controller: _amount,
            label: 'Montant reçu',
            autofocus: true,
            validator: (v) {
              final n = int.tryParse(v ?? '') ?? 0;
              if (n <= 0) return 'Le montant doit être positif';
              if (n > balance) return 'Au plus ${formatFcfa(balance)}';
              return null;
            },
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final m in RepaymentMethod.values)
                ChoiceChip(
                  label: Text(m.label),
                  selected: _method == m,
                  onSelected: (_) => setState(() => _method = m),
                ),
            ],
          ),
          const SizedBox(height: 16),
          ActionButton(label: 'Enregistrer', color: NagawColors.menthe, busy: _saving, onPressed: _save),
        ],
      ),
    );
  }
}
