import 'dart:math' as math;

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

/// Rapports : chiffres de la boutique (gérant, propriétaire) ou ses propres
/// chiffres (vendeur, ADR-036).
class ReportsScreen extends StatelessWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final shop = AppScope.of(context).session.seller?.can(Perm.statsRead) ?? false;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            ScreenHeader(title: shop ? 'Rapports' : 'Mes chiffres'),
            Expanded(child: shop ? const _ShopReport() : const _MyReport()),
          ],
        ),
      ),
    );
  }
}

enum _Period {
  today('Aujourd\'hui', 0),
  week('7 jours', 6),
  month('30 jours', 29);

  const _Period(this.label, this.daysBack);

  final String label;
  final int daysBack;
}

class _ShopReport extends StatefulWidget {
  const _ShopReport();

  @override
  State<_ShopReport> createState() => _ShopReportState();
}

class _ShopReportState extends State<_ShopReport> {
  _Period _period = _Period.week;
  Future<ShopStats>? _stats;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_stats == null) _reload();
  }

  void _reload() {
    final now = DateTime.now();
    final to = DateTime(now.year, now.month, now.day);
    setState(() {
      _stats = AppScope.of(context).reports.shopStats(from: to.subtract(Duration(days: _period.daysBack)), to: to);
    });
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: NagawColors.indigo,
      onRefresh: () async => _reload(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          Wrap(
            spacing: 8,
            children: [
              for (final p in _Period.values)
                ChoiceChip(
                  label: Text(p.label),
                  selected: _period == p,
                  onSelected: (_) {
                    _period = p;
                    _reload();
                  },
                ),
            ],
          ),
          const SizedBox(height: 12),
          AsyncView<ShopStats>(
            future: _stats,
            onRetry: _reload,
            builder: (context, s) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FadeUp(
                  child: HeroFigure(
                    label: 'Chiffre d\'affaires',
                    amount: s.revenue,
                    caption: s.salesCount > 1 ? '${s.salesCount} ventes' : '${s.salesCount} vente',
                  ),
                ),
                const SizedBox(height: 10),
                FadeUp(
                  index: 1,
                  child: Row(
                    children: [
                      Expanded(child: StatTile(label: 'Panier moyen', value: formatFcfa(s.averageBasket))),
                      const SizedBox(width: 10),
                      Expanded(
                        child: StatTile(
                          label: 'Marge',
                          value: formatFcfa(s.margin),
                          hint: s.marginCoveragePercent < 100 ? 'sur ${s.marginCoveragePercent} % des ventes' : null,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                FadeUp(index: 2, child: StatTile(label: 'Dépenses', value: formatFcfa(s.expenses))),
                if (s.days.length > 1) ...[
                  const SectionTitle('Jour par jour'),
                  FadeUp(index: 3, child: DayBars(days: s.days)),
                ],
                if (s.byMethod.isNotEmpty) ...[
                  const SectionTitle('Par moyen de paiement'),
                  Tile(child: Column(children: [for (final (label, amount) in s.byMethod) _Share(label: label, amount: amount, total: s.revenue)])),
                ],
                const SectionTitle('Les plus vendus'),
                TopProducts(products: s.topProducts),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MyReport extends StatefulWidget {
  const _MyReport();

  @override
  State<_MyReport> createState() => _MyReportState();
}

class _MyReportState extends State<_MyReport> {
  Future<MyStats>? _stats;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_stats == null) _reload();
  }

  void _reload() => setState(() {
      _stats = AppScope.of(context).sales.myStats();
    });

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: NagawColors.indigo,
      onRefresh: () async => _reload(),
      child: AsyncView<MyStats>(
        future: _stats,
        onRetry: _reload,
        builder: (context, s) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            FadeUp(
              child: HeroFigure(
                label: 'Mes ventes aujourd\'hui',
                amount: s.today.total,
                caption: s.today.count > 1 ? '${s.today.count} ventes' : '${s.today.count} vente',
              ),
            ),
            const SizedBox(height: 10),
            FadeUp(
              index: 1,
              child: Row(
                children: [
                  Expanded(child: StatTile(label: '7 derniers jours', value: formatFcfa(s.weekTotal), hint: '${s.weekCount} ventes')),
                  const SizedBox(width: 10),
                  Expanded(child: StatTile(label: 'Panier moyen', value: formatFcfa(s.averageBasket))),
                ],
              ),
            ),
            const SectionTitle('Jour par jour'),
            FadeUp(index: 2, child: DayBars(days: s.days)),
            const SectionTitle('Ce que je vends le plus'),
            TopProducts(products: s.topProducts),
          ],
        ),
      ),
    );
  }
}

/// Barres par jour, animées à l'apparition, avec le montant lisible au toucher.
class DayBars extends StatelessWidget {
  const DayBars({super.key, required this.days});

  final List<DayTotals> days;

  static const _short = ['lun', 'mar', 'mer', 'jeu', 'ven', 'sam', 'dim'];

  @override
  Widget build(BuildContext context) {
    final shown = days.length > 14 ? days.sublist(days.length - 14) : days;
    final maxTotal = shown.fold<int>(1, (m, d) => math.max(m, d.total));
    final reduced = NagawMotion.reduced(context);
    return Tile(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 10),
      child: SizedBox(
        height: 150,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final (i, d) in shown.indexed)
              Expanded(
                child: Semantics(
                  label: '${dayLabel(d.day)} : ${formatFcfa(d.total)}, ${d.count} ventes',
                  excludeSemantics: true,
                  child: Tooltip(
                    message: '${dayLabel(d.day)} · ${formatFcfa(d.total)}',
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: d.total / maxTotal),
                          duration: reduced ? Duration.zero : Duration(milliseconds: 500 + i * 40),
                          curve: NagawMotion.curve,
                          builder: (context, v, _) => Container(
                            height: math.max(4.0, 110 * v),
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            decoration: BoxDecoration(
                              color: i == shown.length - 1 ? NagawColors.mangue : NagawColors.indigo,
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          shown.length <= 7 ? _short[d.day.weekday - 1] : '${d.day.day}',
                          style: NagawText.small().copyWith(fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class TopProducts extends StatelessWidget {
  const TopProducts({super.key, required this.products});

  final List<ProductFigure> products;

  @override
  Widget build(BuildContext context) {
    if (products.isEmpty) {
      return const EmptyState(glyph: NagawGlyph.rapports, title: 'Pas encore de ventes sur la période');
    }
    return Tile(
      child: Column(
        children: [
          for (final (i, p) in products.take(5).indexed)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  SizedBox(width: 26, child: Text('${i + 1}', style: NagawText.display(16, color: NagawColors.indigo))),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(p.label, style: NagawText.bodyStrong(), maxLines: 1, overflow: TextOverflow.ellipsis),
                        Text('${formatQty(p.quantity)} vendus', style: NagawText.small()),
                      ],
                    ),
                  ),
                  Text(formatFcfa(p.total), style: NagawText.bodyStrong()),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Share extends StatelessWidget {
  const _Share({required this.label, required this.amount, required this.total});

  final String label;
  final int amount;
  final int total;

  @override
  Widget build(BuildContext context) {
    final part = total == 0 ? 0.0 : amount / total;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(label, style: NagawText.body())),
              Text('${formatFcfa(amount)} · ${(part * 100).round()} %', style: NagawText.bodyStrong()),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: part.clamp(0.0, 1.0).toDouble(),
              minHeight: 8,
              color: NagawColors.indigo,
              backgroundColor: NagawColors.indigoTeinte,
            ),
          ),
        ],
      ),
    );
  }
}
