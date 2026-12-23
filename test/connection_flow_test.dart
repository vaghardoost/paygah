import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paygah/core/database_failure.dart';
import 'package:paygah/features/connection/domain/connection_config.dart';
import 'package:paygah/features/connection/presentation/connection_page.dart';
import 'package:paygah/features/table_editor/presentation/table_editor_page.dart';
import 'package:paygah/features/workspace/presentation/workspace_page.dart';
import 'package:paygah/routing/app_router.dart';

import 'fakes.dart';

void main() {
  late FakeDriver driver;
  late FakeRepository repository;

  setUp(() {
    driver = FakeDriver();
    repository = FakeRepository();
  });

  Finder field(String label) => find.widgetWithText(TextFormField, label);

  Future<void> fillForm(WidgetTester tester) async {
    await tester.enterText(field('Database'), 'shop');
    await tester.enterText(field('Username'), 'alice');
    await tester.enterText(field('Password'), 'secret');
  }

  testWidgets('does not connect while required fields are empty', (
    tester,
  ) async {
    await pumpApp(tester, driver, repository);
    await tapAndSettle(tester, 'Connect');

    // Only the database: the username and password are optional.
    expect(find.text('Required'), findsOneWidget);
    expect(driver.connectedTo, isNull);
  });

  testWidgets('tests a connection without connecting', (tester) async {
    await pumpApp(tester, driver, repository);
    await fillForm(tester);
    await tapAndSettle(tester, 'Test connection');

    expect(find.text('Connection successful.'), findsOneWidget);
    expect(driver.tested?.database, 'shop');
    expect(driver.connectedTo, isNull);
  });

  testWidgets('shows the failure when connecting fails', (tester) async {
    driver.failure = const AuthenticationFailure('Wrong password');
    await pumpApp(tester, driver, repository);
    await fillForm(tester);
    await tapAndSettle(tester, 'Connect');

    expect(find.text('Wrong password'), findsOneWidget);
    expect(find.text('Add a database'), findsOneWidget);

    // The failure says nothing about the new password.
    await tester.enterText(field('Password'), 'other');
    await tester.pump();
    expect(find.text('Wrong password'), findsNothing);
  });

  testWidgets('disconnects', (tester) async {
    await pumpApp(tester, driver, repository);
    await fillForm(tester);
    await tapAndSettle(tester, 'Connect');
    expect(find.byType(TableEditorPage), findsOneWidget);
    expect(driver.connectedTo, isNotNull);

    await tapAndSettle(tester, 'Disconnect');
    expect(find.text('Add a database'), findsOneWidget);
    expect(driver.connectedTo, isNull);
  });

  testWidgets('lists a database after connecting to it', (tester) async {
    await pumpApp(tester, driver, repository);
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
    await pumpApp(tester, driver, repository);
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

  testWidgets('asks for the password if it was not saved', (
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
    await pumpApp(tester, driver, repository);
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

  testWidgets('fills in the username and password of the last login', (
    tester,
  ) async {
    await pumpApp(tester, driver, repository);
    await fillForm(tester);
    await tapAndSettle(tester, 'Connect');
    await tapAndSettle(tester, 'Disconnect');

    await tapAndSettle(tester, 'shop');
    await tapAndSettle(tester, 'Connect');
    expect(driver.connectedTo?.username, 'alice');
    expect(driver.connectedTo?.password, 'secret');
  });

  testWidgets('does not save a login that failed', (tester) async {
    driver.failure = const AuthenticationFailure('Wrong password');
    await pumpApp(tester, driver, repository);
    await fillForm(tester);
    await tapAndSettle(tester, 'Connect');

    expect(repository.profiles, isEmpty);
  });

  testWidgets('says when the saved password cannot be read', (tester) async {
    await pumpApp(tester, driver, repository);
    await fillForm(tester);
    await tapAndSettle(tester, 'Connect');
    await tapAndSettle(tester, 'Disconnect');

    repository.failure = const StorageFailure('No access.');
    await tapAndSettle(tester, 'shop');
    expect(find.text('No access.'), findsOneWidget);
    expect(find.text('alice'), findsOneWidget);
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
    await pumpApp(tester, driver, repository);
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
    await pumpApp(tester, driver, repository);
    await fillForm(tester);
    await tapAndSettle(tester, 'Connect');

    expect(find.byType(WorkspacePage), findsOneWidget);
    expect(find.textContaining('Disk full.'), findsOneWidget);
  });

  testWidgets('keeps the values of the form when the window gets narrow', (
    tester,
  ) async {
    await pumpApp(tester, driver, repository);
    await fillForm(tester);
    tester.view.physicalSize = const Size(600, 900);
    await tester.pumpAndSettle();

    expect(find.text('shop'), findsOneWidget);
    expect(find.text('alice'), findsOneWidget);
  });

  testWidgets('only opens the workspace while connected', (tester) async {
    await pumpApp(tester, driver, repository);
    GoRouter.of(
      tester.element(find.byType(ConnectionPage)),
    ).go(AppRouter.overview);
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
    await pumpApp(tester, driver, repository);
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
