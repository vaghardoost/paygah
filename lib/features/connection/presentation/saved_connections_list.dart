import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/app_database.dart';
import '../domain/connection_config.dart';
import 'saved_connections.dart';

class SavedConnectionsList extends ConsumerWidget {
  const SavedConnectionsList({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  final ConnectionProfile? selected;

  /// Null disables the list.
  final ValueChanged<ConnectionProfile>? onSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    return ref
        .watch(savedConnectionsProvider)
        .when(
          data: (profiles) => profiles.isEmpty
              ? Text(
                  'No connections yet. A database is added to this list when '
                  'you connect to it.',
                  style: TextStyle(color: colors.onSurfaceVariant),
                )
              : Column(
                  spacing: 8,
                  children: [
                    for (final profile in profiles)
                      _ConnectionTile(
                        profile,
                        selected: profile == selected,
                        onSelected: onSelected,
                      ),
                  ],
                ),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              Text('$error', style: TextStyle(color: colors.error)),
              TextButton(
                // Opens the database again, and then reloads this list.
                onPressed: () => ref.invalidate(appDatabaseProvider),
                child: const Text('Retry'),
              ),
            ],
          ),
        );
  }
}

class _ConnectionTile extends StatelessWidget {
  const _ConnectionTile(
    this.profile, {
    required this.selected,
    required this.onSelected,
  });

  final ConnectionProfile profile;
  final bool selected;
  final ValueChanged<ConnectionProfile>? onSelected;

  @override
  Widget build(BuildContext context) {
    final onSelected = this.onSelected;
    final user = profile.username.isEmpty ? '' : '${profile.username}@';
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        selected: selected,
        selectedTileColor: Theme.of(context).colorScheme.secondaryContainer,
        leading: const Icon(Icons.storage_outlined),
        title: Text(profile.database, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          '${profile.engine.label} · $user${profile.host}:${profile.port}',
          overflow: TextOverflow.ellipsis,
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: onSelected == null ? null : () => onSelected(profile),
      ),
    );
  }
}
