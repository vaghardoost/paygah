import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/connection/presentation/connection_controller.dart';
import 'connection_route.dart';
import 'workspace_route.dart';

/// The paths of all pages, and the router that shows them.
///
/// To add a page, define its path here, configure it in its own file in this
/// directory, and list it in [create]. A page that needs a connection belongs in
/// `workspace_route.dart` instead.
abstract final class AppRouter {
  static const connection = '/connection';
  static const overview = '/overview';
  static const tableEditor = '/table-editor';

  static GoRouter create(Ref ref) {
    final router = GoRouter(
      initialLocation: connection,
      routes: [connectionRoute(ref), workspaceRoute(ref)],
    );
    // Run the redirects of the routes again after connecting or disconnecting.
    ref.listen(connectionControllerProvider, (_, _) => router.refresh());
    ref.onDispose(router.dispose);
    return router;
  }
}

final appRouterProvider = Provider<GoRouter>(AppRouter.create);
