import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsProvider extends ChangeNotifier {
  SettingsProvider(String uid, {SharedPreferencesAsync? storage})
      : _previewKey = 'showPreview.$uid',
        _themeKey = 'themeMode.$uid',
        _prefs = storage ?? SharedPreferencesAsync() {
    _load();
  }

  final String _previewKey;
  final String _themeKey;
  final SharedPreferencesAsync _prefs;
  bool _disposed = false;
  bool ready = false;
  bool preview = false;
  ThemeMode themeMode = ThemeMode.system;

  Future<void> _load() async {
    try {
      preview = await _prefs.getBool(_previewKey) ?? true;
    } catch (_) {
      preview = false;
    }
    try {
      themeMode = switch (await _prefs.getString(_themeKey)) {
        'dark' => ThemeMode.dark,
        'light' => ThemeMode.light,
        _ => ThemeMode.system,
      };
    } catch (_) {
      themeMode = ThemeMode.system;
    }
    ready = true;
    if (!_disposed) notifyListeners();
  }

  Future<bool> toggle(bool value) => _save(() async {
    await _prefs.setBool(_previewKey, value);
    preview = value;
  });

  Future<bool> setTheme(ThemeMode mode) => _save(() async {
    await _prefs.setString(_themeKey, mode.name);
    themeMode = mode;
  });

  Future<bool> _save(Future<void> Function() write) async {
    if (!ready || _disposed) return false;
    ready = false;
    notifyListeners();
    try {
      await write();
      return true;
    } catch (_) {
      return false;
    } finally {
      ready = true;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
