import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';

void main() {
  runApp(
    ProviderScope(
      // Riverpod retries failed providers by default. Show the error instead,
      // and let the user decide when to retry.
      retry: (_, _) => null,
      child: const PaygahApp(),
    ),
  );
}
