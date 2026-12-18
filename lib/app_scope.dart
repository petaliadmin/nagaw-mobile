import 'package:flutter/widgets.dart';

import 'domain/models.dart';
import 'domain/repositories.dart';
import 'features/sale/cart_controller.dart';

/// Dépendances de l'app, accessibles partout via `AppScope.of(context)`.
/// Pas de paquet de gestion d'état : un InheritedWidget suffit à cette taille.
class AppScope extends InheritedWidget {
  const AppScope({
    super.key,
    required this.auth,
    required this.catalog,
    required this.sales,
    required this.cart,
    required this.session,
    this.demo = false,
    required super.child,
  });

  final AuthRepository auth;
  final CatalogRepository catalog;
  final SalesRepository sales;
  final CartController cart;
  final SessionController session;

  /// Données de démonstration (aucun appel réseau).
  final bool demo;

  static AppScope of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope introuvable au-dessus de ce widget');
    return scope!;
  }

  @override
  bool updateShouldNotify(AppScope old) =>
      auth != old.auth || catalog != old.catalog || sales != old.sales || cart != old.cart || session != old.session || demo != old.demo;
}

/// Vendeur connecté.
class SessionController extends ChangeNotifier {
  Seller? _seller;

  Seller? get seller => _seller;

  void signIn(Seller seller) {
    _seller = seller;
    notifyListeners();
  }

  void signOut() {
    _seller = null;
    notifyListeners();
  }
}
