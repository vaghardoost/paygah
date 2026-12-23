import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paygah/core/database_failure.dart';
import 'package:paygah/features/connection/domain/row_query.dart';
import 'package:paygah/features/table_editor/presentation/relation_grid.dart';
import 'package:paygah/features/table_editor/presentation/relation_panel.dart';
import 'package:paygah/features/table_editor/presentation/relation_tabs.dart';

import 'fakes.dart';

void main() {
  late FakeDriver driver;

  setUp(() => driver = FakeDriver());

  Future<void> connect(WidgetTester tester) async {
    await pumpApp(tester, driver, FakeRepository());
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Database'),
      'shop',
    );
    await tapAndSettle(tester, 'Connect');
  }

  Finder inPanel(String text) => find.descendant(
    of: find.byType(RelationPanel),
    matching: find.text(text),
  );
  Finder inTabs(String text) => find.descendant(
    of: find.byType(RelationTabs),
    matching: find.text(text),
  );
  Finder inGrid(String text) => find.descendant(
    of: find.byType(RelationGrid),
    matching: find.text(text),
  );

  // The tooltip has the full name and type.
  Finder header(String column) => find.byTooltip(column);

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('lists the tables and views of the chosen schema', (
    tester,
  ) async {
    await connect(tester);
    for (final name in ['customers', 'daily_sales', 'orders', 'vip']) {
      expect(inPanel(name), findsOneWidget);
    }
    // The letter of the materialized view.
    expect(inPanel('M'), findsOneWidget);
    expect(inPanel('invoices'), findsNothing);

    await tap(tester, inPanel('public'));
    await tap(tester, find.text('sales').last);
    expect(inPanel('invoices'), findsOneWidget);
    expect(inPanel('customers'), findsNothing);
  });

  testWidgets('searches tables and hides views', (tester) async {
    await connect(tester);
    final search = find.widgetWithText(TextField, 'Search tables');
    await tester.enterText(search, 'ORD');
    await tester.pumpAndSettle();
    expect(inPanel('orders'), findsOneWidget);
    expect(inPanel('customers'), findsNothing);

    await tester.enterText(search, '');
    await tap(tester, find.byTooltip('Show or hide tables and views'));
    await tap(tester, find.text('Views (1)'));
    expect(inPanel('vip'), findsNothing);
    expect(inPanel('orders'), findsOneWidget);
  });

  testWidgets('opens tables in tabs and closes them', (tester) async {
    await connect(tester);
    await tap(tester, inPanel('customers'));
    expect(inGrid('Name 1'), findsOneWidget);
    expect(inGrid('NULL'), findsWidgets);
    expect(find.text('250 records'), findsOneWidget);

    await tap(tester, inPanel('orders'));
    expect(inTabs('customers'), findsOneWidget);
    expect(inTabs('orders'), findsOneWidget);
    expect(header('customer_id int8'), findsOneWidget);
    expect(inGrid('Name 1'), findsNothing);

    await tap(tester, find.byTooltip('Close orders'));
    expect(inTabs('orders'), findsNothing);
    expect(inGrid('Name 1'), findsOneWidget);

    await tap(tester, find.byTooltip('Close customers'));
    expect(find.byType(RelationGrid), findsNothing);
  });

  testWidgets('goes through the pages', (tester) async {
    await connect(tester);
    await tap(tester, inPanel('customers'));
    expect(find.text('of 3'), findsOneWidget);

    await tap(tester, find.byTooltip('Next page'));
    expect(driver.query?.page, 2);
    expect(inGrid('Name 101'), findsOneWidget);

    // Goes to the last page instead.
    await tester.enterText(find.widgetWithText(TextField, '2'), '99');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(driver.query?.page, 3);
    expect(inGrid('Name 201'), findsOneWidget);

    // Nothing comes after the last page.
    await tap(tester, find.byTooltip('Next page'));
    expect(driver.query?.page, 3);
  });

  testWidgets('sorts and filters by a column', (tester) async {
    await connect(tester);
    await tap(tester, inPanel('customers'));
    await tap(tester, find.byTooltip('Next page'));

    await tap(tester, header('name text'));
    await tap(tester, find.text('Sort descending'));
    expect(driver.query?.sort?.column, 'name');
    expect(driver.query?.sort?.descending, isTrue);
    expect(driver.query?.page, 1);
    expect(find.text('Sorted by name'), findsOneWidget);

    await tap(tester, header('name text'));
    await tap(tester, find.text('Filter by this column'));
    await tester.enterText(find.widgetWithText(TextFormField, 'Value'), 'Bob');
    await tap(tester, find.text('Apply'));
    final filter = driver.query!.filters.single;
    expect(filter.column, 'name');
    expect(filter.operator, FilterOperator.equals);
    expect(filter.value, 'Bob');
    expect(driver.query?.sort?.column, 'name');

    await tap(
      tester,
      find.descendant(
        of: find.widgetWithText(InputChip, 'name = Bob'),
        matching: find.byIcon(Icons.clear),
      ),
    );
    expect(driver.query?.filters, isEmpty);
  });

  testWidgets('opens the row that a foreign key refers to', (tester) async {
    await connect(tester);
    await tap(tester, inPanel('orders'));
    await tap(tester, find.byTooltip('Open in customers').first);

    expect(inTabs('customers'), findsOneWidget);
    expect(find.text('id = 7'), findsOneWidget);
    expect(inGrid('Name 1'), findsOneWidget);
    expect(driver.query?.filters.single.column, 'id');
  });

  testWidgets('shows the definition of a table', (tester) async {
    await connect(tester);
    await tap(tester, inPanel('customers'));
    await tap(tester, find.text('Definition'));
    expect(find.text('CREATE TABLE customers ();'), findsOneWidget);
    expect(find.byType(RelationGrid), findsNothing);

    await tap(tester, find.text('Data'));
    expect(inGrid('Name 1'), findsOneWidget);
  });

  testWidgets('shows why rows could not be loaded, and tries again', (
    tester,
  ) async {
    driver.rowsFailure = const QueryFailure('Permission denied.');
    await connect(tester);
    await tap(tester, inPanel('customers'));
    expect(find.text('Permission denied.'), findsOneWidget);

    driver.rowsFailure = null;
    await tap(tester, find.text('Retry'));
    expect(inGrid('Name 1'), findsOneWidget);
  });

  testWidgets('keeps the open tabs while another section is visible', (
    tester,
  ) async {
    await connect(tester);
    await tap(tester, inPanel('customers'));

    await tap(tester, find.text('Overview'));
    expect(find.text('Schemas'), findsOneWidget);
    expect(find.byType(RelationGrid), findsNothing);

    await tap(tester, find.text('Table Editor').first);
    expect(inGrid('Name 1'), findsOneWidget);
  });

  testWidgets('opens a schema from the overview', (tester) async {
    await connect(tester);
    await tap(tester, find.text('Overview'));
    expect(
      find.text('2 tables · 1 view · 1 materialized view'),
      findsOneWidget,
    );
    expect(find.text('1 table'), findsOneWidget);

    await tap(tester, find.widgetWithText(ListTile, 'sales'));
    expect(inPanel('invoices'), findsOneWidget);
  });

  testWidgets('hides the tables and the labels of the navigation', (
    tester,
  ) async {
    await connect(tester);
    await tap(tester, find.byTooltip('Collapse navigation'));
    expect(find.text('Overview'), findsNothing);
    expect(find.byTooltip('Overview'), findsOneWidget);

    await tap(tester, find.byTooltip('Hide tables'));
    expect(inPanel('customers'), findsNothing);
    await tap(tester, find.byTooltip('Show tables'));
    expect(inPanel('customers'), findsOneWidget);
  });

  testWidgets('fits into a small window', (tester) async {
    await connect(tester);
    await tap(tester, inPanel('orders'));
    tester.view.physicalSize = const Size(700, 500);
    await tester.pumpAndSettle();
    // The labels made room for the rows.
    expect(find.text('Overview'), findsNothing);
    expect(header('customer_id int8'), findsOneWidget);
  });
}
