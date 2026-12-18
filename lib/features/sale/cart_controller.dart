import 'package:flutter/foundation.dart';

import '../../domain/models.dart';

/// Panier de la vente en cours. Une ligne par produit ; quantité 0 = ligne retirée.
class CartController extends ChangeNotifier {
  final List<CartLine> _lines = [];

  List<CartLine> get lines => List.unmodifiable(_lines);
  bool get isEmpty => _lines.isEmpty;
  int get total => _lines.fold(0, (sum, l) => sum + l.subtotal);
  int get itemCount => _lines.fold(0, (sum, l) => sum + l.quantity);

  /// Ajoute une unité ; un produit déjà présent voit sa quantité augmenter.
  void add(Product product) {
    final i = _lines.indexWhere((l) => l.product.id == product.id);
    if (i == -1) {
      _lines.add(CartLine(product: product, quantity: 1));
    } else {
      _lines[i] = _lines[i].copyWith(quantity: _lines[i].quantity + 1);
    }
    notifyListeners();
  }

  void increment(String productId) => _change(productId, 1);

  void decrement(String productId) => _change(productId, -1);

  void _change(String productId, int delta) {
    final i = _lines.indexWhere((l) => l.product.id == productId);
    if (i == -1) return;
    final q = _lines[i].quantity + delta;
    if (q <= 0) {
      _lines.removeAt(i);
    } else {
      _lines[i] = _lines[i].copyWith(quantity: q);
    }
    notifyListeners();
  }

  void clear() {
    if (_lines.isEmpty) return;
    _lines.clear();
    notifyListeners();
  }
}
