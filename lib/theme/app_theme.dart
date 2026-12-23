import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

abstract final class AppTheme {
  /// Generates the roles that are not set here.
  static final _colors = ColorScheme.fromSeed(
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
    surfaceContainerHigh: AppColors.lightNight,
    onSurface: AppColors.honeydew,
    onSurfaceVariant: AppColors.lightSlate,
    outline: AppColors.steelBlue,
    outlineVariant: AppColors.navy,
  );

  static const _radius = BorderRadius.all(Radius.circular(8));
  static const _shape = RoundedRectangleBorder(borderRadius: _radius);

  static final dark = ThemeData(
    colorScheme: _colors,
    // The menus of dropdown buttons, which have no theme of their own.
    canvasColor: _colors.secondaryContainer,
    // Flat, with a thin border instead of a shadow.
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: _shape.copyWith(side: BorderSide(color: _colors.outlineVariant)),
    ),
    dialogTheme: DialogThemeData(
      shape: _shape.copyWith(side: BorderSide(color: _colors.outlineVariant)),
    ),
    dividerTheme: DividerThemeData(color: _colors.outlineVariant),
    // Rounded like a card, and without the default divider lines.
    expansionTileTheme: ExpansionTileThemeData(
      backgroundColor: _colors.surface,
      // Needed: a collapsed tile falls back to the color above.
      collapsedBackgroundColor: _colors.surface.withValues(alpha: 0),
      shape: _shape,
      collapsedShape: _shape,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(shape: _shape),
    ),
    inputDecorationTheme: const InputDecorationThemeData(
      border: OutlineInputBorder(borderRadius: _radius),
    ),
    menuTheme: MenuThemeData(
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(_colors.secondaryContainer),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(shape: _shape),
    ),
    popupMenuTheme: PopupMenuThemeData(color: _colors.secondaryContainer),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(shape: _shape),
    ),
  );
}
