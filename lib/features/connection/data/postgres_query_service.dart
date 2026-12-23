import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:postgres/postgres.dart' as pg;

import '../../../core/database_failure.dart';
import '../domain/connection_config.dart';
import '../domain/query_result.dart';

typedef _Request = ({int id, String sql, List<Object?> parameters});

/// Runs any SQL on a PostgreSQL server, in a background isolate.
///
/// The isolate waits for the server and decodes the rows, so that slow queries
/// and large results do not freeze the window. Each service has one isolate
/// with one connection, which runs the queries in the order they arrive.
class PostgresQueryService {
  PostgresQueryService._() {
    _messages.listen(_onMessage);
  }

  /// Everything the isolate sends: its request port, results and failures.
  final _messages = ReceivePort();
  final _connected = Completer<SendPort>();
  final _closed = Completer<void>();
  final _pending = <int, Completer<QueryResult>>{};
  late final SendPort _requests;
  int _nextId = 0;

  /// Starts an isolate and connects it to the server.
  static Future<PostgresQueryService> connect(ConnectionConfig config) async {
    final service = PostgresQueryService._();
    await Isolate.spawn(
      _runIsolate,
      (config, service._messages.sendPort),
      onExit: service._messages.sendPort,
      debugName: 'PostgreSQL',
    );
    service._requests = await service._connected.future;
    return service;
  }

  /// Runs [sql] and returns its result.
  ///
  /// [sql] can contain several statements, separated by semicolons. The result
  /// is then the one of the last statement.
  ///
  /// With [parameters], [sql] must be a single statement that refers to them as
  /// `$1`, `$2` and so on.
  Future<QueryResult> execute(
    String sql, {
    List<Object?> parameters = const [],
  }) async {
    if (_closed.isCompleted) throw _closedFailure;

    final id = _nextId++;
    _requests.send((id: id, sql: sql, parameters: parameters));
    return (_pending[id] = Completer()).future;
  }

  /// Disconnects and ends the isolate. Queries that did not finish fail.
  Future<void> close() {
    _requests.send(null);
    return _closed.future;
  }

  static const _closedFailure = ConnectionFailure('The connection was closed.');

  void _onMessage(Object? message) {
    switch (message) {
      case final SendPort requests:
        _connected.complete(requests);
      case final DatabaseFailure failure:
        _connected.completeError(failure);
      case (final int id, final QueryResult result):
        _pending.remove(id)?.complete(result);
      case (final int id, final DatabaseFailure failure):
        _pending.remove(id)?.completeError(failure);
      case null:
        _onExit();
    }
  }

  /// Runs whenever the isolate ends, also if it ends unexpectedly.
  void _onExit() {
    _messages.close();
    _closed.complete();
    if (!_connected.isCompleted) _connected.completeError(_closedFailure);
    for (final query in _pending.values) {
      query.completeError(_closedFailure);
    }
    _pending.clear();
  }

  // Everything below runs in the background isolate.

  static Future<void> _runIsolate((ConnectionConfig, SendPort) args) async {
    final (config, messages) = args;

    final pg.Connection connection;
    try {
      connection = await _open(config);
    } on DatabaseFailure catch (failure) {
      messages.send(failure);
      Isolate.exit();
    }

    final requests = ReceivePort();
    requests.listen((request) async {
      if (request is! _Request) {
        // Without force, this would wait for a running query to finish.
        await connection.close(force: true);
        Isolate.exit();
      }
      try {
        messages.send((request.id, await _execute(connection, request)));
      } catch (error) {
        // Whatever goes wrong with one query must not end the isolate.
        messages.send((
          request.id,
          error is DatabaseFailure ? error : QueryFailure('$error'),
        ));
      }
    });
    messages.send(requests.sendPort);
  }

  static Future<pg.Connection> _open(ConnectionConfig config) async {
    // The same default as psql. Every connection needs the name of a role, which
    // is the name of the operating system user if not given.
    final username = config.username.isEmpty
        ? Platform.environment[Platform.isWindows ? 'USERNAME' : 'USER']
        : config.username;
    try {
      return await _mapErrors(
        () => pg.Connection.open(
          pg.Endpoint(
            host: config.host,
            port: config.port,
            database: config.database,
            username: username,
            // PostgreSQL has no empty passwords: a role has one or it does not.
            password: config.password.isEmpty ? null : config.password,
          ),
          settings: pg.ConnectionSettings(
            sslMode: switch (config.sslMode) {
              SslMode.disable => pg.SslMode.disable,
              SslMode.require => pg.SslMode.require,
              SslMode.verifyFull => pg.SslMode.verifyFull,
            },
          ),
        ),
      );
    } on AuthenticationFailure catch (failure) {
      if (config.username.isNotEmpty) rethrow;
      // The server reports a role that does not exist as a wrong password.
      throw AuthenticationFailure(
        '${failure.message}\n'
        'The username is empty, so your computer user name was used. The role '
        'on the server may have another name, often "postgres".',
      );
    }
  }

  static Future<QueryResult> _execute(
    pg.Connection connection,
    _Request request,
  ) {
    return _mapErrors(() async {
      final result = await connection.execute(
        request.sql,
        parameters: request.parameters,
        // The simple protocol allows several statements, and returns values as
        // text, which keeps types readable that the package does not know. It
        // does not support parameters.
        queryMode: request.parameters.isEmpty
            ? pg.QueryMode.simple
            : pg.QueryMode.extended,
      );
      return QueryResult(
        columns: [
          for (final (index, column) in result.schema.columns.indexed)
            column.columnName ?? 'column${index + 1}',
        ],
        rows: [
          for (final row in result) [for (final value in row) _toPlain(value)],
        ],
        affectedRows: result.affectedRows,
      );
    });
  }

  /// Replaces the value types of the postgres package (intervals, ranges,
  /// geometry...) so that they do not leave this service.
  static Object? _toPlain(Object? value) => switch (value) {
    null || bool() || num() || String() || DateTime() || Uint8List() => value,
    final List<Object?> list => [for (final item in list) _toPlain(item)],
    final Map<Object?, Object?> map => {
      for (final MapEntry(:key, :value) in map.entries) key: _toPlain(value),
    },
    pg.UndecodedBytes(:final bytes) => utf8.decode(bytes, allowMalformed: true),
    _ => value.toString(),
  };

  static Future<T> _mapErrors<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on pg.BadCertificateException {
      throw const ConnectionFailure(
        'The server certificate could not be verified.',
      );
    } on pg.ServerException catch (e) {
      throw _fromServerException(e);
    } on pg.PgException catch (e) {
      if (e.message.contains('no password was provided')) {
        throw const AuthenticationFailure('The server asks for a password.');
      }
      // The package message refers to its own Dart settings.
      throw e.message.contains('does not support SSL')
          ? const ConnectionFailure(
              'The server does not support SSL. '
              'Set the SSL mode to "Disabled" to connect without it.',
            )
          : ConnectionFailure(e.message);
    } on SocketException catch (e) {
      throw ConnectionFailure(
        'Could not reach the server: ${e.osError?.message ?? e.message}',
      );
    } on TlsException catch (e) {
      throw ConnectionFailure('SSL error: ${e.osError?.message ?? e.message}');
    } on TimeoutException {
      throw const ConnectionFailure('The server took too long to respond.');
    }
  }

  static DatabaseFailure _fromServerException(pg.ServerException e) {
    // The first characters of an SQLSTATE code are its error class.
    final code = e.code ?? '';
    if (code.startsWith('28')) return AuthenticationFailure(e.message);
    // Connection lost, unknown database, too many connections, shutting down.
    if (RegExp('^(08|3D|53|57P)').hasMatch(code)) {
      return ConnectionFailure(e.message);
    }
    return QueryFailure(e.message);
  }
}
