import 'dart:convert';
import 'dart:io';

import 'package:mssql_connection/mssql_connection.dart' show SQLException;
// The class that the package exports refuses an empty username or password.
// This one, which does the work for it, accepts them. It is not part of the
// public API, so pubspec.yaml allows only the version that this is written for.
// ignore: implementation_imports
import 'package:mssql_connection/src/mssql_client.dart';

import '../../../core/database_failure.dart';
import '../domain/connection_config.dart';
import '../domain/database_driver.dart';
import '../domain/query_result.dart';

class MssqlDriver implements DatabaseDriver {
  static const _timeout = Duration(seconds: 15);

  /// Null while disconnected.
  MssqlClient? _client;

  @override
  Future<void> connect(ConnectionConfig config) async {
    if (config.sslMode == SslMode.verifyFull) {
      throw const ConnectionFailure(
        'Certificate verification is not available for SQL Server.',
      );
    }
    await disconnect();
    await _checkReachable(config);

    final client = MssqlClient(
      server: '${config.host}:${config.port}',
      // Without a username, the native library uses the Windows account that
      // runs the app.
      username: config.username,
      password: config.password,
      encrypt: config.sslMode == SslMode.require,
      tdsVersion: '7.4',
    );
    if (!await client.connect(loginTimeoutSeconds: _timeout.inSeconds)) {
      throw ConnectionFailure(
        config.username.isEmpty
            ? 'SQL Server did not accept your Windows account. '
                  'Check that it has access, and the SSL mode.'
            : 'SQL Server did not accept the connection. '
                  'Check the username, password and SSL mode.',
      );
    }

    _client = client;
    try {
      await execute('USE [${config.database.replaceAll(']', ']]')}]');
    } on QueryFailure catch (failure) {
      await disconnect();
      throw ConnectionFailure(failure.message);
    }
  }

  @override
  Future<void> disconnect() async {
    final client = _client;
    _client = null;
    await client?.close();
  }

  @override
  Future<void> testConnection(ConnectionConfig config) async {
    await connect(config);
    await disconnect();
  }

  @override
  Future<QueryResult> execute(String sql) async {
    final client = _client;
    if (client == null) throw const ConnectionFailure('Not connected.');

    final Map<String, dynamic> result;
    try {
      result = jsonDecode(await client.execute(sql)) as Map<String, dynamic>;
    } on SQLException catch (e) {
      throw QueryFailure(e.message);
    }
    // Errors after the first result are returned instead of thrown.
    if (result['error'] case final String error) throw QueryFailure(error);

    final columns = (result['columns'] as List).cast<String>();
    final rows = (result['rows'] as List).cast<Map<String, dynamic>>();
    return QueryResult(
      columns: columns,
      rows: [
        for (final row in rows) [for (final column in columns) row[column]],
      ],
      affectedRows: result['affected'] as int,
    );
  }

  @override
  Future<List<String>> listSchemas() async {
    // Ids from 16384 up belong to the fixed database roles.
    final result = await execute(
      'SELECT name FROM sys.schemas '
      'WHERE schema_id < 16384 '
      "AND name NOT IN ('sys', 'INFORMATION_SCHEMA', 'guest') "
      'ORDER BY name',
    );
    return [for (final row in result.rows) row.first! as String];
  }

  @override
  Future<List<String>> listTables(String schema) async {
    // Not a query parameter, because the package sends those as varchar and
    // loses characters outside the code page of the database.
    final schemaLiteral = "N'${schema.replaceAll("'", "''")}'";
    final result = await execute(
      'SELECT t.name FROM sys.tables AS t '
      'JOIN sys.schemas AS s ON s.schema_id = t.schema_id '
      'WHERE s.name = $schemaLiteral AND t.is_ms_shipped = 0 '
      'ORDER BY t.name',
    );
    return [for (final row in result.rows) row.first! as String];
  }

  /// The package reports every connection problem as `false`. Checking the
  /// address first lets the user tell a wrong host from a rejected login.
  static Future<void> _checkReachable(ConnectionConfig config) async {
    try {
      final socket = await Socket.connect(
        config.host,
        config.port,
        timeout: _timeout,
      );
      socket.destroy();
    } on SocketException catch (e) {
      throw ConnectionFailure(
        'Could not reach the server: ${e.osError?.message ?? e.message}',
      );
    }
  }
}
