import 'dart:io';

import 'package:mssql_connection/mssql_connection.dart';

import '../../../core/database_failure.dart';
import '../domain/connection_config.dart';
import '../domain/database_driver.dart';
import '../domain/query_result.dart';

class MssqlDriver implements DatabaseDriver {
  static const _timeout = Duration(seconds: 15);

  // The package allows a single connection for the whole app.
  final _connection = MssqlConnection.getInstance();

  @override
  Future<void> connect(ConnectionConfig config) async {
    if (config.sslMode == SslMode.verifyFull) {
      throw const ConnectionFailure(
        'Certificate verification is not available for SQL Server.',
      );
    }
    await disconnect();
    await _checkReachable(config);

    final connected = await _connection.connect(
      ip: config.host,
      port: '${config.port}',
      databaseName: config.database,
      username: config.username,
      password: config.password,
      timeoutInSeconds: _timeout.inSeconds,
      encrypt: config.sslMode == SslMode.require,
      tdsVersion: '7.4',
    );
    if (!connected) {
      // The session can still be open here, if only selecting the database
      // failed.
      await disconnect();
      throw const ConnectionFailure(
        'SQL Server did not accept the connection. '
        'Check the username, password, database and SSL mode.',
      );
    }
  }

  @override
  Future<void> disconnect() => _connection.disconnect();

  @override
  Future<void> testConnection(ConnectionConfig config) async {
    await connect(config);
    await disconnect();
  }

  @override
  Future<QueryResult> execute(String sql) async {
    if (!_connection.isConnected) {
      throw const ConnectionFailure('Not connected.');
    }

    final Map<String, dynamic> result;
    try {
      result = await _connection.getDataAsMap(sql);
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
