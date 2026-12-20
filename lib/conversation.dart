import 'package:material_ui/material_ui.dart';

import 'store.dart';

class Conversation extends StatefulWidget {
  final HangoutStore store;
  final Thread thread;
  const Conversation(this.store, this.thread, {super.key});
  @override
  State<Conversation> createState() => _ConversationState();
}

class _ConversationState extends State<Conversation> {
  final draft = TextEditingController();
  final scroll = ScrollController();

  @override
  void dispose() {
    draft.dispose();
    scroll.dispose();
    super.dispose();
  }

  void send() {
    if (!widget.store.send(widget.thread, draft.text)) return;
    draft.clear();
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.thread;
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(t.title, overflow: TextOverflow.ellipsis),
        actions: [
          if (t.group)
            TextButton(
              onPressed: () {
                t.joined = false;
                widget.store.save();
                Navigator.pop(context);
              },
              child: const Text('Leave'),
            ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              children: [
                const Text('Local demo • Only visible on this device'),
                Expanded(
                  child: ListenableBuilder(
                    listenable: widget.store,
                    builder: (context, _) => t.messages.isEmpty
                        ? const Center(child: Text('Write the first message'))
                        : ListView.builder(
                            controller: scroll,
                            reverse: true,
                            padding: const EdgeInsets.all(16),
                            itemCount: t.messages.length,
                            itemBuilder: (context, i) {
                              final m = t.messages[t.messages.length - 1 - i];
                              final stamp = m['time'] as int;
                              final mine = stamp != 0;
                              final ink = mine
                                  ? colors.onPrimary
                                  : colors.onSurface;
                              final date = DateTime.fromMillisecondsSinceEpoch(
                                stamp,
                              );
                              return Align(
                                alignment: mine
                                    ? Alignment.centerRight
                                    : Alignment.centerLeft,
                                child: Container(
                                  constraints: BoxConstraints(
                                    maxWidth:
                                        MediaQuery.sizeOf(context).width * .74,
                                  ),
                                  margin: const EdgeInsets.symmetric(
                                    vertical: 4,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: mine
                                        ? colors.primary
                                        : colors.surfaceContainerHigh,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      SelectableText(
                                        m['body'] as String,
                                        style: TextStyle(
                                          color: ink,
                                          fontSize: 16,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        mine
                                            ? '${MaterialLocalizations.of(context).formatShortDate(date)} · ${TimeOfDay.fromDateTime(date).format(context)}'
                                            : 'Sample',
                                        style: TextStyle(
                                          color: ink,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: draft,
                          minLines: 1,
                          maxLines: 3,
                          maxLength: 1000,
                          textCapitalization: TextCapitalization.sentences,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => send(),
                          decoration: const InputDecoration(
                            hintText: 'Write a message',
                            counterText: '',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        tooltip: 'Send',
                        onPressed: send,
                        icon: const Icon(Icons.send_rounded),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
