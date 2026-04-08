import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LanguageService extends ChangeNotifier {
  static const _languageKey = 'app_language_code';
  static const Locale _defaultLocale = Locale('en');

  Locale _locale;
  Locale get locale => _locale;

  LanguageService({Locale? initialLocale})
      : _locale = initialLocale ?? _defaultLocale;

  static Future<Locale> loadInitialLocale() async {
    final prefs = await SharedPreferences.getInstance();
    final code = prefs.getString(_languageKey);
    if (code == null || code.isEmpty) return _defaultLocale;
    return Locale(code);
  }

  Future<void> setLanguage(String languageCode) async {
    if (_locale.languageCode == languageCode) return;
    _locale = Locale(languageCode);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_languageKey, languageCode);
    notifyListeners();
  }
}
