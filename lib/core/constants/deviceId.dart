import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

class Deviceid {
  Deviceid(this._prefs);

  static const _key = 'sync_device_id';
  final SharedPreferences _prefs;

  Future<String> getOrCreate() async {
    final existing = _prefs.getString(_key);
    if (existing != null) {
      return existing;
    }

    final generated = _generateUuidV4();
    await _prefs.setString(_key, generated);
    return generated;
  }

  String _generateUuidV4() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));

    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    String hex(int start, int end) => bytes
        .sublist(start, end)
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join();
    return '${hex(0, 4)}-${hex(4, 6)}-${hex(6, 8)}-${hex(8, 10)}-${hex(10, 16)}';
  }
}

