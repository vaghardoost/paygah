import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../base_widgets/app_button.dart';
import '../../../base_widgets/app_form.dart';
import '../../../core/database_failure.dart';
import '../../../theme/app_colors.dart';
import '../domain/connection_config.dart';
import 'connection_controller.dart';

enum _Action { test, connect }

class ConnectionPage extends ConsumerStatefulWidget {
  const ConnectionPage({super.key});

  @override
  ConsumerState<ConnectionPage> createState() => _ConnectionPageState();
}

class _ConnectionPageState extends ConsumerState<ConnectionPage> {
  final _formKey = GlobalKey<FormState>();
  final _host = TextEditingController(text: 'localhost');
  final _port = TextEditingController(
    text: '${DatabaseEngine.postgres.defaultPort}',
  );
  final _database = TextEditingController();
  final _username = TextEditingController();
  final _password = TextEditingController();

  DatabaseEngine _engine = DatabaseEngine.postgres;
  SslMode _sslMode = SslMode.require;

  /// The action started last, how it went, and what to tell the user about it.
  _Action? _action;
  AppButtonStatus _status = AppButtonStatus.idle;
  String? _message;

  bool get _busy => _status == AppButtonStatus.loading;

  @override
  void dispose() {
    _host.dispose();
    _port.dispose();
    _database.dispose();
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  void _selectEngine(DatabaseEngine engine) {
    // Keep a port that the user typed.
    if (_port.text == '${_engine.defaultPort}') {
      _port.text = '${engine.defaultPort}';
    }
    setState(() {
      if (!engine.sslModes.contains(_sslMode)) _sslMode = SslMode.require;
      _engine = engine;
    });
    _clearResult();
  }

  /// The last result says nothing about values that changed since.
  void _clearResult() {
    if (_busy) return;
    setState(() {
      _status = AppButtonStatus.idle;
      _message = null;
    });
  }

  Future<void> _submit(_Action action) async {
    if (!_formKey.currentState!.validate()) return;

    final controller = ref.read(connectionControllerProvider.notifier);
    final config = ConnectionConfig(
      engine: _engine,
      host: _host.text.trim(),
      port: int.parse(_port.text.trim()),
      database: _database.text.trim(),
      username: _username.text.trim(),
      password: _password.text,
      sslMode: _sslMode,
    );
    setState(() {
      _action = action;
      _status = AppButtonStatus.loading;
      _message = null;
    });

    var status = AppButtonStatus.error;
    String? message;
    try {
      switch (action) {
        case _Action.test:
          await controller.testConnection(config);
          message = 'Connection successful.';
        case _Action.connect:
          await controller.connect(config);
      }
      status = AppButtonStatus.success;
    } on DatabaseFailure catch (failure) {
      message = failure.message;
    } finally {
      if (mounted) {
        setState(() {
          _status = status;
          _message = message;
        });
      }
    }
  }

  AppButtonStatus _statusOf(_Action action) =>
      action == _action ? _status : AppButtonStatus.idle;

  static String? _validateRequired(String? value) {
    return (value ?? '').trim().isEmpty ? 'Required' : null;
  }

  static String? _validatePort(String? value) {
    final port = int.tryParse((value ?? '').trim());
    return port == null || port < 1 || port > 65535 ? 'Invalid port' : null;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 496),
            child: AppForm(
              formKey: _formKey,
              title: 'Connect to a database',
              onChanged: _clearResult,
              fields: [
                SegmentedButton<DatabaseEngine>(
                  segments: [
                    for (final engine in DatabaseEngine.values)
                      ButtonSegment(value: engine, label: Text(engine.label)),
                  ],
                  selected: {_engine},
                  onSelectionChanged: _busy
                      ? null
                      : (selection) => _selectEngine(selection.single),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 16,
                  children: [
                    Expanded(
                      flex: 3,
                      child: _Field(
                        label: 'Host',
                        controller: _host,
                        validator: _validateRequired,
                      ),
                    ),
                    Expanded(
                      child: _Field(
                        label: 'Port',
                        controller: _port,
                        validator: _validatePort,
                      ),
                    ),
                  ],
                ),
                _Field(
                  label: 'Database',
                  controller: _database,
                  validator: _validateRequired,
                ),
                _Field(
                  label: 'Username',
                  controller: _username,
                  validator: _validateRequired,
                ),
                // Optional: PostgreSQL can be set up to not ask for one.
                _Field(
                  label: 'Password',
                  controller: _password,
                  obscureText: true,
                ),
                DropdownButtonFormField<SslMode>(
                  // The modes depend on the engine: rebuild the field, and its
                  // selected value, when the engine changes.
                  key: ValueKey(_engine),
                  initialValue: _sslMode,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: 'SSL mode',
                    helperText: _sslMode == SslMode.disable
                        ? 'The password may be readable on the network.'
                        : null,
                  ),
                  items: [
                    for (final mode in _engine.sslModes)
                      DropdownMenuItem(value: mode, child: Text(mode.label)),
                  ],
                  onChanged: _busy
                      ? null
                      : (mode) => setState(() => _sslMode = mode!),
                ),
              ],
              actions: [
                AppButton.outlined(
                  label: 'Test connection',
                  status: _statusOf(_Action.test),
                  onPressed: _busy ? null : () => _submit(_Action.test),
                ),
                AppButton(
                  label: 'Connect',
                  status: _statusOf(_Action.connect),
                  onPressed: _busy ? null : () => _submit(_Action.connect),
                ),
              ],
              footer: switch (_message) {
                final message? => Text(
                  message,
                  style: TextStyle(
                    color: _status == AppButtonStatus.error
                        ? colors.error
                        : colors.success,
                  ),
                ),
                null => null,
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.label,
    required this.controller,
    this.validator,
    this.obscureText = false,
  });

  final String label;
  final TextEditingController controller;
  final FormFieldValidator<String>? validator;
  final bool obscureText;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      validator: validator,
      obscureText: obscureText,
      autocorrect: false,
      enableSuggestions: false,
      decoration: InputDecoration(labelText: label),
    );
  }
}
