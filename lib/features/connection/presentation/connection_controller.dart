import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/database_driver_provider.dart';
import '../domain/connection_config.dart';
import '../domain/database_driver.dart';

/// The open connection. Leaves out the credentials on purpose.
class ActiveConnection {
  const ActiveConnection({
    required this.driver,
    required this.engine,
    required this.host,
    required this.database,
  });

  final DatabaseDriver driver;
  final DatabaseEngine engine;
  final String host;
  final String database;
}

final connectionControllerProvider =
    NotifierProvider<ConnectionController, ActiveConnection?>(
      ConnectionController.new,
    );

/// Holds the open connection, or null while disconnected.
class ConnectionController extends Notifier<ActiveConnection?> {
  @override
  ActiveConnection? build() => null;

  Future<void> testConnection(ConnectionConfig config) {
    final driver = ref.read(databaseDriverProvider(config.engine));
    return driver.testConnection(config);
  }

  Future<void> connect(ConnectionConfig config) async {
    final driver = ref.read(databaseDriverProvider(config.engine));
    await driver.connect(config);
    state = ActiveConnection(
      driver: driver,
      engine: config.engine,
      host: config.host,
      database: config.database,
    );
  }

  Future<void> disconnect() async {
    await state?.driver.disconnect();
    state = null;
  }
}
