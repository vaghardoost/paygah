import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/connection/presentation/connection_controller.dart';
import '../features/workspace/presentation/workspace_page.dart';
import 'app_router.dart';
import 'overview_route.dart';
import 'table_editor_route.dart';

/// The frame of all pages that need a connection. Leads to the form without
/// one. The pages keep their state while another one is visible.
StatefulShellRoute workspaceRoute(Ref ref) => StatefulShellRoute.indexedStack(
  redirect: (_, _) => ref.read(connectionControllerProvider) == null
      ? AppRouter.connection
      : null,
  pageBuilder: (_, state, navigationShell) => NoTransitionPage(
    key: state.pageKey,
    child: WorkspacePage(
      // Not null, because of the redirect.
      connection: ref.read(connectionControllerProvider)!,
      navigationShell: navigationShell,
    ),
  ),
  branches: [
    for (final section in WorkspaceSection.values)
      StatefulShellBranch(
        routes: [
          switch (section) {
            WorkspaceSection.overview => overviewRoute(ref),
            WorkspaceSection.tableEditor => tableEditorRoute(),
          },
        ],
      ),
  ],
);
