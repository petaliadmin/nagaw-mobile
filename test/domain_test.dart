import 'package:flutter_test/flutter_test.dart';
import 'package:nagaw/core/format/fcfa.dart';
import 'package:nagaw/domain/barcode.dart';
import 'package:nagaw/domain/models.dart';
import 'package:nagaw/domain/phone.dart';
import 'package:nagaw/features/sale/cart_controller.dart';
import 'package:nagaw/features/sale/receipt.dart';

const _riz = Product(id: 'p-1', productId: 'p-1', name: 'Riz brisé', unit: 'sac', price: 12500);
const _huile = Product(id: 'p-2', productId: 'p-2', name: 'Huile', unit: 'bouteille', price: 1300);

void main() {
  group('formatFcfa', () {
    test('groupe les milliers avec une espace fine', () {
      expect(formatFcfa(0), '0 F');
      expect(formatFcfa(900), '900 F');
      expect(formatFcfa(1300), '1\u202F300 F');
      expect(formatFcfa(12500), '12\u202F500 F');
      expect(formatFcfa(1250000), '1\u202F250\u202F000 F');
      expect(formatFcfa(12500, withUnit: false), '12\u202F500');
    });

    test('parseFcfa ignore espaces et unité', () {
      expect(parseFcfa('12 500'), 12500);
      expect(parseFcfa('12500F'), 12500);
      expect(parseFcfa(''), isNull);
      expect(parseFcfa('abc'), isNull);
    });
  });

  group('codes-barres', () {
    test('UPC-A (12) et EAN-13 (0 + 12) donnent le même code', () {
      expect(canonicalBarcode('036000291452'), '0036000291452');
      expect(canonicalBarcode('0036000291452'), '0036000291452');
    });

    test('un code non numérique est gardé tel quel', () {
      expect(canonicalBarcode(' AB-123 '), 'AB-123');
    });

    test('clé de contrôle EAN-13', () {
      expect(isValidEan13('2000000000015'), isTrue);
      expect(isValidEan13('2000000000016'), isFalse);
      expect(isValidEan13('123'), isFalse);
    });
  });

  group('CartController', () {
    test('ajouter deux fois le même produit augmente la quantité', () {
      final cart = CartController()
        ..add(_riz)
        ..add(_riz)
        ..add(_huile);
      expect(cart.lines, hasLength(2));
      expect(cart.itemCount, 3);
      expect(cart.total, 12500 * 2 + 1300);
    });

    test('descendre à zéro retire la ligne', () {
      final cart = CartController()..add(_huile);
      cart.decrement(_huile.id);
      expect(cart.isEmpty, isTrue);
      expect(cart.total, 0);
    });

    test('notifie les écrans à chaque changement', () {
      final cart = CartController();
      var calls = 0;
      cart.addListener(() => calls++);
      cart
        ..add(_riz)
        ..increment(_riz.id)
        ..clear();
      expect(calls, 3);
    });
  });

  group('Sale', () {
    test('monnaie à rendre en espèces', () {
      final sale = Sale(
        id: 'v-1',
        lines: const [CartLine(product: _huile, quantity: 2)],
        method: PaymentMethod.especes,
        createdAt: DateTime(2026, 12, 18, 9, 5),
        sellerId: 's-1',
        cashReceived: 5000,
      );
      expect(sale.total, 2600);
      expect(sale.change, 2400);
    });

    test('le reçu WhatsApp reprend lignes, total et rendu', () {
      final sale = Sale(
        id: 'v-7',
        lines: const [CartLine(product: _riz, quantity: 1)],
        method: PaymentMethod.especes,
        createdAt: DateTime(2026, 12, 18, 9, 5),
        sellerId: 's-1',
        cashReceived: 15000,
      );
      final text = buildReceiptText(sale, shopName: 'Boutique Test');
      expect(text, contains('*Boutique Test* — vente n° v-7'));
      expect(text, contains('18/12/2026 09:05'));
      expect(text, contains('1 × Riz brisé (sac)'));
      expect(text, contains('*Total : 12\u202F500 F*'));
      expect(text, contains('Rendu : 2\u202F500 F'));
    });
  });

  group('téléphone', () {
    test('ajoute l\'indicatif du Sénégal aux numéros locaux', () {
      expect(internationalPhone('77 123 45 67'), '221771234567');
      expect(internationalPhone('+221 77 123 45 67'), '221771234567');
      expect(internationalPhone('00221771234567'), '221771234567');
      expect(internationalPhone('221771234567'), '221771234567');
    });

    test('refuse un numéro trop court', () {
      expect(internationalPhone('77 12'), isNull);
    });

    test('affichage lisible', () {
      expect(displayPhone('221771234567'), '+221 77 123 45 67');
    });
  });

  test('DaySummary : évolution vs hier', () {
    expect(const DaySummary(total: 110, count: 3, yesterdayTotal: 100).trendPercent, 10);
    expect(const DaySummary(total: 90, count: 3, yesterdayTotal: 100).trendPercent, -10);
    expect(const DaySummary(total: 90, count: 3).trendPercent, isNull);
  });
}
