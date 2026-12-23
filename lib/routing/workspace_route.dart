import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/connection/presentation/connection_controller.dart';
import '../features/workspace/presentation/workspace_page.dart';
import 'app_router.dart';

/// The main layout. Needs a connection, and leads to the form without one.
GoRoute workspaceRoute(Ref ref) => GoRoute(
  path: AppRouter.workspace,
  redirect: (_, _) => ref.read(connectionControllerProvider) == null
      ? AppRouter.connection
      : null,
  pageBuilder: (_, state) => NoTransitionPage(
    key: state.pageKey,
    // Not null, because of the redirect.
    child: WorkspacePage(connection: ref.read(connectionControllerProvider)!),
  ),
);
