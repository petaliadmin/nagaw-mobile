import 'dart:typed_data';

import 'business.dart';
import 'models.dart';

/// Contrats d'accès aux données. Les écrans ne dépendent que de ces
/// interfaces : démo en mémoire ou API Nagaw (`lib/data/api`).
///
/// Toute erreur métier ou réseau sort en [BusinessException] (message prêt
/// à afficher) ; la connexion lève [AuthException].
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

  /// Produits vendables dont le nom contient [query] (recherche en caisse).
  Future<List<Product>> searchByName(String query);

  /// Création depuis la caisse (gérant ou propriétaire uniquement).
  /// Lève [BarcodeTakenException] si le code existe déjà.
  Future<Product> createFromCheckout({
    required String barcode,
    required String name,
    required int price,
    required String stockUnit,
  });

  Future<int> lowStockCount();

  /// Produits actifs, filtrés par nom et/ou niveau de stock (`low` = bas ou épuisé).
  Future<List<StockItem>> stockList({String query = '', bool lowOnly = false});

  Future<StockSummary> stockSummary();

  Future<StockItem> stockItem(String productId);

  Future<List<StockMovement>> movements(String productId);

  /// Arrivage (tous), perte ou inventaire (gérant, propriétaire).
  /// Rend l'article avec son nouveau stock.
  Future<StockItem> recordMovement(
    String productId, {
    required MovementKind kind,
    num? quantity,
    num? counted,
    int? unitCost,
    String? reason,
  });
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

  Future<List<SaleListItem>> recent({int limit = 3});

  /// Ventes d'un jour (toutes celles de la boutique pour un gérant,
  /// les siennes pour un vendeur).
  Future<List<SaleListItem>> list(DateTime day);

  Future<DaySummary> daySummary(DateTime day);

  Future<SaleDetail> detail(String saleId);

  Future<SaleDetail> cancel(String saleId, String reason);

  Future<MyStats> myStats();
}

abstract interface class CustomersRepository {
  /// Clients actifs dont le nom ou le téléphone contient [query].
  Future<List<Customer>> search(String query);

  /// Clients qui doivent de l'argent, la plus grosse dette d'abord.
  Future<List<Customer>> owing();

  Future<CustomerDetail> detail(String customerId);

  Future<Customer> create({required String name, required String phone});

  /// Remboursement d'une dette (au plus le solde dû).
  Future<CustomerDetail> repay(String customerId, {required int amount, required RepaymentMethod method});
}

abstract interface class ReportsRepository {
  Future<ShopStats> shopStats({required DateTime from, required DateTime to});

  /// Le tiroir-caisse (espèces) de la boutique.
  Future<CashAccount> cashDrawer();

  Future<ExpectedClosing> expectedClosing(String accountId, DateTime day);

  Future<Closing> close(String accountId, {required DateTime day, required int counted, String note = ''});

  Future<List<Expense>> expenses({required DateTime from, required DateTime to});

  Future<List<ExpenseCategory>> expenseCategories();

  Future<Expense> createExpense({
    required String categoryId,
    required String accountId,
    required String label,
    required int amount,
    required DateTime day,
  });
}

abstract interface class InvoicesRepository {
  Future<List<InvoiceItem>> list();

  /// Facture émise (numérotée) d'une vente payée en caisse.
  /// [customerId] : client à facturer si la vente n'en a pas.
  Future<InvoiceItem> invoiceSale(String saleId, {String? customerId});

  /// PDF A4 de la facture.
  Future<Uint8List> pdf(String invoiceId);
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

/// Refus métier de l'API (stock, crédit, total…) ou problème réseau,
/// avec un message prêt à afficher.
class BusinessException implements Exception {
  const BusinessException(this.message, {this.code});

  final String message;
  final String? code;

  @override
  String toString() => message;
}
