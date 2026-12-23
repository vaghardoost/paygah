import 'package:material_ui/material_ui.dart';

import '../../../base_widgets/app_button.dart';
import '../../../base_widgets/app_form.dart';
import '../../connection/domain/relation.dart';
import '../../connection/domain/row_query.dart';

/// Asks for a filter, starting with [column]. Returns null if cancelled.
Future<RowFilter?> showFilterDialog(
  BuildContext context, {
  required List<RelationColumn> columns,
  required RelationColumn column,
}) => showDialog(
  context: context,
  builder: (_) => _FilterDialog(columns: columns, column: column),
);

class _FilterDialog extends StatefulWidget {
  const _FilterDialog({required this.columns, required this.column});

  final List<RelationColumn> columns;
  final RelationColumn column;

  @override
  State<_FilterDialog> createState() => _FilterDialogState();
}

class _FilterDialogState extends State<_FilterDialog> {
  final _formKey = GlobalKey<FormState>();
  final _value = TextEditingController();
  late String _column = widget.column.name;
  var _operator = FilterOperator.equals;

  @override
  void dispose() {
    _value.dispose();
    super.dispose();
  }

  void _apply() =>
      Navigator.pop(context, RowFilter(_column, _operator, _value.text));

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: SingleChildScrollView(
          child: AppForm(
            formKey: _formKey,
            title: 'Filter rows',
            fields: [
              DropdownButtonFormField(
                initialValue: _column,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Column'),
                items: [
                  for (final RelationColumn(:name, :type) in widget.columns)
                    DropdownMenuItem(
                      value: name,
                      child: Text(
                        '$name ($type)',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (column) => _column = column!,
              ),
              DropdownButtonFormField(
                initialValue: _operator,
                decoration: const InputDecoration(labelText: 'Condition'),
                items: [
                  for (final operator in FilterOperator.values)
                    DropdownMenuItem(
                      value: operator,
                      child: Text(operator.symbol),
                    ),
                ],
                onChanged: (operator) => setState(() => _operator = operator!),
              ),
              if (_operator.needsValue)
                TextFormField(
                  controller: _value,
                  autofocus: true,
                  decoration: const InputDecoration(labelText: 'Value'),
                  onFieldSubmitted: (_) => _apply(),
                ),
            ],
            actions: [
              AppButton.outlined(
                label: 'Cancel',
                onPressed: () => Navigator.pop(context),
              ),
              AppButton(label: 'Apply', onPressed: _apply),
            ],
          ),
        ),
      ),
    );
  }
}
