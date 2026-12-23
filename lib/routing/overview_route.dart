import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/connection/presentation/connection_controller.dart';
import '../features/workspace/presentation/overview_page.dart';
import 'app_router.dart';

GoRoute overviewRoute(Ref ref) => GoRoute(
  path: AppRouter.overview,
  pageBuilder: (_, state) => NoTransitionPage(
    key: state.pageKey,
    // Not null, because of the redirect of the workspace.
    child: OverviewPage(connection: ref.read(connectionControllerProvider)!),
  ),
);
