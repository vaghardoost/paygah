import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:postgres/postgres.dart' as pg;

import '../../../core/database_failure.dart';
import '../domain/connection_config.dart';
import '../domain/database_driver.dart';
import '../domain/query_result.dart';

class PostgresDriver implements DatabaseDriver {
  pg.Connection? _connection;

  @override
  Future<void> connect(ConnectionConfig config) async {
    await disconnect();
    _connection = await _open(config);
  }

  @override
  Future<void> disconnect() async {
    final connection = _connection;
    _connection = null;
    // Without force, this would wait for a running query to finish.
    await connection?.close(force: true);
  }

  @override
  Future<void> testConnection(ConnectionConfig config) async {
    final connection = await _open(config);
    await connection.close();
  }

  @override
  Future<QueryResult> execute(String sql) => _run(sql);

  @override
  Future<List<String>> listSchemas() async {
    // PostgreSQL reserves the pg_ prefix for system schemas.
    final result = await _run(
      'SELECT nspname FROM pg_catalog.pg_namespace '
      "WHERE nspname !~ '^pg_' AND nspname <> 'information_schema' "
      'ORDER BY nspname',
    );
    return [for (final row in result.rows) row.first! as String];
  }

  @override
  Future<List<String>> listTables(String schema) async {
    final result = await _run(
      pg.Sql(
        r'SELECT tablename FROM pg_catalog.pg_tables '
        r'WHERE schemaname = $1 ORDER BY tablename',
        types: [pg.Type.text],
      ),
      parameters: [schema],
    );
    return [for (final row in result.rows) row.first! as String];
  }

  Future<pg.Connection> _open(ConnectionConfig config) {
    return _mapErrors(
      () => pg.Connection.open(
        pg.Endpoint(
          host: config.host,
          port: config.port,
          database: config.database,
          username: config.username,
          password: config.password,
        ),
        settings: pg.ConnectionSettings(
          sslMode: switch (config.sslMode) {
            SslMode.disable => pg.SslMode.disable,
            SslMode.require => pg.SslMode.require,
            SslMode.verifyFull => pg.SslMode.verifyFull,
          },
        ),
      ),
    );
  }

  Future<QueryResult> _run(Object query, {List<Object?>? parameters}) async {
    final connection = _connection;
    if (connection == null) throw const ConnectionFailure('Not connected.');

    return _mapErrors(() async {
      final result = await connection.execute(query, parameters: parameters);
      return QueryResult(
        columns: [
          for (final (index, column) in result.schema.columns.indexed)
            column.columnName ?? 'column${index + 1}',
        ],
        rows: [
          for (final row in result) [for (final value in row) _toPlain(value)],
        ],
      );
    });
  }

  /// Replaces the value types of the postgres package (intervals, ranges,
  /// geometry...) so that they do not leave this driver.
  static Object? _toPlain(Object? value) => switch (value) {
    null || bool() || num() || String() || DateTime() || Uint8List() => value,
    final List<Object?> list => [for (final item in list) _toPlain(item)],
    final Map<Object?, Object?> map => {
      for (final MapEntry(:key, :value) in map.entries) key: _toPlain(value),
    },
    pg.UndecodedBytes(:final bytes) => utf8.decode(bytes, allowMalformed: true),
    _ => value.toString(),
  };

  static Future<T> _mapErrors<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on pg.BadCertificateException {
      throw const ConnectionFailure(
        'The server certificate could not be verified.',
      );
    } on pg.ServerException catch (e) {
      throw _fromServerException(e);
    } on pg.PgException catch (e) {
      // The package message refers to its own Dart settings.
      throw e.message.contains('does not support SSL')
          ? const ConnectionFailure(
              'The server does not support SSL. '
              'Set the SSL mode to "Disabled" to connect without it.',
            )
          : ConnectionFailure(e.message);
    } on SocketException catch (e) {
      throw ConnectionFailure(
        'Could not reach the server: ${e.osError?.message ?? e.message}',
      );
    } on TlsException catch (e) {
      throw ConnectionFailure('SSL error: ${e.osError?.message ?? e.message}');
    } on TimeoutException {
      throw const ConnectionFailure('The server took too long to respond.');
    }
  }

  static DatabaseFailure _fromServerException(pg.ServerException e) {
    // The first characters of an SQLSTATE code are its error class.
    final code = e.code ?? '';
    if (code.startsWith('28')) return AuthenticationFailure(e.message);
    // Connection lost, unknown database, too many connections, shutting down.
    if (RegExp('^(08|3D|53|57P)').hasMatch(code)) {
      return ConnectionFailure(e.message);
    }
    return QueryFailure(e.message);
  }
}
