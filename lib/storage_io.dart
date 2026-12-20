import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'store.dart';

Future<LocalStorage> openStorage() async {
  final folder = await getApplicationSupportDirectory();
  final file = File('${folder.path}/${HangoutStore.key}.json');
  return LocalStorage(await file.exists() ? await file.readAsString() : null, (
    value,
  ) async {
    final temp = File('${file.path}.tmp');
    await temp.writeAsString(value, flush: true);
    await temp.rename(file.path);
  });
}
