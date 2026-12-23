import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/connection/presentation/connection_controller.dart';
import '../features/connection/presentation/connection_page.dart';
import 'app_router.dart';

/// The connection form. Leads to the workspace once connected.
GoRoute connectionRoute(Ref ref) => GoRoute(
  path: AppRouter.connection,
  redirect: (_, _) => ref.read(connectionControllerProvider) == null
      ? null
      : AppRouter.workspace,
  pageBuilder: (_, state) =>
      NoTransitionPage(key: state.pageKey, child: const ConnectionPage()),
);
