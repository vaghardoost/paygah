import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paygah/app.dart';
import 'package:paygah/core/database_failure.dart';
import 'package:paygah/features/connection/data/database_driver_provider.dart';
import 'package:paygah/features/connection/domain/connection_config.dart';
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

void main() {
  late _FakeDriver driver;

  setUp(() => driver = _FakeDriver());

  Future<void> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseDriverProvider.overrideWith((ref, engine) => driver),
        ],
        retry: (_, _) => null,
        child: const PaygahApp(),
      ),
    );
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

    expect(find.text('Required'), findsNWidgets(2));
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
    expect(find.text('Connect to a database'), findsOneWidget);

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

    await tester.tap(find.byTooltip('Disconnect'));
    await tester.pumpAndSettle();
    expect(find.text('Connect to a database'), findsOneWidget);
    expect(driver.connectedTo, isNull);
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
