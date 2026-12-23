import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database_failure.dart';
import '../../connection/domain/database_driver.dart';
import '../../connection/domain/relation.dart';
import '../../connection/domain/row_query.dart';
import '../../connection/presentation/connection_controller.dart';
import 'table_editor_controller.dart';

DatabaseDriver _driver(Ref ref) =>
    ref.watch(connectionControllerProvider)?.driver ??
    (throw const ConnectionFailure('Not connected.'));

final schemasProvider = FutureProvider.autoDispose<List<String>>(
  (ref) => _driver(ref).listSchemas(),
);

final relationsProvider = FutureProvider.autoDispose
    .family<List<Relation>, String>(
      (ref, schema) => _driver(ref).listRelations(schema),
    );

final columnsProvider = FutureProvider.autoDispose
    .family<List<RelationColumn>, Relation>(
      (ref, relation) => _driver(ref).listColumns(relation),
    );

/// The columns come with the rows, because both can change at any time.
typedef RelationRows = ({
  List<RelationColumn> columns,
  List<List<String?>> rows,
});

/// The page of rows that the tab of a relation shows.
final rowsProvider = FutureProvider.autoDispose.family<RelationRows, Relation>((
  ref,
  relation,
) async {
  final driver = _driver(ref);
  final query = ref.watch(
    tableEditorProvider.select((state) => state.tabs[relation]),
  );
  final columns = await ref.watch(columnsProvider(relation).future);
  final rows = await driver.fetchRows(
    relation,
    columns,
    query ?? const RowQuery(),
  );
  return (columns: columns, rows: rows);
});

/// How many rows match the filters of a tab, on all pages.
final rowCountProvider = FutureProvider.autoDispose.family<RowCount, Relation>((
  ref,
  relation,
) async {
  final driver = _driver(ref);
  // Only the filters: other pages or another order have the same rows.
  final filters = ref.watch(
    tableEditorProvider.select((state) => state.tabs[relation]?.filters),
  );
  // Counting can take long, and a connection runs one query after the other.
  await ref.read(rowsProvider(relation).future);
  return driver.countRows(relation, filters ?? const []);
});

final definitionProvider = FutureProvider.autoDispose.family<String, Relation>(
  (ref, relation) => _driver(ref).getDefinition(relation),
);
