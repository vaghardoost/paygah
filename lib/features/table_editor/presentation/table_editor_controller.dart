import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../connection/domain/relation.dart';
import '../../connection/domain/row_query.dart';
import '../../connection/presentation/connection_controller.dart';

class TableEditorState {
  const TableEditorState({this.schema, this.tabs = const {}, this.selected});

  /// The schema that the user chose last. Null until then.
  final String? schema;

  /// The open tables and views in the order of their tabs, and which of their
  /// rows each tab shows.
  final Map<Relation, RowQuery> tabs;

  /// The relation of the visible tab. Null while no tab is open.
  final Relation? selected;
}

final tableEditorProvider =
    NotifierProvider<TableEditorController, TableEditorState>(
      TableEditorController.new,
    );

/// Knows which schema and tabs are open.
class TableEditorController extends Notifier<TableEditorState> {
  @override
  TableEditorState build() {
    // Start again with every connection.
    ref.watch(connectionControllerProvider);
    return const TableEditorState();
  }

  void selectSchema(String schema) => state = TableEditorState(
    schema: schema,
    tabs: state.tabs,
    selected: state.selected,
  );

  /// Shows the tab of [relation] and its schema. Opens the tab if needed.
  ///
  /// With [filters], the tab shows only the rows that match them.
  void open(Relation relation, {List<RowFilter>? filters}) {
    final query = filters == null
        ? state.tabs[relation] ?? const RowQuery()
        : RowQuery(filters: filters);
    state = TableEditorState(
      schema: relation.schema,
      tabs: {...state.tabs, relation: query},
      selected: relation,
    );
  }

  /// Closes the tab of [relation]. If it was visible, the next one takes its
  /// place, or else the previous one.
  void close(Relation relation) {
    final relations = state.tabs.keys.toList();
    final index = relations.indexOf(relation);
    relations.removeAt(index);
    final selected = state.selected != relation
        ? state.selected
        : relations.elementAtOrNull(index) ?? relations.lastOrNull;
    state = TableEditorState(
      schema: state.schema,
      tabs: {...state.tabs}..remove(relation),
      selected: selected,
    );
  }

  /// Changes which rows the tab of [relation] shows.
  void setQuery(Relation relation, RowQuery query) => state = TableEditorState(
    schema: state.schema,
    tabs: {...state.tabs, relation: query},
    selected: state.selected,
  );
}
