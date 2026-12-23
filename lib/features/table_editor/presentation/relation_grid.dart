import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../connection/domain/relation.dart';
import '../../connection/domain/row_query.dart';

/// Rows in a grid that scrolls in both directions below a fixed header.
///
/// The header opens a menu to sort and filter. Values of a foreign key have a
/// button that opens the row they refer to.
class RelationGrid extends StatefulWidget {
  const RelationGrid({
    super.key,
    required this.columns,
    required this.rows,
    required this.sort,
    required this.onSort,
    required this.onFilter,
    required this.onOpenReference,
  });

  final List<RelationColumn> columns;

  /// The values of the [columns]. Null stands for the null of the database.
  final List<List<String?>> rows;
  final RowSort? sort;
  final ValueChanged<RowSort> onSort;
  final ValueChanged<RelationColumn> onFilter;
  final void Function(ColumnReference reference, String value) onOpenReference;

  @override
  State<RelationGrid> createState() => _RelationGridState();
}

class _RelationGridState extends State<RelationGrid> {
  static const _rowHeight = 36.0;

  final _horizontal = ScrollController();
  final _vertical = ScrollController();
  late List<double> _widths = _measure();

  @override
  void didUpdateWidget(RelationGrid oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.rows == oldWidget.rows) return;
    _widths = _measure();
    // Start at the first of the new rows.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _vertical.hasClients) _vertical.jumpTo(0);
    });
  }

  @override
  void dispose() {
    _horizontal.dispose();
    _vertical.dispose();
    super.dispose();
  }

  /// Fits each column to its longest text, within limits. An estimate is good
  /// enough: text that does not fit is cut off.
  List<double> _measure() {
    const characterWidth = 7.5;
    return [
      for (final (index, column) in widget.columns.indexed)
        [
          (column.name.length + column.type.length) * characterWidth + 88,
          for (final row in widget.rows)
            (row[index]?.length ?? 4) * characterWidth +
                (column.reference == null ? 28 : 60),
        ].reduce((a, b) => a > b ? a : b).clamp(100, 360),
    ];
  }

  void _showValue(RelationColumn column, String value) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(column.name),
        content: SingleChildScrollView(child: SelectableText(value)),
        actions: [
          TextButton(
            onPressed: () => Clipboard.setData(ClipboardData(text: value)),
            child: const Text('Copy'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.columns.isEmpty) {
      return const Center(child: Text('No columns'));
    }

    return Scrollbar(
      controller: _vertical,
      thumbVisibility: true,
      // The rows scroll inside of the horizontal scroll view. The scrollbar is
      // outside of it, to stay at the edge of the window.
      notificationPredicate: (notification) => notification.depth == 1,
      child: Scrollbar(
        controller: _horizontal,
        thumbVisibility: true,
        child: ScrollConfiguration(
          behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
          child: SingleChildScrollView(
            controller: _horizontal,
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: _widths.reduce((a, b) => a + b),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: _rowHeight,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final (index, column) in widget.columns.indexed)
                          _cell(index, _buildHeader(column), isHeader: true),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView.builder(
                      controller: _vertical,
                      // Keeps the scrollbar off the last row.
                      padding: const EdgeInsets.only(bottom: 16),
                      itemExtent: _rowHeight,
                      itemCount: widget.rows.isEmpty ? 1 : widget.rows.length,
                      itemBuilder: (context, index) => widget.rows.isEmpty
                          ? const Padding(
                              padding: EdgeInsets.all(12),
                              child: Text('No rows', maxLines: 1),
                            )
                          : _buildRow(widget.rows[index]),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _cell(int index, Widget child, {bool isHeader = false}) {
    final colors = Theme.of(context).colorScheme;
    final border = BorderSide(color: colors.outlineVariant);
    return Container(
      width: _widths[index],
      decoration: BoxDecoration(
        color: isHeader ? colors.surfaceContainer : null,
        border: Border(right: border, bottom: border),
      ),
      child: child,
    );
  }

  Widget _buildHeader(RelationColumn column) {
    final ThemeData(colorScheme: colors, textTheme: texts) = Theme.of(context);
    final sort = widget.sort?.column == column.name ? widget.sort : null;
    return PopupMenuButton<void>(
      tooltip: '${column.name} ${column.type}',
      position: PopupMenuPosition.under,
      itemBuilder: (context) => [
        PopupMenuItem(
          onTap: () => widget.onSort(RowSort(column.name)),
          child: const Text('Sort ascending'),
        ),
        PopupMenuItem(
          onTap: () => widget.onSort(RowSort(column.name, descending: true)),
          child: const Text('Sort descending'),
        ),
        PopupMenuItem(
          onTap: () => widget.onFilter(column),
          child: const Text('Filter by this column'),
        ),
      ],
      child: Padding(
        padding: const EdgeInsets.only(left: 12, right: 8),
        child: Row(
          spacing: 6,
          children: [
            if (column.isPrimaryKey)
              Icon(
                Icons.key,
                size: 14,
                color: colors.secondary,
                semanticLabel: 'Primary key',
              ),
            if (column.reference != null)
              Icon(
                Icons.link,
                size: 14,
                color: colors.secondary,
                semanticLabel: 'Foreign key',
              ),
            Expanded(
              child: Text.rich(
                TextSpan(
                  text: column.name,
                  style: texts.bodyMedium?.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                  children: [
                    TextSpan(
                      text: '  ${column.type}',
                      style: TextStyle(
                        color: colors.onSurfaceVariant,
                        fontSize: 12,
                        fontWeight: FontWeight.normal,
                      ),
                    ),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Icon(
              switch (sort) {
                null => Icons.expand_more,
                RowSort(descending: true) => Icons.arrow_downward,
                RowSort() => Icons.arrow_upward,
              },
              size: 14,
              color: sort == null ? colors.onSurfaceVariant : colors.primary,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRow(List<String?> row) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, column) in widget.columns.indexed)
          _cell(index, _buildValue(column, row[index])),
      ],
    );
  }

  Widget _buildValue(RelationColumn column, String? value) {
    final ThemeData(colorScheme: colors, textTheme: texts) = Theme.of(context);
    final style = texts.bodyMedium?.copyWith(fontSize: 13);
    if (value == null) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.centerLeft,
        child: Text(
          'NULL',
          style: style?.copyWith(
            color: colors.onSurfaceVariant,
            fontStyle: FontStyle.italic,
          ),
        ),
      );
    }

    final text = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onDoubleTap: () => _showValue(column, value),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.centerLeft,
        child: Text(
          _toLine(value),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: style,
        ),
      ),
    );
    final reference = column.reference;
    if (reference == null) return text;

    return Row(
      children: [
        Expanded(child: text),
        IconButton(
          tooltip: 'Open in ${reference.relation.name}',
          iconSize: 14,
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.arrow_forward),
          onPressed: () => widget.onOpenReference(reference, value),
        ),
      ],
    );
  }

  /// The start of a value, as much as a cell can show, on a single line.
  static String _toLine(String value) =>
      String.fromCharCodes(value.runes.take(100)).replaceAll('\n', ' ');
}
