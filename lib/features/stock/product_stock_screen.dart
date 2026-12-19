import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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
import 'stock_screen.dart';

/// Fiche stock d'un produit : niveau, historique, arrivage / perte / inventaire.
class ProductStockScreen extends StatefulWidget {
  const ProductStockScreen({super.key, required this.productId, required this.name});

  final String productId;
  final String name;

  @override
  State<ProductStockScreen> createState() => _ProductStockScreenState();
}

class _ProductStockScreenState extends State<ProductStockScreen> {
  Future<(StockItem, List<StockMovement>)>? _data;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_data == null) _reload();
  }

  void _reload() {
    final catalog = AppScope.of(context).catalog;
    setState(() {
      _data = () async {
        final r = await Future.wait([catalog.stockItem(widget.productId), catalog.movements(widget.productId)]);
        return (r[0] as StockItem, r[1] as List<StockMovement>);
      }();
    });
  }

  Future<void> _move(StockItem item, MovementKind kind) async {
    final done = await showFormSheet<bool>(
      context,
      title: switch (kind) {
        MovementKind.purchase => 'Arrivage',
        MovementKind.loss => 'Perte ou casse',
        _ => 'Inventaire',
      },
      builder: (context) => _MovementForm(item: item, kind: kind),
    );
    if (done == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Stock mis à jour.')));
      _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    final seller = AppScope.of(context).session.seller;
    final canMove = seller?.can(Perm.stockMove) ?? false;
    final canReceive = seller?.can(Perm.stockReceive) ?? false;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            ScreenHeader(title: widget.name),
            Expanded(
              child: AsyncView<(StockItem, List<StockMovement>)>(
                future: _data,
                onRetry: _reload,
                builder: (context, data) {
                  final (item, movements) = data;
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                    children: [
                      FadeUp(child: _LevelCard(item: item)),
                      if (item.level != StockLevel.untracked) ...[
                        const SizedBox(height: 14),
                        if (canReceive)
                          FadeUp(
                            index: 1,
                            child: ActionButton(
                              label: 'Arrivage',
                              leading: const NagawIcon(NagawGlyph.vendre, size: 22),
                              onPressed: () => _move(item, MovementKind.purchase),
                            ),
                          ),
                        if (canMove) ...[
                          const SizedBox(height: 10),
                          FadeUp(
                            index: 2,
                            child: Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: () => _move(item, MovementKind.loss),
                                    style: _outlined,
                                    child: const Text('Perte'),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: () => _move(item, MovementKind.inventory),
                                    style: _outlined,
                                    child: const Text('Inventaire'),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ] else ...[
                        const SizedBox(height: 12),
                        Text('Le stock de ce produit n\'est pas suivi. Activez le suivi sur le site Nagaw.', style: NagawText.small()),
                      ],
                      const SectionTitle('Mouvements'),
                      if (movements.isEmpty)
                        const EmptyState(glyph: NagawGlyph.stock, title: 'Aucun mouvement')
                      else
                        for (final m in movements.take(50))
                          Padding(padding: const EdgeInsets.only(bottom: 8), child: _MovementRow(m: m, unit: item.unitLabel)),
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
}

final _outlined = OutlinedButton.styleFrom(
  minimumSize: const Size(44, 52),
  foregroundColor: NagawColors.nuit,
  side: const BorderSide(color: NagawColors.bordure, width: 2),
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
  textStyle: NagawText.bodyStrong(),
);

class _LevelCard extends StatelessWidget {
  const _LevelCard({required this.item});

  final StockItem item;

  @override
  Widget build(BuildContext context) {
    return Tile(
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('EN STOCK', style: NagawText.overline()),
                const SizedBox(height: 2),
                Text(
                  item.stock == null ? '—' : '${formatQty(item.stock!)} ${item.unitLabel}',
                  style: NagawText.display(30),
                ),
                const SizedBox(height: 4),
                Text(
                  [
                    '${formatFcfa(item.price)} / ${item.unitLabel}',
                    if (item.threshold != null) 'alerte à ${formatQty(item.threshold!)}',
                  ].join(' · '),
                  style: NagawText.small(),
                ),
              ],
            ),
          ),
          levelBadge(item.level),
        ],
      ),
    );
  }
}

class _MovementRow extends StatelessWidget {
  const _MovementRow({required this.m, required this.unit});

  final StockMovement m;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final positive = m.quantity >= 0;
    return Tile(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(m.kind.label, style: NagawText.bodyStrong()),
                Text(
                  [
                    '${dayLabel(m.occurredAt)} ${timeOf(m.occurredAt)}',
                    if (m.reason != null && m.reason!.isNotEmpty) m.reason!,
                  ].join(' · '),
                  style: NagawText.small(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Text(
            '${positive ? '+' : '−'}${formatQty(m.quantity.abs())}',
            style: NagawText.bodyStrong(color: positive ? NagawColors.mentheTexte : const Color(0xFFC62828)),
          ),
        ],
      ),
    );
  }
}

class _MovementForm extends StatefulWidget {
  const _MovementForm({required this.item, required this.kind});

  final StockItem item;
  final MovementKind kind;

  @override
  State<_MovementForm> createState() => _MovementFormState();
}

class _MovementFormState extends State<_MovementForm> {
  final _form = GlobalKey<FormState>();
  final _qty = TextEditingController();
  final _cost = TextEditingController();
  final _reason = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _qty.dispose();
    _cost.dispose();
    _reason.dispose();
    super.dispose();
  }

  num? _parseQty(String s) => num.tryParse(s.trim().replaceAll(',', '.'));

  Future<void> _save() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final qty = _parseQty(_qty.text)!;
    try {
      await AppScope.of(context).catalog.recordMovement(
            widget.item.productId,
            kind: widget.kind,
            quantity: widget.kind == MovementKind.inventory ? null : qty,
            counted: widget.kind == MovementKind.inventory ? qty : null,
            unitCost: widget.kind == MovementKind.purchase && _cost.text.isNotEmpty ? int.tryParse(_cost.text) : null,
            reason: _reason.text.trim().isEmpty ? null : _reason.text.trim(),
          );
      navigator.pop(true);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(errorMessage(e))));
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final inventory = widget.kind == MovementKind.inventory;
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            inventory
                ? 'Comptez ce qu\'il y a vraiment en rayon. Aujourd\'hui : ${widget.item.stock == null ? '—' : formatQty(widget.item.stock!)} ${widget.item.unitLabel}.'
                : widget.item.name,
            style: NagawText.small(),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _qty,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
            style: NagawText.display(22),
            decoration: InputDecoration(
              labelText: inventory ? 'Quantité comptée' : 'Quantité',
              suffixText: widget.item.unitLabel,
            ),
            validator: (v) {
              final q = _parseQty(v ?? '');
              if (q == null) return 'Indiquez une quantité';
              if (inventory ? q < 0 : q <= 0) return inventory ? 'Le compte ne peut pas être négatif' : 'La quantité doit être positive';
              return null;
            },
          ),
          if (widget.kind == MovementKind.purchase) ...[
            const SizedBox(height: 12),
            AmountField(controller: _cost, label: 'Prix d\'achat par ${widget.item.unitLabel} (facultatif)'),
          ],
          if (widget.kind != MovementKind.purchase) ...[
            const SizedBox(height: 12),
            TextFormField(
              controller: _reason,
              textCapitalization: TextCapitalization.sentences,
              maxLength: 500,
              decoration: InputDecoration(labelText: inventory ? 'Remarque (facultatif)' : 'Raison (casse, périmé…)'),
              validator: (v) => !inventory && (v == null || v.trim().isEmpty) ? 'Indiquez la raison' : null,
            ),
          ],
          const SizedBox(height: 12),
          ActionButton(label: 'Enregistrer', busy: _saving, onPressed: _save),
        ],
      ),
    );
  }
}
