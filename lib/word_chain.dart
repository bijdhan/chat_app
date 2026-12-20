import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

class WordChain extends StatelessWidget {
  final Map<String, dynamic> room;
  final String name;
  final TextEditingController draft;
  final bool busy;
  final VoidCallback submit;
  final VoidCallback restart;

  const WordChain({
    super.key,
    required this.room,
    required this.name,
    required this.draft,
    required this.busy,
    required this.submit,
    required this.restart,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final turns = room['chain'] as List? ?? const [];
    final finished = turns.length >= 10;
    final last = turns.isEmpty ? null : turns.last;
    final waiting =
        last != null &&
        (last['name'] as String).toLowerCase() == name.toLowerCase();
    final solo = room['people'].length == 1;
    final next = last == null
        ? ''
        : (last['word'] as String)
              .substring(last['word'].length - 1)
              .toUpperCase();
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.link_rounded, color: colors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  finished ? 'Chain complete!' : 'Word Chain',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              Text('${turns.length} / 10'),
            ],
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: turns.length / 10,
            minHeight: 6,
            borderRadius: BorderRadius.circular(10),
          ),
          const SizedBox(height: 14),
          if (last == null)
            const Text(
              'Build a chain of 10 words together. Take turns starting with the last letter. No repeats.',
            ),
          if (last != null)
            Text(
              '${last['name']} played ${last['word']}',
              style: theme.textTheme.titleLarge,
            ),
          const SizedBox(height: 10),
          if (!finished && waiting)
            Text(
              solo
                  ? 'Invite a friend to continue with $next.'
                  : 'A friend plays next with $next.',
            ),
          if (!finished && !waiting)
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: draft,
                    enabled: !busy,
                    textInputAction: TextInputAction.done,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp('[a-zA-Z]')),
                      LengthLimitingTextInputFormatter(24),
                    ],
                    decoration: InputDecoration(
                      labelText: last == null
                          ? 'First word'
                          : 'Start with $next',
                    ),
                    onSubmitted: (_) => submit(),
                  ),
                ),
                const SizedBox(width: 6),
                IconButton.filled(
                  tooltip: 'Play word',
                  onPressed: busy ? null : submit,
                  icon: const Icon(Icons.arrow_forward),
                ),
              ],
            ),
          if (finished || (waiting && solo))
            TextButton.icon(
              onPressed: busy ? null : restart,
              icon: const Icon(Icons.refresh),
              label: const Text('New chain'),
            ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final t in turns)
                Tooltip(
                  message: t['name'] as String,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: colors.secondaryContainer,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      t['word'] as String,
                      style: TextStyle(color: colors.onSecondaryContainer),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
