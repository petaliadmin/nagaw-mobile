import 'dart:convert';
import 'dart:typed_data';

import '../../domain/business.dart';
import '../../domain/models.dart';
import '../../domain/repositories.dart';

/// Données de démonstration, en mémoire, sans réseau (`--dart-define=NAGAW_DEMO=true`).
/// L'app affiche alors un bandeau « DÉMO » : rien n'est présenté comme réel.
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

class _DemoProduct {
  _DemoProduct(this.id, this.name, this.unit, this.price, this.barcode, this.stock);

  final String id;
  final String name;
  final String unit;
  final int price;
  final String barcode;
  num stock;
  final num threshold = 5;
  final List<StockMovement> movements = [];

  StockLevel get level => stock <= 0
      ? StockLevel.out
      : stock <= threshold
          ? StockLevel.low
          : StockLevel.ok;

  Product get sellable => Product(
        id: id,
        productId: id,
        name: name,
        unit: unit,
        price: price,
        barcode: barcode,
        stock: stock,
        isLowStock: level != StockLevel.ok,
      );

  StockItem get item => StockItem(
        productId: id,
        name: name,
        unitLabel: unit,
        price: price,
        stock: stock,
        level: level,
        threshold: threshold,
        barcode: barcode,
      );
}

class DemoCatalogRepository implements CatalogRepository {
  DemoCatalogRepository() {
    for (final p in _products) {
      p.movements.add(StockMovement(
        kind: MovementKind.initial,
        quantity: p.stock,
        occurredAt: DateTime.now().subtract(const Duration(days: 7)),
        by: 'démo',
      ));
    }
  }

  final List<_DemoProduct> _products = [
    _DemoProduct('p-1', 'Riz brisé', 'sac', 12500, '2000000000015', 14),
    _DemoProduct('p-2', 'Huile', 'bouteille', 1300, '2000000000022', 3),
    _DemoProduct('p-3', 'Sucre en morceaux', 'paquet', 900, '2000000000039', 40),
    _DemoProduct('p-4', 'Lait en poudre', 'sachet', 2100, '2000000000046', 0),
  ];
  var _nextId = 5;

  _DemoProduct _get(String id) =>
      _products.firstWhere((p) => p.id == id, orElse: () => throw const BusinessException('Produit introuvable.'));

  /// Utilisé par la démo des ventes pour sortir (ou remettre) le stock vendu.
  void sold(String productId, int quantity) {
    final p = _products.where((p) => p.id == productId).firstOrNull;
    if (p == null) return;
    p.stock -= quantity;
    p.movements.insert(
      0,
      StockMovement(
        kind: quantity >= 0 ? MovementKind.sale : MovementKind.returned,
        quantity: -quantity,
        occurredAt: DateTime.now(),
        by: 'démo',
      ),
    );
  }

  @override
  Future<Product?> findByBarcode(String code) async => _products.where((p) => p.barcode == code).firstOrNull?.sellable;

  @override
  Future<List<Product>> searchByName(String query) async {
    final q = query.trim().toLowerCase();
    return [
      for (final p in _products)
        if (p.name.toLowerCase().contains(q)) p.sellable,
    ];
  }

  @override
  Future<Product> createFromCheckout({
    required String barcode,
    required String name,
    required int price,
    required String stockUnit,
  }) async {
    if (_products.any((p) => p.barcode == barcode)) throw BarcodeTakenException(barcode);
    final p = _DemoProduct('p-${_nextId++}', name, stockUnits[stockUnit] ?? stockUnit, price, barcode, 0);
    _products.add(p);
    return p.sellable;
  }

  @override
  Future<int> lowStockCount() async => _products.where((p) => p.level != StockLevel.ok).length;

  @override
  Future<List<StockItem>> stockList({String query = '', bool lowOnly = false}) async {
    final q = query.trim().toLowerCase();
    return [
      for (final p in _products)
        if (p.name.toLowerCase().contains(q) && (!lowOnly || p.level != StockLevel.ok)) p.item,
    ];
  }

  @override
  Future<StockSummary> stockSummary() async => StockSummary(
        tracked: _products.length,
        low: _products.where((p) => p.level == StockLevel.low).length,
        out: _products.where((p) => p.level == StockLevel.out).length,
        value: 0,
      );

  @override
  Future<StockItem> stockItem(String productId) async => _get(productId).item;

  @override
  Future<List<StockMovement>> movements(String productId) async => List.of(_get(productId).movements);

  @override
  Future<StockItem> recordMovement(
    String productId, {
    required MovementKind kind,
    num? quantity,
    num? counted,
    int? unitCost,
    String? reason,
  }) async {
    final p = _get(productId);
    final num change = switch (kind) {
      MovementKind.purchase => quantity!,
      MovementKind.loss => -quantity!,
      MovementKind.inventory => counted! - p.stock,
      _ => throw const BusinessException('Mouvement non disponible.'),
    };
    p.stock += change;
    p.movements.insert(0, StockMovement(kind: kind, quantity: change, occurredAt: DateTime.now(), reason: reason, by: 'démo'));
    return p.item;
  }
}

class DemoCustomersRepository implements CustomersRepository {
  final List<Customer> _customers = [
    const Customer(id: 'c-1', name: 'Moussa Ndiaye', phone: '221770000001', balance: 4500),
    const Customer(id: 'c-2', name: 'Fatou Sow', phone: '221770000002'),
  ];
  final Map<String, List<CustomerActivity>> _activity = {
    'c-1': [CustomerActivity(isRepayment: false, amount: 4500, at: DateTime.now().subtract(const Duration(days: 3)))],
  };
  var _nextId = 3;

  Customer _get(String id) =>
      _customers.firstWhere((c) => c.id == id, orElse: () => throw const BusinessException('Client introuvable.'));

  void _setBalance(String id, int balance) {
    final i = _customers.indexWhere((c) => c.id == id);
    final c = _customers[i];
    _customers[i] = Customer(id: c.id, name: c.name, phone: c.phone, balance: balance);
  }

  /// Utilisé par la démo des ventes : une vente à crédit augmente la dette.
  void credited(String customerId, int amount, int saleNumber) {
    if (!_customers.any((c) => c.id == customerId)) return;
    _setBalance(customerId, _get(customerId).balance + amount);
    (_activity[customerId] ??= [])
        .insert(0, CustomerActivity(isRepayment: false, amount: amount, at: DateTime.now(), saleNumber: saleNumber));
  }

  @override
  Future<List<Customer>> search(String query) async {
    final q = query.trim().toLowerCase();
    return _customers.where((c) => c.name.toLowerCase().contains(q) || c.phone.contains(q)).toList();
  }

  @override
  Future<List<Customer>> owing() async =>
      _customers.where((c) => c.balance > 0).toList()..sort((a, b) => b.balance.compareTo(a.balance));

  @override
  Future<CustomerDetail> detail(String customerId) async =>
      CustomerDetail(customer: _get(customerId), activity: List.of(_activity[customerId] ?? const []));

  @override
  Future<Customer> create({required String name, required String phone}) async {
    final c = Customer(id: 'c-${_nextId++}', name: name.trim(), phone: phone.trim());
    _customers.add(c);
    return c;
  }

  @override
  Future<CustomerDetail> repay(String customerId, {required int amount, required RepaymentMethod method}) async {
    final c = _get(customerId);
    if (amount > c.balance) throw const BusinessException('Le remboursement dépasse ce que le client doit.');
    _setBalance(customerId, c.balance - amount);
    (_activity[customerId] ??= [])
        .insert(0, CustomerActivity(isRepayment: true, amount: amount, at: DateTime.now(), methodLabel: method.label));
    return detail(customerId);
  }
}

class DemoSalesRepository implements SalesRepository {
  DemoSalesRepository({this.catalog, this.customers, this.latency = const Duration(milliseconds: 300)});

  final DemoCatalogRepository? catalog;
  final DemoCustomersRepository? customers;

  /// Attente simulée d'un enregistrement (zéro dans les tests).
  final Duration latency;

  /// (vente, motif d'annulation ou null)
  final List<(Sale, String?)> _sales = [];
  var _nextId = 1;

  @override
  Future<Sale> record({
    required List<CartLine> lines,
    required PaymentMethod method,
    required String sellerId,
    int? cashReceived,
    Customer? customer,
  }) async {
    if (latency > Duration.zero) await Future<void>.delayed(latency);
    final sale = Sale(
      id: '${_nextId++}',
      lines: List.unmodifiable(lines),
      method: method,
      createdAt: DateTime.now(),
      sellerId: sellerId,
      cashReceived: cashReceived,
      customer: customer,
    );
    _sales.insert(0, (sale, null));
    for (final l in lines) {
      catalog?.sold(l.product.productId, l.quantity);
    }
    if (method == PaymentMethod.credit && customer != null) {
      customers?.credited(customer.id, sale.total, int.parse(sale.id));
    }
    return sale;
  }

  static bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

  @override
  Future<DaySummary> today() => daySummary(DateTime.now());

  @override
  Future<DaySummary> daySummary(DateTime day) async {
    final done = _sales.where((s) => s.$2 == null && _sameDay(s.$1.createdAt, day));
    return DaySummary(total: done.fold(0, (sum, s) => sum + s.$1.total), count: done.length);
  }

  SaleListItem _item((Sale, String?) s) => SaleListItem(
        id: s.$1.id,
        number: int.parse(s.$1.id),
        occurredAt: s.$1.createdAt,
        total: s.$1.total,
        methodLabel: s.$1.method.label,
        isCash: s.$1.method == PaymentMethod.especes,
        itemCount: s.$1.itemCount,
        customerName: s.$1.customer?.name,
        cancelled: s.$2 != null,
      );

  @override
  Future<List<SaleListItem>> recent({int limit = 3}) async => [for (final s in _sales.take(limit)) _item(s)];

  @override
  Future<List<SaleListItem>> list(DateTime day) async => [
        for (final s in _sales)
          if (_sameDay(s.$1.createdAt, day)) _item(s),
      ];

  (Sale, String?) _get(String id) =>
      _sales.firstWhere((s) => s.$1.id == id, orElse: () => throw const BusinessException('Vente introuvable.'));

  SaleDetail _detail((Sale, String?) entry) {
    final s = entry.$1;
    return SaleDetail(
      id: s.id,
      number: int.parse(s.id),
      occurredAt: s.createdAt,
      lines: [
        for (final l in s.lines)
          SaleDetailLine(label: l.product.name, quantityText: '${l.quantity} ${l.product.unit}', total: l.subtotal),
      ],
      payments: [(s.method.label, s.total)],
      total: s.total,
      isCredit: s.method == PaymentMethod.credit,
      customer: s.customer,
      seller: 'Awa Diop',
      cashReceived: s.cashReceived,
      changeGiven: s.method == PaymentMethod.especes && s.cashReceived != null ? s.change : null,
      cancelReason: entry.$2,
    );
  }

  @override
  Future<SaleDetail> detail(String saleId) async => _detail(_get(saleId));

  @override
  Future<SaleDetail> cancel(String saleId, String reason) async {
    final i = _sales.indexWhere((s) => s.$1.id == saleId);
    if (i == -1) throw const BusinessException('Vente introuvable.');
    if (_sales[i].$2 != null) throw const BusinessException('Cette vente est déjà annulée.');
    _sales[i] = (_sales[i].$1, reason.trim());
    for (final l in _sales[i].$1.lines) {
      catalog?.sold(l.product.productId, -l.quantity);
    }
    return _detail(_sales[i]);
  }

  @override
  Future<MyStats> myStats() async {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day);
    final days = <DayTotals>[];
    for (var i = 6; i >= 0; i--) {
      final d = start.subtract(Duration(days: i));
      final done = _sales.where((s) => s.$2 == null && _sameDay(s.$1.createdAt, d));
      days.add(DayTotals(day: d, count: done.length, total: done.fold(0, (sum, s) => sum + s.$1.total)));
    }
    final weekTotal = days.fold(0, (sum, d) => sum + d.total);
    final weekCount = days.fold(0, (sum, d) => sum + d.count);
    final byProduct = <String, (num, int)>{};
    for (final s in _sales.where((s) => s.$2 == null)) {
      for (final l in s.$1.lines) {
        final prev = byProduct[l.product.name] ?? (0, 0);
        byProduct[l.product.name] = (prev.$1 + l.quantity, prev.$2 + l.subtotal);
      }
    }
    final top = byProduct.entries.map((e) => ProductFigure(label: e.key, quantity: e.value.$1, total: e.value.$2)).toList()
      ..sort((a, b) => b.total.compareTo(a.total));
    return MyStats(
      today: days.last,
      days: days,
      weekTotal: weekTotal,
      weekCount: weekCount,
      averageBasket: weekCount == 0 ? 0 : weekTotal ~/ weekCount,
      topProducts: top.take(5).toList(),
    );
  }
}

class DemoReportsRepository implements ReportsRepository {
  DemoReportsRepository({required this.sales});

  final DemoSalesRepository sales;
  final List<Expense> _expenses = [];
  Closing? _closing;
  DateTime? _closedOn;
  var _nextId = 1;

  static const _categories = [
    ExpenseCategory(id: 'cat-1', name: 'Transport'),
    ExpenseCategory(id: 'cat-2', name: 'Électricité'),
    ExpenseCategory(id: 'cat-3', name: 'Fournitures'),
  ];

  static bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

  static bool _within(DateTime d, DateTime from, DateTime to) =>
      !d.isBefore(DateTime(from.year, from.month, from.day)) && !d.isAfter(DateTime(to.year, to.month, to.day, 23, 59));

  @override
  Future<ShopStats> shopStats({required DateTime from, required DateTime to}) async {
    final mine = await sales.myStats();
    final inRange = mine.days.where((d) => _within(d.day, from, to)).toList();
    final revenue = inRange.fold(0, (sum, d) => sum + d.total);
    final count = inRange.fold(0, (sum, d) => sum + d.count);
    final expenses =
        _expenses.where((e) => !e.cancelled && _within(e.day, from, to)).fold(0, (sum, e) => sum + e.amount);
    return ShopStats(
      revenue: revenue,
      salesCount: count,
      averageBasket: count == 0 ? 0 : revenue ~/ count,
      margin: 0,
      marginCoveragePercent: 0,
      expenses: expenses,
      byMethod: revenue == 0 ? const [] : [('Toutes', revenue)],
      days: inRange,
      topProducts: mine.topProducts,
    );
  }

  @override
  Future<CashAccount> cashDrawer() async => const CashAccount(id: 'acc-cash', name: 'Caisse', balance: 0, isDrawer: true);

  @override
  Future<ExpectedClosing> expectedClosing(String accountId, DateTime day) async {
    final summary = await sales.daySummary(day);
    final out = _expenses.where((e) => !e.cancelled && _sameDay(e.day, day)).fold(0, (sum, e) => sum + e.amount);
    final closedOn = _closedOn;
    return ExpectedClosing(
      expected: summary.total - out,
      moneyIn: summary.total,
      moneyOut: out,
      closing: closedOn != null && _sameDay(closedOn, day) ? _closing : null,
    );
  }

  @override
  Future<Closing> close(String accountId, {required DateTime day, required int counted, String note = ''}) async {
    final e = await expectedClosing(accountId, day);
    if (e.closing != null) throw const BusinessException('Cette journée est déjà clôturée.');
    final closing = Closing(expected: e.expected, counted: counted, difference: counted - e.expected, note: note);
    _closing = closing;
    _closedOn = day;
    return closing;
  }

  @override
  Future<List<Expense>> expenses({required DateTime from, required DateTime to}) async => [
        for (final e in _expenses)
          if (_within(e.day, from, to)) e,
      ];

  @override
  Future<List<ExpenseCategory>> expenseCategories() async => _categories;

  @override
  Future<Expense> createExpense({
    required String categoryId,
    required String accountId,
    required String label,
    required int amount,
    required DateTime day,
  }) async {
    final n = _nextId++;
    final e = Expense(
      id: 'e-$n',
      number: 'DEP-${DateTime.now().year}-${n.toString().padLeft(4, '0')}',
      label: label.trim(),
      category: _categories.firstWhere((c) => c.id == categoryId).name,
      amount: amount,
      day: day,
    );
    _expenses.insert(0, e);
    return e;
  }
}

class DemoInvoicesRepository implements InvoicesRepository {
  DemoInvoicesRepository({required this.sales});

  final DemoSalesRepository sales;
  final List<InvoiceItem> _invoices = [];
  var _next = 1;

  @override
  Future<List<InvoiceItem>> list() async => List.of(_invoices);

  @override
  Future<InvoiceItem> invoiceSale(String saleId, {String? customerId}) async {
    final s = await sales.detail(saleId);
    if (s.isCredit) throw const BusinessException('Une vente à crédit se facture depuis le site Nagaw.');
    if (s.customer == null && customerId == null) {
      throw const BusinessException('Choisissez le client à facturer.', code: 'CUSTOMER_REQUIRED');
    }
    final n = _next++;
    final invoice = InvoiceItem(
      id: 'inv-$n',
      number: 'F-${DateTime.now().year}-${n.toString().padLeft(4, '0')}',
      customerName: s.customer?.name ?? 'Client',
      total: s.total,
      balance: 0,
      date: DateTime.now(),
      stateLabel: 'Payée',
    );
    _invoices.insert(0, invoice);
    return invoice;
  }

  /// En démo, un PDF minimal mais valide (une page « Facture de démonstration »).
  @override
  Future<Uint8List> pdf(String invoiceId) async {
    const content = 'BT /F1 24 Tf 72 720 Td (Facture de demonstration - Nagaw) Tj ET';
    final objects = [
      '<< /Type /Catalog /Pages 2 0 R >>',
      '<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
      '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Contents 4 0 R /Resources << /Font << /F1 5 0 R >> >> >>',
      '<< /Length ${content.length} >>\nstream\n$content\nendstream',
      '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>',
    ];
    final b = StringBuffer('%PDF-1.4\n');
    final offsets = <int>[];
    for (var i = 0; i < objects.length; i++) {
      offsets.add(b.length);
      b.write('${i + 1} 0 obj\n${objects[i]}\nendobj\n');
    }
    final xref = b.length;
    b.write('xref\n0 ${objects.length + 1}\n0000000000 65535 f \n');
    for (final o in offsets) {
      b.write('${o.toString().padLeft(10, '0')} 00000 n \n');
    }
    b.write('trailer\n<< /Size ${objects.length + 1} /Root 1 0 R >>\nstartxref\n$xref\n%%EOF\n');
    return Uint8List.fromList(latin1.encode(b.toString()));
  }
}
