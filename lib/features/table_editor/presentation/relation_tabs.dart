import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../connection/domain/relation.dart';
import 'relation_icon.dart';
import 'table_editor_controller.dart';

/// The tabs of the open tables and views, next to a button for the panel.
class RelationTabs extends ConsumerWidget {
  const RelationTabs({
    super.key,
    required this.isPanelVisible,
    required this.onTogglePanel,
  });

  final bool isPanelVisible;
  final VoidCallback onTogglePanel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final TableEditorState(:tabs, :selected) = ref.watch(tableEditorProvider);
    final controller = ref.read(tableEditorProvider.notifier);
    return Material(
      color: colors.surfaceContainer,
      child: SizedBox(
        height: 40,
        child: Row(
          children: [
            IconButton(
              tooltip: isPanelVisible ? 'Hide tables' : 'Show tables',
              iconSize: 18,
              icon: Icon(isPanelVisible ? Icons.menu_open : Icons.menu),
              onPressed: onTogglePanel,
            ),
            const VerticalDivider(width: 1),
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final relation in tabs.keys)
                      _Tab(
                        relation,
                        key: ValueKey(relation),
                        isSelected: relation == selected,
                        onSelect: () => controller.open(relation),
                        onClose: () => controller.close(relation),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Tab extends StatefulWidget {
  const _Tab(
    this.relation, {
    super.key,
    required this.isSelected,
    required this.onSelect,
    required this.onClose,
  });

  final Relation relation;
  final bool isSelected;
  final VoidCallback onSelect;
  final VoidCallback onClose;

  @override
  State<_Tab> createState() => _TabState();
}

class _TabState extends State<_Tab> {
  @override
  void initState() {
    super.initState();
    if (widget.isSelected) _scrollIntoView();
  }

  @override
  void didUpdateWidget(_Tab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isSelected && !oldWidget.isSelected) _scrollIntoView();
  }

  /// The tab may have been opened from the panel, or by a foreign key.
  void _scrollIntoView() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Scrollable.ensureVisible(context, alignment: 0.5);
    });
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData(colorScheme: colors, textTheme: texts) = Theme.of(context);
    final Relation(:schema, :name, :kind) = widget.relation;
    final border = BorderSide(color: colors.outlineVariant);
    return Tooltip(
      message: '$schema.$name',
      waitDuration: const Duration(milliseconds: 500),
      child: InkWell(
        onTap: widget.onSelect,
        child: Container(
          padding: const EdgeInsets.only(left: 12, right: 4),
          decoration: BoxDecoration(
            color: widget.isSelected ? colors.surface : null,
            border: Border(
              top: BorderSide(
                width: 2,
                color: widget.isSelected ? colors.primary : Colors.transparent,
              ),
              right: border,
            ),
          ),
          child: Row(
            children: [
              RelationIcon(kind),
              const SizedBox(width: 8),
              Text(
                name,
                style: texts.bodyMedium?.copyWith(
                  color: widget.isSelected ? null : colors.onSurfaceVariant,
                ),
              ),
              IconButton(
                tooltip: 'Close $name',
                iconSize: 14,
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.close),
                onPressed: widget.onClose,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
