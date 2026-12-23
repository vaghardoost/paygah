/// The result of a statement, as plain Dart values.
class QueryResult {
  const QueryResult({
    required this.columns,
    required this.rows,
    required this.affectedRows,
  });

  /// Empty when the statement does not return rows, such as an `UPDATE`.
  final List<String> columns;
  final List<List<Object?>> rows;

  /// How many rows the statement returned or changed, according to the server.
  final int affectedRows;
}
