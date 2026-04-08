import 'package:translator/translator.dart';

/// Google Translate wrapper with in-memory caching.
class TranslationService {
  static final TranslationService _instance = TranslationService._();
  TranslationService._();
  factory TranslationService() => _instance;

  final _translator = GoogleTranslator();
  final Map<String, String> _cache = {};

  String? getCachedTranslation(
    String input, {
    String to = 'te',
  }) {
    final text = input.trim();
    if (text.isEmpty) return input;
    return _cache['$to::$text'];
  }

  Future<String> translateText(
    String input, {
    String to = 'te',
  }) async {
    final text = input.trim();
    if (text.isEmpty) return input;

    final key = '$to::$text';
    if (_cache.containsKey(key)) {
      return _cache[key]!;
    }

    try {
      final translated = await _translator.translate(text, to: to);
      final result = translated.text.trim().isEmpty ? input : translated.text;
      _cache[key] = result;
      return result;
    } catch (_) {
      return input;
    }
  }
}
