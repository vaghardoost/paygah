import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:paygah/core/database_failure.dart';
import 'package:paygah/features/connection/data/postgres_query_service.dart';
import 'package:paygah/features/connection/domain/connection_config.dart';

/// The tests that need a server use the variables of the PostgreSQL tools:
/// PGHOST, PGPORT, PGDATABASE, PGUSER and PGPASSWORD. They only read data.
void main() {
  final environment = Platform.environment;

  test('reports a server that cannot be reached', () async {
    // Find a port that nothing listens on.
    final socket = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final port = socket.port;
    await socket.close();

    await expectLater(
      PostgresQueryService.connect(
        ConnectionConfig(
          engine: DatabaseEngine.postgres,
          host: '127.0.0.1',
          port: port,
          database: 'database',
          username: 'username',
          password: '',
          sslMode: SslMode.disable,
        ),
      ),
      throwsA(isA<ConnectionFailure>()),
    );
  });

  test('uses the name of the computer user without a username', () async {
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    // Only what is sent first matters here: nothing answers, so this fails.
    PostgresQueryService.connect(
      ConnectionConfig(
        engine: DatabaseEngine.postgres,
        host: '127.0.0.1',
        port: server.port,
        database: 'database',
        username: '',
        password: '',
        sslMode: SslMode.disable,
      ),
    ).ignore();

    final socket = await server.first;
    final startupMessage = utf8.decode(
      await socket.first,
      allowMalformed: true,
    );
    socket.destroy();
    final user = environment[Platform.isWindows ? 'USERNAME' : 'USER'];
    expect(startupMessage, contains('user\u0000$user\u0000'));
  });

  /// Connects without a password to a server that asks for one.
  Future<void> expectFailure({
    required String username,
    required Matcher message,
  }) async {
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final failure = expectLater(
      PostgresQueryService.connect(
        ConnectionConfig(
          engine: DatabaseEngine.postgres,
          host: '127.0.0.1',
          port: server.port,
          database: 'database',
          username: username,
          password: '',
          sslMode: SslMode.disable,
        ),
      ),
      throwsA(
        isA<AuthenticationFailure>().having(
          (failure) => failure.message,
          'message',
          message,
        ),
      ),
    );

    final socket = await server.first;
    // Answer the startup message with a request for SCRAM authentication.
    await StreamIterator(socket).moveNext();
    const mechanisms = 'SCRAM-SHA-256\u0000\u0000';
    socket.add([
      ...ascii.encode('R'),
      ...[0, 0, 0, 8 + mechanisms.length],
      ...[0, 0, 0, 10],
      ...ascii.encode(mechanisms),
    ]);
    await failure;
    socket.destroy();
  }

  test('reports a server that asks for a missing password', () async {
    await expectFailure(
      username: 'alice',
      message: equals('The server asks for a password.'),
    );
  });

  test('explains a failed login without a username', () async {
    await expectFailure(username: '', message: contains('username is empty'));
  });

  group(
    'with a server',
    () {
      late PostgresQueryService service;

      setUp(() async {
        service = await PostgresQueryService.connect(
          ConnectionConfig(
            engine: DatabaseEngine.postgres,
            host: environment['PGHOST']!,
            port: int.parse(environment['PGPORT'] ?? '5432'),
            database: environment['PGDATABASE'] ?? 'postgres',
            username: environment['PGUSER'] ?? 'postgres',
            password: environment['PGPASSWORD'] ?? '',
            sslMode: SslMode.disable,
          ),
        );
      });

      tearDown(() => service.close());

      test('returns columns, rows and the number of rows', () async {
        final result = await service.execute(
          "SELECT 1 AS number, 'a' AS word, NULL AS nothing, "
          "ARRAY[1, 2] AS list, '10.0.0.1'::inet AS address",
        );

        expect(result.columns, [
          'number',
          'word',
          'nothing',
          'list',
          'address',
        ]);
        expect(result.rows, [
          [1, 'a', null, '{1,2}', '10.0.0.1'],
        ]);
        expect(result.affectedRows, 1);
      });

      test('returns the last result of several statements', () async {
        final result = await service.execute('SELECT 1; SELECT 2');

        expect(result.rows, [
          [2],
        ]);
      });

      test('passes parameters', () async {
        final result = await service.execute(
          r'SELECT $1::int + 1, $2::text',
          parameters: [41, "it's"],
        );

        expect(result.rows, [
          [42, "it's"],
        ]);
      });

      test('answers each of several queries sent at once', () async {
        final results = await Future.wait([
          for (var i = 0; i < 5; i++) service.execute('SELECT $i'),
        ]);

        expect(
          [for (final result in results) result.rows.single.single],
          [0, 1, 2, 3, 4],
        );
      });

      test('still works after a query failed', () async {
        await expectLater(
          service.execute('SELECT * FROM paygah_missing_table'),
          throwsA(isA<QueryFailure>()),
        );

        final result = await service.execute('SELECT 1');
        expect(result.rows, [
          [1],
        ]);
      });

      test('closing ends a running query', () async {
        final query = expectLater(
          service.execute('SELECT pg_sleep(30)'),
          throwsA(isA<ConnectionFailure>()),
        );
        await service.close();
        await query;

        await expectLater(
          service.execute('SELECT 1'),
          throwsA(isA<ConnectionFailure>()),
        );
      });
    },
    skip: environment.containsKey('PGHOST')
        ? false
        : 'Set PGHOST to run these tests.',
  );
}
