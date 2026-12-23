import 'package:material_ui/material_ui.dart';

import '../../connection/domain/relation.dart';

/// Tells the kinds of relations apart: icons for tables and views, and letters
/// for the less common kinds.
class RelationIcon extends StatelessWidget {
  const RelationIcon(this.kind, {super.key});

  static const _size = 16.0;

  final RelationKind kind;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return switch (kind) {
      RelationKind.table => _icon(Icons.table_chart_outlined, colors),
      RelationKind.view => _icon(Icons.visibility_outlined, colors),
      RelationKind.materializedView => _letter(
        'M',
        colors.primary,
        colors.onPrimary,
      ),
      RelationKind.partitionedTable => _letter(
        'P',
        colors.secondary,
        colors.onSecondary,
      ),
      RelationKind.foreignTable => _letter(
        'F',
        colors.secondaryContainer,
        colors.onSecondaryContainer,
      ),
    };
  }

  Widget _icon(IconData icon, ColorScheme colors) => Icon(
    icon,
    size: _size,
    color: colors.onSurfaceVariant,
    semanticLabel: kind.label,
  );

  Widget _letter(String letter, Color color, Color onColor) => Container(
    width: _size,
    height: _size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: color,
      borderRadius: const BorderRadius.all(Radius.circular(3)),
    ),
    child: Text(
      letter,
      semanticsLabel: kind.label,
      textScaler: TextScaler.noScaling,
      style: TextStyle(
        color: onColor,
        fontSize: 10,
        height: 1,
        fontWeight: FontWeight.bold,
      ),
    ),
  );
}
