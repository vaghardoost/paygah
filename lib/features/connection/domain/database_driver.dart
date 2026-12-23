import 'connection_config.dart';
import 'query_result.dart';

/// Access to one database engine.
///
/// Every method throws a `DatabaseFailure` when the database reports an error.
abstract interface class DatabaseDriver {
  /// Opens the connection used by the other methods, replacing any open one.
  Future<void> connect(ConnectionConfig config);

  /// Closes the connection. Does nothing when there is none.
  Future<void> disconnect();

  /// Checks that [config] can connect, without staying connected.
  ///
  /// Call this only while disconnected: a driver may have to reuse its single
  /// connection for the test.
  Future<void> testConnection(ConnectionConfig config);

  Future<QueryResult> execute(String sql);

  /// Lists the schemas of the connected database, without system schemas.
  Future<List<String>> listSchemas();

  Future<List<String>> listTables(String schema);
}
