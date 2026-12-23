import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../connection/presentation/connection_controller.dart';
import 'schema_providers.dart';
import 'schema_sidebar.dart';

class WorkspacePage extends StatelessWidget {
  const WorkspacePage({super.key, required this.connection});

  final ActiveConnection connection;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Row(
        children: [
          SizedBox(width: 260, child: SchemaSidebar(connection: connection)),
          const VerticalDivider(width: 1),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _TopBar(connection),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: _Overview(connection),
                ),
                // The rest of the content area, empty for now.
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Shows where the user is: the server and the database.
class _TopBar extends StatelessWidget {
  const _TopBar(this.connection);

  final ActiveConnection connection;

  @override
  Widget build(BuildContext context) {
    final ThemeData(colorScheme: colors, textTheme: texts) = Theme.of(context);
    return Container(
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      alignment: Alignment.centerLeft,
      child: Text.rich(
        TextSpan(
          text: '${connection.host}  /  ',
          style: TextStyle(color: colors.onSurfaceVariant),
          children: [
            TextSpan(
              text: connection.database,
              style: TextStyle(
                color: colors.onSurface,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        style: texts.bodyLarge,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

/// A row of cards with facts about the connected database.
class _Overview extends ConsumerWidget {
  const _Overview(this.connection);

  final ActiveConnection connection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Without the value of the previous connection.
    final schemas = ref.watch(schemasProvider).unwrapPrevious().value;
    return Row(
      spacing: 12,
      children: [
        _FactCard(Icons.memory, 'Engine', connection.engine.label),
        _FactCard(Icons.dns_outlined, 'Server', connection.host),
        _FactCard(Icons.storage_outlined, 'Database', connection.database),
        _FactCard(
          Icons.folder_outlined,
          'Schemas',
          // Unknown while loading, or when that failed.
          schemas == null ? '–' : '${schemas.length}',
        ),
      ],
    );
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
