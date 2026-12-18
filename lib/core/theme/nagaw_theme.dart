import 'dart:ui' show FontVariation;

import 'package:flutter/material.dart';

import 'nagaw_colors.dart';

/// Styles de texte. Les polices sont variables : le poids passe par
/// [FontVariation] (fiable sur Android et iOS) en plus de [FontWeight].
abstract final class NagawText {
  static TextStyle _inter(double size, double weight, {Color? color, double? height}) => TextStyle(
        fontFamily: 'Inter',
        fontSize: size,
        fontWeight: _toWeight(weight),
        fontVariations: [FontVariation('wght', weight)],
        color: color ?? NagawColors.nuit,
        height: height,
      );

  static TextStyle _display(double size, {Color? color, double letter = -0.03}) => TextStyle(
        fontFamily: 'Bricolage',
        fontSize: size,
        fontWeight: FontWeight.w800,
        fontVariations: const [FontVariation('wght', 800), FontVariation('opsz', 48)],
        letterSpacing: size * letter,
        color: color ?? NagawColors.nuit,
        height: 1.1,
      );

  static FontWeight _toWeight(double w) => FontWeight.values[((w / 100).round() - 1).clamp(0, 8).toInt()];

  // Titres et montants (Bricolage Grotesque)
  static TextStyle display(double size, {Color? color}) => _display(size, color: color);
  static final h1 = _display(30);
  static final h2 = _display(24);
  static final amount = _display(38, color: NagawColors.blanc);

  // Texte courant (Inter)
  static TextStyle body({Color? color}) => _inter(15, 500, color: color);
  static TextStyle bodyStrong({Color? color}) => _inter(15, 700, color: color);
  static TextStyle small({Color? color}) => _inter(13, 500, color: color ?? NagawColors.texteDoux);
  static TextStyle smallStrong({Color? color}) => _inter(13, 600, color: color);
  static TextStyle button({Color? color}) => _inter(18, 800, color: color ?? NagawColors.nuit);
  static TextStyle overline({Color? color}) => _inter(12, 600, color: color ?? NagawColors.texteDoux)
      .copyWith(letterSpacing: 1.2);
  static TextStyle key() => _inter(22, 600);
}

/// Rayons et espacements partagés.
abstract final class NagawRadius {
  static const card = BorderRadius.all(Radius.circular(26));
  static const tile = BorderRadius.all(Radius.circular(20));
  static const field = BorderRadius.all(Radius.circular(16));
  static const chip = BorderRadius.all(Radius.circular(14));
}

ThemeData buildNagawTheme() {
  const scheme = ColorScheme(
    brightness: Brightness.light,
    primary: NagawColors.indigo,
    onPrimary: NagawColors.blanc,
    secondary: NagawColors.mangue,
    onSecondary: NagawColors.nuit,
    tertiary: NagawColors.menthe,
    onTertiary: NagawColors.nuit,
    error: Color(0xFFC62828),
    onError: NagawColors.blanc,
    surface: NagawColors.blanc,
    onSurface: NagawColors.nuit,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: NagawColors.nuage,
    fontFamily: 'Inter',
    splashFactory: InkSparkle.splashFactory,
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: NagawColors.blanc,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      hintStyle: NagawText.body(color: NagawColors.texteDoux),
      border: const OutlineInputBorder(borderRadius: NagawRadius.field, borderSide: BorderSide.none),
      focusedBorder: const OutlineInputBorder(
        borderRadius: NagawRadius.field,
        borderSide: BorderSide(color: NagawColors.indigo, width: 2),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: NagawColors.nuit,
      contentTextStyle: NagawText.body(color: NagawColors.blanc),
      shape: const RoundedRectangleBorder(borderRadius: NagawRadius.field),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: ZoomPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      },
    ),
  );
}
