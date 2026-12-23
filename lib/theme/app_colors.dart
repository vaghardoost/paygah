import 'package:material_ui/material_ui.dart';

abstract final class AppColors {
  /// The main color of PostgreSQL, "base blue" in the palette of the project:
  /// https://wiki.postgresql.org/wiki/Color_Palette
  static const postgresBlue = Color(0xFF336791);

  static const green = Color(0xFF2E7D32);
  static const lightGreen = Color(0xFF81C784);
}

/// The counterparts of `error` and `onError`, which [ColorScheme] lacks.
extension SuccessColors on ColorScheme {
  Color get success => brightness == Brightness.light
      ? AppColors.green
      : AppColors.lightGreen;

  Color get onSuccess =>
      brightness == Brightness.light ? Colors.white : Colors.black;
}
