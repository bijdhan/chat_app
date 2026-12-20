import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import 'word_chain.dart';
import 'club_art.dart';

const configuredServer = String.fromEnvironment('ROOM_SERVER');
const projectUrl = String.fromEnvironment('SUPABASE_URL');
const publishableKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
final useCloud =
    configuredServer.isEmpty &&
    RegExp(r'^https://[a-z0-9]+\.supabase\.co$').hasMatch(projectUrl) &&
    publishableKey.startsWith('sb_publishable_');
final localServer = configuredServer.isNotEmpty
    ? configuredServer
    : (Uri.base.isScheme('http') || Uri.base.isScheme('https'))
    ? Uri.base.origin
    : 'http://127.0.0.1:8787';
final endpoint = Uri.parse(
  useCloud ? '$projectUrl/rest/v1/rpc/hangout_play' : '$localServer/room',
);
final roomHeaders = {
  'Content-Type': 'application/json',
  if (useCloud) 'apikey': publishableKey,
};
String roomBody(Map<String, dynamic> data) =>
    jsonEncode(useCloud ? {'payload': data} : data);

class LiveRoom extends StatefulWidget {
  final String name;
  final http.Client Function()? clientFactory;
  final String? invitation;
  final bool join;
  final int activity;
  final void Function(String code, String title)? onEntered;
  const LiveRoom(
    this.name, {
    this.onEntered,
    this.join = false,
    this.activity = 0,
    super.key,
    this.clientFactory,
    this.invitation,
  });
  @override
  State<LiveRoom> createState() => _LiveRoomState();
}

class _LiveRoomState extends State<LiveRoom> {
  late final client = widget.clientFactory?.call() ?? http.Client();
  final entry = TextEditingController();
  final draft = TextEditingController();
  final wordDraft = TextEditingController();
  final chat = ScrollController();
  Timer? timer;
  Map<String, dynamic>? room;
  String? error;
  bool create = true, busy = false, watching = true, syncing = false;
  int version = 0;
  bool voting = false;
  bool chaining = false;
  @override
  void initState() {
    super.initState();
    create = !widget.join;
    watching = widget.activity != 2;
    voting = widget.activity == 1;
    chaining = widget.activity == 3;
    final code = widget.invitation?.toUpperCase() ?? '';
    if (RegExp(r'^[0-9A-F]{10}$').hasMatch(code)) {
      create = false;
      entry.text = code;
    }
  }

  Future<void> request(
    String action, [
    Map<String, dynamic> data = const {},
  ]) async {
    final polling = action == 'sync';
    if (busy || (polling && syncing)) return;
    if (polling) syncing = true;
    if (!polling) setState(() => busy = true);
    final ticket = ++version;
    final sent = draft.text;
    try {
      final response = await client
          .post(
            endpoint,
            headers: roomHeaders,
            body: roomBody({
              'action': action,
              'name': widget.name,
              'code': room?['code'],
              'token': room?['token'],
              ...data,
            }),
          )
          .timeout(const Duration(seconds: 5));
      if (!mounted || ticket != version) return;
      if (response.statusCode >= 400 && useCloud) {
        setState(
          () => error =
              'Room request failed (${response.statusCode}). Please retry.',
        );
        return;
      }
      final result =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      if (result['expired'] == true) {
        timer?.cancel();
        timer = null;
        setState(() {
          entry.text = room?['code'] as String? ?? '';
          room = null;
          create = false;
          draft.clear();
          wordDraft.clear();
          error = 'Session expired. Tap Join room to reconnect.';
        });
        return;
      }
      if (result['error'] != null) {
        if (polling || room == null) {
          setState(() => error = result['error'] as String);
        } else {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(result['error'] as String)));
        }
        return;
      }
      if (action == 'leave') {
        timer?.cancel();
        room = null;
        Navigator.pop(context);
        return;
      }
      if (action == 'word' || action == 'restart_chain') wordDraft.clear();
      if (action == 'say' && sent == draft.text) {
        draft.clear();
        if (chat.hasClients) chat.jumpTo(0);
      }
      if (room == null && (action == 'create' || action == 'join')) {
        widget.onEntered?.call(
          result['code'] as String,
          result['title'] as String,
        );
      }
      timer ??= Timer.periodic(
        const Duration(seconds: 1),
        (_) => request('sync'),
      );
      setState(() {
        room = result;
        error = null;
      });
    } catch (_) {
      if (mounted && ticket == version) {
        setState(
          () =>
              error = 'Cannot reach Hangout. Check your connection and retry.',
        );
      }
    } finally {
      if (polling) syncing = false;
      if (mounted && ticket == version && !polling) {
        setState(() => busy = false);
      }
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    final current = room;
    if (current != null) {
      unawaited(leaveQuietly(current));
    }
    client.close();
    entry.dispose();
    draft.dispose();
    wordDraft.dispose();
    chat.dispose();
    super.dispose();
  }

  Future<void> leaveQuietly(Map<String, dynamic> current) async {
    try {
      await http
          .post(
            endpoint,
            headers: roomHeaders,
            body: roomBody({
              'action': 'leave',
              'code': current['code'],
              'token': current['token'],
            }),
          )
          .timeout(const Duration(seconds: 3));
    } catch (_) {
      // The server also expires disconnected guests.
    }
  }

  void connect() {
    final value = entry.text.trim();
    if (busy || value.isEmpty) return;
    if (create) {
      request('create', {'title': value});
      return;
    }
    if (!RegExp(r'^[A-Fa-f0-9]{10}$').hasMatch(value)) {
      setState(
        () => error = 'Enter the 10 letters and numbers from the room code.',
      );
      return;
    }
    request('join', {'code': value.toUpperCase()});
  }

  Widget lobby() => ListView(
    padding: const EdgeInsets.all(24),
    children: [
      if (!watching)
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: sun,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: ink, width: 2),
          ),
          child: const Row(
            children: [
              Icon(Icons.forum_rounded, color: ink, size: 36),
              SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Room chat',
                      style: TextStyle(
                        color: ink,
                        fontWeight: FontWeight.w900,
                        fontSize: 25,
                      ),
                    ),
                    Text(
                      'Start with a conversation. Pick a game whenever you like.',
                      style: TextStyle(color: ink),
                    ),
                  ],
                ),
              ),
            ],
          ),
        )
      else
        Container(
          decoration: BoxDecoration(
            color:
                const [lilac, mint, coral][chaining
                    ? 2
                    : voting
                    ? 1
                    : 0],
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: ink, width: 2),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'OPENING ACTIVITY',
                      style: TextStyle(
                        color: ink,
                        fontSize: 11,
                        letterSpacing: 1.2,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      chaining
                          ? 'Word Chain'
                          : voting
                          ? 'This or That'
                          : 'Tic-tac-toe',
                      style: const TextStyle(
                        fontSize: 24,
                        color: ink,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const Text(
                      'Switch anytime in the room.',
                      style: TextStyle(color: ink),
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: 84,
                height: 90,
                child: CustomPaint(
                  painter: ClubArt(
                    chaining
                        ? 2
                        : voting
                        ? 1
                        : 0,
                  ),
                ),
              ),
            ],
          ),
        ),
      const SizedBox(height: 12),
      Row(
        children: [
          Icon(useCloud ? Icons.cloud_outlined : Icons.computer, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              useCloud ? 'Supabase rooms' : 'Local test rooms',
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
      Text(
        'Joining as ${widget.name}. Anyone with the room code can see recent messages. Use test data only.',
      ),
      const SizedBox(height: 24),
      SegmentedButton<bool>(
        segments: const [
          ButtonSegment(value: true, label: Text('Create')),
          ButtonSegment(value: false, label: Text('Join')),
        ],
        selected: {create},
        onSelectionChanged: busy
            ? null
            : (v) => setState(() {
                create = v.single;
                entry.clear();
                error = null;
              }),
      ),
      const SizedBox(height: 20),
      TextField(
        controller: entry,
        enabled: !busy,
        maxLength: create ? 40 : 10,
        textCapitalization: create
            ? TextCapitalization.words
            : TextCapitalization.characters,
        decoration: InputDecoration(
          labelText: create ? 'Room name' : '10-character code',
        ),
        onChanged: (_) => setState(() {}),
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => connect(),
      ),
      FilledButton(
        onPressed: busy || entry.text.trim().isEmpty ? null : connect,
        child: Text(
          busy
              ? 'Connecting…'
              : create
              ? 'Create room'
              : 'Join room',
        ),
      ),
    ],
  );

  Widget game(Map<String, dynamic> r) {
    final seats = r['seats'] as List;
    final cells = r['board'] as List;
    final me = seats.indexOf(widget.name);
    final turn = r['turn'] == 'X' ? 0 : 1;
    final result = r['result'];
    final ready = !seats.contains(null);
    final canMove = ready && result == '' && me == turn && !busy;
    final colors = Theme.of(context).colorScheme;
    final status = !ready
        ? 'Waiting for players'
        : result == 'draw'
        ? 'Draw!'
        : result != ''
        ? '${seats[result == 'X' ? 0 : 1]} wins!'
        : me == turn
        ? 'Your turn'
        : '${seats[turn]} to play';
    return SingleChildScrollView(
      child: Column(
        children: [
          Text(
            'X  ${seats[0] ?? 'Open'}     •     O  ${seats[1] ?? 'Open'}',
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 6),
          Text(status, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          SizedBox.square(
            dimension: 192,
            child: GridView.count(
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 3,
              mainAxisSpacing: 5,
              crossAxisSpacing: 5,
              padding: EdgeInsets.zero,
              children: List.generate(
                9,
                (i) => Material(
                  color: cells[i] == 'X'
                      ? colors.primaryContainer
                      : cells[i] == 'O'
                      ? colors.tertiaryContainer
                      : colors.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(16),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: canMove && cells[i] == ''
                        ? () => request('move', {'index': i})
                        : null,
                    child: Center(
                      child: Text(
                        cells[i] as String,
                        semanticsLabel: 'Square ${i + 1} ${cells[i]}',
                        style: TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.w900,
                          color: cells[i] == 'X'
                              ? colors.onPrimaryContainer
                              : colors.onTertiaryContainer,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Wrap(
            alignment: WrapAlignment.center,
            children: [
              if (me < 0 && !ready)
                FilledButton.tonal(
                  onPressed: busy ? null : () => request('sit'),
                  child: const Text('Take a seat'),
                ),
              if (me < 0 && ready)
                const Padding(
                  padding: EdgeInsets.all(10),
                  child: Text('Watching this round'),
                ),
              if (me >= 0 && result != '')
                FilledButton.tonal(
                  onPressed: busy ? null : () => request('again'),
                  child: const Text('Rematch'),
                ),
              if (me >= 0)
                TextButton(
                  onPressed: busy ? null : () => request('stand'),
                  child: const Text('Give up seat'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget poll(Map<String, dynamic> r) {
    final counts = List<int>.from(r['counts'] as List);
    final total = counts[0] + counts[1];
    final canSkip =
        r['vote'] != null && (total >= 2 || r['people'].length == 1);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          Text(
            'Which would you pick?',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < 2; i++)
            Card(
              color: r['vote'] == i
                  ? Theme.of(context).colorScheme.primaryContainer
                  : null,
              child: ListTile(
                title: Text(r['choices'][i] as String),
                subtitle: LinearProgressIndicator(
                  value: total == 0 ? 0.0 : counts[i] / total,
                ),
                leading: Icon(
                  r['vote'] == i ? Icons.check_circle : Icons.circle_outlined,
                ),
                trailing: Text('${counts[i]}'),
                onTap: busy
                    ? null
                    : () => request('vote', {'round': r['round'], 'index': i}),
              ),
            ),
          TextButton(
            onPressed: canSkip && !busy
                ? () => request('next', {'round': r['round']})
                : null,
            child: const Text('Next question'),
          ),
          if (!canSkip && total == 1) const Text('Waiting for another vote'),
        ],
      ),
    );
  }

  Widget inside(Map<String, dynamic> r) {
    final messages = r['messages'] as List;
    final people = r['people'] as List;
    final colors = Theme.of(context).colorScheme;
    final controls = Wrap(
      alignment: WrapAlignment.center,
      children: [
        TextButton.icon(
          icon: const Icon(Icons.copy, size: 16),
          label: Text(r['code'] as String),
          onPressed: () async {
            try {
              await Clipboard.setData(ClipboardData(text: r['code'] as String));
            } catch (_) {
              if (mounted) {
                showDialog<void>(
                  context: context,
                  builder: (_) => AlertDialog(
                    title: const Text('Room code'),
                    content: SelectableText(r['code'] as String),
                  ),
                );
              }
              return;
            }
            if (mounted) {
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(const SnackBar(content: Text('Room code copied')));
            }
          },
        ),
        TextButton.icon(
          icon: const Icon(Icons.people_outline),
          label: Text('${people.length} here'),
          onPressed: () => showDialog<void>(
            context: context,
            builder: (_) => AlertDialog(
              title: const Text('In the room'),
              scrollable: true,
              content: Text(people.join('\n')),
            ),
          ),
        ),
        if (Uri.base.isScheme('https') || Uri.base.isScheme('http'))
          IconButton(
            tooltip: 'Copy invite link',
            icon: const Icon(Icons.link),
            onPressed: () async {
              final mode = !watching
                  ? 2
                  : chaining
                  ? 3
                  : voting
                  ? 1
                  : 0;
              final link = Uri.base
                  .replace(
                    queryParameters: {
                      'room': r['code'] as String,
                      'activity': '$mode',
                    },
                    fragment: '',
                  )
                  .toString();
              try {
                await Clipboard.setData(ClipboardData(text: link));
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Invite link copied')),
                  );
                }
              } catch (_) {
                if (mounted) {
                  showDialog<void>(
                    context: context,
                    builder: (_) => AlertDialog(
                      title: const Text('Invite link'),
                      content: SelectableText(link),
                    ),
                  );
                }
              }
            },
          ),
        PopupMenuButton<int>(
          tooltip: 'Choose activity',
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.sports_esports_outlined),
                const SizedBox(width: 6),
                Text(
                  !watching
                      ? 'Chat only'
                      : chaining
                      ? 'Word Chain'
                      : voting
                      ? 'This or That'
                      : 'Tic-tac-toe',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const Icon(Icons.expand_more),
              ],
            ),
          ),
          onSelected: (value) => setState(() {
            voting = value == 1;
            chaining = value == 3;
            watching = value != 2;
            FocusScope.of(context).unfocus();
          }),
          itemBuilder: (_) => const [
            PopupMenuItem(value: 0, child: Text('Tic-tac-toe')),
            PopupMenuItem(value: 1, child: Text('This or That')),
            PopupMenuItem(value: 3, child: Text('Word Chain')),
            PopupMenuItem(value: 2, child: Text('Chat only')),
          ],
        ),
      ],
    );
    final conversation = Column(
      children: [
        Expanded(
          child: messages.isEmpty
              ? const Center(child: Text('Send the first message'))
              : ListView.builder(
                  controller: chat,
                  reverse: true,
                  itemCount: messages.length,
                  itemBuilder: (context, i) {
                    final m = messages[i];
                    final mine = m['name'] == widget.name;
                    return Align(
                      alignment: mine
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.symmetric(
                          vertical: 3,
                          horizontal: 14,
                        ),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          color: mine
                              ? colors.primaryContainer
                              : colors.surfaceContainerHigh,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              m['name'] as String,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(m['body'] as String),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
        Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: draft,
                  maxLength: 500,
                  decoration: const InputDecoration(
                    hintText: 'Message the room',
                    counterText: '',
                  ),
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => send(),
                ),
              ),
              IconButton.filled(
                tooltip: 'Send',
                onPressed: busy ? null : send,
                icon: const Icon(Icons.send),
              ),
            ],
          ),
        ),
      ],
    );
    return LayoutBuilder(
      builder: (context, size) {
        final wide = size.maxWidth >= 840 && size.maxHeight >= 480;
        final activity = chaining
            ? WordChain(
                room: r,
                name: widget.name,
                draft: wordDraft,
                busy: busy,
                submit: () {
                  if (busy) return;
                  if (wordDraft.text.length < 2) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Enter at least two letters.'),
                      ),
                    );
                    return;
                  }
                  request('word', {
                    'word': wordDraft.text,
                    'revision': r['revision'],
                  });
                },
                restart: () =>
                    request('restart_chain', {'revision': r['revision']}),
              )
            : voting
            ? poll(r)
            : game(r);
        if (wide) {
          return Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              children: [
                controls,
                const SizedBox(height: 10),
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (watching)
                        Expanded(
                          flex: 6,
                          child: Container(
                            padding: const EdgeInsets.all(22),
                            decoration: BoxDecoration(
                              color: colors.surfaceContainerLow,
                              borderRadius: BorderRadius.circular(28),
                            ),
                            child: Column(
                              children: [
                                Text(
                                  chaining
                                      ? 'Team challenge'
                                      : voting
                                      ? 'This or That'
                                      : 'Tic-tac-toe',
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineSmall,
                                ),
                                const SizedBox(height: 16),
                                Expanded(child: Center(child: activity)),
                              ],
                            ),
                          ),
                        ),
                      if (watching) const SizedBox(width: 18),
                      Expanded(
                        flex: 5,
                        child: Container(
                          decoration: BoxDecoration(
                            border: Border.all(color: colors.outlineVariant),
                            borderRadius: BorderRadius.circular(28),
                          ),
                          child: Column(
                            children: [
                              const ListTile(
                                leading: Icon(Icons.forum_outlined),
                                title: Text('Room chat'),
                              ),
                              const Divider(height: 1),
                              Expanded(child: conversation),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }
        return Column(
          children: [
            controls,
            if (watching &&
                (size.maxHeight > 370 || (chaining && size.maxHeight > 290)))
              SizedBox(
                height: (size.maxHeight - 246)
                    .clamp(chaining ? 140 : 124, 320)
                    .toDouble(),
                child: activity,
              ),
            const Divider(),
            Expanded(child: conversation),
          ],
        );
      },
    );
  }

  void send() {
    if (draft.text.trim().isNotEmpty) {
      request('say', {'body': draft.text.trim()});
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(room?['title'] as String? ?? 'Live rooms'),
      actions: [
        if (room != null)
          TextButton(
            onPressed: busy ? null : () => request('leave'),
            child: const Text('Leave'),
          ),
      ],
    ),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: room == null ? 620 : 1360),
          child: Column(
            children: [
              if (error != null)
                Text(
                  error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              Expanded(child: room == null ? lobby() : inside(room!)),
            ],
          ),
        ),
      ),
    ),
  );
}
