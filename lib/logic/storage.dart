/// Хранение данных только на этом телефоне: один JSON в настройках приложения
/// (на iPhone — NSUserDefaults, на Android — SharedPreferences).
library;

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Куда сохраняется состояние. В тестах — [MemoryStore].
abstract class Store {
  Future<Map<String, dynamic>?> load();
  Future<void> save(Map<String, dynamic> data);
}

class PrefsStore implements Store {
  PrefsStore._(this._prefs);

  static const _key = 'skate_tracker_v1';
  final SharedPreferencesAsync _prefs;

  static PrefsStore create() => PrefsStore._(SharedPreferencesAsync());

  @override
  Future<Map<String, dynamic>?> load() async {
    final raw = await _prefs.getString(_key);
    if (raw == null || raw.isEmpty) return null;
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } on FormatException {
      return null; // повреждённые данные не должны ронять приложение
    }
  }

  @override
  Future<void> save(Map<String, dynamic> data) => _prefs.setString(_key, jsonEncode(data));
}

/// Хранилище в памяти (тесты и веб-просмотр).
class MemoryStore implements Store {
  MemoryStore([this.data]);

  Map<String, dynamic>? data;
  int saves = 0;

  @override
  Future<Map<String, dynamic>?> load() async =>
      data == null ? null : jsonDecode(jsonEncode(data)) as Map<String, dynamic>;

  @override
  Future<void> save(Map<String, dynamic> d) async {
    saves++;
    data = jsonDecode(jsonEncode(d)) as Map<String, dynamic>;
  }
}
