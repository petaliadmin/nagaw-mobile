/// Modèles des modules Stock, Crédits, Ventes, Rapports, Caisse et Factures.
/// Montants : entiers en francs CFA. Quantités : décimales possibles (kg, litre).
library;

import 'models.dart';

// ---------------------------------------------------------------------------
// Stock
// ---------------------------------------------------------------------------

enum StockLevel { ok, low, out, untracked }

class StockItem {
  const StockItem({
    required this.productId,
    required this.name,
    required this.unitLabel,
    required this.price,
    required this.stock,
    required this.level,
    this.threshold,
    this.barcode,
  });

  final String productId;
  final String name;
  final String unitLabel;
  final int price;

  /// null : stock non suivi (service, ou produit sans comptage).
  final num? stock;
  final StockLevel level;
  final num? threshold;
  final String? barcode;
}

class StockSummary {
  const StockSummary({
    required this.tracked,
    required this.low,
    required this.out,
    required this.value,
  });

  final int tracked;
  final int low;
  final int out;

  /// Stock × prix d'achat (produits qui ont un prix d'achat).
  final int value;
}

enum MovementKind {
  initial('Stock de départ'),
  purchase('Arrivage'),
  sale('Vente'),
  returned('Retour'),
  loss('Perte'),
  inventory('Inventaire'),
  adjustment('Correction');

  const MovementKind(this.label);

  final String label;
}

class StockMovement {
  const StockMovement({
    required this.kind,
    required this.quantity,
    required this.occurredAt,
    this.reason,
    this.by,
  });

  final MovementKind kind;

  /// Variation signée du stock.
  final num quantity;
  final DateTime occurredAt;
  final String? reason;
  final String? by;
}

// ---------------------------------------------------------------------------
// Clients et crédits
// ---------------------------------------------------------------------------

class CustomerActivity {
  const CustomerActivity({required this.isRepayment, required this.amount, required this.at, this.saleNumber, this.methodLabel});

  final bool isRepayment;
  final int amount;
  final DateTime at;
  final int? saleNumber;
  final String? methodLabel;
}

class CustomerDetail {
  const CustomerDetail({required this.customer, required this.activity, this.creditLimit});

  final Customer customer;
  final List<CustomerActivity> activity;
  final int? creditLimit;
}

/// Moyens d'un remboursement de crédit.
enum RepaymentMethod {
  especes('Espèces'),
  wave('Wave'),
  orangeMoney('Orange Money');

  const RepaymentMethod(this.label);

  final String label;
}

// ---------------------------------------------------------------------------
// Ventes
// ---------------------------------------------------------------------------

class SaleListItem {
  const SaleListItem({
    required this.id,
    required this.number,
    required this.occurredAt,
    required this.total,
    required this.methodLabel,
    required this.isCash,
    this.itemCount = 0,
    this.customerName,
    this.cancelled = false,
  });

  final String id;
  final int number;
  final DateTime occurredAt;
  final int total;
  final String methodLabel;
  final bool isCash;
  final int itemCount;
  final String? customerName;
  final bool cancelled;
}

class SaleDetailLine {
  const SaleDetailLine({required this.label, required this.quantityText, required this.total});

  final String label;

  /// « 2 × paquet de 10 », « 3 sac »…
  final String quantityText;
  final int total;
}

class SaleDetail {
  const SaleDetail({
    required this.id,
    required this.number,
    required this.occurredAt,
    required this.lines,
    required this.payments,
    required this.total,
    required this.isCredit,
    this.discount = 0,
    this.customer,
    this.seller,
    this.cashReceived,
    this.changeGiven,
    this.cancelReason,
  });

  final String id;
  final int number;
  final DateTime occurredAt;
  final List<SaleDetailLine> lines;

  /// (libellé, montant) : « Espèces », « Wave »…
  final List<(String, int)> payments;
  final int total;
  final int discount;
  final bool isCredit;
  final Customer? customer;
  final String? seller;
  final int? cashReceived;
  final int? changeGiven;

  /// Non nul : vente annulée.
  final String? cancelReason;

  bool get cancelled => cancelReason != null;
}

class DayTotals {
  const DayTotals({required this.day, required this.count, required this.total});

  final DateTime day;
  final int count;
  final int total;
}

class ProductFigure {
  const ProductFigure({required this.label, required this.quantity, required this.total});

  final String label;
  final num quantity;
  final int total;
}

/// Chiffres du vendeur lui-même (ADR-036), jamais ceux de la boutique.
class MyStats {
  const MyStats({required this.today, required this.days, required this.weekTotal, required this.weekCount, required this.averageBasket, required this.topProducts});

  final DayTotals today;
  final List<DayTotals> days;
  final int weekTotal;
  final int weekCount;
  final int averageBasket;
  final List<ProductFigure> topProducts;
}

/// Chiffres de la boutique sur une période (gérant, propriétaire).
class ShopStats {
  const ShopStats({
    required this.revenue,
    required this.salesCount,
    required this.averageBasket,
    required this.margin,
    required this.marginCoveragePercent,
    required this.expenses,
    required this.byMethod,
    required this.days,
    required this.topProducts,
  });

  final int revenue;
  final int salesCount;
  final int averageBasket;
  final int margin;

  /// Part du chiffre dont on connaît le prix d'achat (fiabilité de la marge).
  final int marginCoveragePercent;
  final int expenses;

  /// (libellé, montant), du plus grand au plus petit.
  final List<(String, int)> byMethod;
  final List<DayTotals> days;
  final List<ProductFigure> topProducts;
}

// ---------------------------------------------------------------------------
// Caisse du jour et dépenses
// ---------------------------------------------------------------------------

class CashAccount {
  const CashAccount({required this.id, required this.name, required this.balance, required this.isDrawer});

  final String id;
  final String name;
  final int balance;

  /// Le tiroir-caisse (espèces).
  final bool isDrawer;
}

class Closing {
  const Closing({required this.expected, required this.counted, required this.difference, required this.note});

  final int expected;
  final int counted;
  final int difference;
  final String note;
}

class ExpectedClosing {
  const ExpectedClosing({required this.expected, required this.moneyIn, required this.moneyOut, this.closing});

  final int expected;
  final int moneyIn;
  final int moneyOut;

  /// Déjà clôturée aujourd'hui.
  final Closing? closing;
}

class ExpenseCategory {
  const ExpenseCategory({required this.id, required this.name});

  final String id;
  final String name;
}

class Expense {
  const Expense({
    required this.id,
    required this.number,
    required this.label,
    required this.category,
    required this.amount,
    required this.day,
    this.cancelled = false,
  });

  final String id;
  final String number;
  final String label;
  final String category;
  final int amount;
  final DateTime day;
  final bool cancelled;
}

// ---------------------------------------------------------------------------
// Factures
// ---------------------------------------------------------------------------

class InvoiceItem {
  const InvoiceItem({
    required this.id,
    required this.customerName,
    required this.total,
    required this.date,
    required this.stateLabel,
    this.number,
    this.balance,
    this.overdue = false,
    this.isDraft = false,
  });

  final String id;

  /// null : brouillon (le numéro est donné à l'émission).
  final String? number;
  final String customerName;
  final int total;
  final int? balance;
  final DateTime date;
  final String stateLabel;
  final bool overdue;
  final bool isDraft;
}

String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// `2026-12-18` → date locale (minuit).
DateTime parseDay(String s) {
  final p = s.split('-').map(int.parse).toList();
  return DateTime(p[0], p[1], p[2]);
}

String formatQty(num q) {
  if (q == q.roundToDouble()) return q.toInt().toString();
  return q.toStringAsFixed(3).replaceFirst(RegExp(r'0+$'), '').replaceFirst('.', ',');
}
