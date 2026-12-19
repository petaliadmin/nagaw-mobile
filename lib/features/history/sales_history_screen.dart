import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../core/format/fcfa.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/nagaw_colors.dart';
import '../../core/theme/nagaw_theme.dart';
import '../../domain/business.dart';
import '../../domain/models.dart';
import '../../ui/brand/motifs.dart';
import '../../ui/brand/nagaw_icons.dart';
import '../../ui/widgets/buttons.dart';
import '../../ui/widgets/common.dart';
import 'sale_detail_screen.dart';

/// Ventes d'un jour : total, liste, accès au détail.
class SalesHistoryScreen extends StatefulWidget {
  const SalesHistoryScreen({super.key});

  @override
  State<SalesHistoryScreen> createState() => _SalesHistoryScreenState();
}

class _SalesHistoryScreenState extends State<SalesHistoryScreen> {
  DateTime _day = DateTime.now();
  Future<(DaySummary, List<SaleListItem>)>? _data;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_data == null) _reload();
  }

  void _reload() {
    final sales = AppScope.of(context).sales;
    final day = _day;
    setState(() {
      _data = () async {
        final r = await Future.wait([sales.daySummary(day), sales.list(day)]);
        return (r[0] as DaySummary, r[1] as List<SaleListItem>);
      }();
    });
  }

  void _shift(int days) {
    final next = _day.add(Duration(days: days));
    if (next.isAfter(DateTime.now())) return;
    _day = next;
    _reload();
  }

  Future<void> _pick() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(now.year - 2),
      lastDate: now,
      helpText: 'Choisir le jour',
    );
    if (picked != null && mounted) {
      _day = picked;
      _reload();
    }
  }

  Future<void> _open(SaleListItem s) async {
    await push<void>(context, SaleDetailScreen(saleId: s.id, number: s.number));
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final isToday = DateUtils.isSameDay(_day, DateTime.now());
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const ScreenHeader(title: 'Ventes'),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Row(
                children: [
                  SquareIconButton(glyph: NagawGlyph.retour, label: 'Jour précédent', onPressed: () => _shift(-1)),
                  Expanded(
                    child: TextButton(
                      onPressed: _pick,
                      style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
                      child: Text(dayLabel(_day), style: NagawText.bodyStrong(color: NagawColors.indigo)),
                    ),
                  ),
                  SquareIconButton(
                    glyph: NagawGlyph.suivant,
                    label: 'Jour suivant',
                    onPressed: isToday ? null : () => _shift(1),
                    ink: isToday ? NagawColors.bordure : NagawColors.nuit,
                  ),
                ],
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                color: NagawColors.indigo,
                onRefresh: () async => _reload(),
                child: AsyncView<(DaySummary, List<SaleListItem>)>(
                  future: _data,
                  onRetry: _reload,
                  builder: (context, data) {
                    final (summary, sales) = data;
                    return ListView(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                      children: [
                        FadeUp(
                          child: HeroFigure(
                            label: 'Total du jour',
                            amount: summary.total,
                            caption: summary.count > 1 ? '${summary.count} ventes' : '${summary.count} vente',
                          ),
                        ),
                        const SizedBox(height: 8),
                        if (sales.isEmpty)
                          const EmptyState(glyph: NagawGlyph.vendre, title: 'Aucune vente ce jour-là')
                        else
                          for (final (i, s) in sales.indexed)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: FadeUp(index: i.clamp(0, 8).toInt(), child: SaleRow(sale: s, onTap: () => _open(s))),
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

/// Ligne de vente (accueil, historique).
class SaleRow extends StatelessWidget {
  const SaleRow({super.key, required this.sale, this.onTap});

  final SaleListItem sale;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final details = [
      timeOf(sale.occurredAt),
      sale.methodLabel,
      if (sale.customerName != null && sale.customerName!.isNotEmpty) sale.customerName!,
    ].join(' · ');
    return Tile(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          DiamondDot(
            color: sale.cancelled
                ? NagawColors.texteDoux2
                : sale.isCash
                    ? NagawColors.menthe
                    : NagawColors.mangue,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(sale.number > 0 ? 'Vente n° ${sale.number}' : 'Vente', style: NagawText.bodyStrong()),
                Text(details, style: NagawText.small(), maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                formatFcfa(sale.total),
                style: NagawText.bodyStrong(color: sale.cancelled ? NagawColors.texteDoux : NagawColors.nuit).copyWith(
                  decoration: sale.cancelled ? TextDecoration.lineThrough : null,
                ),
              ),
              if (sale.cancelled)
                const StatusBadge('Annulée', background: Color(0xFFFDE7E7), foreground: Color(0xFFC62828)),
            ],
          ),
        ],
      ),
    );
  }
}
