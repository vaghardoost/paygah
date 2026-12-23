import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../base_widgets/app_load_error.dart';
import '../../connection/domain/relation.dart';
import '../../connection/presentation/connection_controller.dart';
import 'relation_icon.dart';
import 'table_editor_controller.dart';
import 'table_editor_providers.dart';

/// Where the user chooses a schema, and opens its tables and views.
class RelationPanel extends ConsumerWidget {
  const RelationPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData(colorScheme: colors, textTheme: texts) = Theme.of(context);
    return Material(
      color: colors.surfaceContainer,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Table Editor',
                    overflow: TextOverflow.ellipsis,
                    style: texts.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Reload schemas and tables',
                  iconSize: 18,
                  icon: const Icon(Icons.refresh),
                  onPressed: () {
                    ref.invalidate(schemasProvider);
                    ref.invalidate(relationsProvider);
                  },
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ref
                .watch(schemasProvider)
                .when(
                  // Show the progress of a retry instead of the previous error.
                  skipLoadingOnRefresh: false,
                  data: (schemas) => _build(ref, schemas),
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (error, _) => AppLoadError(
                    error: error,
                    onRetry: () => ref.invalidate(schemasProvider),
                  ),
                ),
          ),
        ],
      ),
    );
  }

  Widget _build(WidgetRef ref, List<String> schemas) {
    if (schemas.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Text('No schemas'),
      );
    }

    final chosen = ref.watch(tableEditorProvider.select((s) => s.schema));
    final defaultSchema = ref.watch(
      connectionControllerProvider.select((c) => c?.engine.defaultSchema),
    );
    final schema = [
      chosen,
      defaultSchema,
      schemas.first,
    ].firstWhere(schemas.contains)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 16, 12, 0),
          child: InputDecorator(
            decoration: const InputDecoration(
              labelText: 'Schema',
              isDense: true,
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton(
                value: schema,
                isDense: true,
                isExpanded: true,
                items: [
                  for (final schema in schemas)
                    DropdownMenuItem(
                      value: schema,
                      child: Text(schema, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (schema) => ref
                    .read(tableEditorProvider.notifier)
                    .selectSchema(schema!),
              ),
            ),
          ),
        ),
        Expanded(
          // The key starts a new search in every schema.
          child: _RelationList(schema, key: ValueKey(schema)),
        ),
      ],
    );
  }
}

/// The tables and views of a schema in one list, like the database has them:
/// a name can be used only once, whatever the kind.
class _RelationList extends ConsumerStatefulWidget {
  const _RelationList(this.schema, {super.key});

  final String schema;

  @override
  ConsumerState<_RelationList> createState() => _RelationListState();
}

class _RelationListState extends ConsumerState<_RelationList> {
  final _hiddenKinds = <RelationKind>{};
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final provider = relationsProvider(widget.schema);
    final relations = ref.watch(provider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 4, 8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  decoration: const InputDecoration(
                    hintText: 'Search tables',
                    isDense: true,
                    prefixIcon: Icon(Icons.search, size: 18),
                  ),
                  onChanged: (search) => setState(() => _search = search),
                ),
              ),
              _KindFilter(
                relations: relations.value ?? const [],
                hidden: _hiddenKinds,
                onToggle: (kind) => setState(
                  () => _hiddenKinds.remove(kind) || _hiddenKinds.add(kind),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: relations.when(
            skipLoadingOnRefresh: false,
            data: _buildList,
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => AppLoadError(
              error: error,
              onRetry: () => ref.invalidate(provider),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildList(List<Relation> all) {
    final search = _search.trim().toLowerCase();
    final relations = [
      for (final relation in all)
        if (!_hiddenKinds.contains(relation.kind) &&
            relation.name.toLowerCase().contains(search))
          relation,
    ];
    if (relations.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Text(all.isEmpty ? 'No tables or views' : 'Nothing found'),
      );
    }

    final selected = ref.watch(tableEditorProvider.select((s) => s.selected));
    return ListView.builder(
      itemExtent: 32,
      itemCount: relations.length,
      itemBuilder: (context, index) => _RelationTile(
        relations[index],
        isSelected: relations[index] == selected,
        onTap: () =>
            ref.read(tableEditorProvider.notifier).open(relations[index]),
      ),
    );
  }
}

/// A menu to hide kinds of relations, with only the kinds that there are.
class _KindFilter extends StatelessWidget {
  const _KindFilter({
    required this.relations,
    required this.hidden,
    required this.onToggle,
  });

  final List<Relation> relations;
  final Set<RelationKind> hidden;
  final ValueChanged<RelationKind> onToggle;

  @override
  Widget build(BuildContext context) {
    final counts = <RelationKind, int>{};
    for (final Relation(:kind) in relations) {
      counts[kind] = (counts[kind] ?? 0) + 1;
    }
    return MenuAnchor(
      menuChildren: [
        for (final kind in RelationKind.values)
          if (counts[kind] case final count?)
            CheckboxMenuButton(
              value: !hidden.contains(kind),
              onChanged: (_) => onToggle(kind),
              closeOnActivate: false,
              child: Text('${kind.pluralLabel} ($count)'),
            ),
      ],
      builder: (context, menu, _) => IconButton(
        tooltip: 'Show or hide tables and views',
        iconSize: 18,
        // Filled while something is hidden.
        isSelected: counts.keys.any(hidden.contains),
        icon: const Icon(Icons.filter_alt_outlined),
        selectedIcon: const Icon(Icons.filter_alt),
        onPressed: counts.isEmpty
            ? null
            : () => menu.isOpen ? menu.close() : menu.open(),
      ),
    );
  }
}

class _RelationTile extends StatelessWidget {
  const _RelationTile(
    this.relation, {
    required this.isSelected,
    required this.onTap,
  });

  final Relation relation;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData(colorScheme: colors, textTheme: texts) = Theme.of(context);
    return Tooltip(
      message: '${relation.kind.label}: ${relation.name}',
      waitDuration: const Duration(milliseconds: 500),
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.only(left: 13, right: 12),
          decoration: BoxDecoration(
            color: isSelected ? colors.secondaryContainer : null,
            border: Border(
              left: BorderSide(
                width: 3,
                color: isSelected ? colors.primary : Colors.transparent,
              ),
            ),
          ),
          child: Row(
            spacing: 10,
            children: [
              RelationIcon(relation.kind),
              Expanded(
                child: Text(
                  relation.name,
                  overflow: TextOverflow.ellipsis,
                  style: texts.bodyMedium?.copyWith(
                    fontWeight: isSelected ? FontWeight.w600 : null,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
