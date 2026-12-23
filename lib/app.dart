import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'features/connection/presentation/connection_controller.dart';
import 'features/connection/presentation/connection_page.dart';
import 'features/workspace/presentation/workspace_page.dart';

class PaygahApp extends StatelessWidget {
  const PaygahApp({super.key});

  static const _seedColor = Color(0xFF3ECF8E);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Paygah',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: _seedColor),
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: _seedColor,
          brightness: Brightness.dark,
        ),
      ),
      home: const _Home(),
    );
  }
}

class _Home extends ConsumerWidget {
  const _Home();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final connection = ref.watch(connectionControllerProvider);
    return connection == null
        ? const ConnectionPage()
        : WorkspacePage(connection: connection);
  }
}
