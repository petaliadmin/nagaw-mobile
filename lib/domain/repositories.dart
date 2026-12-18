import 'models.dart';

/// Contrats d'accès aux données. L'app ne dépend que de ces interfaces :
/// la version de démo ([lib/data/demo]) se remplace par l'API Nagaw sans
/// toucher aux écrans.
abstract interface class AuthRepository {
  /// Vendeur dont le téléphone est appairé (affiché sur l'écran de code).
  Future<Seller?> pairedSeller();

  /// Vérifie le code à 4 chiffres. Rend null si le code est faux.
  Future<Seller?> verifyPin(String sellerId, String pin);
}

abstract interface class CatalogRepository {
  /// [code] doit déjà être canonique (voir `canonicalBarcode`).
  Future<Product?> findByBarcode(String code);

  /// Création depuis la caisse (gérant ou propriétaire uniquement).
  /// Lève [BarcodeTakenException] si le code existe déjà.
  Future<Product> createFromCheckout({
    required String barcode,
    required String name,
    required int price,
    required String unit,
  });

  Future<int> lowStockCount();
}

abstract interface class SalesRepository {
  Future<Sale> record({
    required List<CartLine> lines,
    required PaymentMethod method,
    required String sellerId,
    int? cashReceived,
    String? customer,
  });

  Future<DaySummary> today();

  Future<List<Sale>> recent({int limit = 5});
}

class BarcodeTakenException implements Exception {
  const BarcodeTakenException(this.code);

  final String code;

  @override
  String toString() => 'BARCODE_TAKEN: $code';
}
