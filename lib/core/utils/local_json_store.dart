import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Lists of JSON records in [SharedPreferences], used by the offline
/// repositories.
class LocalJsonStore {
  const LocalJsonStore(this._prefs);

  final SharedPreferences _prefs;

  List<T> read<T>(String key, T Function(Map<String, dynamic> map) parser) {
    final String? raw = _prefs.getString(key);
    if (raw == null || raw.isEmpty) {
      return <T>[];
    }
    return (jsonDecode(raw) as List<dynamic>)
        .map((dynamic item) => parser(item as Map<String, dynamic>))
        .toList();
  }

  List<Map<String, dynamic>> readMaps(String key) =>
      read<Map<String, dynamic>>(key, (Map<String, dynamic> m) => m);

  Future<void> write(String key, List<Map<String, dynamic>> items) async {
    await _prefs.setString(key, jsonEncode(items));
  }
}
