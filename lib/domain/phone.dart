/// Numéros de téléphone, comme l'API les attend : chiffres internationaux
/// (`77 123 45 67` → `221771234567`). Repris de `packages/shared/src/phone.ts`.
library;

const _minNationalDigits = 8;
final _accountPhone = RegExp(r'^[1-9][0-9]{7,14}$');

/// Chiffres internationaux, ou null si le numéro ne peut pas être réel.
String? internationalPhone(String input, {String countryCode = '221'}) {
  final written = input.trim();
  final digits = written.replaceAll(RegExp(r'\D'), '');
  if (digits.length < _minNationalDigits) return null;
  String result;
  if (written.startsWith('+')) {
    result = digits;
  } else if (digits.startsWith('00')) {
    result = digits.substring(2);
  } else if (digits.startsWith(countryCode) && digits.length >= countryCode.length + _minNationalDigits) {
    result = digits;
  } else {
    result = '$countryCode$digits';
  }
  return _accountPhone.hasMatch(result) ? result : null;
}

/// `221771234567` → `+221 77 123 45 67` (lisible, pour l'affichage).
String displayPhone(String international, {String countryCode = '221'}) {
  if (!international.startsWith(countryCode)) return '+$international';
  final national = international.substring(countryCode.length);
  final groups = <String>[];
  var rest = national;
  if (rest.length > 2) {
    groups.add(rest.substring(0, 2));
    rest = rest.substring(2);
  }
  while (rest.length > 2) {
    groups.add(rest.substring(0, rest.length >= 5 ? 3 : 2));
    rest = rest.substring(rest.length >= 5 ? 3 : 2);
  }
  if (rest.isNotEmpty) groups.add(rest);
  return '+$countryCode ${groups.join(' ')}';
}
