import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app_scope.dart';
import '../../core/format/fcfa.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/nagaw_colors.dart';
import '../../core/theme/nagaw_theme.dart';
import '../../domain/models.dart';
import '../../domain/repositories.dart';
import '../../ui/brand/motifs.dart';
import '../../ui/brand/nagaw_icons.dart';
import '../../ui/widgets/buttons.dart';
import '../customers/credits_screen.dart';
import 'receipt.dart';
import 'success_screen.dart';

/// Écran 4 — encaisser : mode de paiement, monnaie à rendre, reçu WhatsApp.
class PaymentScreen extends StatefulWidget {
  const PaymentScreen({super.key});

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  PaymentMethod _method = PaymentMethod.especes;
  final _received = TextEditingController();
  Customer? _customer;
  bool _sendReceipt = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _received.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _received.dispose();
    super.dispose();
  }

  bool _canValidate(int total) => switch (_method) {
        PaymentMethod.especes => (parseFcfa(_received.text) ?? 0) >= total,
        PaymentMethod.credit => _customer != null,
        _ => true,
      };

  Future<void> _validate() async {
    final scope = AppScope.of(context);
    final seller = scope.session.seller;
    if (seller == null) return;
    setState(() => _saving = true);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final sale = await scope.sales.record(
        lines: scope.cart.lines,
        method: _method,
        sellerId: seller.id,
        cashReceived: _method == PaymentMethod.especes ? parseFcfa(_received.text) : null,
        customer: _method == PaymentMethod.credit ? _customer : null,
      );
      HapticFeedback.mediumImpact();
      scope.cart.clear();
      var receiptSent = false;
      if (_sendReceipt) receiptSent = await shareReceiptOnWhatsApp(sale, shopName: seller.shopName);
      navigator.pushReplacement(
        MaterialPageRoute<void>(builder: (_) => SuccessScreen(sale: sale, receiptSent: receiptSent)),
      );
    } on BusinessException catch (e) {
      // Refus du serveur (prix changé, crédit dépassé…) : le panier reste intact.
      messenger.showSnackBar(SnackBar(content: Text('Vente non enregistrée : ${e.message}')));
      if (mounted) setState(() => _saving = false);
    } catch (e) {
      // ADR-057 : la caisse exige internet. On garde le panier intact.
      debugPrint('Enregistrement de la vente : $e');
      messenger.showSnackBar(
        const SnackBar(content: Text('Vente non enregistrée. Vérifiez la connexion puis réessayez.')),
      );
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = AppScope.of(context).cart;
    final total = cart.total;
    final received = parseFcfa(_received.text);
    final change = received == null ? null : received - total;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const ScreenHeader(title: 'Encaisser'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                children: [
                  FadeUp(child: _AmountCard(total: total, items: cart.itemCount)),
                  const SizedBox(height: 22),
                  FadeUp(
                    index: 1,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 4, bottom: 10),
                      child: Text('Comment le client paie ?', style: NagawText.bodyStrong()),
                    ),
                  ),
                  FadeUp(
                    index: 2,
                    child: _MethodGrid(selected: _method, onSelect: (m) => setState(() => _method = m)),
                  ),
                  const SizedBox(height: 18),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    switchInCurve: NagawMotion.curve,
                    transitionBuilder: (child, a) => FadeTransition(
                      opacity: a,
                      child: SlideTransition(
                        position: Tween(begin: const Offset(0, 0.06), end: Offset.zero).animate(a),
                        child: child,
                      ),
                    ),
                    child: switch (_method) {
                      PaymentMethod.especes => _CashPanel(key: const ValueKey('cash'), controller: _received, change: change),
                      PaymentMethod.credit => _CreditPanel(
                          key: const ValueKey('credit'),
                          selected: _customer,
                          onSelected: (c) => setState(() => _customer = c),
                        ),
                      _ => _MobileMoneyPanel(key: ValueKey(_method), method: _method),
                    },
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Column(
                children: [
                  CheckboxListTile(
                    value: _sendReceipt,
                    onChanged: (v) => setState(() => _sendReceipt = v ?? false),
                    controlAffinity: ListTileControlAffinity.leading,
                    contentPadding: EdgeInsets.zero,
                    activeColor: NagawColors.menthe,
                    checkColor: NagawColors.nuit,
                    title: Text('Envoyer le reçu par WhatsApp', style: NagawText.body()),
                  ),
                  const SizedBox(height: 4),
                  ActionButton(
                    label: 'Valider la vente',
                    color: NagawColors.menthe,
                    busy: _saving,
                    leading: const NagawIcon(NagawGlyph.valider, size: 22, strokeWidth: 2.6),
                    onPressed: _canValidate(total) ? _validate : null,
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

class _AmountCard extends StatelessWidget {
  const _AmountCard({required this.total, required this.items});

  final int total;
  final int items;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: NagawRadius.card,
      child: ColoredBox(
        color: NagawColors.indigo,
        child: Stack(
          children: [
            const Positioned(right: -30, top: -30, child: DiamondShape(size: 110, color: NagawColors.indigoClair, stroke: 10)),
            const Positioned(left: -26, bottom: -30, child: DiamondShape(size: 80, color: NagawColors.indigoClair)),
            SizedBox(
              width: double.infinity,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 20),
                child: Column(
                  children: [
                    Text('À PAYER', style: NagawText.overline(color: const Color(0xFFDCD9FB))),
                    const SizedBox(height: 4),
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(text: formatFcfa(total, withUnit: false), style: NagawText.display(42, color: NagawColors.blanc)),
                          TextSpan(text: '  F CFA', style: NagawText.display(18, color: const Color(0xFFFFC79A))),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(items > 1 ? '$items articles' : '$items article', style: NagawText.small(color: const Color(0xFFDCD9FB))),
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

class _MethodGrid extends StatelessWidget {
  const _MethodGrid({required this.selected, required this.onSelect});

  final PaymentMethod selected;
  final ValueChanged<PaymentMethod> onSelect;

  static (NagawGlyph, Color, Color) _style(PaymentMethod m) => switch (m) {
        PaymentMethod.especes => (NagawGlyph.especes, NagawColors.mentheTeinte, NagawColors.mentheEncre),
        PaymentMethod.wave => (NagawGlyph.mobileMoney, NagawColors.bleuTeinte, NagawColors.bleuEncre),
        PaymentMethod.orangeMoney => (NagawGlyph.mobileMoney, NagawColors.mangueTeinte, NagawColors.mangueEncre),
        PaymentMethod.credit => (NagawGlyph.credits, NagawColors.indigoTeinte, NagawColors.indigo),
      };

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 2.6,
      children: [
        for (final m in PaymentMethod.values)
          Builder(
            builder: (context) {
              final (glyph, bg, ink) = _style(m);
              final on = m == selected;
              return Semantics(
                inMutuallyExclusiveGroup: true,
                checked: on,
                button: true,
                label: m.label,
                excludeSemantics: true,
                child: PressScale(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    decoration: BoxDecoration(
                      color: NagawColors.blanc,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: on ? NagawColors.indigo : NagawColors.blanc, width: 2),
                      boxShadow: on
                          ? [BoxShadow(color: NagawColors.indigo.withValues(alpha: 0.35), blurRadius: 16, offset: const Offset(0, 6), spreadRadius: -8)]
                          : null,
                    ),
                    child: Material(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(16),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => onSelect(m),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Row(
                            children: [
                              IconChip(glyph: glyph, background: bg, ink: ink, size: 38, iconSize: 20),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(m.label, style: NagawText.bodyStrong().copyWith(fontSize: 14), maxLines: 2),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}

class _CashPanel extends StatelessWidget {
  const _CashPanel({super.key, required this.controller, required this.change});

  final TextEditingController controller;
  final int? change;

  @override
  Widget build(BuildContext context) {
    final c = change;
    final enough = c != null && c >= 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          style: NagawText.display(20),
          decoration: const InputDecoration(labelText: 'Montant reçu', suffixText: 'F'),
        ),
        const SizedBox(height: 8),
        AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          decoration: BoxDecoration(
            color: c == null || enough ? NagawColors.mentheTeinte : NagawColors.mangueTeinte,
            borderRadius: NagawRadius.field,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  c != null && !enough ? 'Il manque' : 'Monnaie à rendre',
                  style: NagawText.body(color: enough || c == null ? NagawColors.mentheTexte : NagawColors.mangueEncre),
                ),
              ),
              Text(
                c == null ? '—' : formatFcfa(c.abs()),
                style: NagawText.bodyStrong(color: enough || c == null ? NagawColors.mentheTexte : NagawColors.mangueEncre),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MobileMoneyPanel extends StatelessWidget {
  const _MobileMoneyPanel({super.key, required this.method});

  final PaymentMethod method;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: const BoxDecoration(color: NagawColors.blanc, borderRadius: NagawRadius.tile),
      child: Row(
        children: [
          const IconChip(glyph: NagawGlyph.scanner, background: NagawColors.nuit, ink: NagawColors.mangue, size: 52, iconSize: 28),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Paiement ${method.label}', style: NagawText.bodyStrong()),
                const SizedBox(height: 2),
                // TODO(api): afficher le QR marchand de la boutique et confirmer automatiquement.
                Text('Le client scanne le QR de la boutique. Validez à la confirmation.', style: NagawText.small()),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Crédit : le client doit être connu (`GET /customers?q=`).
class _CreditPanel extends StatefulWidget {
  const _CreditPanel({super.key, required this.selected, required this.onSelected});

  final Customer? selected;
  final ValueChanged<Customer?> onSelected;

  @override
  State<_CreditPanel> createState() => _CreditPanelState();
}

class _CreditPanelState extends State<_CreditPanel> {
  final _query = TextEditingController();
  List<Customer> _results = const [];
  bool _searching = false;
  String? _message;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final q = _query.text.trim();
    if (q.isEmpty) return;
    setState(() {
      _searching = true;
      _message = null;
    });
    try {
      final found = await AppScope.of(context).customers.search(q);
      if (!mounted) return;
      setState(() {
        _results = found;
        _message = found.isEmpty ? 'Aucun client trouvé.' : null;
      });
    } on BusinessException catch (e) {
      if (mounted) setState(() => _message = e.message);
    } catch (e) {
      debugPrint('Recherche client : $e');
      if (mounted) setState(() => _message = 'Recherche impossible. Vérifiez la connexion.');
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    if (selected != null) {
      return Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        decoration: const BoxDecoration(color: NagawColors.indigoTeinte, borderRadius: NagawRadius.tile),
        child: Row(
          children: [
            const IconChip(glyph: NagawGlyph.clients, background: NagawColors.blanc, ink: NagawColors.indigo, size: 40, iconSize: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(selected.name, style: NagawText.bodyStrong()),
                  Text(
                    selected.balance > 0 ? 'Doit déjà ${formatFcfa(selected.balance)}' : 'Aucune dette',
                    style: NagawText.small(),
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: () => widget.onSelected(null),
              child: Text('Changer', style: NagawText.smallStrong(color: NagawColors.indigo)),
            ),
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _query,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _search(),
                decoration: const InputDecoration(labelText: 'Client', hintText: 'Nom ou téléphone'),
              ),
            ),
            const SizedBox(width: 8),
            SquareIconButton(
              glyph: NagawGlyph.recherche,
              label: 'Chercher le client',
              background: NagawColors.indigoTeinte,
              ink: NagawColors.indigo,
              onPressed: _searching ? null : _search,
            ),
          ],
        ),
        if (_searching)
          const Padding(
            padding: EdgeInsets.all(12),
            child: Center(child: CircularProgressIndicator(strokeWidth: 3, color: NagawColors.indigo)),
          ),
        if (_message != null)
          Padding(
            padding: const EdgeInsets.only(top: 10, left: 4),
            child: Text(_message!, style: NagawText.small()),
          ),
        if (_message != null || _results.isEmpty)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () async {
                final created = await showNewCustomerSheet(context);
                if (created != null) widget.onSelected(created);
              },
              style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
              child: Text('+ Nouveau client', style: NagawText.smallStrong(color: NagawColors.indigo)),
            ),
          ),
        for (final c in _results.take(5))
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Material(
              color: NagawColors.blanc,
              borderRadius: NagawRadius.field,
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                minVerticalPadding: 12,
                title: Text(c.name, style: NagawText.bodyStrong()),
                subtitle: Text(c.phone, style: NagawText.small()),
                trailing: c.balance > 0 ? Text(formatFcfa(c.balance), style: NagawText.smallStrong(color: NagawColors.mangueEncre)) : null,
                onTap: () => widget.onSelected(c),
              ),
            ),
          ),
      ],
    );
  }
}
