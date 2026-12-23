import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Loaded once in main() and injected with overrideWithValue.
final sharedPrefsProvider = Provider<SharedPreferences>(
  (_) => throw UnimplementedError('sharedPrefsProvider must be overridden in main()'),
);

// ---------------------------------------------------------------------
// Theme mode (System / Light / Dark), remembered on the device
// ---------------------------------------------------------------------
class ThemeModeNotifier extends Notifier<ThemeMode> {
  static const _key = 'theme_mode';

  @override
  ThemeMode build() {
    final v = ref.read(sharedPrefsProvider).getString(_key);
    return ThemeMode.values.firstWhere((m) => m.name == v, orElse: () => ThemeMode.system);
  }

  Future<void> set(ThemeMode mode) async {
    state = mode;
    await ref.read(sharedPrefsProvider).setString(_key, mode.name);
  }
}

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(ThemeModeNotifier.new);

// ---------------------------------------------------------------------
// Simple on/off preferences (in-app alerts, sounds...)
// ---------------------------------------------------------------------
class BoolPref extends FamilyNotifier<bool, String> {
  @override
  bool build(String key) => ref.read(sharedPrefsProvider).getBool(key) ?? true;

  Future<void> set(bool value) async {
    state = value;
    await ref.read(sharedPrefsProvider).setBool(arg, value);
  }
}

final boolPrefProvider = NotifierProvider.family<BoolPref, bool, String>(BoolPref.new);

const prefInAppAlerts = 'pref_in_app_alerts';
const prefEmailDigest = 'pref_email_digest';

// ---------------------------------------------------------------------
// Offline cache: the last good result of each list is saved on the device.
// When the network fails, the saved copy is shown and [offline] turns true.
// ---------------------------------------------------------------------
class LocalCache {
  LocalCache(this._prefs);
  final SharedPreferences _prefs;

  /// True while screens are showing saved (offline) data.
  final offline = ValueNotifier<bool>(false);

  Future<List<Map<String, dynamic>>> rows(
    String key,
    Future<List<Map<String, dynamic>>> Function() fetch,
  ) async {
    final k = 'cache_$key';
    try {
      final fresh = await fetch();
      offline.value = false;
      // Fire and forget: saving must never block the UI.
      _prefs.setString(k, jsonEncode(fresh));
      return fresh;
    } catch (e) {
      final saved = _prefs.getString(k);
      if (saved == null) rethrow;
      offline.value = true;
      return (jsonDecode(saved) as List).cast<Map<String, dynamic>>();
    }
  }

  Future<void> clear() async {
    for (final k in _prefs.getKeys().where((k) => k.startsWith('cache_')).toList()) {
      await _prefs.remove(k);
    }
  }
}

final localCacheProvider = Provider<LocalCache>((ref) => LocalCache(ref.watch(sharedPrefsProvider)));
