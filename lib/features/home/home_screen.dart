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
import '../../ui/brand/nagaw_logo.dart';
import '../../ui/widgets/buttons.dart';
import '../../ui/widgets/common.dart';
import '../auth/login_screen.dart';
import '../customers/credits_screen.dart';
import '../history/sale_detail_screen.dart';
import '../history/sales_history_screen.dart';
import '../menu/more_screen.dart';
import '../reports/reports_screen.dart';
import '../sale/sale_screen.dart';
import '../stock/stock_screen.dart';

/// Écran 2 — accueil : ventes du jour, une grosse action « Nouvelle vente ».
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late Future<_HomeData> _data;
  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loaded) {
      _loaded = true;
      _data = _load();
    }
  }

  Future<_HomeData> _load() async {
    final scope = AppScope.of(context);
    final results = await Future.wait([
      scope.sales.today(),
      scope.sales.recent(limit: 3),
      scope.catalog.lowStockCount(),
    ]);
    return _HomeData(
      summary: results[0] as DaySummary,
      recent: results[1] as List<SaleListItem>,
      lowStock: results[2] as int,
    );
  }

  Future<void> _refresh() async {
    final next = _load();
    setState(() {
      _data = next;
    });
    await next;
  }

  Future<void> _startSale() async {
    AppScope.of(context).cart.clear();
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SaleScreen()));
    if (mounted) await _refresh();
  }

  Future<void> _chooseShop() async {
    final scope = AppScope.of(context);
    final seller = scope.session.seller;
    if (seller == null) return;
    final picked = await showModalBottomSheet<Shop>(
      context: context,
      backgroundColor: NagawColors.nuage,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Choisir la boutique', style: NagawText.h2),
              const SizedBox(height: 12),
              for (final shop in seller.shops)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color: NagawColors.blanc,
                    borderRadius: NagawRadius.tile,
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      minVerticalPadding: 14,
                      selected: shop.id == seller.shopId,
                      selectedColor: NagawColors.indigo,
                      title: Text(shop.name, style: NagawText.bodyStrong()),
                      subtitle: Text(_roleLabel(shop.role), style: NagawText.small()),
                      trailing: shop.id == seller.shopId
                          ? const NagawIcon(NagawGlyph.valider, color: NagawColors.indigo, semanticLabel: 'Boutique actuelle')
                          : null,
                      onTap: () => Navigator.of(context).pop(shop),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (picked == null || picked.id == seller.shopId || !mounted) return;
    final next = await scope.auth.switchShop(seller, picked);
    if (!mounted) return;
    scope.cart.clear();
    scope.session.signIn(next);
    setState(() {});
    await _refresh();
  }

  static String _roleLabel(SellerRole role) => switch (role) {
        SellerRole.proprietaire => 'Propriétaire',
        SellerRole.gerant => 'Gérant',
        SellerRole.vendeur => 'Vendeur',
      };

  Future<void> _account() async {
    final scope = AppScope.of(context);
    final seller = scope.session.seller;
    final out = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: NagawColors.nuage,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(seller?.displayName ?? '', style: NagawText.h2),
              const SizedBox(height: 4),
              Text(seller?.shopName ?? '', style: NagawText.small()),
              const SizedBox(height: 20),
              ActionButton(
                label: 'Se déconnecter',
                color: NagawColors.nuit,
                textColor: NagawColors.blanc,
                onPressed: () => Navigator.of(context).pop(true),
              ),
            ],
          ),
        ),
      ),
    );
    if (out != true || !mounted) return;
    _signOut();
  }

  void _signOut() {
    final scope = AppScope.of(context);
    scope.session.signOut();
    scope.cart.clear();
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  /// Ouvre un module, puis rafraîchit l'accueil au retour (stock, ventes…).
  Future<void> _go(Widget screen) async {
    await push<void>(context, screen);
    if (mounted) await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final seller = AppScope.of(context).session.seller;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<_HomeData>(
          future: _data,
          builder: (context, snap) {
            final data = snap.data;
            final failed = snap.hasError && snap.connectionState == ConnectionState.done;
            return RefreshIndicator(
              color: NagawColors.indigo,
              onRefresh: _refresh,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 120),
                children: [
                  FadeUp(
                    child: _Header(
                      seller: seller,
                      onAccount: _account,
                      onShop: (seller?.shops.length ?? 0) > 1 ? _chooseShop : null,
                    ),
                  ),
                  const SizedBox(height: 16),
                  FadeUp(
                    index: 1,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Na nga def ?', style: NagawText.small()),
                        const SizedBox(height: 2),
                        Semantics(header: true, child: Text('Bonjour ${seller?.firstName ?? ''}', style: NagawText.h1)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (failed) ...[
                    _LoadError(onRetry: _refresh),
                    const SizedBox(height: 14),
                  ],
                  FadeUp(index: 2, child: _TodayCard(summary: data?.summary)),
                  const SizedBox(height: 14),
                  FadeUp(
                    index: 3,
                    child: _NewSaleButton(onPressed: _startSale),
                  ),
                  const SizedBox(height: 14),
                  FadeUp(
                    index: 4,
                    child: Row(
                      children: [
                        Expanded(
                          child: _Shortcut(
                            glyph: NagawGlyph.stock,
                            label: 'Stock',
                            bg: NagawColors.indigoTeinte,
                            ink: NagawColors.indigo,
                            onTap: () => _go(const StockScreen()),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _Shortcut(
                            glyph: NagawGlyph.rapports,
                            label: 'Rapports',
                            bg: NagawColors.mentheTeinte,
                            ink: NagawColors.mentheEncre,
                            onTap: () => _go(const ReportsScreen()),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _Shortcut(
                            glyph: NagawGlyph.credits,
                            label: 'Crédits',
                            bg: NagawColors.mangueTeinte,
                            ink: NagawColors.mangueEncre,
                            onTap: () => _go(const CreditsScreen()),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if ((data?.lowStock ?? 0) > 0) ...[
                    const SizedBox(height: 12),
                    FadeUp(index: 5, child: _LowStockCard(count: data!.lowStock, onTap: () => _go(const StockScreen(lowOnly: true)))),
                  ],
                  const SizedBox(height: 16),
                  FadeUp(index: 6, child: _RecentSales(
                      sales: data?.recent ?? const [],
                      onOpen: (s) => _go(SaleDetailScreen(saleId: s.id, number: s.number)),
                      onAll: () => _go(const SalesHistoryScreen()),
                    )),
                ],
              ),
            );
          },
        ),
      ),
      extendBody: true,
      bottomNavigationBar: _BottomNav(
        onSell: _startSale,
        onStock: () => _go(const StockScreen()),
        onMore: () => _go(MoreScreen(onSignOut: _signOut)),
      ),
    );
  }
}

class _HomeData {
  const _HomeData({required this.summary, required this.recent, required this.lowStock});

  final DaySummary summary;
  final List<SaleListItem> recent;
  final int lowStock;
}

class _Header extends StatelessWidget {
  const _Header({required this.seller, required this.onAccount, this.onShop});

  final Seller? seller;
  final VoidCallback onAccount;

  /// Non nul quand le compte a plusieurs boutiques.
  final VoidCallback? onShop;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const NagawLogo(animate: true),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('nagaw', style: NagawText.display(21)),
              if (onShop == null)
                Text(seller?.shopName ?? '', style: NagawText.small(), maxLines: 1, overflow: TextOverflow.ellipsis)
              else
                Semantics(
                  button: true,
                  label: 'Boutique : ${seller?.shopName ?? ''}. Changer de boutique',
                  excludeSemantics: true,
                  child: InkWell(
                    onTap: onShop,
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              seller?.shopName ?? '',
                              style: NagawText.smallStrong(color: NagawColors.indigo),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 2),
                          const RotatedBox(
                            quarterTurns: 1,
                            child: NagawIcon(NagawGlyph.suivant, size: 14, color: NagawColors.indigo),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Semantics(
          button: true,
          label: 'Mon compte',
          excludeSemantics: true,
          child: PressScale(
            child: InkWell(
              onTap: onAccount,
              customBorder: const CircleBorder(),
              child: CircleAvatar(
                radius: 22,
                backgroundColor: NagawColors.nuit,
                child: Text(seller?.initials ?? '', style: NagawText.smallStrong(color: NagawColors.blanc)),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _TodayCard extends StatelessWidget {
  const _TodayCard({required this.summary});

  final DaySummary? summary;

  @override
  Widget build(BuildContext context) {
    final s = summary;
    final trend = s?.trendPercent;
    return ClipRRect(
      borderRadius: NagawRadius.card,
      child: ColoredBox(
        color: NagawColors.nuit,
        child: Stack(
          children: [
            const Positioned(right: -24, top: -24, child: DiamondShape(size: 120, color: NagawColors.nuitClaire, stroke: 10)),
            const Positioned(right: 12, top: 12, child: DiamondShape(size: 48, color: NagawColors.indigo)),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('VENTES DU JOUR', style: NagawText.overline(color: NagawColors.texteDoux2)),
                      const SizedBox(height: 6),
                      _AnimatedAmount(value: s?.total ?? 0),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        children: [
                          _Pill(text: '${s?.count ?? 0} ventes', bg: NagawColors.nuitClaire, fg: NagawColors.blanc),
                          if (trend != null)
                            _Pill(
                              text: '${trend >= 0 ? '+' : ''}$trend % vs hier',
                              bg: trend >= 0 ? NagawColors.menthe : NagawColors.mangue,
                              fg: NagawColors.nuit,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const ZigzagStrip(),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Le montant « compte » jusqu'à sa valeur (désactivé en mouvement réduit).
class _AnimatedAmount extends StatelessWidget {
  const _AnimatedAmount({required this.value});

  final int value;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: value.toDouble()),
      duration: NagawMotion.reduced(context) ? Duration.zero : const Duration(milliseconds: 900),
      curve: NagawMotion.curve,
      builder: (context, v, _) => Text.rich(
        TextSpan(
          children: [
            TextSpan(text: formatFcfa(v.round(), withUnit: false), style: NagawText.amount),
            TextSpan(text: '  F CFA', style: NagawText.display(17, color: NagawColors.mangue)),
          ],
        ),
        semanticsLabel: '${formatFcfa(value, withUnit: false)} francs CFA',
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.text, required this.bg, required this.fg});

  final String text;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
      child: Text(text, style: NagawText.smallStrong(color: fg)),
    );
  }
}

class _NewSaleButton extends StatelessWidget {
  const _NewSaleButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(color: NagawColors.mangue.withValues(alpha: 0.5), blurRadius: 24, offset: const Offset(0, 10), spreadRadius: -10),
          ],
        ),
        child: Material(
          color: NagawColors.mangue,
          borderRadius: BorderRadius.circular(22),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            child: SizedBox(
              height: 68,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 0, 10, 0),
                child: Row(
                  children: [
                    Expanded(child: Text('Nouvelle vente', style: NagawText.button().copyWith(fontSize: 19))),
                    Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(color: NagawColors.nuit, borderRadius: BorderRadius.circular(16)),
                      alignment: Alignment.center,
                      child: const NagawIcon(NagawGlyph.scanner, size: 26, color: NagawColors.blanc),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Shortcut extends StatelessWidget {
  const _Shortcut({required this.glyph, required this.label, required this.bg, required this.ink, required this.onTap});

  final NagawGlyph glyph;
  final String label;
  final Color bg;
  final Color ink;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      child: Material(
        color: NagawColors.blanc,
        borderRadius: NagawRadius.tile,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Column(
              children: [
                IconChip(glyph: glyph, background: bg, ink: ink),
                const SizedBox(height: 8),
                Text(label, style: NagawText.smallStrong()),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LowStockCard extends StatelessWidget {
  const _LowStockCard({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      child: Material(
        color: NagawColors.blanc,
        borderRadius: NagawRadius.tile,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                const IconChip(glyph: NagawGlyph.alerte, background: NagawColors.mangueTeinte, ink: NagawColors.mangueEncre, iconSize: 22),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        count == 1 ? '1 produit presque épuisé' : '$count produits presque épuisés',
                        style: NagawText.bodyStrong(),
                      ),
                      Text('Voir et commander', style: NagawText.small()),
                    ],
                  ),
                ),
                const NagawIcon(NagawGlyph.suivant, size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RecentSales extends StatelessWidget {
  const _RecentSales({required this.sales, required this.onOpen, required this.onAll});

  final List<SaleListItem> sales;
  final ValueChanged<SaleListItem> onOpen;
  final VoidCallback onAll;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(
          'Dernières ventes',
          trailing: TextButton(
            onPressed: onAll,
            style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
            child: Text('Tout voir', style: NagawText.smallStrong(color: NagawColors.indigo)),
          ),
        ),
        if (sales.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: const BoxDecoration(color: NagawColors.blanc, borderRadius: NagawRadius.tile),
            child: Text('Aucune vente aujourd\'hui. La première, c\'est maintenant !', style: NagawText.small()),
          )
        else
          for (final s in sales)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: SaleRow(sale: s, onTap: () => onOpen(s)),
            ),
      ],
    );
  }
}

class _BottomNav extends StatelessWidget {
  const _BottomNav({required this.onSell, required this.onStock, required this.onMore});

  final VoidCallback onSell;
  final VoidCallback onStock;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: NagawColors.nuit, borderRadius: BorderRadius.circular(26)),
          child: Row(
            children: [
              const Expanded(child: _NavItem(glyph: NagawGlyph.accueil, label: 'Accueil', selected: true)),
              Expanded(child: _NavItem(glyph: NagawGlyph.vendre, label: 'Vendre', onTap: onSell)),
              Expanded(child: _NavItem(glyph: NagawGlyph.stock, label: 'Stock', onTap: onStock)),
              Expanded(child: _NavItem(glyph: NagawGlyph.plus, label: 'Plus', onTap: onMore)),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({required this.glyph, required this.label, this.selected = false, this.onTap});

  final NagawGlyph glyph;
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? NagawColors.blanc : NagawColors.texteDoux2;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: PressScale(
        child: Material(
          color: selected ? NagawColors.indigo : Colors.transparent,
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: selected ? null : onTap,
            child: SizedBox(
              height: 56,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  NagawIcon(glyph, size: 22, color: color),
                  const SizedBox(height: 3),
                  Text(label, style: NagawText.small(color: color).copyWith(fontSize: 11)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.onRetry});

  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      decoration: const BoxDecoration(color: NagawColors.mangueTeinte, borderRadius: NagawRadius.tile),
      child: Row(
        children: [
          const NagawIcon(NagawGlyph.alerte, size: 22, color: NagawColors.mangueEncre),
          const SizedBox(width: 12),
          Expanded(child: Text('Chiffres du jour indisponibles. Vérifiez la connexion.', style: NagawText.small(color: NagawColors.mangueEncre))),
          TextButton(onPressed: onRetry, child: Text('Réessayer', style: NagawText.smallStrong(color: NagawColors.mangueEncre))),
        ],
      ),
    );
  }
}
