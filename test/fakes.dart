import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paygah/app.dart';
import 'package:paygah/core/database_failure.dart';
import 'package:paygah/features/connection/data/database_driver_provider.dart';
import 'package:paygah/features/connection/data/sqlite_connection_repository.dart';
import 'package:paygah/features/connection/domain/connection_config.dart';
import 'package:paygah/features/connection/domain/connection_repository.dart';
import 'package:paygah/features/connection/domain/database_driver.dart';
import 'package:paygah/features/connection/domain/query_result.dart';
import 'package:paygah/features/connection/domain/relation.dart';
import 'package:paygah/features/connection/domain/row_query.dart';

/// A database with a few tables and views. Filters do not change the rows.
class FakeDriver implements DatabaseDriver {
  static const customers = Relation(
    schema: 'public',
    name: 'customers',
    kind: RelationKind.table,
  );
  static const orders = Relation(
    schema: 'public',
    name: 'orders',
    kind: RelationKind.table,
  );
  static const relations = [
    customers,
    Relation(
      schema: 'public',
      name: 'daily_sales',
      kind: RelationKind.materializedView,
    ),
    orders,
    Relation(schema: 'public', name: 'vip', kind: RelationKind.view),
    Relation(schema: 'sales', name: 'invoices', kind: RelationKind.table),
  ];

  DatabaseFailure? failure;

  /// Thrown instead of returning rows.
  DatabaseFailure? rowsFailure;
  ConnectionConfig? connectedTo;
  ConnectionConfig? tested;

  /// What the app asked for last.
  RowQuery? query;
  int rowCount = 250;

  @override
  Future<void> connect(ConnectionConfig config) async {
    if (failure case final failure?) throw failure;
    connectedTo = config;
  }

  @override
  Future<void> disconnect() async => connectedTo = null;

  @override
  Future<void> testConnection(ConnectionConfig config) async {
    if (failure case final failure?) throw failure;
    tested = config;
  }

  @override
  Future<QueryResult> execute(String sql) => throw UnimplementedError();

  @override
  Future<List<String>> listSchemas() async => ['public', 'sales'];

  @override
  Future<List<Relation>> listRelations(String schema) async => [
    for (final relation in relations)
      if (relation.schema == schema) relation,
  ];

  @override
  Future<List<RelationColumn>> listColumns(Relation relation) async => [
    const RelationColumn(name: 'id', type: 'int8', isPrimaryKey: true),
    if (relation == orders)
      const RelationColumn(
        name: 'customer_id',
        type: 'int8',
        reference: ColumnReference(relation: customers, column: 'id'),
      )
    else
      const RelationColumn(name: 'name', type: 'text'),
    const RelationColumn(name: 'note', type: 'text'),
  ];

  @override
  Future<List<List<String?>>> fetchRows(
    Relation relation,
    List<RelationColumn> columns,
    RowQuery query,
  ) async {
    if (rowsFailure case final failure?) throw failure;
    this.query = query;
    final rows = (rowCount - query.offset).clamp(0, query.pageSize);
    return [
      for (var id = query.offset + 1; id <= query.offset + rows; id++)
        ['$id', relation == orders ? '7' : 'Name $id', null],
    ];
  }

  @override
  Future<RowCount> countRows(
    Relation relation,
    List<RowFilter> filters,
  ) async => RowCount(rowCount);

  @override
  Future<String> getDefinition(Relation relation) async =>
      'CREATE TABLE ${relation.name} ();';
}

class FakeRepository implements ConnectionRepository {
  final profiles = <ConnectionProfile>[];
  StorageFailure? failure;

  @override
  Future<List<ConnectionProfile>> list() async => [...profiles];

  @override
  Future<void> save(ConnectionConfig config) async {
    if (failure case final failure?) throw failure;
    profiles.add(config);
  }

  @override
  Future<String> getPassword(ConnectionProfile profile) async {
    if (failure case final failure?) throw failure;
    return profile is ConnectionConfig ? profile.password : '';
  }
}

/// Starts the app in a window of a usual size.
Future<void> pumpApp(
  WidgetTester tester,
  FakeDriver driver,
  FakeRepository repository,
) async {
  tester.view.physicalSize = const Size(1280, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        databaseDriverProvider.overrideWith((ref, engine) => driver),
        connectionRepositoryProvider.overrideWith((ref) => repository),
      ],
      retry: (_, _) => null,
      child: const PaygahApp(),
    ),
  );
  // Loads the saved connections.
  await tester.pumpAndSettle();
}

Future<void> tapAndSettle(WidgetTester tester, String text) async {
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}
