import '../../../core/database_failure.dart';
import '../domain/connection_config.dart';
import '../domain/database_driver.dart';
import '../domain/query_result.dart';
import '../domain/relation.dart';
import '../domain/row_query.dart';
import 'postgres_query_service.dart';

class PostgresDriver implements DatabaseDriver {
  /// Longer values are cut off, to keep a page of large documents small.
  static const _maxValueLength = 10000;

  /// Larger tables take too long to count.
  static const _maxExactCount = 1000000;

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
  Future<List<Relation>> listRelations(String schema) async {
    final result = await _run(
      r'SELECT c.relname::text, c.relkind::text FROM pg_catalog.pg_class AS c '
      r'JOIN pg_catalog.pg_namespace AS n ON n.oid = c.relnamespace '
      r"WHERE n.nspname = $1 AND c.relkind IN ('r', 'p', 'f', 'v', 'm') "
      r'ORDER BY c.relname',
      parameters: [schema],
    );
    return [
      for (final row in result.rows)
        Relation(
          schema: schema,
          name: row[0]! as String,
          kind: _toKind(row[1]! as String),
        ),
    ];
  }

  @override
  Future<List<RelationColumn>> listColumns(Relation relation) async {
    final result = await _run(r'''
SELECT
  a.attname::text,
  -- The short names of the built-in types, such as int8 and timestamptz.
  CASE
    WHEN t.typnamespace = 'pg_catalog'::regnamespace
      THEN regexp_replace(t.typname::text, '^_(.*)$', '\1[]')
    ELSE format_type(a.atttypid, a.atttypmod)
  END,
  EXISTS (
    SELECT FROM pg_catalog.pg_index AS i
    WHERE i.indrelid = a.attrelid AND i.indisprimary
      AND a.attnum = ANY (i.indkey)
  ),
  f.nspname::text, f.relname::text, f.relkind::text, f.attname::text
FROM pg_catalog.pg_attribute AS a
JOIN pg_catalog.pg_type AS t ON t.oid = a.atttypid
LEFT JOIN LATERAL (
  SELECT n.nspname, c.relname, c.relkind, fa.attname
  FROM pg_catalog.pg_constraint AS k
  JOIN pg_catalog.pg_class AS c ON c.oid = k.confrelid
  JOIN pg_catalog.pg_namespace AS n ON n.oid = c.relnamespace
  JOIN pg_catalog.pg_attribute AS fa
    ON fa.attrelid = k.confrelid AND fa.attnum = k.confkey[1]
  WHERE k.conrelid = a.attrelid AND k.contype = 'f'
    AND k.conkey = ARRAY[a.attnum]
  ORDER BY k.conname
  LIMIT 1
) AS f ON true
WHERE a.attrelid = to_regclass(format('%I.%I', $1::text, $2::text))
  AND a.attnum > 0 AND NOT a.attisdropped
ORDER BY a.attnum
''', parameters: [relation.schema, relation.name]);
    return [
      for (final row in result.rows)
        RelationColumn(
          name: row[0]! as String,
          type: row[1]! as String,
          isPrimaryKey: row[2]! as bool,
          reference: row[3] == null
              ? null
              : ColumnReference(
                  relation: Relation(
                    schema: row[3]! as String,
                    name: row[4]! as String,
                    kind: _toKind(row[5]! as String),
                  ),
                  column: row[6]! as String,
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
      for (final column in columns)
        'left(${_column(column.name)}::text, $_maxValueLength)',
    ];
    final sort = query.sort;
    final order = [
      if (sort != null)
        '${_column(sort.column)} ${sort.descending ? 'DESC' : 'ASC'}',
      // Keeps the order of equal rows the same on every page.
      for (final column in columns)
        if (column.isPrimaryKey && column.name != sort?.column)
          _column(column.name),
    ];
    final (where, parameters) = _where(query.filters);
    final result = await _run(
      'SELECT ${values.join(', ')} FROM ${_table(relation)}$where'
      '${order.isEmpty ? '' : ' ORDER BY ${order.join(', ')}'}'
      ' LIMIT ${query.pageSize} OFFSET ${query.offset}',
      parameters: parameters,
    );
    return [for (final row in result.rows) row.cast<String?>()];
  }

  @override
  Future<RowCount> countRows(
    Relation relation,
    List<RowFilter> filters,
  ) async {
    if (filters.isEmpty) {
      // The subquery runs only if its result is needed.
      final result = await _run(
        'SELECT c.reltuples > $_maxExactCount, '
        'CASE WHEN c.reltuples > $_maxExactCount THEN c.reltuples::int8 '
        'ELSE (SELECT count(*) FROM ${_table(relation)}) END '
        'FROM pg_catalog.pg_class AS c '
        r"WHERE c.oid = to_regclass(format('%I.%I', $1::text, $2::text))",
        parameters: [relation.schema, relation.name],
      );
      if (result.rows case [[final bool isEstimate, final int value]]) {
        return RowCount(value, isEstimate: isEstimate);
      }
    }
    final (where, parameters) = _where(filters);
    final result = await _run(
      'SELECT count(*)::text FROM ${_table(relation)}$where',
      parameters: parameters,
    );
    return RowCount(int.parse(result.rows.single.single! as String));
  }

  /// PostgreSQL keeps the SQL of views, but not that of tables. The one of a
  /// table is put together here. It leaves out triggers, policies, privileges,
  /// storage settings, sequences and the table that a partition belongs to.
  @override
  Future<String> getDefinition(Relation relation) async {
    final result = await _run(r'''
SELECT concat_ws(E'\n\n',
  CASE
    WHEN c.relkind IN ('v', 'm') THEN format(
      E'CREATE %s %I.%I AS\n%s',
      CASE c.relkind WHEN 'v' THEN 'VIEW' ELSE 'MATERIALIZED VIEW' END,
      n.nspname, c.relname, pg_get_viewdef(c.oid, true)
    )
    ELSE format(
      E'CREATE %sTABLE %I.%I (%s)%s%s;',
      CASE c.relkind WHEN 'f' THEN 'FOREIGN ' END, n.nspname, c.relname,
      E'\n' || (
        SELECT string_agg('  ' || line, E',\n' ORDER BY part, position, line)
        FROM (
          SELECT 1 AS part, a.attnum::int AS position, concat_ws(' ',
            quote_ident(a.attname), format_type(a.atttypid, a.atttypmod),
            CASE WHEN a.attnotnull THEN 'NOT NULL' END,
            CASE
              WHEN a.attidentity = 'a' THEN 'GENERATED ALWAYS AS IDENTITY'
              WHEN a.attidentity = 'd' THEN 'GENERATED BY DEFAULT AS IDENTITY'
              WHEN a.attgenerated = 's'
                THEN format('GENERATED ALWAYS AS (%s) STORED', d.value)
              WHEN a.attgenerated = 'v'
                THEN format('GENERATED ALWAYS AS (%s)', d.value)
              WHEN d.value IS NOT NULL THEN 'DEFAULT ' || d.value
            END
          ) AS line
          FROM pg_catalog.pg_attribute AS a
          LEFT JOIN LATERAL (
            SELECT pg_get_expr(ad.adbin, ad.adrelid) AS value
            FROM pg_catalog.pg_attrdef AS ad
            WHERE ad.adrelid = a.attrelid AND ad.adnum = a.attnum
          ) AS d ON true
          WHERE a.attrelid = c.oid AND a.attnum > 0 AND NOT a.attisdropped
          UNION ALL
          SELECT 2, strpos('pufcx', k.contype::text), format(
            'CONSTRAINT %I %s', k.conname, pg_get_constraintdef(k.oid, true)
          )
          FROM pg_catalog.pg_constraint AS k
          WHERE k.conrelid = c.oid AND k.contype IN ('p', 'u', 'f', 'c', 'x')
        ) AS lines
      ) || E'\n',
      ' PARTITION BY ' || pg_get_partkeydef(c.oid),
      (
        SELECT format(' SERVER %I', s.srvname)
        FROM pg_catalog.pg_foreign_table AS ft
        JOIN pg_catalog.pg_foreign_server AS s ON s.oid = ft.ftserver
        WHERE ft.ftrelid = c.oid
      )
    )
  END,
  (
    -- The indexes of constraints are created together with the constraint.
    SELECT string_agg(
      pg_get_indexdef(i.indexrelid) || ';', E'\n' ORDER BY i.indexrelid
    )
    FROM pg_catalog.pg_index AS i
    WHERE i.indrelid = c.oid AND NOT EXISTS (
      SELECT FROM pg_catalog.pg_constraint AS k
      WHERE k.conindid = i.indexrelid AND k.contype IN ('p', 'u', 'x')
    )
  )
)
FROM pg_catalog.pg_class AS c
JOIN pg_catalog.pg_namespace AS n ON n.oid = c.relnamespace
WHERE c.oid = to_regclass(format('%I.%I', $1::text, $2::text))
''', parameters: [relation.schema, relation.name]);
    if (result.rows case [[final String definition]]) return definition;
    throw QueryFailure('${relation.name} no longer exists.');
  }

  static RelationKind _toKind(String relkind) => switch (relkind) {
    'p' => RelationKind.partitionedTable,
    'f' => RelationKind.foreignTable,
    'v' => RelationKind.view,
    'm' => RelationKind.materializedView,
    _ => RelationKind.table,
  };

  static String _quote(String name) => '"${name.replaceAll('"', '""')}"';

  static String _table(Relation relation) =>
      '${_quote(relation.schema)}.${_quote(relation.name)} AS t';

  static String _column(String name) => 't.${_quote(name)}';

  /// Returns the condition of [filters] and its parameters.
  static (String, List<Object?>) _where(List<RowFilter> filters) {
    if (filters.isEmpty) return ('', const []);

    final parameters = <Object?>[];
    final conditions = <String>[];
    for (final RowFilter(:column, :operator, :value) in filters) {
      final name = _column(column);
      if (!operator.needsValue) {
        conditions.add('$name ${operator.symbol}');
        continue;
      }
      parameters.add(value);
      final parameter = '\$${parameters.length}';
      conditions.add(
        operator == FilterOperator.contains
            ? 'strpos(lower($name::text), lower($parameter::text)) > 0'
            // The server reads the value as the type of the column.
            : '$name ${operator.symbol} $parameter',
      );
    }
    return (' WHERE ${conditions.join(' AND ')}', parameters);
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
