import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../base_widgets/app_load_error.dart';
import '../../../routing/app_router.dart';
import '../../connection/domain/relation.dart';
import '../../connection/presentation/connection_controller.dart';
import '../../table_editor/presentation/table_editor_controller.dart';
import '../../table_editor/presentation/table_editor_providers.dart';

/// Facts about the connected database, and what its schemas contain.
class OverviewPage extends ConsumerWidget {
  const OverviewPage({super.key, required this.connection});

  final ActiveConnection connection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final schemas = ref.watch(schemasProvider);
    final count = schemas.value?.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            spacing: 12,
            children: [
              _FactCard(Icons.memory, 'Engine', connection.engine.label),
              _FactCard(Icons.dns_outlined, 'Server', connection.host),
              _FactCard(
                Icons.storage_outlined,
                'Database',
                connection.database,
              ),
              // Unknown while loading, or when that failed.
              _FactCard(Icons.folder_outlined, 'Schemas', '${count ?? '–'}'),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: schemas.when(
            skipLoadingOnRefresh: false,
            data: (schemas) => ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: schemas.length,
              itemBuilder: (_, index) => _SchemaTile(schemas[index]),
            ),
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => AppLoadError(
              error: error,
              onRetry: () => ref.invalidate(schemasProvider),
            ),
          ),
        ),
      ],
    );
  }
}

/// Opens a schema in the table editor.
class _SchemaTile extends ConsumerWidget {
  const _SchemaTile(this.schema);

  final String schema;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    return ListTile(
      leading: Icon(Icons.folder_outlined, color: colors.secondary),
      title: Text(schema, overflow: TextOverflow.ellipsis),
      subtitle: Text(switch (ref.watch(relationsProvider(schema))) {
        AsyncValue(isLoading: true) => '…',
        AsyncValue(hasError: false, :final value?) => _describe(value),
        _ => 'Could not load the tables',
      }),
      trailing: const Icon(Icons.chevron_right),
      onTap: () {
        ref.read(tableEditorProvider.notifier).selectSchema(schema);
        context.go(AppRouter.tableEditor);
      },
    );
  }

  /// For example "12 tables · 1 materialized view".
  static String _describe(List<Relation> relations) {
    if (relations.isEmpty) return 'No tables or views';

    final counts = <RelationKind, int>{};
    for (final Relation(:kind) in relations) {
      counts[kind] = (counts[kind] ?? 0) + 1;
    }
    return [
      for (final kind in RelationKind.values)
        if (counts[kind] case final count?)
          '$count ${count == 1 ? kind.label : kind.pluralLabel}'.toLowerCase(),
    ].join(' · ');
  }
}

class _FactCard extends StatelessWidget {
  const _FactCard(this.icon, this.label, this.value);

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final ThemeData(colorScheme: colors, textTheme: texts) = Theme.of(context);
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Icon(icon, size: 20, color: colors.secondary),
              Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: texts.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              Text(
                value,
                overflow: TextOverflow.ellipsis,
                style: texts.titleLarge,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
