import 'package:material_ui/material_ui.dart';

import '../../connection/presentation/connection_controller.dart';
import 'schema_sidebar.dart';

class WorkspacePage extends StatelessWidget {
  const WorkspacePage({super.key, required this.connection});

  final ActiveConnection connection;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Row(
        children: [
          SizedBox(width: 280, child: SchemaSidebar(connection: connection)),
          const VerticalDivider(width: 1),
          // The content area, empty for now.
          const Expanded(child: SizedBox.expand()),
        ],
      ),
    );
  }
}
