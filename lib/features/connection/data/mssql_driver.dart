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
import '../domain/relation.dart';
import '../domain/row_query.dart';

class MssqlDriver implements DatabaseDriver {
  static const _timeout = Duration(seconds: 15);

  /// Longer values are cut off, to keep a page of large documents small.
  static const _maxValueLength = 10000;

  /// Larger tables take too long to count.
  static const _maxExactCount = 1000000;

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
      await execute('USE ${_quote(config.database)}');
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
  Future<List<Relation>> listRelations(String schema) async {
    final result = await execute(
      'SELECT o.name, RTRIM(o.type) AS type FROM sys.objects AS o '
      'JOIN sys.schemas AS s ON s.schema_id = o.schema_id '
      'WHERE s.name = ${_literal(schema)} '
      "AND o.type IN ('U', 'V') AND o.is_ms_shipped = 0 "
      'ORDER BY o.name',
    );
    return [
      for (final row in result.rows)
        Relation(
          schema: schema,
          name: row[0]! as String,
          kind: row[1] == 'V' ? RelationKind.view : RelationKind.table,
        ),
    ];
  }

  @override
  Future<List<RelationColumn>> listColumns(Relation relation) async {
    final result = await execute('''
SELECT
  c.name AS name,
  -- The base type of alias types.
  COALESCE(b.name, t.name) AS type,
  CASE WHEN EXISTS (
    SELECT 1 FROM sys.indexes AS i
    JOIN sys.index_columns AS ic
      ON ic.object_id = i.object_id AND ic.index_id = i.index_id
    WHERE i.is_primary_key = 1 AND i.object_id = c.object_id
      AND ic.column_id = c.column_id
  ) THEN 1 ELSE 0 END AS is_primary_key,
  f.schema_name, f.table_name, f.column_name
FROM sys.columns AS c
JOIN sys.types AS t ON t.user_type_id = c.user_type_id
LEFT JOIN sys.types AS b ON b.user_type_id = c.system_type_id
OUTER APPLY (
  SELECT TOP 1
    fs.name AS schema_name, fo.name AS table_name, fc.name AS column_name
  FROM sys.foreign_key_columns AS k
  JOIN sys.objects AS fo ON fo.object_id = k.referenced_object_id
  JOIN sys.schemas AS fs ON fs.schema_id = fo.schema_id
  JOIN sys.columns AS fc ON fc.object_id = k.referenced_object_id
    AND fc.column_id = k.referenced_column_id
  WHERE k.parent_object_id = c.object_id AND k.parent_column_id = c.column_id
    AND NOT EXISTS (
      SELECT 1 FROM sys.foreign_key_columns AS other
      WHERE other.constraint_object_id = k.constraint_object_id
        AND other.constraint_column_id > 1
    )
  ORDER BY k.constraint_object_id
) AS f
WHERE c.object_id = OBJECT_ID(${_literal(_table(relation))})
ORDER BY c.column_id
''');
    return [
      for (final row in result.rows)
        RelationColumn(
          name: row[0]! as String,
          type: row[1]! as String,
          isPrimaryKey: row[2] == 1,
          reference: row[3] == null
              ? null
              : ColumnReference(
                  relation: Relation(
                    schema: row[3]! as String,
                    name: row[4]! as String,
                    kind: RelationKind.table,
                  ),
                  column: row[5]! as String,
                ),
        ),
    ];
  }

  @override
  Future<List<List<String?>>> fetchRows(
    Relation relation,
    List<RelationColumn> columns,
    RowQuery query,
  ) async {
    final values = [
      // The package needs a different name for every column.
      for (final (index, column) in columns.indexed)
        '${_text(column)} AS [$index]',
    ];
    final sort = query.sort;
    final order = [
      if (sort != null)
        '${_quote(sort.column)} ${sort.descending ? 'DESC' : 'ASC'}',
      // Keeps the order of equal rows the same on every page.
      for (final column in columns)
        if (column.isPrimaryKey && column.name != sort?.column)
          _quote(column.name),
    ];
    final result = await execute(
      'SELECT ${values.join(', ')} FROM ${_table(relation)}'
      '${_where(query.filters)} '
      // Pages need an order, even if there is none.
      'ORDER BY ${order.isEmpty ? '(SELECT NULL)' : order.join(', ')} '
      'OFFSET ${query.offset} ROWS FETCH NEXT ${query.pageSize} ROWS ONLY',
    );
    return [
      for (final row in result.rows) [for (final value in row) value?.toString()],
    ];
  }

  @override
  Future<RowCount> countRows(
    Relation relation,
    List<RowFilter> filters,
  ) async {
    if (filters.isEmpty) {
      // The number that the server keeps for a table. Null for a view.
      final result = await execute(
        'SELECT SUM(rows) AS value FROM sys.partitions '
        'WHERE object_id = OBJECT_ID(${_literal(_table(relation))}) '
        'AND index_id IN (0, 1)',
      );
      if (result.rows case [[final int value]] when value > _maxExactCount) {
        return RowCount(value, isEstimate: true);
      }
    }
    final result = await execute(
      'SELECT COUNT_BIG(*) AS value FROM ${_table(relation)}'
      '${_where(filters)}',
    );
    return RowCount(result.rows.single.single! as int);
  }

  @override
  Future<String> getDefinition(Relation relation) async {
    final result = await execute(
      'SELECT OBJECT_DEFINITION(OBJECT_ID(${_literal(_table(relation))})) '
      'AS definition',
    );
    if (result.rows case [[final String definition]]) return definition;
    throw const QueryFailure(
      'SQL Server only has the definition of views, unless they are encrypted.',
    );
  }

  static String _quote(String name) => '[${name.replaceAll(']', ']]')}]';

  static String _table(Relation relation) =>
      '${_quote(relation.schema)}.${_quote(relation.name)}';

  /// Not a query parameter, because the package sends those as varchar and
  /// loses characters outside the code page of the database.
  static String _literal(String value) => "N'${value.replaceAll("'", "''")}'";

  /// Converts a column to text, for the types that the package would not return
  /// in a readable form.
  static String _text(RelationColumn column) {
    final name = _quote(column.name);
    return switch (column.type) {
      // The package reads these well, and SQL Server would round the numbers.
      'float' || 'real' || 'image' => name,
      'sql_variant' => 'CONVERT(nvarchar(4000), $name)',
      'date' ||
      'time' ||
      'datetime' ||
      'datetime2' ||
      'datetimeoffset' ||
      'smalldatetime' => 'CONVERT(nvarchar(50), $name, 121)',
      // In hexadecimal.
      'binary' || 'varbinary' || 'timestamp' =>
        'LEFT(CONVERT(nvarchar(max), $name, 1), $_maxValueLength)',
      _ => 'LEFT(CONVERT(nvarchar(max), $name), $_maxValueLength)',
    };
  }

  static String _where(List<RowFilter> filters) {
    if (filters.isEmpty) return '';

    final conditions = [
      for (final RowFilter(:column, :operator, :value) in filters)
        switch (operator) {
          FilterOperator.isNull ||
          FilterOperator.isNotNull => '${_quote(column)} ${operator.symbol}',
          // Ignores upper and lower case in most collations.
          FilterOperator.contains =>
            'CHARINDEX(${_literal(value)}, '
                'CONVERT(nvarchar(max), ${_quote(column)})) > 0',
          _ => '${_quote(column)} ${operator.symbol} ${_literal(value)}',
        },
    ];
    return ' WHERE ${conditions.join(' AND ')}';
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
