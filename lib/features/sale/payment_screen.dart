import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app_scope.dart';
import '../../core/format/fcfa.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/nagaw_colors.dart';
import '../../core/theme/nagaw_theme.dart';
import '../../domain/models.dart';
import '../../ui/brand/motifs.dart';
import '../../ui/brand/nagaw_icons.dart';
import '../../ui/widgets/buttons.dart';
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
  final _customer = TextEditingController();
  bool _sendReceipt = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _received.addListener(() => setState(() {}));
    _customer.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _received.dispose();
    _customer.dispose();
    super.dispose();
  }

  bool _canValidate(int total) => switch (_method) {
        PaymentMethod.especes => (parseFcfa(_received.text) ?? 0) >= total,
        PaymentMethod.credit => _customer.text.trim().isNotEmpty,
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
        customer: _method == PaymentMethod.credit ? _customer.text.trim() : null,
      );
      HapticFeedback.mediumImpact();
      scope.cart.clear();
      var receiptSent = false;
      if (_sendReceipt) receiptSent = await shareReceiptOnWhatsApp(sale);
      navigator.pushReplacement(
        MaterialPageRoute<void>(builder: (_) => SuccessScreen(sale: sale, receiptSent: receiptSent)),
      );
    } catch (_) {
      // ADR-057 : la caisse exige internet. On garde le panier intact.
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
                      PaymentMethod.credit => _CreditPanel(key: const ValueKey('credit'), controller: _customer),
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

class _CreditPanel extends StatelessWidget {
  const _CreditPanel({super.key, required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      textCapitalization: TextCapitalization.words,
      decoration: const InputDecoration(labelText: 'Client', hintText: 'Nom ou numéro de téléphone'),
    );
  }
}
