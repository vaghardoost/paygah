/// The rows of a statement, as plain Dart values.
class QueryResult {
  const QueryResult({required this.columns, required this.rows});

  final List<String> columns;
  final List<List<Object?>> rows;
}
