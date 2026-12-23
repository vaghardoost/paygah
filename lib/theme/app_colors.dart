import 'package:material_ui/material_ui.dart';

/// The colors of the app. `AppTheme` assigns them to their roles: widgets take
/// colors from the `ColorScheme` of the theme.
abstract final class AppColors {
  // The palette.
  static const red = Color(0xFFE63946);
  static const honeydew = Color(0xFFF1FAEE);
  static const aqua = Color(0xFFA8DADC);
  static const steelBlue = Color(0xFF457B9D);
  static const navy = Color(0xFF1D3557);

  // Shades of the palette, for what its colors are too light or too dark for.
  static const lightSlate = Color(0xFF9FB3C8);
  static const night = Color(0xFF070D18);
  static const lightNight = Color(0xFF0A1220);

  // The palette has no color for success.
  static const green = Color(0xFF81C784);
}

/// The counterparts of `error` and `onError`, which [ColorScheme] lacks.
extension SuccessColors on ColorScheme {
  Color get success => AppColors.green;

  Color get onSuccess => AppColors.night;
}
