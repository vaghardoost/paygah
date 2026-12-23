import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqlite3/sqlite3.dart';

import '../../../core/app_database.dart';
import '../domain/connection_config.dart';
import '../domain/connection_repository.dart';

final connectionRepositoryProvider = FutureProvider<ConnectionRepository>(
  (ref) async =>
      SqliteConnectionRepository(await ref.watch(appDatabaseProvider.future)),
);

/// Keeps the connections in SQLite, without their passwords: the file is not
/// encrypted.
class SqliteConnectionRepository implements ConnectionRepository {
  SqliteConnectionRepository(this._database) {
    guardStorage(() => _database.execute(_createTable));
  }

  /// The engine and SSL mode are stored as the names of their enum values, so
  /// renaming a value makes the saved connections unreadable.
  static const _createTable = '''
    CREATE TABLE IF NOT EXISTS connections (
      engine TEXT NOT NULL,
      host TEXT NOT NULL,
      port INTEGER NOT NULL,
      database TEXT NOT NULL,
      username TEXT NOT NULL,
      ssl_mode TEXT NOT NULL,
      PRIMARY KEY (engine, host, port, database, username)
    ) STRICT
  ''';

  final Database _database;

  @override
  Future<List<ConnectionProfile>> list() async => guardStorage(() {
    final rows = _database.select('''
      SELECT engine, host, port, database, username, ssl_mode
      FROM connections
      ORDER BY database COLLATE NOCASE, host, port, username, engine
    ''');
    return [
      for (final row in rows)
        ConnectionProfile(
          engine: DatabaseEngine.values.byName(row['engine'] as String),
          host: row['host'] as String,
          port: row['port'] as int,
          database: row['database'] as String,
          username: row['username'] as String,
          sslMode: SslMode.values.byName(row['ssl_mode'] as String),
        ),
    ];
  });

  @override
  Future<void> save(ConnectionProfile profile) async => guardStorage(
    () => _database.execute(
      '''
      INSERT OR REPLACE INTO connections
        (engine, host, port, database, username, ssl_mode)
      VALUES (?, ?, ?, ?, ?, ?)
      ''',
      [
        profile.engine.name,
        profile.host,
        profile.port,
        profile.database,
        profile.username,
        profile.sslMode.name,
      ],
    ),
  );
}
