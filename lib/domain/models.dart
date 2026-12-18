/// Modèles métier. Les montants sont des entiers en francs CFA (pas de centimes).
library;

/// Rôles de l'API (`owner`, `admin`, `member`, `viewer`) vus par la caisse.
enum SellerRole { vendeur, gerant, proprietaire }

/// Une boutique (organisation) du compte, avec le rôle qu'on y a.
class Shop {
  const Shop({required this.id, required this.name, required this.role});

  final String id;
  final String name;
  final SellerRole role;
}

class Seller {
  const Seller({
    required this.id,
    required this.displayName,
    required this.role,
    required this.shopName,
    this.shopId,
    this.shops = const [],
    this.phone,
  });

  final String id;
  final String displayName;
  final SellerRole role;
  final String shopName;
  final String? shopId;

  /// Toutes les boutiques actives du compte (plusieurs : on peut changer).
  final List<Shop> shops;
  final String? phone;

  Seller inShop(Shop shop) => Seller(
        id: id,
        displayName: displayName,
        role: shop.role,
        shopName: shop.name,
        shopId: shop.id,
        shops: shops,
        phone: phone,
      );

  String get firstName => displayName.trim().split(RegExp(r'\s+')).first;

  String get initials {
    final parts = displayName.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '';
    final first = parts.first[0];
    final last = parts.length > 1 ? parts.last[0] : '';
    return '$first$last'.toUpperCase();
  }

  /// ADR-036 : les vendeurs ne gèrent pas le catalogue.
  bool get canManageCatalog => role != SellerRole.vendeur;
}

/// Un article vendable : un produit dans son unité de stock, ou une de ses
/// unités de vente (paquet, carton…, ADR-038). [id] distingue les deux dans le panier.
class Product {
  const Product({
    required this.id,
    required this.productId,
    required this.name,
    required this.unit,
    required this.price,
    this.unitId,
    this.barcode,
    this.stock,
    this.isLowStock = false,
  });

  /// Clé du panier : identifiant de l'unité de vente, sinon du produit.
  final String id;
  final String productId;

  /// Unité de vente (null : unité de stock du produit).
  final String? unitId;
  final String name;

  /// Libellé affiché : « sac », « paquet de 10 »…
  final String unit;
  final int price;
  final String? barcode;
  final num? stock;
  final bool isLowStock;
}

class CartLine {
  const CartLine({required this.product, required this.quantity});

  final Product product;
  final int quantity;

  /// Même calcul que l'API (prix × quantité, arrondi au franc).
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

class Customer {
  const Customer({required this.id, required this.name, required this.phone, this.balance = 0});

  final String id;
  final String name;
  final String phone;

  /// Ce que le client doit déjà.
  final int balance;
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
    this.serverTotal,
  });

  /// Numéro affiché (numéro de vente de l'API, ou identifiant local en démo).
  final String id;
  final List<CartLine> lines;
  final PaymentMethod method;
  final DateTime createdAt;
  final String sellerId;
  final int? cashReceived;
  final Customer? customer;

  /// Total recalculé par le serveur ; il fait foi quand il est connu.
  final int? serverTotal;

  int get total => serverTotal ?? lines.fold(0, (sum, l) => sum + l.subtotal);
  int get itemCount => lines.fold(0, (sum, l) => sum + l.quantity);
  int get change => method == PaymentMethod.especes && cashReceived != null ? cashReceived! - total : 0;
}

/// Ligne « Dernières ventes » de l'accueil.
class RecentSale {
  const RecentSale({required this.occurredAt, required this.total, required this.methodLabel, required this.isCash});

  final DateTime occurredAt;
  final int total;
  final String methodLabel;
  final bool isCash;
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

/// Unités de stock de l'API (clé → libellé), pour créer un produit.
const stockUnits = <String, String>{
  'piece': 'pièce',
  'sac': 'sac',
  'sachet': 'sachet',
  'paquet': 'paquet',
  'carton': 'carton',
  'bouteille': 'bouteille',
  'kg': 'kg',
  'g': 'g',
  'litre': 'litre',
  'ml': 'ml',
  'metre': 'mètre',
  'prestation': 'prestation',
  'forfait': 'forfait',
  'heure': 'heure',
  'jour': 'jour',
};
