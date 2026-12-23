import 'connection_config.dart';
import 'query_result.dart';
import 'relation.dart';
import 'row_query.dart';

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

  /// Lists the tables and views of [schema] by name.
  Future<List<Relation>> listRelations(String schema);

  /// Lists the columns of [relation] in the order of its definition.
  Future<List<RelationColumn>> listColumns(Relation relation);

  /// Returns one page of rows, with the values of [columns] as text.
  ///
  /// Null stands for the null of the database. Very long values are cut off.
  Future<List<List<String?>>> fetchRows(
    Relation relation,
    List<RelationColumn> columns,
    RowQuery query,
  );

  /// Counts the rows of [relation] that match [filters].
  Future<RowCount> countRows(Relation relation, List<RowFilter> filters);

  /// Returns the SQL that creates [relation].
  Future<String> getDefinition(Relation relation);
}
