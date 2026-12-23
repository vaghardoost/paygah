import 'package:go_router/go_router.dart';

import '../features/table_editor/presentation/table_editor_page.dart';
import 'app_router.dart';

GoRoute tableEditorRoute() => GoRoute(
  path: AppRouter.tableEditor,
  pageBuilder: (_, state) =>
      NoTransitionPage(key: state.pageKey, child: const TableEditorPage()),
);
