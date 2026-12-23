import '../../../core/database_failure.dart';
import '../domain/connection_config.dart';
import '../domain/database_driver.dart';
import '../domain/query_result.dart';
import 'postgres_query_service.dart';

class PostgresDriver implements DatabaseDriver {
  PostgresQueryService? _service;

  @override
  Future<void> connect(ConnectionConfig config) async {
    await disconnect();
    _service = await PostgresQueryService.connect(config);
  }

  @override
  Future<void> disconnect() async {
    final service = _service;
    _service = null;
    await service?.close();
  }

  @override
  Future<void> testConnection(ConnectionConfig config) async {
    final service = await PostgresQueryService.connect(config);
    await service.close();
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
      r'SELECT tablename FROM pg_catalog.pg_tables '
      r'WHERE schemaname = $1 ORDER BY tablename',
      parameters: [schema],
    );
    return [for (final row in result.rows) row.first! as String];
  }

  Future<QueryResult> _run(
    String sql, {
    List<Object?> parameters = const [],
  }) async {
    final service = _service;
    if (service == null) throw const ConnectionFailure('Not connected.');
    return service.execute(sql, parameters: parameters);
  }
}
