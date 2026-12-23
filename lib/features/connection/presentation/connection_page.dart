import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database_failure.dart';
import '../domain/connection_config.dart';
import 'connection_controller.dart';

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
  bool _busy = false;
  ({String text, bool isError})? _status;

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
    setState(() {
      // Keep a port that the user typed.
      if (_port.text == '${_engine.defaultPort}') {
        _port.text = '${engine.defaultPort}';
      }
      if (!engine.sslModes.contains(_sslMode)) _sslMode = SslMode.require;
      _engine = engine;
      _status = null;
    });
  }

  Future<void> _testConnection() => _submit(
    ref.read(connectionControllerProvider.notifier).testConnection,
    success: 'Connection successful.',
  );

  Future<void> _connect() =>
      _submit(ref.read(connectionControllerProvider.notifier).connect);

  Future<void> _submit(
    Future<void> Function(ConnectionConfig config) action, {
    String? success,
  }) async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _busy = true;
      _status = null;
    });
    ({String text, bool isError})? status;
    try {
      await action(
        ConnectionConfig(
          engine: _engine,
          host: _host.text.trim(),
          port: int.parse(_port.text.trim()),
          database: _database.text.trim(),
          username: _username.text.trim(),
          password: _password.text,
          sslMode: _sslMode,
        ),
      );
      if (success != null) status = (text: success, isError: false);
    } on DatabaseFailure catch (failure) {
      status = (text: failure.message, isError: true);
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _status = status;
        });
      }
    }
  }

  static String? _validateRequired(String? value) {
    return (value ?? '').trim().isEmpty ? 'Required' : null;
  }

  static String? _validatePort(String? value) {
    final port = int.tryParse((value ?? '').trim());
    return port == null || port < 1 || port > 65535 ? 'Invalid port' : null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 16,
                children: [
                  Text(
                    'Connect to a database',
                    style: theme.textTheme.headlineSmall,
                  ),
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
                    // The modes depend on the engine: rebuild the field, and
                    // its selected value, when the engine changes.
                    key: ValueKey(_engine),
                    initialValue: _sslMode,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: 'SSL mode',
                      border: const OutlineInputBorder(),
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
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    spacing: 8,
                    children: [
                      OutlinedButton(
                        onPressed: _busy ? null : _testConnection,
                        child: const Text('Test connection'),
                      ),
                      FilledButton(
                        onPressed: _busy ? null : _connect,
                        child: const Text('Connect'),
                      ),
                    ],
                  ),
                  if (_busy) const LinearProgressIndicator(),
                  if (_status case final status?)
                    Text(
                      status.text,
                      style: TextStyle(
                        color: status.isError
                            ? theme.colorScheme.error
                            : theme.colorScheme.primary,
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
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
    );
  }
}
