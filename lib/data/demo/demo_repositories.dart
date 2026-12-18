import '../../domain/models.dart';
import '../../domain/repositories.dart';

/// Données de démonstration, en mémoire. À remplacer par les implémentations
/// API (même interfaces). Les produits et prix ci-dessous sont des exemples.
class DemoAuthRepository implements AuthRepository {
  static const _seller = Seller(id: 's-1', firstName: 'Awa', lastName: 'Diop', role: SellerRole.gerant);
  static const _demoPin = '1234';

  @override
  Future<Seller?> pairedSeller() async => _seller;

  @override
  Future<Seller?> verifyPin(String sellerId, String pin) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    return sellerId == _seller.id && pin == _demoPin ? _seller : null;
  }
}

class DemoCatalogRepository implements CatalogRepository {
  final Map<String, Product> _byCode = {
    for (final p in const [
      Product(id: 'p-1', name: 'Riz brisé', unit: 'Sac 25 kg', price: 12500, barcode: '2000000000015', stock: 14),
      Product(id: 'p-2', name: 'Huile', unit: 'Bidon 1 L', price: 1300, barcode: '2000000000022', stock: 3),
      Product(id: 'p-3', name: 'Sucre en morceaux', unit: 'Boîte 1 kg', price: 900, barcode: '2000000000039', stock: 40),
      Product(id: 'p-4', name: 'Lait en poudre', unit: 'Sachet 400 g', price: 2100, barcode: '2000000000046', stock: 2),
    ])
      p.barcode!: p,
  };
  var _nextId = 5;

  @override
  Future<Product?> findByBarcode(String code) async => _byCode[code];

  @override
  Future<Product> createFromCheckout({
    required String barcode,
    required String name,
    required int price,
    required String unit,
  }) async {
    if (_byCode.containsKey(barcode)) throw BarcodeTakenException(barcode);
    final p = Product(id: 'p-${_nextId++}', name: name, unit: unit, price: price, barcode: barcode);
    _byCode[barcode] = p;
    return p;
  }

  @override
  Future<int> lowStockCount() async => _byCode.values.where((p) => p.isLowStock).length;
}

class DemoSalesRepository implements SalesRepository {
  final List<Sale> _sales = [];
  var _nextId = 1;

  @override
  Future<Sale> record({
    required List<CartLine> lines,
    required PaymentMethod method,
    required String sellerId,
    int? cashReceived,
    String? customer,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final sale = Sale(
      id: 'v-${_nextId++}',
      lines: List.unmodifiable(lines),
      method: method,
      createdAt: DateTime.now(),
      sellerId: sellerId,
      cashReceived: cashReceived,
      customer: customer,
    );
    _sales.insert(0, sale);
    return sale;
  }

  @override
  Future<DaySummary> today() async {
    final now = DateTime.now();
    final todays = _sales.where(
      (s) => s.createdAt.year == now.year && s.createdAt.month == now.month && s.createdAt.day == now.day,
    );
    return DaySummary(total: todays.fold(0, (sum, s) => sum + s.total), count: todays.length);
  }

  @override
  Future<List<Sale>> recent({int limit = 5}) async => _sales.take(limit).toList();
}
