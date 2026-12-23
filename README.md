# Paygah

A desktop database manager for PostgreSQL and SQL Server, built with Flutter.

So far it can test and open a connection, remember it for the next time, and
show what is in the database:

- **Overview**: the server, and what each schema contains.
- **Table Editor**: choose a schema, then open its tables and views in tabs.
  Sort and filter the rows, follow foreign keys, and see the SQL definition.
  The rows cannot be edited yet.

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

On Windows, `flutter_secure_storage` needs the C++ ATL component of Visual
Studio, which the "Desktop development with C++" workload includes by default.
If the build cannot find `atlstr.h`, add it in the Visual Studio Installer.

The first build needs internet access: the `sqlite3` package downloads the
SQLite library that is bundled with the app.

## App data

The app keeps its own data in one SQLite file,
`%APPDATA%\com.vaghardoost\paygah\paygah.db`. It holds the connections that
were opened before. On macOS the file is in the container of the app, in
`~/Library/Containers`.

A connection is saved with its username and password after a successful login.
The SQLite file is not encrypted, so the password is kept by
`flutter_secure_storage` instead: on Windows in `flutter_secure_storage.dat` next
to that file, encrypted for your Windows account, and on macOS in the keychain.

## PostgreSQL notes

- Every connection uses the name of a role. Without a username, the app uses the
  name of your computer user, like `psql`. This works only if the server has a
  role with that name that may log in. The first role of a server is often named
  `postgres`; enter that name to use it. The Windows installer of PostgreSQL
  creates that role, with the password you chose during the installation.
- Without a password, the app connects only if the server does not ask for one,
  which depends on its `pg_hba.conf`.

- The definition of a table is put together by the app, because PostgreSQL does
  not keep it. Triggers, policies, privileges and storage settings are missing.
- Above a million rows, the number of records is the estimate of the server.

## SQL Server notes

- TCP/IP must be enabled on the server. For a named instance, enter its TCP port.
- Without a username, the app signs in with your Windows account.
- SSL encrypts the connection, but `mssql_connection` cannot verify the server
  certificate. PostgreSQL supports both.
- Only views have a definition. Above a million rows, the number of records is
  the estimate of the server.
- The FreeTDS DLLs of `mssql_connection` are copied next to the executable by
  `windows/CMakeLists.txt`.

## Structure

```
lib/
  routing/         AppRouter with all paths, and one file per page
  theme/           colors and the dark theme
  base_widgets/    reusable widgets: AppButton, AppForm and AppLoadError
  core/            the SQLite database and failures, shared by all features
  features/
    connection/    domain, PostgreSQL and SQL Server drivers, saved
                   connections, and the entry page with the connection form
    table_editor/  schemas, tables and views, and their rows
    workspace/     main layout with the top bar and navigation, and the overview
```

PostgreSQL queries run in a background isolate, in `PostgresQueryService`. Its
tests need a server, and are skipped unless you set `PGHOST` (and `PGPORT`,
`PGDATABASE`, `PGUSER` and `PGPASSWORD` if needed). They only read data.

To add a section to the navigation, add it to `WorkspaceSection` and give it a
route in `workspace_route.dart`.

`DatabaseDriver`, in `features/connection/domain`, is the boundary to the
databases. Their SQL and packages are used only in `features/connection/data`.

Data that the app has to remember belongs in SQLite: get the database from
`appDatabaseProvider` in `core/app_database.dart`, and let the repository that
uses a table create it, like `SqliteConnectionRepository`.
