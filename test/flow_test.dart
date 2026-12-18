import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nagaw/app.dart';

/// Parcours : code vendeur → accueil. Les animations en boucle (soleil, motif)
/// empêchent `pumpAndSettle` : on avance l'horloge à la main.
void main() {
  Future<void> advance(WidgetTester tester, [int ms = 600]) async {
    for (var i = 0; i < ms ~/ 100; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('un code faux est refusé, le bon ouvre l\'accueil', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(const NagawApp());
    await advance(tester);
    expect(find.text('Entrez votre code vendeur'), findsOneWidget);

    for (final d in ['9', '9', '9', '9']) {
      await tester.tap(find.text(d));
      await tester.pump();
    }
    await advance(tester, 1000);
    expect(find.text('Code incorrect. Réessayez.'), findsOneWidget);

    for (final d in ['1', '2', '3', '4']) {
      await tester.tap(find.text(d));
      await tester.pump();
    }
    await advance(tester, 1500);
    expect(find.text('Nouvelle vente'), findsOneWidget);
    expect(find.text('Bonjour Awa'), findsOneWidget);
  });
}
