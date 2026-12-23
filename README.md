# Paygah

A desktop database manager for PostgreSQL and SQL Server, built with Flutter.

So far it can test and open a connection, and list schemas and tables.

## Run

You need Windows x64, Flutter 3.50.2 or later (stable), and Visual Studio with
the "Desktop development with C++" workload.

```sh
flutter pub get
flutter analyze
flutter test
flutter run -d windows
```

## SQL Server notes

- TCP/IP must be enabled on the server. For a named instance, enter its TCP port.
- Only SQL Server logins (username and password) are supported.
- SSL encrypts the connection, but `mssql_connection` cannot verify the server
  certificate. PostgreSQL supports both.
- The FreeTDS DLLs of `mssql_connection` are copied next to the executable by
  `windows/CMakeLists.txt`.

## Structure

```
lib/
  routing/         AppRouter with all paths, and one file per page
  theme/           colors and the light and dark themes
  base_widgets/    reusable widgets: AppButton and AppForm
  core/            failures shared by all features
  features/
    connection/    domain, PostgreSQL and SQL Server drivers, connection form
    workspace/     main layout and the schema sidebar
```

PostgreSQL queries run in a background isolate, in `PostgresQueryService`. Its
tests need a server, and are skipped unless you set `PGHOST` (and `PGPORT`,
`PGDATABASE`, `PGUSER` and `PGPASSWORD` if needed). They only read data.

`DatabaseDriver`, in `features/connection/domain`, is the boundary to the
databases. SQL and database packages are used only in
`features/connection/data`.
