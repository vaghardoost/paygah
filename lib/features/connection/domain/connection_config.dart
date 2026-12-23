enum SslMode {
  disable('Disabled'),
  require('Required, certificate not verified'),
  verifyFull('Required, certificate verified');

  const SslMode(this.label);

  final String label;
}

enum DatabaseEngine {
  postgres('PostgreSQL', defaultPort: 5432, sslModes: SslMode.values),

  /// Has no [SslMode.verifyFull]: the SQL Server package cannot verify the
  /// server certificate.
  sqlServer(
    'SQL Server',
    defaultPort: 1433,
    sslModes: [SslMode.disable, SslMode.require],
  );

  const DatabaseEngine(
    this.label, {
    required this.defaultPort,
    required this.sslModes,
  });

  final String label;
  final int defaultPort;
  final List<SslMode> sslModes;
}

/// Where and how to connect, without the password.
class ConnectionProfile {
  const ConnectionProfile({
    required this.engine,
    required this.host,
    required this.port,
    required this.database,
    required this.username,
    required this.sslMode,
  });

  final DatabaseEngine engine;
  final String host;
  final int port;
  final String database;
  final String username;
  final SslMode sslMode;
}

/// Everything needed to open a connection.
///
/// Holds the password: do not log it, and do not add a `toString`.
class ConnectionConfig extends ConnectionProfile {
  const ConnectionConfig({
    required super.engine,
    required super.host,
    required super.port,
    required super.database,
    required super.username,
    required this.password,
    required super.sslMode,
  });

  final String password;
}
