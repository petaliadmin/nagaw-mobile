/// Formatage des montants en francs CFA (XOF). Pas de centimes : entiers.
///
/// `formatFcfa(12500)` → `12 500 F`. L'espace insécable fine (U+202F)
/// garde les milliers groupés à l'affichage.
String formatFcfa(int amount, {bool withUnit = true, String unit = 'F'}) {
  final negative = amount < 0;
  final digits = amount.abs().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    final fromEnd = digits.length - i;
    buffer.write(digits[i]);
    if (fromEnd > 1 && fromEnd % 3 == 1) buffer.write('\u202F');
  }
  final value = '${negative ? '−' : ''}$buffer';
  return withUnit ? '$value $unit' : value;
}

/// Lit une saisie libre (« 12 500 », « 12500F ») et rend un entier, ou null.
int? parseFcfa(String input) {
  final cleaned = input.replaceAll(RegExp(r'[^0-9]'), '');
  if (cleaned.isEmpty) return null;
  return int.tryParse(cleaned);
}
