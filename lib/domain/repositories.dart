import 'models.dart';

/// Contrats d'accès aux données. Les écrans ne dépendent que de ces
/// interfaces : démo en mémoire ou API Nagaw (`lib/data/api`).
abstract interface class AuthRepository {
  /// Numéro mémorisé sur ce téléphone (chiffres internationaux), ou null.
  Future<String?> savedPhone();

  Future<void> forgetPhone();

  /// Ouvre la session. Lève [AuthException] si le code est faux, le
  /// numéro bloqué, ou si le compte n'a aucune boutique.
  Future<Seller> signIn({required String phone, required String pin});

  /// Travaille désormais dans [shop] (mémorisée pour les prochaines connexions).
  Future<Seller> switchShop(Seller seller, Shop shop);
}

abstract interface class CatalogRepository {
  /// [code] doit déjà être canonique (voir `canonicalBarcode`).
  /// Trouve un produit ou une de ses unités de vente (paquet, carton…).
  Future<Product?> findByBarcode(String code);

  /// Création depuis la caisse (gérant ou propriétaire uniquement).
  /// Lève [BarcodeTakenException] si le code existe déjà.
  Future<Product> createFromCheckout({
    required String barcode,
    required String name,
    required int price,
    required String stockUnit,
  });

  Future<int> lowStockCount();
}

abstract interface class SalesRepository {
  Future<Sale> record({
    required List<CartLine> lines,
    required PaymentMethod method,
    required String sellerId,
    int? cashReceived,
    Customer? customer,
  });

  Future<DaySummary> today();

  Future<List<RecentSale>> recent({int limit = 3});

  /// Clients actifs dont le nom ou le téléphone contient [query].
  Future<List<Customer>> searchCustomers(String query);
}

class AuthException implements Exception {
  const AuthException(this.message);

  /// Message prêt à afficher, en français.
  final String message;

  @override
  String toString() => message;
}

class BarcodeTakenException implements Exception {
  const BarcodeTakenException(this.code);

  final String code;

  @override
  String toString() => 'BARCODE_TAKEN: $code';
}

/// Refus métier de l'API (stock, crédit, total…), message prêt à afficher.
class BusinessException implements Exception {
  const BusinessException(this.message, {this.code});

  final String message;
  final String? code;

  @override
  String toString() => message;
}
