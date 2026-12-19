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

/// Caisse du jour : ce qui doit être dans le tiroir, clôture par comptage,
/// dépenses payées depuis la caisse.
class CashScreen extends StatefulWidget {
  const CashScreen({super.key});

  @override
  State<CashScreen> createState() => _CashScreenState();
}

class _CashScreenState extends State<CashScreen> {
  Future<(CashAccount, ExpectedClosing, List<Expense>)>? _data;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_data == null) _reload();
  }

  DateTime get _today {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  void _reload() {
    final reports = AppScope.of(context).reports;
    final today = _today;
    setState(() {
      _data = () async {
        final drawer = await reports.cashDrawer();
        final r = await Future.wait([
          reports.expectedClosing(drawer.id, today),
          reports.expenses(from: today.subtract(const Duration(days: 6)), to: today),
        ]);
        return (drawer, r[0] as ExpectedClosing, r[1] as List<Expense>);
      }();
    });
  }

  Future<void> _close(CashAccount drawer, ExpectedClosing e) async {
    final closing = await showFormSheet<Closing>(
      context,
      title: 'Clôturer la caisse',
      builder: (_) => _ClosingForm(drawer: drawer, expected: e.expected, day: _today),
    );
    if (closing != null && mounted) {
      final d = closing.difference;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(d == 0 ? 'Caisse juste. Journée clôturée.' : 'Journée clôturée avec un écart de ${formatFcfa(d)}.'),
        ),
      );
      _reload();
    }
  }

  Future<void> _expense(CashAccount drawer) async {
    final created = await showFormSheet<Expense>(context, title: 'Nouvelle dépense', builder: (_) => _ExpenseForm(drawer: drawer, day: _today));
    if (created != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Dépense ${created.number} enregistrée.')));
      _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    final canManage = AppScope.of(context).session.seller?.can(Perm.treasuryManage) ?? false;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const ScreenHeader(title: 'Caisse du jour'),
            Expanded(
              child: RefreshIndicator(
                color: NagawColors.indigo,
                onRefresh: () async => _reload(),
                child: AsyncView<(CashAccount, ExpectedClosing, List<Expense>)>(
                  future: _data,
                  onRetry: _reload,
                  builder: (context, data) {
                    final (drawer, e, expenses) = data;
                    final closing = e.closing;
                    return ListView(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                      children: [
                        FadeUp(
                          child: HeroFigure(
                            label: closing == null ? 'Doit être en caisse ce soir' : 'Journée clôturée',
                            amount: closing?.counted ?? e.expected,
                            caption: drawer.name,
                          ),
                        ),
                        const SizedBox(height: 10),
                        FadeUp(
                          index: 1,
                          child: Row(
                            children: [
                              Expanded(child: StatTile(label: 'Entrées', value: '+${formatFcfa(e.moneyIn)}')),
                              const SizedBox(width: 10),
                              Expanded(child: StatTile(label: 'Sorties', value: '−${formatFcfa(e.moneyOut)}')),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        if (closing != null)
                          Tile(
                            color: closing.difference == 0 ? NagawColors.mentheTeinte : NagawColors.mangueTeinte,
                            child: Text(
                              closing.difference == 0
                                  ? 'Caisse juste : ${formatFcfa(closing.counted)} comptés.'
                                  : 'Comptés ${formatFcfa(closing.counted)} pour ${formatFcfa(closing.expected)} attendus : '
                                      'écart de ${closing.difference > 0 ? '+' : '−'}${formatFcfa(closing.difference.abs())}.'
                                      '${closing.note.isEmpty ? '' : ' ${closing.note}'}',
                              style: NagawText.body(color: closing.difference == 0 ? NagawColors.mentheTexte : NagawColors.mangueEncre),
                            ),
                          )
                        else if (canManage)
                          ActionButton(
                            label: 'Compter et clôturer',
                            leading: const NagawIcon(NagawGlyph.especes, size: 22),
                            onPressed: () => _close(drawer, e),
                          ),
                        SectionTitle(
                          'Dépenses des 7 derniers jours',
                          trailing: canManage
                              ? TextButton(
                                  onPressed: () => _expense(drawer),
                                  style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
                                  child: Text('+ Ajouter', style: NagawText.bodyStrong(color: NagawColors.indigo)),
                                )
                              : null,
                        ),
                        if (expenses.isEmpty)
                          const EmptyState(glyph: NagawGlyph.especes, title: 'Aucune dépense')
                        else
                          for (final x in expenses)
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
                                          Text(x.label, style: NagawText.bodyStrong(), maxLines: 1, overflow: TextOverflow.ellipsis),
                                          Text('${dayLabel(x.day)} · ${x.category} · ${x.number}', style: NagawText.small(), maxLines: 1, overflow: TextOverflow.ellipsis),
                                        ],
                                      ),
                                    ),
                                    Text(
                                      '−${formatFcfa(x.amount)}',
                                      style: NagawText.bodyStrong(color: x.cancelled ? NagawColors.texteDoux : const Color(0xFFC62828)).copyWith(
                                        decoration: x.cancelled ? TextDecoration.lineThrough : null,
                                      ),
                                    ),
                                  ],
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

class _ClosingForm extends StatefulWidget {
  const _ClosingForm({required this.drawer, required this.expected, required this.day});

  final CashAccount drawer;
  final int expected;
  final DateTime day;

  @override
  State<_ClosingForm> createState() => _ClosingFormState();
}

class _ClosingFormState extends State<_ClosingForm> {
  final _form = GlobalKey<FormState>();
  final _counted = TextEditingController();
  final _note = TextEditingController();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _counted.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _counted.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final c = await AppScope.of(context).reports.close(
            widget.drawer.id,
            day: widget.day,
            counted: int.parse(_counted.text),
            note: _note.text,
          );
      navigator.pop(c);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(errorMessage(e))));
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final counted = int.tryParse(_counted.text);
    final diff = counted == null ? null : counted - widget.expected;
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Attendu : ${formatFcfa(widget.expected)}. Comptez les billets et les pièces.', style: NagawText.small()),
          const SizedBox(height: 12),
          AmountField(
            controller: _counted,
            label: 'Montant compté',
            autofocus: true,
            validator: (v) => (v == null || v.isEmpty) ? 'Indiquez le montant compté' : null,
          ),
          if (diff != null) ...[
            const SizedBox(height: 8),
            Text(
              diff == 0 ? 'Caisse juste.' : 'Écart : ${diff > 0 ? '+' : '−'}${formatFcfa(diff.abs())}',
              style: NagawText.bodyStrong(color: diff == 0 ? NagawColors.mentheTexte : NagawColors.mangueEncre),
            ),
          ],
          const SizedBox(height: 12),
          TextFormField(
            controller: _note,
            maxLength: 500,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Remarque (facultatif)'),
          ),
          const SizedBox(height: 8),
          Text('Une journée clôturée ne peut plus être modifiée.', style: NagawText.small()),
          const SizedBox(height: 12),
          ActionButton(label: 'Clôturer la journée', busy: _saving, onPressed: _save),
        ],
      ),
    );
  }
}

class _ExpenseForm extends StatefulWidget {
  const _ExpenseForm({required this.drawer, required this.day});

  final CashAccount drawer;
  final DateTime day;

  @override
  State<_ExpenseForm> createState() => _ExpenseFormState();
}

class _ExpenseFormState extends State<_ExpenseForm> {
  final _form = GlobalKey<FormState>();
  final _label = TextEditingController();
  final _amount = TextEditingController();
  Future<List<ExpenseCategory>>? _categories;
  String? _categoryId;
  bool _saving = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _categories ??= AppScope.of(context).reports.expenseCategories();
  }

  @override
  void dispose() {
    _label.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final e = await AppScope.of(context).reports.createExpense(
            categoryId: _categoryId!,
            accountId: widget.drawer.id,
            label: _label.text,
            amount: int.parse(_amount.text),
            day: widget.day,
          );
      navigator.pop(e);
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
          Text('Payée aujourd\'hui depuis ${widget.drawer.name}.', style: NagawText.small()),
          const SizedBox(height: 12),
          TextFormField(
            controller: _label,
            autofocus: true,
            maxLength: 120,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Ce qui a été payé'),
            validator: (v) => (v == null || v.trim().isEmpty) ? 'Dites ce qui a été payé' : null,
          ),
          const SizedBox(height: 4),
          AmountField(
            controller: _amount,
            label: 'Montant',
            validator: (v) => (int.tryParse(v ?? '') ?? 0) <= 0 ? 'Le montant doit être positif' : null,
          ),
          const SizedBox(height: 12),
          FutureBuilder<List<ExpenseCategory>>(
            future: _categories,
            builder: (context, snap) {
              if (snap.hasError) return Text(errorMessage(snap.error!), style: NagawText.small());
              final cats = snap.data;
              if (cats == null) return const LinearProgressIndicator(color: NagawColors.indigo);
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final c in cats)
                    ChoiceChip(
                      label: Text(c.name),
                      selected: _categoryId == c.id,
                      onSelected: (_) => setState(() => _categoryId = c.id),
                    ),
                ],
              );
            },
          ),
          FormField<String>(
            validator: (_) => _categoryId == null ? 'Choisissez une catégorie' : null,
            builder: (state) => state.hasError
                ? Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(state.errorText!, style: NagawText.small(color: const Color(0xFFC62828))),
                  )
                : const SizedBox.shrink(),
          ),
          const SizedBox(height: 12),
          ActionButton(label: 'Enregistrer la dépense', busy: _saving, onPressed: _save),
        ],
      ),
    );
  }
}
