import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../base_widgets/app_load_error.dart';
import '../../connection/domain/relation.dart';
import '../../connection/domain/row_query.dart';
import 'filter_dialog.dart';
import 'relation_definition.dart';
import 'relation_grid.dart';
import 'table_editor_controller.dart';
import 'table_editor_providers.dart';

/// The content of a tab: the rows of a table or view, or its definition.
class RelationView extends ConsumerStatefulWidget {
  const RelationView(this.relation, {super.key});

  final Relation relation;

  @override
  ConsumerState<RelationView> createState() => _RelationViewState();
}

class _RelationViewState extends ConsumerState<RelationView> {
  bool _showsDefinition = false;

  void _setQuery(RowQuery query) =>
      ref.read(tableEditorProvider.notifier).setQuery(widget.relation, query);

  void _refresh() {
    // The rows are loaded again after the columns.
    ref.invalidate(columnsProvider(widget.relation));
    ref.invalidate(rowCountProvider(widget.relation));
  }

  Future<void> _addFilter(
    RowQuery query,
    List<RelationColumn> columns, [
    RelationColumn? column,
  ]) async {
    final filter = await showFilterDialog(
      context,
      columns: columns,
      column: column ?? columns.first,
    );
    if (filter != null && mounted) {
      _setQuery(query.withFilters([...query.filters, filter]));
    }
  }

  @override
  Widget build(BuildContext context) {
    final relation = widget.relation;
    final query =
        ref.watch(tableEditorProvider.select((s) => s.tabs[relation])) ??
        const RowQuery();
    final columns = ref.watch(columnsProvider(relation)).value ?? const [];
    final data = ref.watch(rowsProvider(relation));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_showsDefinition)
          Expanded(child: RelationDefinition(relation))
        else ...[
          _Toolbar(
            query: query,
            onAddFilter: columns.isEmpty
                ? null
                : () => _addFilter(query, columns),
            onChanged: _setQuery,
            onRefresh: _refresh,
          ),
          SizedBox(
            height: 2,
            child: data.isLoading ? const LinearProgressIndicator() : null,
          ),
          const Divider(height: 1),
          Expanded(
            child: switch (data) {
              AsyncValue(isLoading: false, :final error?) => AppLoadError(
                error: error,
                onRetry: _refresh,
              ),
              // While loading, these are the previous rows.
              AsyncValue(:final value?) => RelationGrid(
                columns: value.columns,
                rows: value.rows,
                sort: query.sort,
                onSort: (sort) => _setQuery(query.withSort(sort)),
                onFilter: (column) => _addFilter(query, value.columns, column),
                onOpenReference: (reference, value) => ref
                    .read(tableEditorProvider.notifier)
                    .open(
                      reference.relation,
                      filters: [
                        RowFilter(
                          reference.column,
                          FilterOperator.equals,
                          value,
                        ),
                      ],
                    ),
              ),
              _ => const SizedBox(),
            },
          ),
        ],
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(
            children: [
              Expanded(
                child: _showsDefinition
                    ? const SizedBox()
                    : _Pagination(
                        relation: relation,
                        query: query,
                        loadedRows: data.value?.rows.length ?? 0,
                        onChanged: _setQuery,
                      ),
              ),
              SegmentedButton(
                showSelectedIcon: false,
                style: const ButtonStyle(visualDensity: VisualDensity.compact),
                segments: const [
                  ButtonSegment(value: false, label: Text('Data')),
                  ButtonSegment(value: true, label: Text('Definition')),
                ],
                selected: {_showsDefinition},
                onSelectionChanged: (selection) =>
                    setState(() => _showsDefinition = selection.single),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Shows which filters and which order the rows have, and changes them.
class _Toolbar extends StatelessWidget {
  const _Toolbar({
    required this.query,
    required this.onAddFilter,
    required this.onChanged,
    required this.onRefresh,
  });

  final RowQuery query;

  /// Null while the columns are not known.
  final VoidCallback? onAddFilter;
  final ValueChanged<RowQuery> onChanged;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                TextButton.icon(
                  onPressed: onAddFilter,
                  icon: const Icon(Icons.filter_list, size: 18),
                  label: const Text('Filter'),
                ),
                for (final filter in query.filters)
                  _chip(
                    icon: Icons.filter_list,
                    label: [
                      filter.column,
                      filter.operator.symbol,
                      if (filter.operator.needsValue) filter.value,
                    ].join(' '),
                    onRemove: () => onChanged(
                      query.withFilters([
                        for (final other in query.filters)
                          if (other != filter) other,
                      ]),
                    ),
                  ),
                if (query.sort case final sort?)
                  _chip(
                    icon: sort.descending
                        ? Icons.arrow_downward
                        : Icons.arrow_upward,
                    label: 'Sorted by ${sort.column}',
                    onRemove: () => onChanged(query.withSort(null)),
                  ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Refresh',
            iconSize: 18,
            icon: const Icon(Icons.refresh),
            onPressed: onRefresh,
          ),
        ],
      ),
    );
  }

  Widget _chip({
    required IconData icon,
    required String label,
    required VoidCallback onRemove,
  }) {
    return InputChip(
      avatar: Icon(icon, size: 16),
      label: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 240),
        child: Text(label, overflow: TextOverflow.ellipsis),
      ),
      visualDensity: VisualDensity.compact,
      onDeleted: onRemove,
    );
  }
}

class _Pagination extends ConsumerWidget {
  const _Pagination({
    required this.relation,
    required this.query,
    required this.loadedRows,
    required this.onChanged,
  });

  static const _pageSizes = [100, 500, 1000];

  final Relation relation;
  final RowQuery query;

  /// How many rows the current page has.
  final int loadedRows;
  final ValueChanged<RowQuery> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData(colorScheme: colors, textTheme: texts) = Theme.of(context);
    final (count, countText) = switch (ref.watch(rowCountProvider(relation))) {
      AsyncValue(isLoading: true) => (null, 'Counting…'),
      AsyncValue(hasError: false, :final value?) => (value, _describe(value)),
      _ => (null, 'Could not count the records'),
    };
    final pages = count == null
        ? null
        : (count.value / query.pageSize).ceil().clamp(1, double.infinity);
    // Only an exact count tells which page is the last one.
    final lastPage = count == null || count.isEstimate ? null : pages!.toInt();
    final hasNextPage = lastPage == null
        ? loadedRows == query.pageSize
        : query.page < lastPage;
    return DefaultTextStyle.merge(
      style: texts.bodySmall?.copyWith(color: colors.onSurfaceVariant),
      child: Wrap(
        spacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          IconButton(
            tooltip: 'Previous page',
            iconSize: 18,
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.arrow_back),
            onPressed: query.page == 1
                ? null
                : () => onChanged(query.withPage(query.page - 1)),
          ),
          const Text('Page'),
          _PageField(
            page: query.page,
            lastPage: lastPage,
            onChanged: (page) => onChanged(query.withPage(page)),
          ),
          Text('of ${pages == null ? '–' : _format(pages.toInt())}'),
          IconButton(
            tooltip: 'Next page',
            iconSize: 18,
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.arrow_forward),
            onPressed: hasNextPage
                ? () => onChanged(query.withPage(query.page + 1))
                : null,
          ),
          DropdownButtonHideUnderline(
            child: DropdownButton(
              value: query.pageSize,
              isDense: true,
              style: texts.bodySmall,
              items: [
                for (final size in _pageSizes)
                  DropdownMenuItem(value: size, child: Text('$size rows')),
              ],
              onChanged: (size) => onChanged(query.withPageSize(size!)),
            ),
          ),
          Text(countText),
        ],
      ),
    );
  }

  static String _describe(RowCount count) {
    final about = count.isEstimate ? 'about ' : '';
    return '$about${_format(count.value)} '
        '${count.value == 1 ? 'record' : 'records'}';
  }

  /// Writes 584365 as 584,365.
  static String _format(int number) =>
      '$number'.replaceAll(RegExp(r'\B(?=(\d{3})+$)'), ',');
}

class _PageField extends StatefulWidget {
  const _PageField({
    required this.page,
    required this.lastPage,
    required this.onChanged,
  });

  final int page;

  /// Null if it is not known.
  final int? lastPage;
  final ValueChanged<int> onChanged;

  @override
  State<_PageField> createState() => _PageFieldState();
}

class _PageFieldState extends State<_PageField> {
  late final _controller = TextEditingController(text: '${widget.page}');

  @override
  void didUpdateWidget(_PageField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.page != oldWidget.page) _controller.text = '${widget.page}';
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit(String text) {
    // Goes to the nearest page that exists.
    var page = int.tryParse(text) ?? widget.page;
    if (widget.lastPage case final lastPage? when page > lastPage) {
      page = lastPage;
    }
    if (page < 1) page = 1;
    _controller.text = '$page';
    if (page != widget.page) widget.onChanged(page);
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 56,
      child: TextField(
        controller: _controller,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodySmall,
        decoration: const InputDecoration(
          isDense: true,
          contentPadding: EdgeInsets.all(8),
        ),
        keyboardType: TextInputType.number,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(9),
        ],
        onSubmitted: _submit,
      ),
    );
  }
}
