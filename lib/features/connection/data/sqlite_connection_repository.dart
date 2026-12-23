import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:sqlite3/sqlite3.dart';

import '../../../core/app_database.dart';
import '../../../core/database_failure.dart';
import '../domain/connection_config.dart';
import '../domain/connection_repository.dart';

final connectionRepositoryProvider = FutureProvider<ConnectionRepository>(
  (ref) async =>
      SqliteConnectionRepository(await ref.watch(appDatabaseProvider.future)),
);

/// Keeps the connections in SQLite, and their passwords in the protected
/// storage of the operating system: the SQLite file is not encrypted.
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

  /// Encrypted for the current user: by DPAPI on Windows, in the keychain on
  /// macOS.
  static const _passwords = FlutterSecureStorage(
    mOptions: MacOsOptions(
      accountName: 'paygah',
      // The other keychain needs a provisioning profile from Apple.
      usesDataProtectionKeychain: false,
    ),
  );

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
  Future<void> save(ConnectionConfig config) async {
    guardStorage(
      () => _database.execute(
        '''
        INSERT OR REPLACE INTO connections
          (engine, host, port, database, username, ssl_mode)
        VALUES (?, ?, ?, ?, ?, ?)
        ''',
        [
          config.engine.name,
          config.host,
          config.port,
          config.database,
          config.username,
          config.sslMode.name,
        ],
      ),
    );
    final key = _passwordKey(config);
    try {
      if (config.password.isEmpty) {
        await _passwords.delete(key: key);
      } else {
        await _passwords.write(key: key, value: config.password);
      }
    } on Exception {
      // Without the exception, which can quote the stored passwords.
      throw const StorageFailure('Could not save the password.');
    }
  }

  @override
  Future<String> getPassword(ConnectionProfile profile) async {
    try {
      return await _passwords.read(key: _passwordKey(profile)) ?? '';
    } on Exception {
      throw const StorageFailure('Could not read the saved password.');
    }
  }

  /// Made of the same values as the primary key of the table.
  static String _passwordKey(ConnectionProfile profile) => jsonEncode([
    profile.engine.name,
    profile.host,
    profile.port,
    profile.database,
    profile.username,
  ]);
}
