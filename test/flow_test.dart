import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nagaw/app.dart';

/// Parcours en mode démo : numéro → code faux refusé → bon code → accueil.
/// Les animations en boucle (soleil, motif) empêchent `pumpAndSettle` :
/// on avance l'horloge à la main.
void main() {
  Future<void> advance(WidgetTester tester, [int ms = 600]) async {
    for (var i = 0; i < ms ~/ 100; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> typePin(WidgetTester tester, String pin) async {
    for (final d in pin.split('')) {
      await tester.tap(find.text(d));
      await tester.pump();
    }
  }

  testWidgets('connexion par numéro et code (démo)', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(const NagawApp(demo: true));
    await advance(tester);
    expect(find.text('Votre numéro'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '77 000 00 00');
    await tester.tap(find.text('Continuer'));
    await advance(tester);
    expect(find.text('Entrez votre code secret'), findsOneWidget);
    expect(find.text('+221 77 000 00 00'), findsOneWidget);

    await typePin(tester, '9999');
    await advance(tester, 1000);
    expect(find.text('Numéro ou code incorrect.'), findsOneWidget);

    await typePin(tester, '1357');
    await advance(tester, 1500);
    expect(find.text('Nouvelle vente'), findsOneWidget);
    expect(find.text('Bonjour Awa'), findsOneWidget);
    expect(find.text('Boutique de démonstration'), findsOneWidget);

    // Deux boutiques : on change depuis l'en-tête.
    await tester.tap(find.text('Boutique de démonstration'));
    await advance(tester);
    expect(find.text('Choisir la boutique'), findsOneWidget);
    await tester.tap(find.text('Dépôt de démonstration'));
    await advance(tester, 1000);
    expect(find.text('Choisir la boutique'), findsNothing);
    expect(find.text('Dépôt de démonstration'), findsOneWidget);
  });
}
