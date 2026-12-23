import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';

import 'database_failure.dart';

/// The SQLite database with the data of the app itself.
///
/// The repository that uses a table also creates it. On Windows the file is
/// `%APPDATA%\com.vaghardoost\paygah\paygah.db`.
final appDatabaseProvider = FutureProvider<Database>((ref) async {
  final directory = await getApplicationSupportDirectory();
  final path = '${directory.path}${Platform.pathSeparator}paygah.db';
  final database = guardStorage(() => sqlite3.open(path));
  ref.onDispose(database.close);
  return database;
});

/// Runs [action], and throws a [StorageFailure] when SQLite reports an error.
T guardStorage<T>(T Function() action) {
  try {
    return action();
  } on SqliteException catch (exception) {
    // Only the message: the whole exception includes the values of the query.
    throw StorageFailure('Could not use the app data: ${exception.message}.');
  }
}
