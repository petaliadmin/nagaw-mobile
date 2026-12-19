import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../core/format/fcfa.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/nagaw_colors.dart';
import '../../core/theme/nagaw_theme.dart';
import '../../domain/models.dart';
import '../../domain/permissions.dart';
import '../../ui/brand/nagaw_icons.dart';
import '../../ui/widgets/buttons.dart';
import '../../ui/widgets/common.dart';
import 'customer_screen.dart';

/// Crédits : ce que les clients doivent, du plus gros au plus petit.
class CreditsScreen extends StatefulWidget {
  const CreditsScreen({super.key});

  @override
  State<CreditsScreen> createState() => _CreditsScreenState();
}

class _CreditsScreenState extends State<CreditsScreen> {
  Future<List<Customer>>? _owing;
  final _search = TextEditingController();
  List<Customer>? _found;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_owing == null) _reload();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _reload() => setState(() {
      _owing = AppScope.of(context).customers.owing();
    });

  Future<void> _find() async {
    final q = _search.text.trim();
    if (q.isEmpty) {
      setState(() => _found = null);
      return;
    }
    try {
      final r = await AppScope.of(context).customers.search(q);
      if (mounted) setState(() => _found = r);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errorMessage(e))));
    }
  }

  Future<void> _open(Customer c) async {
    await push<void>(context, CustomerScreen(customerId: c.id, name: c.name));
    if (mounted) _reload();
  }

  Future<void> _create() async {
    final created = await showNewCustomerSheet(context);
    if (created != null && mounted) await _open(created);
  }

  @override
  Widget build(BuildContext context) {
    final canManage = AppScope.of(context).session.seller?.can(Perm.customersManage) ?? false;
    return Scaffold(
      floatingActionButton: canManage
          ? FloatingActionButton.extended(
              onPressed: _create,
              backgroundColor: NagawColors.indigo,
              foregroundColor: NagawColors.blanc,
              icon: const NagawIcon(NagawGlyph.clients, size: 22, color: NagawColors.blanc),
              label: Text('Nouveau client', style: NagawText.bodyStrong(color: NagawColors.blanc)),
            )
          : null,
      body: SafeArea(
        child: Column(
          children: [
            const ScreenHeader(title: 'Crédits'),
            Expanded(
              child: RefreshIndicator(
                color: NagawColors.indigo,
                onRefresh: () async => _reload(),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                  children: [
                    TextField(
                      controller: _search,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => _find(),
                      onChanged: (v) {
                        if (v.isEmpty) setState(() => _found = null);
                      },
                      decoration: InputDecoration(
                        hintText: 'Chercher un client (nom, téléphone)',
                        suffixIcon: IconButton(
                          tooltip: 'Chercher',
                          onPressed: _find,
                          icon: const NagawIcon(NagawGlyph.recherche, size: 20, color: NagawColors.indigo),
                        ),
                      ),
                    ),
                    if (_found != null) ...[
                      const SectionTitle('Résultats'),
                      if (_found!.isEmpty)
                        const EmptyState(glyph: NagawGlyph.clients, title: 'Aucun client trouvé')
                      else
                        for (final c in _found!) _CustomerRow(customer: c, onTap: () => _open(c)),
                    ] else
                      AsyncView<List<Customer>>(
                        future: _owing,
                        onRetry: _reload,
                        builder: (context, owing) {
                          final total = owing.fold(0, (sum, c) => sum + c.balance);
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const SizedBox(height: 12),
                              FadeUp(
                                child: HeroFigure(
                                  label: 'On vous doit',
                                  amount: total,
                                  caption: owing.length > 1 ? '${owing.length} clients' : '${owing.length} client',
                                ),
                              ),
                              const SectionTitle('Clients qui doivent'),
                              if (owing.isEmpty)
                                const EmptyState(
                                  glyph: NagawGlyph.credits,
                                  title: 'Personne ne vous doit rien',
                                  message: 'Les ventes à crédit apparaîtront ici.',
                                )
                              else
                                for (final (i, c) in owing.indexed)
                                  FadeUp(index: i.clamp(0, 8).toInt(), child: _CustomerRow(customer: c, onTap: () => _open(c))),
                            ],
                          );
                        },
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

class _CustomerRow extends StatelessWidget {
  const _CustomerRow({required this.customer, required this.onTap});

  final Customer customer;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final initials = customer.name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).take(2).map((p) => p[0]).join().toUpperCase();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Tile(
        onTap: onTap,
        child: Row(
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: NagawColors.mangueTeinte,
              child: Text(initials, style: NagawText.smallStrong(color: NagawColors.mangueEncre)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(customer.name, style: NagawText.bodyStrong(), maxLines: 1, overflow: TextOverflow.ellipsis),
                  if (customer.phone.isNotEmpty) Text(customer.phone, style: NagawText.small()),
                ],
              ),
            ),
            if (customer.balance > 0)
              Text(formatFcfa(customer.balance), style: NagawText.bodyStrong(color: NagawColors.mangueEncre))
            else
              Text('Rien à payer', style: NagawText.small()),
          ],
        ),
      ),
    );
  }
}

/// « Nouveau client » : nom et téléphone. Rend le client créé.
Future<Customer?> showNewCustomerSheet(BuildContext context) {
  return showFormSheet<Customer>(context, title: 'Nouveau client', builder: (_) => const _NewCustomerForm());
}

class _NewCustomerForm extends StatefulWidget {
  const _NewCustomerForm();

  @override
  State<_NewCustomerForm> createState() => _NewCustomerFormState();
}

class _NewCustomerFormState extends State<_NewCustomerForm> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final c = await AppScope.of(context).customers.create(name: _name.text, phone: _phone.text);
      navigator.pop(c);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(errorMessage(e))));
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _name,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Nom du client'),
            validator: (v) => (v == null || v.trim().isEmpty) ? 'Donnez le nom du client' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(labelText: 'Téléphone (facultatif)', hintText: '77 123 45 67'),
          ),
          const SizedBox(height: 16),
          ActionButton(label: 'Créer le client', busy: _saving, onPressed: _save),
        ],
      ),
    );
  }
}
