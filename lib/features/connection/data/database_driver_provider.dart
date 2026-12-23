import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/connection_config.dart';
import '../domain/database_driver.dart';
import 'mssql_driver.dart';
import 'postgres_driver.dart';

/// The only place that knows which driver belongs to which engine.
final databaseDriverProvider = Provider.family<DatabaseDriver, DatabaseEngine>(
  (ref, engine) => switch (engine) {
    DatabaseEngine.postgres => PostgresDriver(),
    DatabaseEngine.sqlServer => MssqlDriver(),
  },
);
