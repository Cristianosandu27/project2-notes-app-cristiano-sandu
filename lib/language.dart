import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'translations.dart';

class AppLanguage extends ChangeNotifier {
  AppLanguage({SharedPreferencesAsync? storage})
      : _storage = storage ?? SharedPreferencesAsync();

  static const portuguese = Locale('pt', 'PT');
  static const englishUK = Locale('en', 'GB');
  static const supported = [portuguese, englishUK];
  static const _key = 'interfaceLanguage';
  final SharedPreferencesAsync _storage;
  Locale _locale = portuguese;
  Locale get locale => _locale;
  bool _saving = false;
  bool get saving => _saving;

  Future<void> load() async {
    try {
      final code = await _storage.getString(_key);
      _locale = code == 'en' ? englishUK : portuguese;
    } catch (_) {
      _locale = portuguese;
    }
    notifyListeners();
  }

  Future<bool> select(Locale next) async {
    if (_saving || !supported.contains(next)) return false;
    if (_locale == next) return true;
    _saving = true;
    notifyListeners();
    try {
      await _storage.setString(_key, next.languageCode);
      _locale = next;
      return true;
    } catch (_) {
      return false;
    } finally {
      _saving = false;
      notifyListeners();
    }
  }

  String translate(String source) {
    if (_locale == portuguese) return source;
    const cached = 'A mostrar a última seleção guardada.';
    if (source.endsWith(' $cached')) {
      final reason = source.substring(0, source.length - cached.length - 1);
      return '${english[reason] ?? reason} ${english[cached]}';
    }
    return english[source] ?? source;
  }
}

class LanguageScope extends InheritedNotifier<AppLanguage> {
  const LanguageScope({
    super.key,
    required AppLanguage language,
    required super.child,
  }) : super(notifier: language);
}

extension InterfaceText on BuildContext {
  AppLanguage? get appLanguage =>
      dependOnInheritedWidgetOfExactType<LanguageScope>()?.notifier;

  String tr(String source) => appLanguage?.translate(source) ?? source;
}
