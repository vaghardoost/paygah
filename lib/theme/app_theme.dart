import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

abstract final class AppTheme {
  static final light = _create(
    ColorScheme.fromSeed(
      seedColor: AppColors.postgresBlue,
      // The generated color is only close to the official one.
      primary: AppColors.postgresBlue,
    ),
  );

  /// Keeps the generated primary color, a lighter tone of the same blue: the
  /// official one is too dark to read on a dark background.
  static final dark = _create(
    ColorScheme.fromSeed(
      seedColor: AppColors.postgresBlue,
      brightness: Brightness.dark,
    ),
  );

  static ThemeData _create(ColorScheme colorScheme) => ThemeData(
    colorScheme: colorScheme,
    inputDecorationTheme: const InputDecorationThemeData(
      border: OutlineInputBorder(),
    ),
    // No divider lines around an expanded tile.
    expansionTileTheme: const ExpansionTileThemeData(shape: Border()),
  );
}
