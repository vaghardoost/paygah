import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paygah/base_widgets/app_button.dart';
import 'package:paygah/base_widgets/app_form.dart';

void main() {
  Future<void> pump(WidgetTester tester, Widget child) {
    return tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: Center(child: child)),
      ),
    );
  }

  group('AppButton', () {
    late int presses;

    setUp(() => presses = 0);

    for (final (name, create) in [
      ('filled', AppButton.new),
      ('outlined', AppButton.outlined),
    ]) {
      Future<void> pumpAndTap(
        WidgetTester tester,
        AppButtonStatus status,
      ) async {
        await pump(
          tester,
          create(label: 'Save', status: status, onPressed: () => presses++),
        );
        await tester.tap(find.byType(AppButton));
        await tester.pump();
        expect(find.text('Save'), findsOneWidget);
      }

      testWidgets('$name, idle: has no icon', (tester) async {
        await pumpAndTap(tester, AppButtonStatus.idle);
        expect(find.byType(Icon), findsNothing);
        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(presses, 1);
      });

      testWidgets('$name, loading: cannot be pressed', (tester) async {
        await pumpAndTap(tester, AppButtonStatus.loading);
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        expect(presses, 0);
      });

      testWidgets('$name, success: can be pressed again', (tester) async {
        await pumpAndTap(tester, AppButtonStatus.success);
        expect(find.byIcon(Icons.check), findsOneWidget);
        expect(presses, 1);
      });

      testWidgets('$name, error: can be pressed again', (tester) async {
        await pumpAndTap(tester, AppButtonStatus.error);
        expect(find.byIcon(Icons.error_outline), findsOneWidget);
        expect(presses, 1);
      });
    }
  });

  testWidgets('AppForm shows its parts in a card, and can be validated', (
    tester,
  ) async {
    final formKey = GlobalKey<FormState>();
    var changed = false;
    await pump(
      tester,
      AppForm(
        formKey: formKey,
        title: 'Title',
        fields: [
          TextFormField(
            validator: (value) => value!.isEmpty ? 'Required' : null,
          ),
        ],
        actions: [AppButton(label: 'Save', onPressed: () {})],
        footer: const Text('Footer'),
        onChanged: () => changed = true,
      ),
    );

    for (final text in ['Title', 'Save', 'Footer']) {
      expect(
        find.descendant(of: find.byType(Card), matching: find.text(text)),
        findsOneWidget,
      );
    }

    expect(formKey.currentState!.validate(), isFalse);
    await tester.pump();
    expect(find.text('Required'), findsOneWidget);
    expect(changed, isFalse);

    await tester.enterText(find.byType(TextFormField), 'value');
    expect(formKey.currentState!.validate(), isTrue);
    expect(changed, isTrue);
  });
}
