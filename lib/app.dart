import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'routing/app_router.dart';
import 'theme/app_theme.dart';

class PaygahApp extends ConsumerWidget {
  const PaygahApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'Paygah',
      // It would cover the button at the top right.
      debugShowCheckedModeBanner: false,
      // The connection page has its own theme, set in its route.
      theme: AppTheme.light,
      routerConfig: ref.watch(appRouterProvider),
    );
  }
}
