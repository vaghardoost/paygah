import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/sqlite_connection_repository.dart';
import '../domain/connection_config.dart';

final savedConnectionsProvider =
    AsyncNotifierProvider<SavedConnections, List<ConnectionProfile>>(
      SavedConnections.new,
    );

/// The connections that the user opened before.
class SavedConnections extends AsyncNotifier<List<ConnectionProfile>> {
  @override
  Future<List<ConnectionProfile>> build() async {
    final repository = await ref.watch(connectionRepositoryProvider.future);
    return repository.list();
  }

  Future<void> save(ConnectionConfig config) async {
    final repository = await ref.read(connectionRepositoryProvider.future);
    try {
      await repository.save(config);
    } finally {
      // Also after a failure: only the password may be missing.
      ref.invalidateSelf();
    }
  }

  Future<String> getPassword(ConnectionProfile profile) async {
    final repository = await ref.read(connectionRepositoryProvider.future);
    return repository.getPassword(profile);
  }
}
