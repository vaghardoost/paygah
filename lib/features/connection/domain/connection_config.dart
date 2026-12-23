enum SslMode {
  disable('Disabled'),
  require('Required, certificate not verified'),
  verifyFull('Required, certificate verified');

  const SslMode(this.label);

  final String label;
}

enum DatabaseEngine {
  postgres(
    'PostgreSQL',
    defaultPort: 5432,
    defaultSchema: 'public',
    emptyUsernameHint: 'Leave empty to use your computer user name as the role',
    sslModes: SslMode.values,
  ),

  /// Has no [SslMode.verifyFull]: the SQL Server package cannot verify the
  /// server certificate.
  sqlServer(
    'SQL Server',
    defaultPort: 1433,
    defaultSchema: 'dbo',
    emptyUsernameHint: 'Leave empty to use your Windows account',
    sslModes: [SslMode.disable, SslMode.require],
  );

  const DatabaseEngine(
    this.label, {
    required this.defaultPort,
    required this.defaultSchema,
    required this.emptyUsernameHint,
    required this.sslModes,
  });

  final String label;
  final int defaultPort;

  /// The schema of new tables, unless the user chooses another one.
  final String defaultSchema;

  /// Tells the user how the driver connects without a username.
  final String emptyUsernameHint;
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

  /// Can be empty, see [DatabaseEngine.emptyUsernameHint].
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

  /// Can be empty, if the server does not ask for one.
  final String password;
}
