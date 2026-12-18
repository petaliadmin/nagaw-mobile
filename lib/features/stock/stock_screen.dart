import 'dart:async';

import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../core/format/fcfa.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/nagaw_colors.dart';
import '../../core/theme/nagaw_theme.dart';
import '../../domain/business.dart';
import '../../ui/brand/nagaw_icons.dart';
import '../../ui/widgets/buttons.dart';
import '../../ui/widgets/common.dart';
import 'product_stock_screen.dart';

/// Stock : chiffres clés, recherche, filtre « à commander », liste des produits.
class StockScreen extends StatefulWidget {
  const StockScreen({super.key, this.lowOnly = false});

  final bool lowOnly;

  @override
  State<StockScreen> createState() => _StockScreenState();
}

class _StockScreenState extends State<StockScreen> {
  late bool _lowOnly = widget.lowOnly;
  final _search = TextEditingController();
  Timer? _debounce;
  Future<List<StockItem>>? _items;
  Future<StockSummary>? _summary;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_items == null) _reload();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _reload() {
    final catalog = AppScope.of(context).catalog;
    setState(() {
      _items = catalog.stockList(query: _search.text, lowOnly: _lowOnly);
      _summary = catalog.stockSummary();
    });
  }

  void _onSearch(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), _reload);
  }

  Future<void> _open(StockItem item) async {
    await push<void>(context, ProductStockScreen(productId: item.productId, name: item.name));
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const ScreenHeader(title: 'Stock'),
            Expanded(
              child: RefreshIndicator(
                color: NagawColors.indigo,
                onRefresh: () async => _reload(),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  children: [
                    FutureBuilder<StockSummary>(
                      future: _summary,
                      builder: (context, snap) {
                        final s = snap.data;
                        if (s == null) return const SizedBox(height: 4);
                        return FadeUp(
                          child: Row(
                            children: [
                              Expanded(child: _Count(label: 'Suivis', value: s.tracked, color: NagawColors.indigo)),
                              const SizedBox(width: 8),
                              Expanded(child: _Count(label: 'Bas', value: s.low, color: NagawColors.mangueEncre)),
                              const SizedBox(width: 8),
                              Expanded(child: _Count(label: 'Épuisés', value: s.out, color: const Color(0xFFC62828))),
                            ],
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _search,
                      onChanged: _onSearch,
                      textInputAction: TextInputAction.search,
                      decoration: const InputDecoration(
                        hintText: 'Chercher un produit',
                        prefixIcon: Padding(
                          padding: EdgeInsets.all(12),
                          child: NagawIcon(NagawGlyph.recherche, size: 20, color: NagawColors.texteDoux),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      children: [
                        ChoiceChip(
                          label: const Text('Tous'),
                          selected: !_lowOnly,
                          onSelected: (_) {
                            _lowOnly = false;
                            _reload();
                          },
                        ),
                        ChoiceChip(
                          label: const Text('À commander'),
                          selected: _lowOnly,
                          onSelected: (_) {
                            _lowOnly = true;
                            _reload();
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    AsyncView<List<StockItem>>(
                      future: _items,
                      onRetry: _reload,
                      builder: (context, items) {
                        if (items.isEmpty) {
                          return EmptyState(
                            glyph: NagawGlyph.stock,
                            title: _lowOnly ? 'Rien à commander' : 'Aucun produit',
                            message: _lowOnly ? 'Tous les produits suivis ont assez de stock.' : null,
                          );
                        }
                        return Column(
                          children: [
                            for (final (i, item) in items.indexed)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: FadeUp(index: i.clamp(0, 8).toInt(), child: StockRow(item: item, onTap: () => _open(item))),
                              ),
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

class _Count extends StatelessWidget {
  const _Count({required this.label, required this.value, required this.color});

  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Tile(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$value', style: NagawText.display(24, color: color)),
          Text(label, style: NagawText.small()),
        ],
      ),
    );
  }
}

/// Ligne produit avec son niveau de stock.
class StockRow extends StatelessWidget {
  const StockRow({super.key, required this.item, this.onTap});

  final StockItem item;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Tile(
      onTap: onTap,
      child: Row(
        children: [
          IconChip(
            glyph: NagawGlyph.stock,
            background: switch (item.level) {
              StockLevel.out => const Color(0xFFFDE7E7),
              StockLevel.low => NagawColors.mangueTeinte,
              _ => NagawColors.indigoTeinte,
            },
            ink: switch (item.level) {
              StockLevel.out => const Color(0xFFC62828),
              StockLevel.low => NagawColors.mangueEncre,
              _ => NagawColors.indigo,
            },
            iconSize: 22,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.name, style: NagawText.bodyStrong(), maxLines: 1, overflow: TextOverflow.ellipsis),
                Text('${formatFcfa(item.price)} / ${item.unitLabel}', style: NagawText.small()),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                item.stock == null ? '—' : formatQty(item.stock!),
                style: NagawText.display(20, color: item.level == StockLevel.out ? const Color(0xFFC62828) : NagawColors.nuit),
              ),
              levelBadge(item.level),
            ],
          ),
        ],
      ),
    );
  }
}

Widget levelBadge(StockLevel level) => switch (level) {
      StockLevel.out => const StatusBadge('Épuisé', background: Color(0xFFFDE7E7), foreground: Color(0xFFC62828)),
      StockLevel.low => const StatusBadge('Bas', background: NagawColors.mangueTeinte, foreground: NagawColors.mangueEncre),
      StockLevel.ok => const StatusBadge('OK', background: NagawColors.mentheTeinte, foreground: NagawColors.mentheTexte),
      StockLevel.untracked => const StatusBadge('Non suivi', background: NagawColors.indigoTeinte, foreground: NagawColors.indigo),
    };
