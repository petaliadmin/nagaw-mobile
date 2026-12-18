import '../../domain/models.dart';
import '../../domain/repositories.dart';

/// Données de démonstration, en mémoire, sans réseau (`--dart-define=NAGAW_DEMO=true`).
/// L'app affiche alors un bandeau « Démo » : rien n'est présenté comme réel.
class DemoAuthRepository implements AuthRepository {
  static const demoPhone = '221770000000';
  static const demoPin = '1357';
  String? _phone;

  @override
  Future<String?> savedPhone() async => _phone;

  @override
  Future<void> forgetPhone() async => _phone = null;

  @override
  Future<Seller> signIn({required String phone, required String pin}) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    if (phone != demoPhone || pin != demoPin) throw const AuthException('Numéro ou code incorrect.');
    _phone = phone;
    return const Seller(
      id: 's-demo',
      displayName: 'Awa Diop',
      role: SellerRole.gerant,
      shopName: 'Boutique de démonstration',
      shopId: 'shop-1',
      shops: [
        Shop(id: 'shop-1', name: 'Boutique de démonstration', role: SellerRole.gerant),
        Shop(id: 'shop-2', name: 'Dépôt de démonstration', role: SellerRole.vendeur),
      ],
      phone: demoPhone,
    );
  }

  @override
  Future<Seller> switchShop(Seller seller, Shop shop) async => seller.inShop(shop);
}

class DemoCatalogRepository implements CatalogRepository {
  final Map<String, Product> _byCode = {
    for (final p in const [
      Product(id: 'p-1', productId: 'p-1', name: 'Riz brisé', unit: 'sac', price: 12500, barcode: '2000000000015', stock: 14),
      Product(id: 'p-2', productId: 'p-2', name: 'Huile', unit: 'bouteille', price: 1300, barcode: '2000000000022', stock: 3, isLowStock: true),
      Product(id: 'p-3', productId: 'p-3', name: 'Sucre en morceaux', unit: 'paquet', price: 900, barcode: '2000000000039', stock: 40),
      Product(id: 'p-4', productId: 'p-4', name: 'Lait en poudre', unit: 'sachet', price: 2100, barcode: '2000000000046', stock: 2, isLowStock: true),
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
    required String stockUnit,
  }) async {
    if (_byCode.containsKey(barcode)) throw BarcodeTakenException(barcode);
    final id = 'p-${_nextId++}';
    final p = Product(id: id, productId: id, name: name, unit: stockUnits[stockUnit] ?? stockUnit, price: price, barcode: barcode);
    _byCode[barcode] = p;
    return p;
  }

  @override
  Future<int> lowStockCount() async => _byCode.values.where((p) => p.isLowStock).length;
}

class DemoSalesRepository implements SalesRepository {
  final List<Sale> _sales = [];
  var _nextId = 1;

  static const _customers = [
    Customer(id: 'c-1', name: 'Moussa Ndiaye', phone: '221770000001', balance: 4500),
    Customer(id: 'c-2', name: 'Fatou Sow', phone: '221770000002'),
  ];

  @override
  Future<Sale> record({
    required List<CartLine> lines,
    required PaymentMethod method,
    required String sellerId,
    int? cashReceived,
    Customer? customer,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final sale = Sale(
      id: '${_nextId++}',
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
  Future<List<RecentSale>> recent({int limit = 3}) async => [
        for (final s in _sales.take(limit))
          RecentSale(
            occurredAt: s.createdAt,
            total: s.total,
            methodLabel: s.method.label,
            isCash: s.method == PaymentMethod.especes,
          ),
      ];

  @override
  Future<List<Customer>> searchCustomers(String query) async {
    final q = query.trim().toLowerCase();
    return _customers.where((c) => c.name.toLowerCase().contains(q) || c.phone.contains(q)).toList();
  }
}
