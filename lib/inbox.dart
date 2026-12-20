import 'package:material_ui/material_ui.dart';

import 'store.dart';
import 'club_art.dart';
import 'conversation.dart';
import 'live_room.dart';

class Inbox extends StatefulWidget {
  final HangoutStore store;
  const Inbox(this.store, {super.key});
  @override
  State<Inbox> createState() => _InboxState();
}

class _InboxState extends State<Inbox> {
  HangoutStore get store => widget.store;
  final search = TextEditingController();
  int tab = 2;
  // Room codes allow entry. Keep shortcuts in memory only.
  final recent = <String, String>{};
  bool get group => tab == 1;

  @override
  void initState() {
    super.initState();
    final code = Uri.base.queryParameters['room'];
    if (code != null && RegExp(r'^[a-fA-F0-9]{10}$').hasMatch(code)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          final value =
              int.tryParse(Uri.base.queryParameters['activity'] ?? '') ?? 0;
          launch(
            invitation: code,
            activity: value >= 0 && value <= 3 ? value : 0,
          );
        }
      });
    }
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  void open(Thread t) {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => Conversation(store, t)));
  }

  Future<bool> edit({bool profile = false}) async {
    final key = GlobalKey<FormState>();
    String value = profile ? store.name : '';
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) {
        void submit() {
          if (key.currentState!.validate()) Navigator.pop(ctx, value.trim());
        }

        return AlertDialog(
          scrollable: true,
          title: Text(
            profile
                ? (store.name.isEmpty
                      ? 'Choose a display name'
                      : 'Edit profile')
                : group
                ? 'New hangout'
                : 'New local chat',
          ),
          content: Form(
            key: key,
            child: TextFormField(
              initialValue: value,
              autofocus: true,
              maxLength: 32,
              decoration: InputDecoration(
                labelText: profile
                    ? 'Display name'
                    : group
                    ? 'Group name'
                    : 'Contact name',
              ),
              onChanged: (v) => value = v,
              onFieldSubmitted: (_) => submit(),
              validator: (v) {
                if (value.trim().isEmpty) return 'Enter a name';
                if (!profile && store.exists(value, group)) {
                  return 'Already exists';
                }
                return null;
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: submit,
              child: Text(
                profile ? (store.name.isEmpty ? 'Continue' : 'Save') : 'Create',
              ),
            ),
          ],
        );
      },
    );
    if (result == null || !mounted) return false;
    if (profile) {
      store.name = result;
      store.save();
    } else {
      search.clear();
      open(store.create(result, group: group));
    }
    return true;
  }

  Future<void> launch({
    String? invitation,
    bool join = false,
    int activity = 0,
  }) async {
    if (store.name.isEmpty && !await edit(profile: true)) return;
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => LiveRoom(
          store.name,
          invitation: invitation,
          join: join,
          activity: activity,
          onEntered: (code, title) {
            if (!mounted) return;
            setState(() {
              recent.remove(code);
              recent[code] = title;
              if (recent.length > 8) recent.remove(recent.keys.first);
            });
          },
        ),
      ),
    );
  }

  Future<void> select(int i) async {
    if (i < 2 && store.name.isEmpty && !await edit(profile: true)) return;
    if (mounted) {
      setState(() {
        tab = i;
        search.clear();
      });
    }
  }

  Widget header(bool small) {
    return Row(
      children: [
        IconButton.filled(
          tooltip: 'Home',
          onPressed: () => select(2),
          style: IconButton.styleFrom(
            backgroundColor: ink,
            foregroundColor: sun,
          ),
          icon: const Icon(Icons.sentiment_very_satisfied_rounded, size: 28),
        ),
        const SizedBox(width: 8),
        const Expanded(
          flex: 3,
          child: Align(
            alignment: Alignment.centerLeft,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                'Hangout',
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  letterSpacing: -1.2,
                  fontSize: 26,
                ),
              ),
            ),
          ),
        ),
        if (!small) ...[
          TextButton.icon(
            onPressed: () => select(2),
            icon: const Icon(Icons.meeting_room_outlined),
            label: const Text('Rooms'),
          ),
          TextButton.icon(
            onPressed: () => select(3),
            icon: const Icon(Icons.chat_bubble_outline),
            label: const Text('Chats'),
          ),
          const Spacer(),
        ],
        IconButton(
          tooltip: 'Toggle theme',
          icon: Icon(
            store.dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
          ),
          onPressed: () {
            store.dark = !store.dark;
            store.save();
          },
        ),
        if (small)
          IconButton(
            tooltip: 'Chats',
            onPressed: () => select(3),
            icon: const Icon(Icons.chat_bubble_outline),
          ),
        if (small ||
            store.name.isEmpty ||
            MediaQuery.sizeOf(context).width < 950)
          IconButton(
            tooltip: 'Edit profile',
            onPressed: () => edit(profile: true),
            icon: const Icon(Icons.account_circle_outlined),
          )
        else
          TextButton.icon(
            onPressed: () => edit(profile: true),
            icon: const Icon(Icons.account_circle_outlined),
            label: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 130),
              child: Text(store.name, overflow: TextOverflow.ellipsis),
            ),
          ),
      ],
    );
  }

  Widget banner(bool small) {
    final info = Padding(
      padding: EdgeInsets.fromLTRB(
        small ? 22 : 44,
        small ? 24 : 42,
        small ? 22 : 0,
        small ? 0 : 42,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                useCloud ? Icons.cloud_outlined : Icons.computer_rounded,
                color: ink,
                size: 17,
              ),
              const SizedBox(width: 8),
              Text(
                useCloud ? 'CLOUD ROOMS' : 'LOCAL ROOMS',
                style: const TextStyle(
                  color: ink,
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                  letterSpacing: 1.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              'Get the gang\ntogether.',
              style: TextStyle(
                color: ink,
                fontWeight: FontWeight.w900,
                fontSize: small ? 48 : 72,
                letterSpacing: small ? -2 : -3.4,
                height: 1,
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Chat, play a round or just hang out.',
            style: TextStyle(
              color: ink,
              fontSize: 17,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 22),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: ink,
                  foregroundColor: paper,
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                ),
                onPressed: () => launch(),
                icon: const Icon(Icons.add),
                label: const Text('Start a room'),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: ink,
                  backgroundColor: paper,
                  side: const BorderSide(color: ink, width: 1.8),
                  minimumSize: const Size(0, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                ),
                onPressed: () => launch(join: true),
                icon: const Icon(Icons.key_rounded),
                label: const Text('Join with code'),
              ),
            ],
          ),
        ],
      ),
    );
    final art = AspectRatio(
      aspectRatio: 1.5,
      child: const CustomPaint(painter: ClubArt()),
    );
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: sun,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: ink, width: 2),
      ),
      child: small
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                info,
                SizedBox(height: 168, child: Center(child: art)),
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(flex: 11, child: info),
                Expanded(
                  flex: 10,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 18),
                    child: art,
                  ),
                ),
              ],
            ),
    );
  }

  Widget gameTile(int i, bool small) {
    final label = ['Tic-tac-toe', 'This or That', 'Word Chain'][i];
    final description = ['Two players', 'Group vote', 'Team challenge'][i];
    final art = SizedBox(
      width: small ? 78 : 118,
      height: small ? 80 : 114,
      child: CustomPaint(painter: ClubArt(i)),
    );
    final title = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: small ? 21 : 24,
            color: ink,
            fontWeight: FontWeight.w900,
            letterSpacing: -.7,
          ),
        ),
        Text(
          description,
          style: const TextStyle(
            color: ink,
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
    const arrow = CircleAvatar(
      radius: 18,
      backgroundColor: ink,
      child: Icon(Icons.north_east_rounded, color: paper, size: 19),
    );
    return Material(
      color: [lilac, mint, coral][i],
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: ink, width: 2),
        borderRadius: BorderRadius.circular(22),
      ),
      child: InkWell(
        onTap: () => launch(activity: i == 2 ? 3 : i),
        hoverColor: Colors.white24,
        child: Padding(
          padding: EdgeInsets.all(small ? 12 : 20),
          child: small
              ? Row(
                  children: [
                    art,
                    const SizedBox(width: 12),
                    Expanded(child: title),
                    arrow,
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [art, const Spacer(), arrow],
                    ),
                    const SizedBox(height: 12),
                    title,
                  ],
                ),
        ),
      ),
    );
  }

  Widget chats() => Scaffold(
    appBar: AppBar(
      leading: BackButton(onPressed: () => select(2)),
      title: const Text('Chats'),
    ),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: mint,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: ink, width: 2),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.forum_rounded, color: ink, size: 32),
                    const SizedBox(height: 12),
                    const Text(
                      'Just here to talk?',
                      style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w900,
                        color: ink,
                      ),
                    ),
                    const Text(
                      'Share a room code with a friend or your whole group. You can add a game later.',
                      style: TextStyle(color: ink, fontSize: 16),
                    ),
                    const SizedBox(height: 18),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        FilledButton(
                          onPressed: () => launch(activity: 2),
                          style: FilledButton.styleFrom(
                            backgroundColor: ink,
                            foregroundColor: paper,
                          ),
                          child: const Text('Start a chat'),
                        ),
                        FilledButton(
                          onPressed: () => launch(join: true, activity: 2),
                          style: FilledButton.styleFrom(
                            backgroundColor: paper,
                            foregroundColor: ink,
                          ),
                          child: const Text('Join with code'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 26),
              const Text(
                'Recent rooms',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
              ),
              const Text(
                'Shortcuts disappear when you close the app. Messages stay in the room.',
              ),
              if (recent.isEmpty)
                const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.history),
                  title: Text('Your rooms will appear here.'),
                ),
              for (final code in recent.keys.toList().reversed)
                ListTile(
                  leading: const Icon(Icons.chat_bubble_outline),
                  title: Text(
                    recent[code]!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: const Text('Rejoin in chat view'),
                  onTap: () => launch(invitation: code, activity: 2),
                  trailing: IconButton(
                    tooltip: 'Remove shortcut',
                    onPressed: () => setState(() => recent.remove(code)),
                    icon: const Icon(Icons.close),
                  ),
                ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.science_outlined),
                title: const Text('Practice chats'),
                subtitle: const Text('Demo conversations on this device only'),
                onTap: () => select(0),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  Widget home() => LayoutBuilder(
    builder: (context, size) {
      final small =
          size.maxWidth < 760 ||
          MediaQuery.textScalerOf(context).scale(14) > 17;
      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          small ? 14 : 36,
          small ? 10 : 18,
          small ? 14 : 36,
          36,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1180),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                header(
                  small || MediaQuery.textScalerOf(context).scale(14) > 17,
                ),
                SizedBox(height: small ? 14 : 24),
                banner(small),
                SizedBox(height: small ? 24 : 32),
                Text(
                  'Pick a game',
                  style: TextStyle(
                    fontSize: small ? 26 : 32,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -1,
                  ),
                ),
                const SizedBox(height: 14),
                if (small)
                  for (int i = 0; i < 3; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: gameTile(i, true),
                    )
                else
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (int i = 0; i < 3; i++) ...[
                        if (i > 0) const SizedBox(width: 18),
                        Expanded(child: gameTile(i, false)),
                      ],
                    ],
                  ),
              ],
            ),
          ),
        ),
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    if (tab == 3) return chats();
    if (tab == 2) return Scaffold(body: SafeArea(child: home()));
    final colors = Theme.of(context).colorScheme;
    final items = store.threads
        .where((t) => t.group == group && t.matches(search.text))
        .toList();
    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: () => select(2)),
        title: const Text('Practice • On this device'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 112),
            children: [
              SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 0, label: Text('Chats')),
                  ButtonSegment(value: 1, label: Text('Hangouts')),
                ],
                selected: {tab},
                onSelectionChanged: (v) => select(v.single),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: search,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: 'Search names and messages',
                  suffixIcon: search.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          onPressed: () => setState(search.clear),
                          icon: const Icon(Icons.close),
                        ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                group ? 'Practice groups' : 'Practice chats',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              if (items.isEmpty)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('No matches. Try another search.'),
                  ),
                ),
              for (final t in items)
                Card(
                  elevation: 0,
                  color: colors.surfaceContainerLow,
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    leading: CircleAvatar(
                      backgroundColor: group
                          ? colors.tertiaryContainer
                          : colors.primaryContainer,
                      foregroundColor: group
                          ? colors.onTertiaryContainer
                          : colors.onPrimaryContainer,
                      child: group
                          ? const Icon(Icons.groups_outlined)
                          : Text(t.title.characters.first.toUpperCase()),
                    ),
                    title: Text(
                      t.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      t.messages.isEmpty
                          ? (t.joined
                                ? 'Start a conversation'
                                : 'Available to join')
                          : t.messages.last['body'] as String,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: t.joined
                        ? const Icon(Icons.chevron_right)
                        : const Text('Join'),
                    onTap: () {
                      if (!t.joined) {
                        t.joined = true;
                        store.save();
                      }
                      open(t);
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => edit(),
        icon: const Icon(Icons.add),
        label: Text(group ? 'New hangout' : 'New chat'),
      ),
    );
  }
}
