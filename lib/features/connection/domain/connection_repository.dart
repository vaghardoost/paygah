import 'connection_config.dart';

/// The connections that the user opened before.
///
/// Every method throws a `StorageFailure` when the data cannot be used.
abstract interface class ConnectionRepository {
  /// Lists the saved connections by the name of the database.
  Future<List<ConnectionProfile>> list();

  /// Saves [profile], replacing the one with the same engine, host, port,
  /// database and username.
  Future<void> save(ConnectionProfile profile);
}
