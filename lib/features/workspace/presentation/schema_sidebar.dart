import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../base_widgets/app_button.dart';
import '../../../theme/app_colors.dart';
import '../../connection/presentation/connection_controller.dart';
import 'schema_providers.dart';

class SchemaSidebar extends ConsumerWidget {
  const SchemaSidebar({super.key, required this.connection});

  final ActiveConnection connection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData(colorScheme: colors, textTheme: texts) = Theme.of(context);
    return Material(
      color: colors.surfaceContainer,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                'Paygah',
                style: texts.titleLarge?.copyWith(fontWeight: FontWeight.bold),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 16, 8, 8),
              child: Text(
                'SCHEMAS',
                style: texts.labelSmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
            Expanded(
              child: _Names(
                names: ref.watch(schemasProvider),
                emptyText: 'No schemas',
                onRetry: () => ref.invalidate(schemasProvider),
                builder: (schemas) => ListView.builder(
                  itemCount: schemas.length,
                  itemBuilder: (context, index) => _SchemaTile(
                    schemas[index],
                    // Keeps the tile expanded when it is scrolled out of view.
                    key: PageStorageKey(schemas[index]),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            _ConnectionCard(connection),
          ],
        ),
      ),
    );
  }
}

class _ConnectionCard extends ConsumerWidget {
  const _ConnectionCard(this.connection);

  final ActiveConnection connection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            Row(
              spacing: 8,
              children: [
                Icon(
                  Icons.circle,
                  size: 8,
                  color: Theme.of(context).colorScheme.success,
                ),
                Expanded(
                  child: Text(
                    'Connected to ${connection.host}',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            AppButton(
              label: 'Disconnect',
              onPressed: ref
                  .read(connectionControllerProvider.notifier)
                  .disconnect,
            ),
          ],
        ),
      ),
    );
  }
}

/// A schema whose tables are loaded when it is first expanded.
class _SchemaTile extends StatelessWidget {
  const _SchemaTile(this.schema, {super.key});

  final String schema;

  @override
  Widget build(BuildContext context) {
    return ExpansionTile(
      dense: true,
      leading: const Icon(Icons.folder_outlined),
      title: Text(schema, overflow: TextOverflow.ellipsis),
      children: [_TableList(schema)],
    );
  }
}

class _TableList extends ConsumerWidget {
  const _TableList(this.schema);

  final String schema;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _Names(
      names: ref.watch(tablesProvider(schema)),
      emptyText: 'No tables',
      onRetry: () => ref.invalidate(tablesProvider(schema)),
      builder: (tables) => Column(
        children: [
          for (final table in tables)
            ListTile(
              dense: true,
              contentPadding: const EdgeInsets.only(left: 32, right: 16),
              leading: const Icon(Icons.table_chart_outlined),
              title: Text(table, overflow: TextOverflow.ellipsis),
            ),
        ],
      ),
    );
  }
}

/// Shows a list of names, or its loading, empty or error state.
class _Names extends StatelessWidget {
  const _Names({
    required this.names,
    required this.emptyText,
    required this.onRetry,
    required this.builder,
  });

  final AsyncValue<List<String>> names;
  final String emptyText;
  final VoidCallback onRetry;
  final Widget Function(List<String> names) builder;

  @override
  Widget build(BuildContext context) {
    return names.when(
      // Show the progress of a retry instead of the previous error.
      skipLoadingOnRefresh: false,
      data: (names) => names.isEmpty
          ? Padding(padding: const EdgeInsets.all(16), child: Text(emptyText))
          : builder(names),
      loading: () => const Padding(
        padding: EdgeInsets.all(16),
        child: Center(heightFactor: 1, child: CircularProgressIndicator()),
      ),
      error: (error, _) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            Text(
              '$error',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
            TextButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}
