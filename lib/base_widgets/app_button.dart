import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

enum AppButtonStatus { idle, loading, success, error }

/// The standard button of the app, which can also show how its action went.
///
/// The parent owns the [status]. The button cannot be pressed while loading,
/// and works as usual in all other states.
class AppButton extends StatelessWidget {
  /// The main action of a page or form.
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.status = AppButtonStatus.idle,
  }) : _outlined = false;

  /// An action next to the main one.
  const AppButton.outlined({
    super.key,
    required this.label,
    required this.onPressed,
    this.status = AppButtonStatus.idle,
  }) : _outlined = true;

  final String label;

  /// Null disables the button.
  final VoidCallback? onPressed;
  final AppButtonStatus status;
  final bool _outlined;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    // Null keeps the default colors.
    final (Color? color, Color? onColor) = switch (status) {
      AppButtonStatus.idle || AppButtonStatus.loading => (null, null),
      AppButtonStatus.success => (colors.success, colors.onSuccess),
      AppButtonStatus.error => (colors.error, colors.onError),
    };
    final Widget? icon = switch (status) {
      AppButtonStatus.idle => null,
      AppButtonStatus.loading => const SizedBox.square(
        dimension: 16,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          semanticsLabel: 'Loading',
        ),
      ),
      AppButtonStatus.success => const Icon(
        Icons.check,
        semanticLabel: 'Success',
      ),
      AppButtonStatus.error => const Icon(
        Icons.error_outline,
        semanticLabel: 'Error',
      ),
    };
    final onPressed = status == AppButtonStatus.loading ? null : this.onPressed;

    return _outlined
        ? OutlinedButton.icon(
            onPressed: onPressed,
            style: OutlinedButton.styleFrom(
              foregroundColor: color,
              side: color == null ? null : BorderSide(color: color),
            ),
            icon: icon,
            label: Text(label),
          )
        : FilledButton.icon(
            onPressed: onPressed,
            style: FilledButton.styleFrom(
              backgroundColor: color,
              foregroundColor: onColor,
            ),
            icon: icon,
            label: Text(label),
          );
  }
}
