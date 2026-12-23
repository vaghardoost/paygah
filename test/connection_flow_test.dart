import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paygah/app.dart';
import 'package:paygah/core/database_failure.dart';
import 'package:paygah/features/connection/data/database_driver_provider.dart';
import 'package:paygah/features/connection/data/sqlite_connection_repository.dart';
import 'package:paygah/features/connection/domain/connection_config.dart';
import 'package:paygah/features/connection/domain/connection_repository.dart';
import 'package:paygah/features/connection/domain/database_driver.dart';
import 'package:paygah/features/connection/domain/query_result.dart';
import 'package:paygah/features/connection/presentation/connection_page.dart';
import 'package:paygah/features/workspace/presentation/workspace_page.dart';
import 'package:paygah/routing/app_router.dart';

class _FakeDriver implements DatabaseDriver {
  DatabaseFailure? failure;
  ConnectionConfig? connectedTo;
  ConnectionConfig? tested;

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
  Future<List<String>> listTables(String schema) async => ['${schema}_table'];
}

class _FakeRepository implements ConnectionRepository {
  final profiles = <ConnectionProfile>[];
  StorageFailure? failure;

  @override
  Future<List<ConnectionProfile>> list() async => [...profiles];

  @override
  Future<void> save(ConnectionProfile profile) async {
    if (failure case final failure?) throw failure;
    profiles.add(profile);
  }
}

void main() {
  late _FakeDriver driver;
  late _FakeRepository repository;

  setUp(() {
    driver = _FakeDriver();
    repository = _FakeRepository();
  });

  Future<void> pumpApp(WidgetTester tester) async {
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

  Finder field(String label) => find.widgetWithText(TextFormField, label);

  Future<void> fillForm(WidgetTester tester) async {
    await tester.enterText(field('Database'), 'shop');
    await tester.enterText(field('Username'), 'alice');
    await tester.enterText(field('Password'), 'secret');
  }

  Future<void> tapAndSettle(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  testWidgets('does not connect while required fields are empty', (
    tester,
  ) async {
    await pumpApp(tester);
    await tapAndSettle(tester, 'Connect');

    // Only the database: the username and password are optional.
    expect(find.text('Required'), findsOneWidget);
    expect(driver.connectedTo, isNull);
  });

  testWidgets('tests a connection without connecting', (tester) async {
    await pumpApp(tester);
    await fillForm(tester);
    await tapAndSettle(tester, 'Test connection');

    expect(find.text('Connection successful.'), findsOneWidget);
    expect(driver.tested?.database, 'shop');
    expect(driver.connectedTo, isNull);
  });

  testWidgets('shows the failure when connecting fails', (tester) async {
    driver.failure = const AuthenticationFailure('Wrong password');
    await pumpApp(tester);
    await fillForm(tester);
    await tapAndSettle(tester, 'Connect');

    expect(find.text('Wrong password'), findsOneWidget);
    expect(find.text('Add a database'), findsOneWidget);

    // The failure says nothing about the new password.
    await tester.enterText(field('Password'), 'other');
    await tester.pump();
    expect(find.text('Wrong password'), findsNothing);
  });

  testWidgets('lists schemas and tables, and disconnects', (tester) async {
    await pumpApp(tester);
    await fillForm(tester);
    await tapAndSettle(tester, 'Connect');

    expect(find.text('public'), findsOneWidget);
    expect(find.text('sales'), findsOneWidget);
    expect(find.text('sales_table'), findsNothing);

    await tapAndSettle(tester, 'sales');
    expect(find.text('sales_table'), findsOneWidget);
    expect(find.text('public_table'), findsNothing);

    await tapAndSettle(tester, 'Disconnect');
    expect(find.text('Add a database'), findsOneWidget);
    expect(driver.connectedTo, isNull);
  });

  testWidgets('lists a database after connecting to it', (tester) async {
    await pumpApp(tester);
    expect(find.textContaining('No connections yet'), findsOneWidget);

    await fillForm(tester);
    await tapAndSettle(tester, 'Test connection');
    expect(repository.profiles, isEmpty);

    await tapAndSettle(tester, 'Connect');
    await tapAndSettle(tester, 'Disconnect');
    expect(find.widgetWithText(ListTile, 'shop'), findsOneWidget);
    expect(find.text('PostgreSQL · alice@localhost:5432'), findsOneWidget);
    expect(find.textContaining('No connections yet'), findsNothing);
  });

  testWidgets('connects without a username and password', (tester) async {
    await pumpApp(tester);
    expect(
      find.text(DatabaseEngine.postgres.emptyUsernameHint),
      findsOneWidget,
    );
    await tapAndSettle(tester, 'SQL Server');
    expect(
      find.text(DatabaseEngine.sqlServer.emptyUsernameHint),
      findsOneWidget,
    );

    await tester.enterText(field('Database'), 'shop');
    await tapAndSettle(tester, 'Connect');
    expect(driver.connectedTo?.username, isEmpty);
    expect(driver.connectedTo?.password, isEmpty);

    await tapAndSettle(tester, 'Disconnect');
    expect(find.text('SQL Server · localhost:1433'), findsOneWidget);
  });

  testWidgets('opens a saved connection with only its password', (
    tester,
  ) async {
    repository.profiles.add(
      const ConnectionProfile(
        engine: DatabaseEngine.sqlServer,
        host: 'db.example.com',
        port: 1444,
        database: 'crm',
        username: 'bob',
        sslMode: SslMode.disable,
      ),
    );
    await pumpApp(tester);
    await tapAndSettle(tester, 'crm');
    expect(find.text('Connect to crm'), findsOneWidget);

    // The password field has the focus.
    tester.testTextInput.enterText('secret');
    await tapAndSettle(tester, 'Connect');
    final config = driver.connectedTo!;
    expect(config.engine, DatabaseEngine.sqlServer);
    expect(config.host, 'db.example.com');
    expect(config.port, 1444);
    expect(config.database, 'crm');
    expect(config.username, 'bob');
    expect(config.password, 'secret');
    expect(config.sslMode, SslMode.disable);
  });

  testWidgets('goes back from a saved connection to an empty form', (
    tester,
  ) async {
    repository.profiles.add(
      const ConnectionProfile(
        engine: DatabaseEngine.postgres,
        host: 'db.example.com',
        port: 5433,
        database: 'crm',
        username: 'bob',
        sslMode: SslMode.require,
      ),
    );
    await pumpApp(tester);
    expect(find.text('New connection'), findsNothing);
    await tapAndSettle(tester, 'crm');
    await tapAndSettle(tester, 'New connection');

    expect(find.text('Add a database'), findsOneWidget);
    expect(find.text('5432'), findsOneWidget);
    expect(find.text('bob'), findsNothing);
  });

  testWidgets('connects even if the connection cannot be saved', (
    tester,
  ) async {
    repository.failure = const StorageFailure('Disk full.');
    await pumpApp(tester);
    await fillForm(tester);
    await tapAndSettle(tester, 'Connect');

    expect(find.byType(WorkspacePage), findsOneWidget);
    expect(find.textContaining('Disk full.'), findsOneWidget);
  });

  testWidgets('keeps the values of the form when the window gets narrow', (
    tester,
  ) async {
    await pumpApp(tester);
    await fillForm(tester);
    tester.view.physicalSize = const Size(600, 900);
    await tester.pumpAndSettle();

    expect(find.text('shop'), findsOneWidget);
    expect(find.text('alice'), findsOneWidget);
  });

  testWidgets('only opens the workspace while connected', (tester) async {
    await pumpApp(tester);
    GoRouter.of(
      tester.element(find.byType(ConnectionPage)),
    ).go(AppRouter.workspace);
    await tester.pumpAndSettle();
    expect(find.byType(ConnectionPage), findsOneWidget);
    expect(find.byType(WorkspacePage), findsNothing);

    await fillForm(tester);
    await tapAndSettle(tester, 'Connect');
    GoRouter.of(
      tester.element(find.byType(WorkspacePage)),
    ).go(AppRouter.connection);
    await tester.pumpAndSettle();
    expect(find.byType(WorkspacePage), findsOneWidget);
    expect(find.byType(ConnectionPage), findsNothing);
  });

  testWidgets('SQL Server changes the port and hides unsupported SSL modes', (
    tester,
  ) async {
    await pumpApp(tester);
    await tapAndSettle(tester, SslMode.require.label);
    await tapAndSettle(tester, SslMode.verifyFull.label);

    await tapAndSettle(tester, 'SQL Server');
    expect(find.text('1433'), findsOneWidget);
    expect(find.text(SslMode.verifyFull.label), findsNothing);
    expect(find.text(SslMode.require.label), findsOneWidget);

    await fillForm(tester);
    await tapAndSettle(tester, 'Connect');
    expect(driver.connectedTo?.engine, DatabaseEngine.sqlServer);
    expect(driver.connectedTo?.port, 1433);
    expect(driver.connectedTo?.sslMode, SslMode.require);
  });
}
