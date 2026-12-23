/// Which rows of a table or view to show, and in which order.
class RowQuery {
  const RowQuery({
    this.filters = const [],
    this.sort,
    this.page = 1,
    this.pageSize = 100,
  });

  /// A row has to match all of them.
  final List<RowFilter> filters;

  /// Null for the order of the primary key.
  final RowSort? sort;

  /// Starts at 1.
  final int page;
  final int pageSize;

  int get offset => (page - 1) * pageSize;

  // Other rows, or another order, start at the first page again.

  RowQuery withFilters(List<RowFilter> filters) =>
      RowQuery(filters: filters, sort: sort, pageSize: pageSize);

  RowQuery withSort(RowSort? sort) =>
      RowQuery(filters: filters, sort: sort, pageSize: pageSize);

  RowQuery withPageSize(int pageSize) =>
      RowQuery(filters: filters, sort: sort, pageSize: pageSize);

  RowQuery withPage(int page) =>
      RowQuery(filters: filters, sort: sort, page: page, pageSize: pageSize);
}

class RowSort {
  const RowSort(this.column, {this.descending = false});

  final String column;
  final bool descending;
}

class RowFilter {
  const RowFilter(this.column, this.operator, [this.value = '']);

  final String column;
  final FilterOperator operator;

  /// Written like the database writes values of the column. Not used if the
  /// [operator] does not need a value.
  final String value;
}

enum FilterOperator {
  equals('='),
  notEquals('<>'),
  greater('>'),
  less('<'),
  greaterOrEqual('>='),
  lessOrEqual('<='),

  /// Compares the value as text, and ignores upper and lower case.
  contains('contains'),
  isNull('is null'),
  isNotNull('is not null');

  const FilterOperator(this.symbol);

  /// The SQL operator, except for [contains].
  final String symbol;

  bool get needsValue => this != isNull && this != isNotNull;
}

/// How many rows there are.
class RowCount {
  const RowCount(this.value, {this.isEstimate = false});

  final int value;

  /// Whether the database estimated the number, because counting would take
  /// too long.
  final bool isEstimate;
}
