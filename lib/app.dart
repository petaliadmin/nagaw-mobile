import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'app_scope.dart';
import 'core/theme/nagaw_theme.dart';
import 'data/demo/demo_repositories.dart';
import 'domain/repositories.dart';
import 'features/auth/login_screen.dart';
import 'features/sale/cart_controller.dart';

class NagawApp extends StatefulWidget {
  const NagawApp({super.key, this.auth, this.catalog, this.sales});

  /// Injectables pour les tests ou l'API réelle ; démo par défaut.
  final AuthRepository? auth;
  final CatalogRepository? catalog;
  final SalesRepository? sales;

  @override
  State<NagawApp> createState() => _NagawAppState();
}

class _NagawAppState extends State<NagawApp> {
  late final AuthRepository _auth = widget.auth ?? DemoAuthRepository();
  late final CatalogRepository _catalog = widget.catalog ?? DemoCatalogRepository();
  late final SalesRepository _sales = widget.sales ?? DemoSalesRepository();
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
      cart: _cart,
      session: _session,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.transparent),
        child: MaterialApp(
          title: 'Nagaw',
          debugShowCheckedModeBanner: false,
          theme: buildNagawTheme(),
          locale: const Locale('fr'),
          supportedLocales: const [Locale('fr')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: const LoginScreen(),
        ),
      ),
    );
  }
}
