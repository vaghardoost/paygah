import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/connection/presentation/connection_controller.dart';
import '../features/connection/presentation/connection_page.dart';
import '../theme/app_theme.dart';
import 'app_router.dart';

/// The entry page, always dark. Leads to the workspace once connected.
GoRoute connectionRoute(Ref ref) => GoRoute(
  path: AppRouter.connection,
  redirect: (_, _) => ref.read(connectionControllerProvider) == null
      ? null
      : AppRouter.tableEditor,
  pageBuilder: (_, state) => NoTransitionPage(
    key: state.pageKey,
    child: Theme(data: AppTheme.dark, child: const ConnectionPage()),
  ),
);
