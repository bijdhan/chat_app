import 'package:web/web.dart' as web;

import 'store.dart';

Future<LocalStorage> openStorage() async {
  final storage = web.window.localStorage;
  const key = 'flutter.${HangoutStore.key}';
  return LocalStorage(
    storage.getItem(key),
    (s) async => storage.setItem(key, s),
  );
}
