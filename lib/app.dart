import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'app_scope.dart';
import 'core/config.dart';
import 'core/theme/nagaw_theme.dart';
import 'data/api/api_client.dart';
import 'data/api/api_repositories.dart';
import 'data/demo/demo_repositories.dart';
import 'domain/repositories.dart';
import 'features/auth/login_screen.dart';
import 'features/sale/cart_controller.dart';

class NagawApp extends StatefulWidget {
  const NagawApp({super.key, this.auth, this.catalog, this.sales, this.demo});

  /// Injectables pour les tests ; sinon API, ou démo si `NAGAW_DEMO=true`.
  final AuthRepository? auth;
  final CatalogRepository? catalog;
  final SalesRepository? sales;
  final bool? demo;

  @override
  State<NagawApp> createState() => _NagawAppState();
}

class _NagawAppState extends State<NagawApp> {
  late final bool _demo = widget.demo ?? AppConfig.demoMode;
  late final ApiClient _api = ApiClient(baseUrl: AppConfig.apiBaseUrl);

  // En démo, les dépôts partagent leurs données (une vente sort le stock…).
  late final DemoCatalogRepository _demoCatalog = DemoCatalogRepository();
  late final DemoCustomersRepository _demoCustomers = DemoCustomersRepository();
  late final DemoSalesRepository _demoSales = DemoSalesRepository(catalog: _demoCatalog, customers: _demoCustomers);

  late final AuthRepository _auth = widget.auth ?? (_demo ? DemoAuthRepository() : ApiAuthRepository(_api));
  late final CatalogRepository _catalog = widget.catalog ?? (_demo ? _demoCatalog : ApiCatalogRepository(_api));
  late final SalesRepository _sales = widget.sales ?? (_demo ? _demoSales : ApiSalesRepository(_api));
  late final CustomersRepository _customers = _demo ? _demoCustomers : ApiCustomersRepository(_api);
  late final ReportsRepository _reports = _demo ? DemoReportsRepository(sales: _demoSales) : ApiReportsRepository(_api);
  late final InvoicesRepository _invoices = _demo ? DemoInvoicesRepository(sales: _demoSales) : ApiInvoicesRepository(_api);
  final _cart = CartController();
  final _session = SessionController();

  @override
  void dispose() {
    _cart.dispose();
    _session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      auth: _auth,
      catalog: _catalog,
      sales: _sales,
      customers: _customers,
      reports: _reports,
      invoices: _invoices,
      cart: _cart,
      session: _session,
      demo: _demo,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.transparent),
        child: MaterialApp(
          title: 'Nagaw',
          debugShowCheckedModeBanner: false,
          theme: buildNagawTheme(),
          locale: const Locale('fr'),
          supportedLocales: const [Locale('fr')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: (context, child) => _demo
              ? Banner(
                  message: 'DÉMO',
                  location: BannerLocation.topEnd,
                  color: const Color(0xFFFF7A1A),
                  textStyle: const TextStyle(color: Color(0xFF14122B), fontWeight: FontWeight.w800, fontSize: 11),
                  child: child ?? const SizedBox.shrink(),
                )
              : child ?? const SizedBox.shrink(),
          home: const LoginScreen(),
        ),
      ),
    );
  }
}
