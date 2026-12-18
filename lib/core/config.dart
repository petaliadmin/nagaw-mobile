/// Configuration de compilation (`--dart-define`).
///
/// `flutter build apk --dart-define=NAGAW_API_URL=https://nagaw-api.vercel.app`
/// `flutter run --dart-define=NAGAW_DEMO=true` (données de démonstration, sans réseau)
abstract final class AppConfig {
  static const apiBaseUrl = String.fromEnvironment('NAGAW_API_URL', defaultValue: 'https://nagaw-api.vercel.app');

  static const demoMode = bool.fromEnvironment('NAGAW_DEMO');

  /// Indicatif ajouté aux numéros saisis sans indicatif (Sénégal).
  static const defaultCountryCode = String.fromEnvironment('NAGAW_COUNTRY_CODE', defaultValue: '221');
}
