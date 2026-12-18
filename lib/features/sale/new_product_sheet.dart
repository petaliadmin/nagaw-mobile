import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app_scope.dart';
import '../../core/format/fcfa.dart';
import '../../core/theme/nagaw_colors.dart';
import '../../core/theme/nagaw_theme.dart';
import '../../domain/models.dart';
import '../../domain/repositories.dart';
import '../../ui/widgets/buttons.dart';

/// « Ajouter ce produit » : code inconnu scanné par un gérant ou propriétaire.
/// Le code lu est gardé tel quel (règle 1 de la spec scan).
Future<Product?> showNewProductSheet(BuildContext context, String barcode) {
  return showModalBottomSheet<Product>(
    context: context,
    isScrollControlled: true,
    backgroundColor: NagawColors.nuage,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (_) => _NewProductSheet(barcode: barcode),
  );
}

class _NewProductSheet extends StatefulWidget {
  const _NewProductSheet({required this.barcode});

  final String barcode;

  @override
  State<_NewProductSheet> createState() => _NewProductSheetState();
}

/// Unités proposées à la caisse (les autres se choisissent sur le site).
const _sellableUnits = {'piece', 'sac', 'sachet', 'paquet', 'carton', 'bouteille', 'kg', 'litre'};

class _NewProductSheetState extends State<_NewProductSheet> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _price = TextEditingController();
  String _unit = 'piece';
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      final product = await AppScope.of(context).catalog.createFromCheckout(
            barcode: widget.barcode,
            name: _name.text.trim(),
            price: parseFcfa(_price.text)!,
            stockUnit: _unit,
          );
      navigator.pop(product);
    } on BarcodeTakenException {
      messenger.showSnackBar(const SnackBar(content: Text('Ce code existe déjà dans le catalogue.')));
      if (mounted) setState(() => _saving = false);
    } on BusinessException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
      if (mounted) setState(() => _saving = false);
    } catch (e) {
      debugPrint('Création du produit ${widget.barcode} : $e');
      messenger.showSnackBar(const SnackBar(content: Text('Création impossible. Vérifiez la connexion.')));
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Ajouter ce produit', style: NagawText.h2),
                const SizedBox(height: 4),
                Text('Code ${widget.barcode}', style: NagawText.small()),
                const SizedBox(height: 18),
                TextFormField(
                  controller: _name,
                  autofocus: true,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(labelText: 'Nom du produit'),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Indiquez un nom' : null,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _price,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        decoration: const InputDecoration(labelText: 'Prix', suffixText: 'F'),
                        validator: (v) => (parseFcfa(v ?? '') ?? 0) <= 0 ? 'Prix requis' : null,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: _unit,
                        decoration: const InputDecoration(labelText: 'Vendu à la'),
                        items: [
                          for (final e in stockUnits.entries.where((e) => _sellableUnits.contains(e.key)))
                            DropdownMenuItem(value: e.key, child: Text(e.value)),
                        ],
                        onChanged: (v) => setState(() => _unit = v ?? 'piece'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                ActionButton(label: 'Créer et ajouter', onPressed: _save, busy: _saving),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
