import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../domain/business.dart';
import '../../domain/repositories.dart';

/// Télécharge le PDF d'une facture et ouvre le partage (WhatsApp, e-mail…).
Future<void> shareInvoicePdf(InvoicesRepository invoices, InvoiceItem invoice) async {
  final bytes = await invoices.pdf(invoice.id);
  final dir = await getTemporaryDirectory();
  final name = (invoice.number ?? 'facture-brouillon').replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '-');
  final file = File('${dir.path}/$name.pdf');
  await file.writeAsBytes(bytes, flush: true);
  try {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'application/pdf', name: '$name.pdf')],
        text: invoice.number == null ? 'Facture' : 'Facture ${invoice.number}',
      ),
    );
  } on Exception catch (e) {
    debugPrint('Partage de la facture : $e');
    throw const BusinessException('Impossible d\'ouvrir le partage sur ce téléphone.');
  }
}
