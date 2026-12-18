import 'package:shared_preferences/shared_preferences.dart';

import '../../core/config.dart';
import '../../domain/models.dart';
import '../../domain/phone.dart';
import '../../domain/repositories.dart';
import 'api_client.dart';

/// Implémentations branchées sur l'API Nagaw (`docs/API.md` de nagaw-business).
/// Les jetons restent en mémoire : la caisse redemande le code à chaque lancement.

const _phoneKey = 'nagaw.phone';
const _shopKey = 'nagaw.shop';

class ApiAuthRepository implements AuthRepository {
  ApiAuthRepository(this._api);

  final ApiClient _api;

  @override
  Future<String?> savedPhone() async => (await SharedPreferences.getInstance()).getString(_phoneKey);

  @override
  Future<void> forgetPhone() async {
    await (await SharedPreferences.getInstance()).remove(_phoneKey);
    _api
      ..accessToken = null
      ..organizationId = null;
  }

  @override
  Future<Seller> signIn({required String phone, required String pin}) async {
    try {
      final session = await _api.post('/auth/phone/sign-in', {'phone': phone, 'pin': pin}) as Map<String, dynamic>;
      _api.accessToken = session['accessToken'] as String;

      final me = await _api.get('/me') as Map<String, dynamic>;
      final orgs = (me['organizations'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .where((o) => o['status'] == 'active')
          .toList();
      if (orgs.isEmpty) {
        _api.accessToken = null;
        throw const AuthException('Ce compte n\'a pas encore de boutique. Créez-la sur le site Nagaw.');
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_phoneKey, phone);

      final shops = [
        for (final o in orgs)
          Shop(id: o['id'] as String, name: (o['name'] as String?) ?? 'Ma boutique', role: _role(o['role'])),
      ];
      // La dernière boutique utilisée sur ce téléphone, sinon la première.
      final lastId = prefs.getString(_shopKey);
      final shop = shops.firstWhere((x) => x.id == lastId, orElse: () => shops.first);
      _api.organizationId = shop.id;

      final name = (me['displayName'] as String?)?.trim();
      return Seller(
        id: me['id'] as String,
        displayName: name == null || name.isEmpty ? displayPhone(phone, countryCode: AppConfig.defaultCountryCode) : name,
        role: shop.role,
        shopName: shop.name,
        shopId: shop.id,
        shops: shops,
        phone: phone,
      );
    } on ApiException catch (e) {
      _api.accessToken = null;
      throw AuthException(e.code == 'INVALID_CREDENTIALS' ? 'Numéro ou code incorrect.' : e.message);
    }
  }

  static SellerRole _role(Object? role) => switch (role) {
        'owner' => SellerRole.proprietaire,
        'admin' => SellerRole.gerant,
        _ => SellerRole.vendeur,
      };

  @override
  Future<Seller> switchShop(Seller seller, Shop shop) async {
    _api.organizationId = shop.id;
    await (await SharedPreferences.getInstance()).setString(_shopKey, shop.id);
    return seller.inShop(shop);
  }
}

class ApiCatalogRepository implements CatalogRepository {
  ApiCatalogRepository(this._api);

  final ApiClient _api;

  @override
  Future<Product?> findByBarcode(String code) async {
    final List<Map<String, dynamic>> list;
    try {
      list = (await _api.get('/products', query: {'q': code}) as List<dynamic>).cast<Map<String, dynamic>>();
    } on ApiException catch (e) {
      throw BusinessException(e.message, code: e.code);
    }
    for (final p in list) {
      if (p['status'] != 'active') continue;
      if (p['barcode'] == code) return _sellable(p, null);
      for (final u in (p['units'] as List<dynamic>? ?? const []).cast<Map<String, dynamic>>()) {
        if (u['barcode'] == code && u['status'] == 'active') return _sellable(p, u);
      }
    }
    return null;
  }

  Product _sellable(Map<String, dynamic> p, Map<String, dynamic>? unit) {
    if (p['openPrice'] == true) {
      throw const BusinessException('Ce produit a un prix libre : vendez-le depuis le site Nagaw.');
    }
    final productPrice = (p['salePrice'] as num).toInt();
    final level = p['stockLevel'] as String?;
    final stockUnit = p['unit'] as String? ?? 'piece';
    if (unit == null) {
      return Product(
        id: p['id'] as String,
        productId: p['id'] as String,
        name: p['name'] as String,
        unit: stockUnits[stockUnit] ?? stockUnit,
        price: productPrice,
        barcode: p['barcode'] as String?,
        stock: p['stockQuantity'] as num?,
        isLowStock: level == 'low' || level == 'out',
      );
    }
    final factor = (unit['factor'] as num?) ?? 1;
    return Product(
      id: unit['id'] as String,
      productId: p['id'] as String,
      unitId: unit['id'] as String,
      name: p['name'] as String,
      unit: unit['label'] as String,
      // Sans prix propre, l'unité coûte le prix de stock × son facteur (ADR-038).
      price: (unit['salePrice'] as num?)?.toInt() ?? (productPrice * factor).round(),
      barcode: unit['barcode'] as String?,
      isLowStock: level == 'low' || level == 'out',
    );
  }

  @override
  Future<Product> createFromCheckout({
    required String barcode,
    required String name,
    required int price,
    required String stockUnit,
  }) async {
    try {
      final p = await _api.post('/products', {
        'name': name,
        'categoryId': null,
        'unit': stockUnit,
        'salePrice': price,
        'purchasePrice': null,
        'taxRateId': null,
        'barcode': barcode,
        'trackStock': true,
        'lowStockThreshold': null,
        'kind': 'product',
        'openPrice': false,
        'initialStock': null,
        'clientOperationId': uuidV4(),
      }) as Map<String, dynamic>;
      return _sellable(p, null);
    } on ApiException catch (e) {
      if (e.code == 'BARCODE_TAKEN') throw BarcodeTakenException(barcode);
      throw BusinessException(e.message, code: e.code);
    }
  }

  @override
  Future<int> lowStockCount() async => (await _api.get('/products', query: {'stock': 'low'}) as List<dynamic>).length;
}

class ApiSalesRepository implements SalesRepository {
  ApiSalesRepository(this._api);

  final ApiClient _api;

  @override
  Future<Sale> record({
    required List<CartLine> lines,
    required PaymentMethod method,
    required String sellerId,
    int? cashReceived,
    Customer? customer,
  }) async {
    final total = lines.fold<int>(0, (sum, l) => sum + l.subtotal);
    final payment = <String, Object?>{
      'method': switch (method) {
        PaymentMethod.especes => 'cash',
        PaymentMethod.wave || PaymentMethod.orangeMoney => 'mobile_money',
        PaymentMethod.credit => 'credit',
      },
      'amount': total,
      'provider': switch (method) {
        PaymentMethod.wave => 'wave',
        PaymentMethod.orangeMoney => 'orange_money',
        _ => null,
      },
    };
    final body = <String, Object?>{
      'clientOperationId': uuidV4(),
      'customerId': method == PaymentMethod.credit ? customer?.id : null,
      'lines': [
        for (final l in lines)
          {
            'productId': l.product.productId,
            if (l.product.unitId != null) 'productUnitId': l.product.unitId,
            'quantity': l.quantity,
          },
      ],
      'payments': [payment],
      'cashReceived': method == PaymentMethod.especes ? cashReceived : null,
      'expectedTotal': total,
    };
    try {
      final sale = await _api.post('/sales', body) as Map<String, dynamic>;
      return Sale(
        id: '${sale['saleNumber']}',
        lines: List.unmodifiable(lines),
        method: method,
        createdAt: DateTime.tryParse(sale['occurredAt'] as String? ?? '')?.toLocal() ?? DateTime.now(),
        sellerId: sellerId,
        cashReceived: (sale['cashReceived'] as num?)?.toInt(),
        customer: customer,
        serverTotal: (sale['total'] as num?)?.toInt(),
      );
    } on ApiException catch (e) {
      throw BusinessException(e.message, code: e.code);
    }
  }

  static String _day(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  Future<DaySummary> today() async {
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    final results = await Future.wait([
      _api.get('/sales/summary'),
      _api.get('/sales/summary', query: {'day': _day(yesterday)}),
    ]);
    final t = results[0] as Map<String, dynamic>;
    final y = results[1] as Map<String, dynamic>;
    return DaySummary(
      total: (t['total'] as num).toInt(),
      count: (t['count'] as num).toInt(),
      yesterdayTotal: (y['total'] as num?)?.toInt(),
    );
  }

  @override
  Future<List<RecentSale>> recent({int limit = 3}) async {
    final list = (await _api.get('/sales', query: {'limit': '$limit'}) as List<dynamic>).cast<Map<String, dynamic>>();
    return [
      for (final s in list)
        RecentSale(
          occurredAt: DateTime.tryParse(s['occurredAt'] as String? ?? '')?.toLocal() ?? DateTime.now(),
          total: (s['total'] as num).toInt(),
          methodLabel: (s['methods'] as List<dynamic>? ?? const []).map(_methodLabel).toSet().join(' + '),
          isCash: (s['methods'] as List<dynamic>? ?? const []).every((m) => m == 'cash'),
        ),
    ];
  }

  static String _methodLabel(dynamic m) => switch (m) {
        'cash' => 'Espèces',
        'mobile_money' => 'Mobile Money',
        'card' => 'Carte',
        'credit' => 'Crédit',
        _ => '$m',
      };

  @override
  Future<List<Customer>> searchCustomers(String query) async {
    final List<Map<String, dynamic>> list;
    try {
      list = (await _api.get('/customers', query: {'q': query.trim()}) as List<dynamic>).cast<Map<String, dynamic>>();
    } on ApiException catch (e) {
      throw BusinessException(e.message, code: e.code);
    }
    return [
      for (final c in list)
        Customer(
          id: c['id'] as String,
          name: c['name'] as String,
          phone: (c['phone'] as String?) ?? '',
          balance: (c['balance'] as num?)?.toInt() ?? 0,
        ),
    ];
  }
}
