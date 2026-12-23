import 'package:material_ui/material_ui.dart';

import '../domain/connection_config.dart';
import 'connection_backdrop.dart';
import 'connection_form.dart';
import 'saved_connections_list.dart';

/// The entry page: the saved connections, next to the form to add a database
/// or to open the selected connection.
class ConnectionPage extends StatefulWidget {
  const ConnectionPage({super.key});

  @override
  State<ConnectionPage> createState() => _ConnectionPageState();
}

class _ConnectionPageState extends State<ConnectionPage> {
  ConnectionProfile? _selected;
  bool _busy = false;

  /// Replaced to start with a fresh form. Global, so that the form keeps its
  /// values when resizing the window changes the layout.
  GlobalKey _formKey = GlobalKey();

  void _select(ConnectionProfile? profile) {
    setState(() {
      _selected = profile;
      _formKey = GlobalKey();
    });
  }

  @override
  Widget build(BuildContext context) {
    final connections = _Connections(
      selected: _selected,
      onSelected: _busy ? null : _select,
    );
    final form = ConnectionForm(
      key: _formKey,
      profile: _selected,
      onBusyChanged: (busy) => setState(() => _busy = busy),
    );
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          const ConnectionBackdrop(),
          LayoutBuilder(
            builder: (context, constraints) => constraints.maxWidth >= 900
                ? Row(
                    children: [
                      Expanded(child: _ScrollableCenter(child: connections)),
                      Expanded(child: _ScrollableCenter(child: form)),
                    ],
                  )
                : _ScrollableCenter(
                    child: Column(spacing: 32, children: [connections, form]),
                  ),
          ),
        ],
      ),
    );
  }
}

/// Centers its child, and lets it scroll when the window is too small.
class _ScrollableCenter extends StatelessWidget {
  const _ScrollableCenter({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: child,
        ),
      ),
    );
  }
}

class _Connections extends StatelessWidget {
  const _Connections({required this.selected, required this.onSelected});

  final ConnectionProfile? selected;

  /// Called with null to add a new connection. Null disables the selection.
  final ValueChanged<ConnectionProfile?>? onSelected;

  @override
  Widget build(BuildContext context) {
    final ThemeData(colorScheme: colors, textTheme: texts) = Theme.of(context);
    final onSelected = this.onSelected;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(
            text: 'Your databases,\n',
            children: [
              TextSpan(
                text: 'all in one place',
                style: TextStyle(color: colors.onSurfaceVariant),
              ),
            ],
          ),
          style: texts.displaySmall,
        ),
        const SizedBox(height: 12),
        Text(
          'Paygah manages PostgreSQL and SQL Server.',
          style: TextStyle(color: colors.onSurfaceVariant),
        ),
        const SizedBox(height: 40),
        // As high as the button, so the list does not move when it appears.
        SizedBox(
          height: 48,
          child: Row(
            children: [
              Expanded(child: Text('Connections', style: texts.titleMedium)),
              if (selected != null)
                TextButton.icon(
                  onPressed: onSelected == null ? null : () => onSelected(null),
                  icon: const Icon(Icons.add),
                  label: const Text('New connection'),
                ),
            ],
          ),
        ),
        SavedConnectionsList(selected: selected, onSelected: onSelected),
      ],
    );
  }
}
