import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/debug_logger.dart';

/// Виджет, который отображает логи на экране.
class DebugLoggerView extends ConsumerWidget {
  const DebugLoggerView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!kDebugMode) {
      return const SizedBox.shrink();
    }

    final logMessages = ref.watch(loggerProvider);
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
          child: Text(
            "Logs:",
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: Container(
            color: Theme.of(context).colorScheme.surfaceContainerHighest.withAlpha(77),
            child: ListView.builder(
              reverse: true,
              itemCount: logMessages.length,
              itemBuilder: (context, index) {
                final message = logMessages[index];
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 2.0),
                  child: SelectableText(
                    message,
                    style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}