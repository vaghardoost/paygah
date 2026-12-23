/// A database error in terms the app understands, whichever engine caused it.
///
/// Messages are shown to the user as they are, so they must never contain
/// credentials.
sealed class DatabaseFailure implements Exception {
  const DatabaseFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// The server could not be reached, or the connection was refused or lost.
final class ConnectionFailure extends DatabaseFailure {
  const ConnectionFailure(super.message);
}

/// The server rejected the username or password.
final class AuthenticationFailure extends DatabaseFailure {
  const AuthenticationFailure(super.message);
}

/// The server was reached but could not run a statement.
final class QueryFailure extends DatabaseFailure {
  const QueryFailure(super.message);
}

/// The app could not read or write its own data.
final class StorageFailure extends DatabaseFailure {
  const StorageFailure(super.message);
}
