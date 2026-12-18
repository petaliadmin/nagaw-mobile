import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/format/fcfa.dart';
import '../../domain/models.dart';

/// Texte du reçu, lisible dans WhatsApp (pas de mise en page fragile).
String buildReceiptText(Sale sale, {String shopName = 'Ma boutique'}) {
  final d = sale.createdAt;
  final date = '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year} '
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  final b = StringBuffer()
    ..writeln('*$shopName* — vente n° ${sale.id}')
    ..writeln(date)
    ..writeln();
  for (final l in sale.lines) {
    b.writeln('${l.quantity} × ${l.product.name} (${l.product.unit}) : ${formatFcfa(l.subtotal)}');
  }
  b
    ..writeln()
    ..writeln('*Total : ${formatFcfa(sale.total)}*')
    ..writeln('Paiement : ${sale.method.label}');
  if (sale.method == PaymentMethod.especes && sale.cashReceived != null) {
    b
      ..writeln('Reçu : ${formatFcfa(sale.cashReceived!)}')
      ..writeln('Rendu : ${formatFcfa(sale.change)}');
  }
  b
    ..writeln()
    ..write('Jërëjëf ! — envoyé avec Nagaw');
  return b.toString();
}

/// Ouvre WhatsApp avec le reçu prêt à envoyer ; le vendeur choisit le contact.
/// Rend false si WhatsApp n'a pas pu s'ouvrir.
Future<bool> shareReceiptOnWhatsApp(Sale sale, {required String shopName}) async {
  final uri = Uri.https('wa.me', '/', {'text': buildReceiptText(sale, shopName: shopName)});
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } on Exception catch (e) {
    // Pas de WhatsApp sur le téléphone : la vente reste valide, l'écran le dit.
    debugPrint('Reçu WhatsApp : $e');
    return false;
  }
}
