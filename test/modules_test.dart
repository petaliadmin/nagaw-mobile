import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nagaw/app_scope.dart';
import 'package:nagaw/core/theme/nagaw_theme.dart';
import 'package:nagaw/data/demo/demo_repositories.dart';
import 'package:nagaw/domain/models.dart';
import 'package:nagaw/features/customers/credits_screen.dart';
import 'package:nagaw/features/history/sales_history_screen.dart';
import 'package:nagaw/features/menu/more_screen.dart';
import 'package:nagaw/features/reports/cash_screen.dart';
import 'package:nagaw/features/reports/reports_screen.dart';
import 'package:nagaw/features/sale/cart_controller.dart';
import 'package:nagaw/features/stock/stock_screen.dart';

/// Parcours des modules sur les données de démonstration.
/// Les animations en boucle empêchent `pumpAndSettle` : on avance l'horloge.
class _Demo {
  _Demo() {
    sales = DemoSalesRepository(catalog: catalog, customers: customers, latency: Duration.zero);
    reports = DemoReportsRepository(sales: sales);
    invoices = DemoInvoicesRepository(sales: sales);
  }

  final catalog = DemoCatalogRepository();
  final customers = DemoCustomersRepository();
  late final DemoSalesRepository sales;
  late final DemoReportsRepository reports;
  late final DemoInvoicesRepository invoices;
  final cart = CartController();
  final session = SessionController();

  Widget wrap(Widget screen, {SellerRole role = SellerRole.gerant}) {
    session.signIn(Seller(id: 's-1', displayName: 'Awa Diop', role: role, shopName: 'Boutique test'));
    return AppScope(
      auth: DemoAuthRepository(),
      catalog: catalog,
      sales: sales,
      customers: customers,
      reports: reports,
      invoices: invoices,
      cart: cart,
      session: session,
      demo: true,
      child: MaterialApp(
        theme: buildNagawTheme(),
        locale: const Locale('fr'),
        supportedLocales: const [Locale('fr')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: screen,
      ),
    );
  }
}

Future<void> advance(WidgetTester tester, [int ms = 800]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> setPhone(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(const Size(390, 844));
  addTearDown(() => tester.binding.setSurfaceSize(null));
}

void main() {
  testWidgets('stock : un arrivage augmente le stock', (tester) async {
    await setPhone(tester);
    final demo = _Demo();
    await tester.pumpWidget(demo.wrap(const StockScreen()));
    await advance(tester);

    expect(find.text('Huile'), findsOneWidget);
    expect(find.text('Épuisé'), findsOneWidget); // lait en poudre à 0

    await tester.tap(find.text('Huile'));
    await advance(tester);
    expect(find.text('3 bouteille'), findsOneWidget);

    await tester.tap(find.text('Arrivage'));
    await advance(tester);
    await tester.enterText(find.byType(TextFormField).first, '10');
    await tester.tap(find.text('Enregistrer'));
    await advance(tester, 1200);

    expect(find.text('13 bouteille'), findsOneWidget);
    expect(find.text('+10'), findsOneWidget);
  });

  testWidgets('stock : un vendeur ne voit ni perte ni inventaire', (tester) async {
    await setPhone(tester);
    final demo = _Demo();
    await tester.pumpWidget(demo.wrap(const StockScreen(), role: SellerRole.vendeur));
    await advance(tester);
    await tester.tap(find.text('Riz brisé'));
    await advance(tester);

    expect(find.text('Arrivage'), findsOneWidget);
    expect(find.text('Perte'), findsNothing);
    expect(find.text('Inventaire'), findsNothing);
  });

  testWidgets('crédits : rembourser toute la dette', (tester) async {
    await setPhone(tester);
    final demo = _Demo();
    await tester.pumpWidget(demo.wrap(const CreditsScreen()));
    await advance(tester);

    expect(find.text('Moussa Ndiaye'), findsOneWidget);
    await tester.tap(find.text('Moussa Ndiaye'));
    await advance(tester);
    await tester.tap(find.text('Encaisser un remboursement'));
    await advance(tester);
    await tester.tap(find.text('Enregistrer')); // montant prérempli : tout le solde
    await advance(tester, 1200);

    expect(find.text('RIEN À PAYER'), findsOneWidget);
    expect(find.textContaining('Remboursement'), findsWidgets);
  });

  testWidgets('ventes : annuler une vente avec un motif', (tester) async {
    await setPhone(tester);
    final demo = _Demo();
    final riz = (await demo.catalog.findByBarcode('2000000000015'))!;
    await demo.sales.record(
      lines: [CartLine(product: riz, quantity: 2)],
      method: PaymentMethod.especes,
      sellerId: 's-1',
      cashReceived: 25000,
    );

    await tester.pumpWidget(demo.wrap(const SalesHistoryScreen()));
    await advance(tester);
    expect(find.text('Vente n° 1'), findsOneWidget);

    await tester.tap(find.text('Vente n° 1'));
    await advance(tester);
    await tester.ensureVisible(find.text('Annuler la vente'));
    await tester.tap(find.text('Annuler la vente'));
    await advance(tester);
    await tester.enterText(find.byType(TextFormField), 'Erreur de saisie');
    await tester.tap(find.descendant(of: find.byType(BottomSheet), matching: find.text('Annuler la vente')));
    await advance(tester, 1200);

    expect(find.text('Vente annulée : Erreur de saisie'), findsOneWidget);
    expect((await demo.catalog.stockItem('p-1')).stock, 14); // remis en stock
  });

  testWidgets('caisse : clôture avec écart affiché', (tester) async {
    await setPhone(tester);
    final demo = _Demo();
    final huile = (await demo.catalog.findByBarcode('2000000000022'))!;
    await demo.sales.record(lines: [CartLine(product: huile, quantity: 1)], method: PaymentMethod.especes, sellerId: 's-1');

    await tester.pumpWidget(demo.wrap(const CashScreen()));
    await advance(tester);
    expect(find.text('Compter et clôturer'), findsOneWidget);

    await tester.tap(find.text('Compter et clôturer'));
    await advance(tester);
    await tester.enterText(find.byType(TextFormField).first, '1000');
    await tester.pump();
    expect(find.textContaining('Écart'), findsOneWidget);
    await tester.tap(find.text('Clôturer la journée'));
    await advance(tester, 1200);

    expect(find.textContaining('écart de'), findsWidgets);
    expect(find.text('Compter et clôturer'), findsNothing);
  });

  testWidgets('rapports : le gérant voit la boutique, le vendeur ses chiffres', (tester) async {
    await setPhone(tester);
    final demo = _Demo();
    await tester.pumpWidget(demo.wrap(const ReportsScreen()));
    await advance(tester);
    expect(find.text('Rapports'), findsOneWidget);
    expect(find.text('CHIFFRE D\'AFFAIRES'), findsOneWidget);

    final seller = _Demo();
    await tester.pumpWidget(seller.wrap(const ReportsScreen(), role: SellerRole.vendeur));
    await advance(tester);
    expect(find.text('Mes chiffres'), findsOneWidget);
    expect(find.text('MES VENTES AUJOURD\'HUI'), findsOneWidget);
  });

  testWidgets('menu Plus : modules selon le rôle', (tester) async {
    await setPhone(tester);
    final demo = _Demo();
    await tester.pumpWidget(demo.wrap(MoreScreen(onSignOut: () {})));
    await advance(tester);
    expect(find.text('Caisse du jour'), findsOneWidget);
    expect(find.text('Factures'), findsOneWidget);

    final seller = _Demo();
    await tester.pumpWidget(seller.wrap(MoreScreen(onSignOut: () {}), role: SellerRole.vendeur));
    await advance(tester);
    expect(find.text('Caisse du jour'), findsNothing);
    expect(find.text('Mes chiffres'), findsOneWidget);
  });
}
