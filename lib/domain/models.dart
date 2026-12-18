/// Modèles métier. Les montants sont des entiers en francs CFA (pas de centimes).
library;

enum SellerRole { vendeur, gerant, proprietaire }

class Seller {
  const Seller({required this.id, required this.firstName, required this.lastName, required this.role});

  final String id;
  final String firstName;
  final String lastName;
  final SellerRole role;

  String get initials =>
      '${firstName.isEmpty ? '' : firstName[0]}${lastName.isEmpty ? '' : lastName[0]}'.toUpperCase();

  /// ADR-036 : les vendeurs ne gèrent pas le catalogue.
  bool get canManageCatalog => role != SellerRole.vendeur;
}

class Product {
  const Product({
    required this.id,
    required this.name,
    required this.unit,
    required this.price,
    this.barcode,
    this.stock,
    this.lowStockThreshold = 5,
  });

  final String id;
  final String name;

  /// Unité de vente affichée : « Sac 25 kg », « Bidon 1 L »…
  final String unit;
  final int price;
  final String? barcode;
  final int? stock;
  final int lowStockThreshold;

  bool get isLowStock => stock != null && stock! <= lowStockThreshold;
}

class CartLine {
  const CartLine({required this.product, required this.quantity});

  final Product product;
  final int quantity;

  int get subtotal => product.price * quantity;

  CartLine copyWith({int? quantity}) => CartLine(product: product, quantity: quantity ?? this.quantity);
}

enum PaymentMethod {
  especes('Espèces'),
  wave('Wave'),
  orangeMoney('Orange Money'),
  credit('Crédit client');

  const PaymentMethod(this.label);

  final String label;

  bool get isMobileMoney => this == wave || this == orangeMoney;
}

class Sale {
  const Sale({
    required this.id,
    required this.lines,
    required this.method,
    required this.createdAt,
    required this.sellerId,
    this.cashReceived,
    this.customer,
  });

  final String id;
  final List<CartLine> lines;
  final PaymentMethod method;
  final DateTime createdAt;
  final String sellerId;
  final int? cashReceived;
  final String? customer;

  int get total => lines.fold(0, (sum, l) => sum + l.subtotal);
  int get itemCount => lines.fold(0, (sum, l) => sum + l.quantity);
  int get change => method == PaymentMethod.especes && cashReceived != null ? cashReceived! - total : 0;
}

class DaySummary {
  const DaySummary({required this.total, required this.count, this.yesterdayTotal});

  final int total;
  final int count;
  final int? yesterdayTotal;

  /// Évolution en % par rapport à hier, ou null si pas de base de comparaison.
  int? get trendPercent {
    final y = yesterdayTotal;
    if (y == null || y == 0) return null;
    return (((total - y) / y) * 100).round();
  }
}
