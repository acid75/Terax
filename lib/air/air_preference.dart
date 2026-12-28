import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

class AirPreference {
  AirPreference({Future<Directory> Function()? directory})
    : _directory = directory ?? getApplicationSupportDirectory;
  final Future<Directory> Function() _directory;
  Future<void> _writes = Future<void>.value();
  Future<File> _file() async =>
      File(p.join((await _directory()).path, 'gesture_preference.json'));
  Future<bool> load() async {
    try {
      final f = await _file();
      if (!await f.exists() || await f.length() > 512) return false;
      return jsonDecode(await f.readAsString())['enabled'] == true;
    } catch (_) {
      return false;
    }
  }

  Future<void> save(bool enabled) => _writes = _writes.then((_) async {
    try {
      final file = await _file();
      await file.parent.create(recursive: true);
      await file.writeAsString(jsonEncode({'enabled': enabled}), flush: true);
    } catch (_) {
      /* Preference failure never blocks a transfer. */
    }
  });
}
