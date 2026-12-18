import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app_scope.dart';
import '../../core/format/fcfa.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/nagaw_colors.dart';
import '../../core/theme/nagaw_theme.dart';
import '../../domain/barcode.dart';
import '../../domain/models.dart';
import '../../domain/repositories.dart';
import '../../ui/brand/nagaw_icons.dart';
import '../../ui/widgets/buttons.dart';
import '../../ui/widgets/common.dart';
import 'new_product_sheet.dart';
import 'payment_screen.dart';
import 'scanner_view.dart';

/// Écran 3 — caisse : scan (caméra, lecteur ou saisie) + panier.
class SaleScreen extends StatefulWidget {
  const SaleScreen({super.key});

  @override
  State<SaleScreen> createState() => _SaleScreenState();
}

class _SaleScreenState extends State<SaleScreen> {
  final _code = TextEditingController();
  bool _looking = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _handleCode(String raw) async {
    if (_looking) return;
    final code = canonicalBarcode(raw);
    if (code.isEmpty) return;
    final scope = AppScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _looking = true);
    try {
      var product = await scope.catalog.findByBarcode(code);
      if (!mounted) return;
      if (product == null) {
        final seller = scope.session.seller;
        if (seller != null && seller.canManageCatalog) {
          product = await showNewProductSheet(context, code);
        } else {
          HapticFeedback.heavyImpact();
          messenger.showSnackBar(SnackBar(content: Text('Code $code inconnu. Demandez au gérant.')));
        }
      }
      if (product != null) {
        HapticFeedback.lightImpact();
        scope.cart.add(product);
        _code.clear();
      }
    } on BusinessException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } catch (e) {
      debugPrint('Recherche du code $code : $e');
      messenger.showSnackBar(const SnackBar(content: Text('Recherche impossible. Vérifiez la connexion.')));
    } finally {
      if (mounted) setState(() => _looking = false);
    }
  }

  /// Produit sans code-barres (ou code abîmé) : on le cherche par son nom.
  Future<void> _searchByName() async {
    final scope = AppScope.of(context);
    final product = await showFormSheet<Product>(context, title: 'Chercher un produit', builder: (_) => const _NameSearch());
    if (product != null && mounted) {
      HapticFeedback.lightImpact();
      scope.cart.add(product);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = AppScope.of(context).cart;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            ScreenHeader(
              title: 'Nouvelle vente',
              action: SquareIconButton(
                glyph: NagawGlyph.recherche,
                label: 'Rechercher un produit',
                ink: NagawColors.indigo,
                onPressed: _searchByName,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: FadeUp(child: ScannerView(onCode: _handleCode)),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: FadeUp(
                index: 1,
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _code,
                        keyboardType: TextInputType.number,
                        textInputAction: TextInputAction.done,
                        // Un lecteur USB/Bluetooth tape le code puis « Entrée ».
                        onSubmitted: _handleCode,
                        decoration: const InputDecoration(hintText: 'ou tapez le code'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    PressScale(
                      child: SizedBox(
                        height: 52,
                        child: FilledButton(
                          onPressed: _looking ? null : () => _handleCode(_code.text),
                          style: FilledButton.styleFrom(
                            backgroundColor: NagawColors.indigoTeinte,
                            foregroundColor: NagawColors.indigo,
                            shape: const RoundedRectangleBorder(borderRadius: NagawRadius.field),
                            textStyle: NagawText.bodyStrong(),
                          ),
                          child: const Text('Ajouter'),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: ListenableBuilder(
                listenable: cart,
                builder: (context, _) => _CartList(lines: cart.lines, itemCount: cart.itemCount),
              ),
            ),
            ListenableBuilder(
              listenable: cart,
              builder: (context, _) => _TotalBar(
                total: cart.total,
                onCheckout: cart.isEmpty
                    ? null
                    : () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const PaymentScreen())),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CartList extends StatelessWidget {
  const _CartList({required this.lines, required this.itemCount});

  final List<CartLine> lines;
  final int itemCount;

  static const _tints = [
    (NagawColors.indigoTeinte, NagawColors.indigo),
    (NagawColors.mangueTeinte, NagawColors.mangueEncre),
    (NagawColors.mentheTeinte, NagawColors.mentheEncre),
  ];

  /// Produit sans code-barres (ou code abîmé) : on le cherche par son nom.
  Future<void> _searchByName() async {
    final scope = AppScope.of(context);
    final product = await showFormSheet<Product>(context, title: 'Chercher un produit', builder: (_) => const _NameSearch());
    if (product != null && mounted) {
      HapticFeedback.lightImpact();
      scope.cart.add(product);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = AppScope.of(context).cart;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
          child: Row(
            children: [
              Expanded(child: Semantics(header: true, child: Text('Panier', style: NagawText.bodyStrong()))),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: NagawColors.nuit, borderRadius: BorderRadius.circular(10)),
                child: Text(
                  itemCount > 1 ? '$itemCount articles' : '$itemCount article',
                  style: NagawText.smallStrong(color: NagawColors.blanc).copyWith(fontSize: 12),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: lines.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'Scannez un produit pour commencer.',
                      textAlign: TextAlign.center,
                      style: NagawText.small(),
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  itemCount: lines.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    final line = lines[i];
                    final tint = _tints[i % _tints.length];
                    return FadeUp(
                      key: ValueKey(line.product.id),
                      child: _CartRow(
                        line: line,
                        bg: tint.$1,
                        ink: tint.$2,
                        onInc: () => cart.increment(line.product.id),
                        onDec: () => cart.decrement(line.product.id),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _CartRow extends StatelessWidget {
  const _CartRow({required this.line, required this.bg, required this.ink, required this.onInc, required this.onDec});

  final CartLine line;
  final Color bg;
  final Color ink;
  final VoidCallback onInc;
  final VoidCallback onDec;

  @override
  Widget build(BuildContext context) {
    final p = line.product;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
      decoration: const BoxDecoration(color: NagawColors.blanc, borderRadius: NagawRadius.tile),
      child: Row(
        children: [
          IconChip(glyph: NagawGlyph.stock, background: bg, ink: ink, iconSize: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.name, style: NagawText.bodyStrong(), maxLines: 1, overflow: TextOverflow.ellipsis),
                Text('${p.unit} · ${formatFcfa(p.price)}', style: NagawText.small()),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(color: NagawColors.nuage, borderRadius: BorderRadius.circular(14)),
            child: Row(
              children: [
                _QtyButton(label: 'Retirer un ${p.name}', text: '−', onTap: onDec),
                SizedBox(
                  width: 28,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 180),
                    transitionBuilder: (child, a) => ScaleTransition(scale: a, child: child),
                    child: Text(
                      '${line.quantity}',
                      key: ValueKey(line.quantity),
                      textAlign: TextAlign.center,
                      style: NagawText.bodyStrong(),
                    ),
                  ),
                ),
                _QtyButton(label: 'Ajouter un ${p.name}', text: '+', onTap: onInc, primary: true),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QtyButton extends StatelessWidget {
  const _QtyButton({required this.label, required this.text, required this.onTap, this.primary = false});

  final String label;
  final String text;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      scale: 0.9,
      child: Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: Material(
          color: primary ? NagawColors.indigo : NagawColors.blanc,
          borderRadius: BorderRadius.circular(11),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            // 40 px visibles ; la ligne entière fait plus de 44 px de haut.
            child: SizedBox(
              width: 40,
              height: 40,
              child: Center(
                child: Text(
                  text,
                  style: NagawText.button(color: primary ? NagawColors.blanc : NagawColors.nuit).copyWith(fontSize: 20),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TotalBar extends StatelessWidget {
  const _TotalBar({required this.total, required this.onCheckout});

  final int total;
  final VoidCallback? onCheckout;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      padding: const EdgeInsets.fromLTRB(20, 14, 14, 14),
      decoration: BoxDecoration(color: NagawColors.nuit, borderRadius: BorderRadius.circular(26)),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('TOTAL', style: NagawText.overline(color: NagawColors.texteDoux2)),
                Text(formatFcfa(total), style: NagawText.display(24, color: NagawColors.blanc)),
              ],
            ),
          ),
          SizedBox(
            width: 168,
            child: ActionButton(
              label: 'Encaisser',
              height: 56,
              onPressed: onCheckout,
              trailing: const NagawIcon(NagawGlyph.fleche, size: 20),
            ),
          ),
        ],
      ),
    );
  }
}

class _NameSearch extends StatefulWidget {
  const _NameSearch();

  @override
  State<_NameSearch> createState() => _NameSearchState();
}

class _NameSearchState extends State<_NameSearch> {
  final _q = TextEditingController();
  Timer? _debounce;
  List<Product> _results = const [];
  String? _message;
  bool _loading = false;

  @override
  void dispose() {
    _debounce?.cancel();
    _q.dispose();
    super.dispose();
  }

  void _changed(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), _search);
  }

  Future<void> _search() async {
    final q = _q.text.trim();
    if (q.length < 2) {
      setState(() {
        _results = const [];
        _message = null;
      });
      return;
    }
    setState(() => _loading = true);
    try {
      final r = await AppScope.of(context).catalog.searchByName(q);
      if (!mounted) return;
      setState(() {
        _results = r;
        _message = r.isEmpty ? 'Aucun produit ne s\'appelle ainsi.' : null;
      });
    } catch (e) {
      if (mounted) setState(() => _message = errorMessage(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _q,
          autofocus: true,
          onChanged: _changed,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _search(),
          decoration: const InputDecoration(labelText: 'Nom du produit', hintText: 'riz, huile…'),
        ),
        if (_loading)
          const Padding(padding: EdgeInsets.only(top: 12), child: LinearProgressIndicator(color: NagawColors.indigo)),
        if (_message != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_message!, style: NagawText.small())),
        for (final p in _results.take(8))
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Tile(
              onTap: () => Navigator.of(context).pop(p),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(p.name, style: NagawText.bodyStrong()),
                        Text('${formatFcfa(p.price)} / ${p.unit}', style: NagawText.small()),
                      ],
                    ),
                  ),
                  const NagawIcon(NagawGlyph.vendre, size: 22, color: NagawColors.indigo),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
