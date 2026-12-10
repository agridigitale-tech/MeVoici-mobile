import 'package:flutter/material.dart';

// Couleurs échantillonnées sur la maquette.
class AppColors {
  static const green = Color(0xFF4C9601);
  static const lightGreen = Color(0xFFE4F2D3);
  static const field = Color(0xFFF1F1F2);
  static const text = Color(0xFF1C1C1C);
  static const textSoft = Color(0xFF4A4A4A);
  static const grey = Color(0xFF7A7A7A);
  static const badge = Color(0xFFF2111A);
}

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    fontFamily: 'PlusJakartaSans',
    colorSchemeSeed: AppColors.green,
    scaffoldBackgroundColor: Colors.white,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(
      bodyColor: AppColors.text,
      displayColor: AppColors.text,
    ),
  );
}
