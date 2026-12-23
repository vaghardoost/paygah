# Paygah

A desktop database manager for PostgreSQL and SQL Server, built with Flutter.

So far it can test and open a connection, remember it for the next time, and
list schemas and tables.

## Run

You need Windows x64, Flutter 3.50.2 or later (stable), and Visual Studio with
the "Desktop development with C++" workload.

```sh
flutter pub get
flutter analyze
flutter test
flutter run -d windows
```

On macOS, use `flutter run -d macos`. The app runs in a sandbox there, which
blocks connections with "Operation not permitted" unless both
`macos/Runner/DebugProfile.entitlements` and `macos/Runner/Release.entitlements`
contain:

```xml
<key>com.apple.security.network.client</key>
<true/>
```

SQL Server is only set up for Windows.

The first build needs internet access: the `sqlite3` package downloads the
SQLite library that is bundled with the app.

## App data

The app keeps its own data in one SQLite file,
`%APPDATA%\com.vaghardoost\paygah\paygah.db`. It holds the connections that
were opened before, without their passwords, because the file is not encrypted.
On macOS the file is in the container of the app, in `~/Library/Containers`.

## PostgreSQL notes

- Every connection uses the name of a role. Without a username, the app uses the
  name of your computer user, like `psql`. This works only if the server has a
  role with that name that may log in. The first role of a server is often named
  `postgres`; enter that name to use it. The Windows installer of PostgreSQL
  creates that role, with the password you chose during the installation.
- Without a password, the app connects only if the server does not ask for one,
  which depends on its `pg_hba.conf`.

## SQL Server notes

- TCP/IP must be enabled on the server. For a named instance, enter its TCP port.
- Without a username, the app signs in with your Windows account.
- SSL encrypts the connection, but `mssql_connection` cannot verify the server
  certificate. PostgreSQL supports both.
- The FreeTDS DLLs of `mssql_connection` are copied next to the executable by
  `windows/CMakeLists.txt`.

## Structure

```
lib/
  routing/         AppRouter with all paths, and one file per page
  theme/           colors, the light theme, and the dark one of the entry page
  base_widgets/    reusable widgets: AppButton and AppForm
  core/            the SQLite database and failures, shared by all features
  features/
    connection/    domain, PostgreSQL and SQL Server drivers, saved
                   connections, and the entry page with the connection form
    workspace/     main layout, schema sidebar and overview
```

PostgreSQL queries run in a background isolate, in `PostgresQueryService`. Its
tests need a server, and are skipped unless you set `PGHOST` (and `PGPORT`,
`PGDATABASE`, `PGUSER` and `PGPASSWORD` if needed). They only read data.

`DatabaseDriver`, in `features/connection/domain`, is the boundary to the
databases. Their SQL and packages are used only in `features/connection/data`.

Data that the app has to remember belongs in SQLite: get the database from
`appDatabaseProvider` in `core/app_database.dart`, and let the repository that
uses a table create it, like `SqliteConnectionRepository`.
