import 'package:flutter/painting.dart';

/// Palette Nagaw v2 — voir la planche « Identité visuelle » de la maquette.
///
/// Règle de contraste : le texte posé sur [mangue] ou [menthe] est toujours
/// en [nuit] (≥ 7:1). Le blanc n'est utilisé que sur [indigo] et [nuit].
abstract final class NagawColors {
  // Couleurs de marque
  static const indigo = Color(0xFF4B3FE0); // marque, sélection
  static const mangue = Color(0xFFFF7A1A); // action principale
  static const menthe = Color(0xFF12B886); // validé, hausse
  static const nuit = Color(0xFF14122B); // texte, cartes fortes
  static const nuage = Color(0xFFF5F4FA); // fond

  // Nuances de travail
  static const blanc = Color(0xFFFFFFFF);
  static const texteDoux = Color(0xFF5E5B73); // texte secondaire sur clair (6,2:1)
  static const texteDoux2 = Color(0xFFA9A6C9); // texte secondaire sur nuit (7,6:1)
  static const nuitClaire = Color(0xFF2D2861); // filets et puces sur nuit
  static const nuitCarte = Color(0xFF221E45);
  static const indigoClair = Color(0xFF6A60EA);
  static const bordure = Color(0xFFDDDBEA);

  // Teintes des pastilles d'icônes (fond / trait)
  static const indigoTeinte = Color(0xFFECEAFD);
  static const mangueTeinte = Color(0xFFFFEEDF);
  static const mangueEncre = Color(0xFFB4530A);
  static const mentheTeinte = Color(0xFFE3F7F0);
  static const mentheEncre = Color(0xFF0B7A58);
  static const mentheTexte = Color(0xFF0B5C43);
  static const bleuTeinte = Color(0xFFE1EEFC);
  static const bleuEncre = Color(0xFF1F5FB0);
}
