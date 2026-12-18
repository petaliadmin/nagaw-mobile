import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nagaw/data/api/api_client.dart';
import 'package:nagaw/data/api/api_repositories.dart';
import 'package:nagaw/domain/models.dart';
import 'package:nagaw/domain/repositories.dart';

/// Branchement sur l'API Nagaw, contre un faux serveur : chemins, en-têtes,
/// corps envoyés et lecture des réponses (formats de `packages/shared`).
void main() {
  const productId = '11111111-1111-4111-8111-111111111111';
  const unitId = '22222222-2222-4222-8222-222222222222';

  Map<String, dynamic> product() => {
        'id': productId,
        'name': 'Sucre',
        'unit': 'piece',
        'salePrice': 600,
        'barcode': '6111000000017',
        'status': 'active',
        'openPrice': false,
        'stockQuantity': 3,
        'stockLevel': 'low',
        'units': [
          {
            'id': unitId,
            'label': 'paquet de 10',
            'factor': 10,
            'salePrice': null,
            'barcode': '6111000000024',
            'status': 'active',
          },
        ],
      };

  http.Response json(Object body, [int status = 200]) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status, headers: {'content-type': 'application/json'});

  test('un code d\'unité de vente trouve le produit, au prix calculé', () async {
    late http.Request seen;
    final api = ApiClient(
      baseUrl: 'https://api.test',
      httpClient: MockClient((req) async {
        seen = req;
        return json([product()]);
      }),
    )
      ..accessToken = 'jeton'
      ..organizationId = 'org-1';

    final p = await ApiCatalogRepository(api).findByBarcode('6111000000024');

    expect(seen.url.toString(), 'https://api.test/api/v1/products?q=6111000000024');
    expect(seen.headers['Authorization'], 'Bearer jeton');
    expect(seen.headers['X-Organization-Id'], 'org-1');
    expect(p, isNotNull);
    expect(p!.unitId, unitId);
    expect(p.productId, productId);
    expect(p.unit, 'paquet de 10');
    expect(p.price, 6000); // 600 × 10
    expect(p.isLowStock, isTrue);
  });

  test('la vente envoie lignes, paiement Wave et total attendu', () async {
    late Map<String, dynamic> body;
    final api = ApiClient(
      baseUrl: 'https://api.test',
      httpClient: MockClient((req) async {
        body = jsonDecode(req.body) as Map<String, dynamic>;
        return json({'saleNumber': 42, 'total': 6600, 'occurredAt': '2026-12-18T10:00:00Z', 'cashReceived': null}, 201);
      }),
    );
    const unitProduct = Product(id: unitId, productId: productId, unitId: unitId, name: 'Sucre', unit: 'paquet', price: 6000);
    const single = Product(id: productId, productId: productId, name: 'Sucre', unit: 'pièce', price: 600);

    final sale = await ApiSalesRepository(api).record(
      lines: const [CartLine(product: unitProduct, quantity: 1), CartLine(product: single, quantity: 1)],
      method: PaymentMethod.wave,
      sellerId: 'u-1',
    );

    expect(body['expectedTotal'], 6600);
    expect(body['lines'], [
      {'productId': productId, 'productUnitId': unitId, 'quantity': 1},
      {'productId': productId, 'quantity': 1},
    ]);
    expect(body['payments'], [
      {'method': 'mobile_money', 'amount': 6600, 'provider': 'wave'},
    ]);
    expect(body['cashReceived'], isNull);
    expect(body['customerId'], isNull);
    expect((body['clientOperationId'] as String).length, 36);
    expect(sale.id, '42');
    expect(sale.total, 6600);
  });

  test('un refus de l\'API devient un message lisible', () async {
    final api = ApiClient(
      baseUrl: 'https://api.test',
      httpClient: MockClient((_) async => json({
            'error': {'code': 'CREDIT_LIMIT_EXCEEDED', 'message': 'Plafond de crédit dépassé.'},
          }, 409)),
    );
    const p = Product(id: productId, productId: productId, name: 'Sucre', unit: 'pièce', price: 600);
    expect(
      () => ApiSalesRepository(api).record(
        lines: const [CartLine(product: p, quantity: 1)],
        method: PaymentMethod.credit,
        sellerId: 'u-1',
        customer: const Customer(id: 'c-1', name: 'Moussa', phone: '221770000001'),
      ),
      throwsA(isA<BusinessException>().having((e) => e.message, 'message', 'Plafond de crédit dépassé.')),
    );
  });

  test('uuidV4 respecte le format', () {
    expect(
      RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$').hasMatch(uuidV4()),
      isTrue,
    );
  });
}
