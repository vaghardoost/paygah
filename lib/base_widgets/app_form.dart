import 'package:material_ui/material_ui.dart';

/// The standard layout of a form, in a card: a title, the fields below each
/// other, and the buttons at the end.
class AppForm extends StatelessWidget {
  const AppForm({
    super.key,
    required this.formKey,
    required this.title,
    required this.fields,
    required this.actions,
    this.footer,
    this.onChanged,
  });

  /// Gives access to the form, for example to validate it.
  final GlobalKey<FormState> formKey;
  final String title;
  final List<Widget> fields;

  /// The buttons, with the main action last.
  final List<Widget> actions;

  /// Shown below the buttons, for example to explain an error.
  final Widget? footer;

  /// Called when the value of any form field changes.
  final VoidCallback? onChanged;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: formKey,
          onChanged: onChanged,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              Text(title, style: Theme.of(context).textTheme.headlineSmall),
              ...fields,
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: actions,
              ),
              ?footer,
            ],
          ),
        ),
      ),
    );
  }
}
