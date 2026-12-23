import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'relation_panel.dart';
import 'relation_tabs.dart';
import 'relation_view.dart';
import 'table_editor_controller.dart';

/// The schema and its tables on one side, the open ones in tabs on the other.
class TableEditorPage extends ConsumerStatefulWidget {
  const TableEditorPage({super.key});

  @override
  ConsumerState<TableEditorPage> createState() => _TableEditorPageState();
}

class _TableEditorPageState extends ConsumerState<TableEditorPage> {
  bool _isPanelVisible = true;

  @override
  Widget build(BuildContext context) {
    final TableEditorState(:tabs, :selected) = ref.watch(tableEditorProvider);
    return Row(
      children: [
        // Keeps the search while the panel is hidden.
        Visibility(
          visible: _isPanelVisible,
          maintainState: true,
          child: const SizedBox(width: 240, child: RelationPanel()),
        ),
        if (_isPanelVisible) const VerticalDivider(width: 1),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              RelationTabs(
                isPanelVisible: _isPanelVisible,
                onTogglePanel: () =>
                    setState(() => _isPanelVisible = !_isPanelVisible),
              ),
              const Divider(height: 1),
              Expanded(
                child: selected == null
                    ? const _NothingOpen()
                    : Stack(
                        fit: StackFit.expand,
                        children: [
                          // Hidden tabs keep their rows and scroll position.
                          for (final relation in tabs.keys)
                            Visibility(
                              key: ValueKey(relation),
                              visible: relation == selected,
                              maintainState: true,
                              child: RelationView(relation),
                            ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _NothingOpen extends StatelessWidget {
  const _NothingOpen();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: 12,
      children: [
        Icon(Icons.table_chart_outlined, size: 40, color: colors.secondary),
        Text(
          'Open a table or view to see its rows.',
          textAlign: TextAlign.center,
          style: TextStyle(color: colors.onSurfaceVariant),
        ),
      ],
    );
  }
}
