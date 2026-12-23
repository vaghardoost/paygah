import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

import 'package:paygah/core/database_failure.dart';
import 'package:paygah/features/connection/data/sqlite_connection_repository.dart';
import 'package:paygah/features/connection/domain/connection_config.dart';

ConnectionConfig _config(
  String database, {
  String username = 'alice',
  String password = 'secret',
  SslMode sslMode = SslMode.require,
}) {
  return ConnectionConfig(
    engine: DatabaseEngine.postgres,
    host: 'localhost',
    port: 5432,
    database: database,
    username: username,
    password: password,
    sslMode: sslMode,
  );
}

void main() {
  late Database database;
  late SqliteConnectionRepository repository;

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    database = sqlite3.openInMemory();
    repository = SqliteConnectionRepository(database);
  });

  tearDown(() => database.close());

  test('starts empty', () async {
    expect(await repository.list(), isEmpty);
  });

  test('lists saved connections by database name', () async {
    await repository.save(_config('shop'));
    await repository.save(_config('Blog', sslMode: SslMode.verifyFull));

    final [blog, shop] = await repository.list();
    expect(shop.database, 'shop');
    expect(blog.database, 'Blog');
    expect(blog.engine, DatabaseEngine.postgres);
    expect(blog.host, 'localhost');
    expect(blog.port, 5432);
    expect(blog.username, 'alice');
    expect(blog.sslMode, SslMode.verifyFull);
  });

  test('replaces a connection that is saved again', () async {
    await repository.save(_config('shop'));
    await repository.save(_config('shop', sslMode: SslMode.disable));

    final [shop] = await repository.list();
    expect(shop.sslMode, SslMode.disable);
  });

  test('returns the password of each connection', () async {
    await repository.save(_config('shop'));
    await repository.save(_config('shop', username: 'bob', password: 'other'));

    final [alice, bob] = await repository.list();
    expect(await repository.getPassword(alice), 'secret');
    expect(await repository.getPassword(bob), 'other');
    expect(await repository.getPassword(_config('blog')), isEmpty);
  });

  test('replaces and removes the password', () async {
    await repository.save(_config('shop'));
    await repository.save(_config('shop', password: 'new'));
    expect(await repository.getPassword(_config('shop')), 'new');

    await repository.save(_config('shop', password: ''));
    expect(await repository.getPassword(_config('shop')), isEmpty);
  });

  test('keeps the password out of the SQLite file', () async {
    await repository.save(_config('shop'));

    final [row] = database.select('SELECT * FROM connections');
    expect(row.values, isNot(contains('secret')));
  });

  test('keeps the connections when the database is opened again', () async {
    await repository.save(_config('shop'));

    expect(await SqliteConnectionRepository(database).list(), hasLength(1));
  });

  test('reports a storage failure', () async {
    database.execute('DROP TABLE connections');

    await expectLater(repository.list(), throwsA(isA<StorageFailure>()));
  });
}
