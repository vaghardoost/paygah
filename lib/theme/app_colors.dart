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
  static const darkRed = Color(0xFFC9293A);
  static const lightAqua = Color(0xFFCFE4E3);
  static const slate = Color(0xFF55677D);
  static const lightSlate = Color(0xFF9FB3C8);
  static const night = Color(0xFF070D18);
  static const lightNight = Color(0xFF0A1220);

  // The palette has no color for success.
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
