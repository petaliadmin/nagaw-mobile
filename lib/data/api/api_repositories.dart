import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

import '../../core/config.dart';
import '../../domain/business.dart';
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

/// Toute erreur d'API devient un [BusinessException] au message lisible.
Future<T> _guard<T>(Future<T> Function() call) async {
  try {
    return await call();
  } on ApiException catch (e) {
    throw BusinessException(e.message, code: e.code);
  }
}

List<Map<String, dynamic>> _list(dynamic json) => (json as List<dynamic>).cast<Map<String, dynamic>>();

int _int(dynamic v) => (v as num?)?.toInt() ?? 0;

DateTime _at(dynamic v) => DateTime.tryParse(v as String? ?? '')?.toLocal() ?? DateTime.now();

String _methodLabel(dynamic m) => switch (m) {
      'cash' => 'Espèces',
      'mobile_money' => 'Mobile Money',
      'card' => 'Carte',
      'credit' => 'Crédit',
      _ => '$m',
    };

String _paymentLabel(Map<String, dynamic> p) => switch ((p['method'], p['provider'])) {
      ('mobile_money', 'wave') => 'Wave',
      ('mobile_money', 'orange_money') => 'Orange Money',
      ('mobile_money', 'free_money') => 'Free Money',
      (final m, _) => _methodLabel(m),
    };

class ApiCatalogRepository implements CatalogRepository {
  ApiCatalogRepository(this._api);

  final ApiClient _api;

  @override
  Future<Product?> findByBarcode(String code) async {
    final list = await _guard(() async => _list(await _api.get('/products', query: {'q': code})));
    for (final p in list) {
      if (p['status'] != 'active') continue;
      if (p['barcode'] == code) return _sellable(p, null);
      for (final u in (p['units'] as List<dynamic>? ?? const []).cast<Map<String, dynamic>>()) {
        if (u['barcode'] == code && u['status'] == 'active') return _sellable(p, u);
      }
    }
    return null;
  }

  @override
  Future<List<Product>> searchByName(String query) async {
    final list = await _guard(() async => _list(await _api.get('/products', query: {'q': query.trim()})));
    return [
      for (final p in list)
        if (p['status'] == 'active' && p['openPrice'] != true) _sellable(p, null),
    ];
  }

  Product _sellable(Map<String, dynamic> p, Map<String, dynamic>? unit) {
    if (p['openPrice'] == true) {
      throw const BusinessException('Ce produit a un prix libre : vendez-le depuis le site Nagaw.');
    }
    final productPrice = _int(p['salePrice']);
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

  static StockItem _stockItem(Map<String, dynamic> p) {
    final unit = p['unit'] as String? ?? 'piece';
    final tracked = p['trackStock'] == true;
    return StockItem(
      productId: p['id'] as String,
      name: p['name'] as String,
      unitLabel: stockUnits[unit] ?? unit,
      price: _int(p['salePrice']),
      stock: tracked ? p['stockQuantity'] as num? : null,
      level: switch (p['stockLevel']) {
        'out' => StockLevel.out,
        'low' => StockLevel.low,
        'ok' => StockLevel.ok,
        _ => StockLevel.untracked,
      },
      threshold: p['lowStockThreshold'] as num?,
      barcode: p['barcode'] as String?,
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
  Future<int> lowStockCount() =>
      _guard(() async => (await _api.get('/products', query: {'stock': 'low'}) as List<dynamic>).length);

  @override
  Future<List<StockItem>> stockList({String query = '', bool lowOnly = false}) => _guard(() async {
        final list = _list(await _api.get('/products', query: {
          if (query.trim().isNotEmpty) 'q': query.trim(),
          if (lowOnly) 'stock': 'low',
        }));
        return [for (final p in list) _stockItem(p)];
      });

  @override
  Future<StockSummary> stockSummary() => _guard(() async {
        final s = await _api.get('/stock/summary') as Map<String, dynamic>;
        return StockSummary(
          tracked: _int(s['trackedProducts']),
          low: _int(s['lowStock']),
          out: _int(s['outOfStock']),
          value: _int(s['stockValue']),
        );
      });

  @override
  Future<StockItem> stockItem(String productId) =>
      _guard(() async => _stockItem(await _api.get('/products/$productId') as Map<String, dynamic>));

  @override
  Future<List<StockMovement>> movements(String productId) => _guard(() async {
        final list = _list(await _api.get('/products/$productId/movements'));
        return [
          for (final m in list)
            StockMovement(
              kind: switch (m['kind']) {
                'initial' => MovementKind.initial,
                'purchase' => MovementKind.purchase,
                'sale' => MovementKind.sale,
                'return' => MovementKind.returned,
                'loss' => MovementKind.loss,
                'inventory' => MovementKind.inventory,
                _ => MovementKind.adjustment,
              },
              quantity: (m['quantity'] as num?) ?? 0,
              occurredAt: _at(m['occurredAt']),
              reason: m['reason'] as String?,
              by: (m['createdBy'] as Map<String, dynamic>?)?['email'] as String?,
            ),
        ];
      });

  @override
  Future<StockItem> recordMovement(
    String productId, {
    required MovementKind kind,
    num? quantity,
    num? counted,
    int? unitCost,
    String? reason,
  }) =>
      _guard(() async {
        final body = switch (kind) {
          MovementKind.purchase => {
              'kind': 'purchase',
              'quantity': quantity,
              'unitCost': unitCost,
              'supplierId': null,
              'clientOperationId': uuidV4(),
            },
          MovementKind.loss => {
              'kind': 'loss',
              'quantity': quantity,
              'reason': reason,
              'clientOperationId': uuidV4(),
            },
          MovementKind.inventory => {
              'kind': 'inventory',
              'countedQuantity': counted,
              'reason': (reason == null || reason.trim().isEmpty) ? null : reason.trim(),
              'clientOperationId': uuidV4(),
            },
          _ => throw ArgumentError('Mouvement non saisissable : $kind'),
        };
        final res = await _api.post('/products/$productId/movements', body) as Map<String, dynamic>;
        return _stockItem(res['product'] as Map<String, dynamic>);
      });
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
    final sale = await _guard(() async => await _api.post('/sales', body) as Map<String, dynamic>);
    return Sale(
      id: '${sale['saleNumber']}',
      lines: List.unmodifiable(lines),
      method: method,
      createdAt: _at(sale['occurredAt']),
      sellerId: sellerId,
      cashReceived: (sale['cashReceived'] as num?)?.toInt(),
      customer: customer,
      serverTotal: (sale['total'] as num?)?.toInt(),
    );
  }

  @override
  Future<DaySummary> today() => _guard(() async {
        final yesterday = DateTime.now().subtract(const Duration(days: 1));
        final results = await Future.wait([
          _api.get('/sales/summary'),
          _api.get('/sales/summary', query: {'day': dayKey(yesterday)}),
        ]);
        final t = results[0] as Map<String, dynamic>;
        final y = results[1] as Map<String, dynamic>;
        return DaySummary(total: _int(t['total']), count: _int(t['count']), yesterdayTotal: (y['total'] as num?)?.toInt());
      });

  @override
  Future<DaySummary> daySummary(DateTime day) => _guard(() async {
        final t = await _api.get('/sales/summary', query: {'day': dayKey(day)}) as Map<String, dynamic>;
        return DaySummary(total: _int(t['total']), count: _int(t['count']));
      });

  static SaleListItem _item(Map<String, dynamic> s) {
    final methods = (s['methods'] as List<dynamic>? ?? const []);
    return SaleListItem(
      id: s['id'] as String,
      number: _int(s['saleNumber']),
      occurredAt: _at(s['occurredAt']),
      total: _int(s['total']),
      methodLabel: methods.map(_methodLabel).toSet().join(' + '),
      isCash: methods.isNotEmpty && methods.every((m) => m == 'cash'),
      itemCount: _int(s['itemCount']),
      customerName: s['customerName'] as String?,
      cancelled: s['status'] == 'cancelled',
    );
  }

  @override
  Future<List<SaleListItem>> recent({int limit = 3}) =>
      _guard(() async => [for (final s in _list(await _api.get('/sales', query: {'limit': '$limit'}))) _item(s)]);

  @override
  Future<List<SaleListItem>> list(DateTime day) =>
      _guard(() async => [for (final s in _list(await _api.get('/sales', query: {'day': dayKey(day)}))) _item(s)]);

  static SaleDetail _detail(Map<String, dynamic> s) {
    final customer = s['customer'] as Map<String, dynamic>?;
    final payments = _list(s['payments'] ?? const []);
    return SaleDetail(
      id: s['id'] as String,
      number: _int(s['saleNumber']),
      occurredAt: _at(s['occurredAt']),
      lines: [
        for (final l in _list(s['lines'] ?? const []))
          SaleDetailLine(
            label: l['label'] as String,
            quantityText: l['unitLabel'] != null && l['productUnitId'] != null
                ? '${formatQty(l['quantity'] as num)} × ${l['unitLabel']}'
                : '${formatQty(l['quantity'] as num)} ${l['unitLabel'] ?? stockUnits[l['unit']] ?? ''}'.trim(),
            total: _int(l['lineTotal']),
          ),
      ],
      payments: [for (final p in payments) (_paymentLabel(p), _int(p['amount']))],
      total: _int(s['total']),
      discount: _int(s['discount']),
      isCredit: payments.any((p) => p['method'] == 'credit'),
      customer: customer == null
          ? null
          : Customer(id: customer['id'] as String, name: customer['name'] as String, phone: (customer['phone'] as String?) ?? ''),
      seller: (s['seller'] as Map<String, dynamic>?)?['email'] as String?,
      cashReceived: (s['cashReceived'] as num?)?.toInt(),
      changeGiven: (s['changeGiven'] as num?)?.toInt(),
      cancelReason: (s['cancellation'] as Map<String, dynamic>?)?['reason'] as String?,
    );
  }

  @override
  Future<SaleDetail> detail(String saleId) =>
      _guard(() async => _detail(await _api.get('/sales/$saleId') as Map<String, dynamic>));

  @override
  Future<SaleDetail> cancel(String saleId, String reason) => _guard(
        () async => _detail(await _api.post('/sales/$saleId/cancel', {'reason': reason.trim()}) as Map<String, dynamic>),
      );

  @override
  Future<MyStats> myStats() => _guard(() async {
        final s = await _api.get('/sales/my-stats') as Map<String, dynamic>;
        DayTotals day(Map<String, dynamic> d) => DayTotals(day: parseDay(d['day'] as String), count: _int(d['count']), total: _int(d['total']));
        final week = s['week'] as Map<String, dynamic>;
        return MyStats(
          today: day(s['today'] as Map<String, dynamic>),
          days: [for (final d in _list(s['days'])) day(d)],
          weekTotal: _int(week['total']),
          weekCount: _int(week['count']),
          averageBasket: _int(week['averageBasket']),
          topProducts: [
            for (final p in _list(s['topProducts']))
              ProductFigure(label: p['label'] as String, quantity: (p['quantity'] as num?) ?? 0, total: _int(p['total'])),
          ],
        );
      });
}

class ApiCustomersRepository implements CustomersRepository {
  ApiCustomersRepository(this._api);

  final ApiClient _api;

  static Customer _customer(Map<String, dynamic> c) => Customer(
        id: c['id'] as String,
        name: c['name'] as String,
        phone: (c['phone'] as String?) ?? '',
        balance: _int(c['balance']),
      );

  @override
  Future<List<Customer>> search(String query) => _guard(
        () async => [for (final c in _list(await _api.get('/customers', query: {'q': query.trim()}))) _customer(c)],
      );

  @override
  Future<List<Customer>> owing() => _guard(() async {
        final list = [for (final c in _list(await _api.get('/customers', query: {'owing': 'true'}))) _customer(c)];
        return list..sort((a, b) => b.balance.compareTo(a.balance));
      });

  @override
  Future<CustomerDetail> detail(String customerId) => _guard(() async {
        final c = await _api.get('/customers/$customerId') as Map<String, dynamic>;
        return CustomerDetail(
          customer: _customer(c),
          creditLimit: (c['creditLimit'] as num?)?.toInt(),
          activity: [
            for (final a in _list(c['activity'] ?? const []))
              CustomerActivity(
                isRepayment: a['kind'] == 'repayment',
                amount: _int(a['amount']),
                at: _at(a['at']),
                saleNumber: (a['saleNumber'] as num?)?.toInt(),
                methodLabel: a['method'] == null ? null : _methodLabel(a['method']),
              ),
          ],
        );
      });

  @override
  Future<Customer> create({required String name, required String phone}) => _guard(
        () async => _customer(await _api.post('/customers', {
          'name': name.trim(),
          'phone': phone.trim(),
          'clientOperationId': uuidV4(),
        }) as Map<String, dynamic>),
      );

  @override
  Future<CustomerDetail> repay(String customerId, {required int amount, required RepaymentMethod method}) async {
    await _guard(() => _api.post('/customers/$customerId/payments', {
          'method': method == RepaymentMethod.especes ? 'cash' : 'mobile_money',
          'amount': amount,
          'provider': switch (method) {
            RepaymentMethod.wave => 'wave',
            RepaymentMethod.orangeMoney => 'orange_money',
            RepaymentMethod.especes => null,
          },
          'clientOperationId': uuidV4(),
        }));
    return detail(customerId);
  }
}

class ApiReportsRepository implements ReportsRepository {
  ApiReportsRepository(this._api);

  final ApiClient _api;

  @override
  Future<ShopStats> shopStats({required DateTime from, required DateTime to}) => _guard(() async {
        final s = await _api.get('/stats/summary', query: {'from': dayKey(from), 'to': dayKey(to)}) as Map<String, dynamic>;
        final margin = s['margin'] as Map<String, dynamic>? ?? const {};
        final byMethod = (s['byMethod'] as Map<String, dynamic>? ?? const {})
            .entries
            .where((e) => _int(e.value) > 0)
            .map((e) => (_methodLabel(e.key), _int(e.value)))
            .toList()
          ..sort((a, b) => b.$2.compareTo(a.$2));
        return ShopStats(
          revenue: _int(s['revenue']),
          salesCount: _int(s['salesCount']),
          averageBasket: _int(s['averageBasket']),
          margin: _int(margin['amount']),
          marginCoveragePercent: (_int(margin['coverageBasisPoints']) / 100).round(),
          expenses: _int(s['expenses']),
          byMethod: byMethod,
          days: [
            for (final d in _list(s['days'] ?? const []))
              DayTotals(day: parseDay(d['day'] as String), count: _int(d['count']), total: _int(d['revenue'])),
          ],
          topProducts: [
            for (final p in _list(s['topProducts'] ?? const []))
              ProductFigure(label: p['label'] as String, quantity: (p['quantity'] as num?) ?? 0, total: _int(p['revenue'])),
          ],
        );
      });

  @override
  Future<CashAccount> cashDrawer() => _guard(() async {
        final t = await _api.get('/treasury') as Map<String, dynamic>;
        final accounts = _list(t['accounts'] ?? const []);
        final drawer = accounts.firstWhere(
          (a) => a['kind'] == 'cash',
          orElse: () => throw const BusinessException('Aucune caisse en espèces dans cette boutique.'),
        );
        return CashAccount(id: drawer['id'] as String, name: drawer['name'] as String, balance: _int(drawer['balance']), isDrawer: true);
      });

  static Closing _closing(Map<String, dynamic> c) => Closing(
        expected: _int(c['expectedAmount']),
        counted: _int(c['countedAmount']),
        difference: _int(c['difference']),
        note: (c['note'] as String?) ?? '',
      );

  @override
  Future<ExpectedClosing> expectedClosing(String accountId, DateTime day) => _guard(() async {
        final e = await _api.get('/treasury/closings/expected', query: {'cashAccountId': accountId, 'day': dayKey(day)})
            as Map<String, dynamic>;
        final c = e['closing'] as Map<String, dynamic>?;
        return ExpectedClosing(
          expected: _int(e['expectedAmount']),
          moneyIn: _int(e['moneyIn']),
          moneyOut: _int(e['moneyOut']),
          closing: c == null ? null : _closing(c),
        );
      });

  @override
  Future<Closing> close(String accountId, {required DateTime day, required int counted, String note = ''}) => _guard(
        () async => _closing(await _api.post('/treasury/closings', {
          'cashAccountId': accountId,
          'day': dayKey(day),
          'countedAmount': counted,
          'note': note.trim(),
          'clientOperationId': uuidV4(),
        }) as Map<String, dynamic>),
      );

  static Expense _expense(Map<String, dynamic> e) => Expense(
        id: e['id'] as String,
        number: (e['number'] as String?) ?? '',
        label: e['label'] as String,
        category: ((e['category'] as Map<String, dynamic>?)?['name'] as String?) ?? '',
        amount: _int(e['amount']),
        day: parseDay(e['occurredOn'] as String),
        cancelled: e['status'] == 'cancelled',
      );

  @override
  Future<List<Expense>> expenses({required DateTime from, required DateTime to}) => _guard(
        () async => [
          for (final e in _list(await _api.get('/expenses', query: {'from': dayKey(from), 'to': dayKey(to)}))) _expense(e),
        ],
      );

  @override
  Future<List<ExpenseCategory>> expenseCategories() => _guard(
        () async => [
          for (final c in _list(await _api.get('/expense-categories')))
            if (c['status'] != 'archived') ExpenseCategory(id: c['id'] as String, name: c['name'] as String),
        ],
      );

  @override
  Future<Expense> createExpense({
    required String categoryId,
    required String accountId,
    required String label,
    required int amount,
    required DateTime day,
  }) =>
      _guard(
        () async => _expense(await _api.post('/expenses', {
          'categoryId': categoryId,
          'cashAccountId': accountId,
          'label': label.trim(),
          'amount': amount,
          'occurredOn': dayKey(day),
          'clientOperationId': uuidV4(),
        }) as Map<String, dynamic>),
      );
}

class ApiInvoicesRepository implements InvoicesRepository {
  ApiInvoicesRepository(this._api);

  final ApiClient _api;

  static String _state(Map<String, dynamic> d) {
    if (d['status'] == 'draft') return 'Brouillon';
    if (d['status'] == 'cancelled') return 'Annulée';
    if (d['kind'] == 'credit_note') return 'Avoir';
    return switch (d['paymentState']) {
      'paid' => 'Payée',
      'partially_paid' => 'Payée en partie',
      _ => d['overdue'] == true ? 'En retard' : 'À encaisser',
    };
  }

  @override
  Future<List<InvoiceItem>> list() => _guard(
        () async => [
          for (final d in _list(await _api.get('/invoices')))
            InvoiceItem(
              id: d['id'] as String,
              number: d['number'] as String?,
              customerName: (d['customerName'] as String?) ?? '',
              total: _int(d['total']),
              balance: (d['balance'] as num?)?.toInt(),
              date: DateTime.tryParse(d['date'] as String? ?? '') ?? DateTime.now(),
              stateLabel: _state(d),
              overdue: d['overdue'] == true,
              isDraft: d['status'] == 'draft',
            ),
        ],
      );

  static InvoiceItem _fromDto(Map<String, dynamic> d) => InvoiceItem(
        id: d['id'] as String,
        number: d['number'] as String?,
        customerName: ((d['customer'] as Map<String, dynamic>?)?['name'] as String?) ?? '',
        total: _int((d['totals'] as Map<String, dynamic>?)?['total']),
        balance: (d['balance'] as num?)?.toInt(),
        date: DateTime.tryParse(d['issueDate'] as String? ?? '') ?? DateTime.now(),
        stateLabel: _state(d),
        overdue: d['overdue'] == true,
        isDraft: d['status'] == 'draft',
      );

  @override
  Future<InvoiceItem> invoiceSale(String saleId, {String? customerId}) => _guard(() async {
        final draft = await _api.post('/invoices/from-sale/$saleId', {
          'customerId': customerId,
          'clientOperationId': uuidV4(),
        }) as Map<String, dynamic>;
        if (draft['status'] != 'draft') return _fromDto(draft);
        return _fromDto(await _api.post('/invoices/${draft['id']}/issue', const <String, Object?>{}) as Map<String, dynamic>);
      });

  @override
  Future<Uint8List> pdf(String invoiceId) => _guard(() => _api.getBytes('/invoices/$invoiceId/pdf'));
}
