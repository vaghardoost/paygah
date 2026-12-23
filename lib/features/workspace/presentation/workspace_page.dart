import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../base_widgets/app_button.dart';
import '../../../theme/app_colors.dart';
import '../../connection/presentation/connection_controller.dart';

/// The pages of the workspace, in the order of their routes.
enum WorkspaceSection {
  overview('Overview', Icons.home_outlined),
  tableEditor('Table Editor', Icons.table_chart_outlined);

  const WorkspaceSection(this.label, this.icon);

  final String label;
  final IconData icon;
}

/// The frame around all pages that need a connection: the connected database
/// at the top, and the navigation on the side.
class WorkspacePage extends StatelessWidget {
  const WorkspacePage({
    super.key,
    required this.connection,
    required this.navigationShell,
  });

  final ActiveConnection connection;

  /// Shows the page of the current section, and changes the section.
  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _TopBar(connection),
          const Divider(height: 1),
          Expanded(
            child: Row(
              children: [
                _Navigation(navigationShell),
                const VerticalDivider(width: 1),
                Expanded(child: navigationShell),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Shows where the user is: the server and the database.
class _TopBar extends ConsumerWidget {
  const _TopBar(this.connection);

  final ActiveConnection connection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData(colorScheme: colors, textTheme: texts) = Theme.of(context);
    return Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        spacing: 12,
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: colors.primary,
              borderRadius: const BorderRadius.all(Radius.circular(8)),
            ),
            child: Icon(Icons.storage, size: 16, color: colors.onPrimary),
          ),
          Expanded(
            child: Text.rich(
              TextSpan(
                text: 'Paygah  /  ${connection.host}  /  ',
                style: TextStyle(color: colors.onSurfaceVariant),
                children: [
                  TextSpan(
                    text: connection.database,
                    style: TextStyle(
                      color: colors.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              style: texts.bodyLarge,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Icon(Icons.circle, size: 8, color: colors.success),
          Text(connection.engine.label),
          AppButton.outlined(
            label: 'Disconnect',
            onPressed: ref
                .read(connectionControllerProvider.notifier)
                .disconnect,
          ),
        ],
      ),
    );
  }
}

class _Navigation extends StatefulWidget {
  const _Navigation(this.navigationShell);

  final StatefulNavigationShell navigationShell;

  @override
  State<_Navigation> createState() => _NavigationState();
}

class _NavigationState extends State<_Navigation> {
  /// Below this width, the labels take too much space from the page.
  static const _minWindowWidth = 1000;

  bool _isExpanded = true;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final canExpand = MediaQuery.widthOf(context) >= _minWindowWidth;
    final isExpanded = _isExpanded && canExpand;
    return Material(
      color: colors.surfaceContainer,
      child: SizedBox(
        width: isExpanded ? 200 : 56,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 4,
            children: [
              for (final section in WorkspaceSection.values)
                _NavigationItem(
                  section,
                  isExpanded: isExpanded,
                  isSelected:
                      section.index == widget.navigationShell.currentIndex,
                  onTap: () => widget.navigationShell.goBranch(section.index),
                ),
              const Spacer(),
              if (canExpand)
                Align(
                  alignment: Alignment.centerLeft,
                  child: IconButton(
                    tooltip: isExpanded
                        ? 'Collapse navigation'
                        : 'Expand navigation',
                    iconSize: 18,
                    icon: Icon(
                      isExpanded
                          ? Icons.keyboard_double_arrow_left
                          : Icons.keyboard_double_arrow_right,
                    ),
                    onPressed: () => setState(() => _isExpanded = !_isExpanded),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavigationItem extends StatelessWidget {
  const _NavigationItem(
    this.section, {
    required this.isExpanded,
    required this.isSelected,
    required this.onTap,
  });

  final WorkspaceSection section;
  final bool isExpanded;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData(colorScheme: colors, textTheme: texts) = Theme.of(context);
    final color = isSelected
        ? colors.onSecondaryContainer
        : colors.onSurfaceVariant;
    const radius = BorderRadius.all(Radius.circular(8));
    final item = Material(
      color: isSelected ? colors.secondaryContainer : Colors.transparent,
      borderRadius: radius,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            spacing: 12,
            children: [
              Icon(section.icon, size: 20, color: color),
              if (isExpanded)
                Expanded(
                  child: Text(
                    section.label,
                    overflow: TextOverflow.ellipsis,
                    style: texts.bodyMedium?.copyWith(
                      color: color,
                      fontWeight: isSelected ? FontWeight.w600 : null,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    return Semantics(
      selected: isSelected,
      child: isExpanded ? item : Tooltip(message: section.label, child: item),
    );
  }
}
