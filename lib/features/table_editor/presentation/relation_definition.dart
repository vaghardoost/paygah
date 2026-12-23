import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../base_widgets/app_load_error.dart';
import '../../connection/domain/relation.dart';
import 'table_editor_providers.dart';

/// The SQL that creates a table or view.
class RelationDefinition extends ConsumerWidget {
  const RelationDefinition(this.relation, {super.key});

  final Relation relation;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = definitionProvider(relation);
    return ref
        .watch(provider)
        .when(
          skipLoadingOnRefresh: false,
          data: (definition) => SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 8,
              children: [
                TextButton.icon(
                  onPressed: () =>
                      Clipboard.setData(ClipboardData(text: definition)),
                  icon: const Icon(Icons.copy, size: 16),
                  label: const Text('Copy'),
                ),
                SelectableText(
                  definition,
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.5,
                    // Of Windows and macOS.
                    fontFamily: 'Consolas',
                    fontFamilyFallback: ['Menlo', 'monospace'],
                  ),
                ),
              ],
            ),
          ),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => AppLoadError(
            error: error,
            onRetry: () => ref.invalidate(provider),
          ),
        );
  }
}
