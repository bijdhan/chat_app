import 'dart:convert';

import 'package:flutter/foundation.dart';

class LocalStorage {
  String? snapshot;
  final Future<void> Function(String value)? write;
  LocalStorage([this.snapshot, this.write]);

  Future<void> save(String value) async {
    await write?.call(value);
    snapshot = value;
  }
}

typedef RecordMap = Map<String, dynamic>;

class Thread {
  final String title;
  final bool group;
  bool joined;
  final List<RecordMap> messages;

  Thread(this.title, {this.group = false, this.joined = true, String? sample})
    : messages = [
        if (sample != null) {'body': sample, 'time': 0},
      ];

  Thread.from(RecordMap data)
    : title = data['title'] as String,
      group = data['group'] as bool,
      joined = data['joined'] as bool,
      messages = List<RecordMap>.from(data['messages'] as List);

  RecordMap toJson() => {
    'title': title,
    'group': group,
    'joined': joined,
    'messages': messages,
  };

  bool matches(String query) {
    final q = query.trim().toLowerCase();
    return title.toLowerCase().contains(q) ||
        messages.any((m) => (m['body'] as String).toLowerCase().contains(q));
  }
}

class HangoutStore extends ChangeNotifier {
  static const key = 'hangout.local.v1';
  final LocalStorage prefs;
  String name = '';
  bool dark = false;
  bool saveFailed = false;
  Future<void> _pending = Future.value();
  List<Thread> threads = [
    Thread('Rahul', sample: 'Football at 6? ⚽'),
    Thread('Anu', sample: 'Found a little café by the beach!'),
    Thread('Arjun', sample: 'Send me that playlist 🎧'),
    Thread('Meera', sample: 'See you on Saturday'),
    Thread('Gaming Squad', group: true, joined: false),
    Thread('Weekend football', group: true, joined: false),
    Thread('Coffee club', group: true, joined: false),
  ];

  HangoutStore(this.prefs) {
    final raw = prefs.snapshot;
    if (raw == null) return;
    final data = jsonDecode(raw) as RecordMap;
    name = data['name'] as String;
    dark = data['dark'] as bool;
    threads = (data['threads'] as List)
        .map((t) => Thread.from(t as RecordMap))
        .toList();
  }

  Future<void> save() {
    final snapshot = jsonEncode({
      'name': name,
      'dark': dark,
      'threads': threads,
    });
    _pending = _pending.then((_) async {
      try {
        await prefs.save(snapshot);
        saveFailed = false;
      } catch (_) {
        saveFailed = true;
      }
      notifyListeners();
    });
    notifyListeners();
    return _pending;
  }

  bool exists(String title, bool group) => threads.any(
    (t) =>
        t.group == group && t.title.toLowerCase() == title.trim().toLowerCase(),
  );

  Thread create(String title, {required bool group}) {
    if (title.trim().isEmpty || exists(title, group)) {
      throw ArgumentError('Enter a unique name');
    }
    final thread = Thread(title.trim(), group: group);
    threads.insert(0, thread);
    save();
    return thread;
  }

  bool send(Thread thread, String body) {
    if (!thread.joined || body.trim().isEmpty) return false;
    thread.messages.add({
      'body': body.trim(),
      'time': DateTime.now().millisecondsSinceEpoch,
    });
    threads.remove(thread);
    threads.insert(0, thread);
    save();
    return true;
  }
}
