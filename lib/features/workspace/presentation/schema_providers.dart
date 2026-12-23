import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../connection/presentation/connection_controller.dart';

final schemasProvider = FutureProvider<List<String>>((ref) async {
  final connection = ref.watch(connectionControllerProvider);
  if (connection == null) return const [];
  return connection.driver.listSchemas();
});

final tablesProvider = FutureProvider.family<List<String>, String>((
  ref,
  schema,
) async {
  final connection = ref.watch(connectionControllerProvider);
  if (connection == null) return const [];
  return connection.driver.listTables(schema);
});
