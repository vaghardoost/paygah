import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

abstract final class AppTheme {
  /// Used by the workspace: white content next to a tinted sidebar.
  static final light = _create(
    // Generates the roles that are not set here.
    ColorScheme.fromSeed(
      seedColor: AppColors.navy,
      primary: AppColors.navy,
      onPrimary: AppColors.honeydew,
      secondary: AppColors.steelBlue,
      onSecondary: Colors.white,
      secondaryContainer: AppColors.aqua,
      onSecondaryContainer: AppColors.navy,
      // The red of the palette is too light for text on a light background.
      error: AppColors.darkRed,
      onError: Colors.white,
      surface: Colors.white,
      surfaceContainerLow: Colors.white,
      surfaceContainer: AppColors.honeydew,
      onSurface: AppColors.navy,
      onSurfaceVariant: AppColors.slate,
      outline: AppColors.steelBlue,
      outlineVariant: AppColors.lightAqua,
    ),
  );

  /// Used by the connection page.
  static final dark = _create(
    ColorScheme.fromSeed(
      seedColor: AppColors.navy,
      brightness: Brightness.dark,
      primary: AppColors.aqua,
      onPrimary: AppColors.navy,
      secondary: AppColors.steelBlue,
      onSecondary: Colors.white,
      secondaryContainer: AppColors.navy,
      onSecondaryContainer: AppColors.honeydew,
      error: AppColors.red,
      onError: AppColors.night,
      surface: AppColors.night,
      surfaceContainerLow: AppColors.lightNight,
      surfaceContainer: AppColors.lightNight,
      onSurface: AppColors.honeydew,
      onSurfaceVariant: AppColors.lightSlate,
      outline: AppColors.steelBlue,
      outlineVariant: AppColors.navy,
    ),
  );

  static ThemeData _create(ColorScheme colorScheme) {
    const radius = BorderRadius.all(Radius.circular(8));
    const shape = RoundedRectangleBorder(borderRadius: radius);
    return ThemeData(
      colorScheme: colorScheme,
      // Flat, with a thin border instead of a shadow.
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: shape.copyWith(
          side: BorderSide(color: colorScheme.outlineVariant),
        ),
      ),
      dividerTheme: DividerThemeData(color: colorScheme.outlineVariant),
      // Rounded like a card, and without the default divider lines.
      expansionTileTheme: ExpansionTileThemeData(
        backgroundColor: colorScheme.surface,
        // Needed: a collapsed tile falls back to the color above.
        collapsedBackgroundColor: colorScheme.surface.withValues(alpha: 0),
        shape: shape,
        collapsedShape: shape,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(shape: shape),
      ),
      inputDecorationTheme: const InputDecorationThemeData(
        border: OutlineInputBorder(borderRadius: radius),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(shape: shape),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(shape: shape),
      ),
    );
  }
}
