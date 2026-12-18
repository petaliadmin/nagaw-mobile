/// Règles code-barres (spec « Scan code-barres », ADR-078).
library;

/// Forme canonique d'un code lu : chiffres seuls ; un UPC-A (12 chiffres)
/// devient l'EAN-13 équivalent (0 + 12 chiffres). Les autres codes
/// (Code 128, etc.) sont gardés tels quels, sans espaces.
String canonicalBarcode(String raw) {
  final trimmed = raw.trim().replaceAll(' ', '');
  final isDigits = RegExp(r'^\d+$').hasMatch(trimmed);
  if (isDigits && trimmed.length == 12) return '0$trimmed';
  return trimmed;
}

/// Vérifie la clé de contrôle d'un EAN-13.
bool isValidEan13(String code) {
  if (!RegExp(r'^\d{13}$').hasMatch(code)) return false;
  var sum = 0;
  for (var i = 0; i < 12; i++) {
    final d = code.codeUnitAt(i) - 48;
    sum += i.isEven ? d : d * 3;
  }
  final check = (10 - sum % 10) % 10;
  return check == code.codeUnitAt(12) - 48;
}
