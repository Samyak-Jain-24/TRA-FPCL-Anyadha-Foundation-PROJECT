import 'package:flutter/material.dart';
import 'package:tra_fpcl_app/l10n/app_localizations.dart';
import 'package:tra_fpcl_app/services/translation_service.dart';

/// Drop-in replacement for Text that auto-translates literal UI strings
/// when the active app locale is not English.
class TextLocalized extends StatelessWidget {
  const TextLocalized(
    this.data, {
    super.key,
    this.style,
    this.strutStyle,
    this.textAlign,
    this.textDirection,
    this.locale,
    this.softWrap,
    this.overflow,
    this.textScaler,
    this.maxLines,
    this.semanticsLabel,
    this.textWidthBasis,
    this.textHeightBehavior,
    this.selectionColor,
  });

  final String data;
  final TextStyle? style;
  final StrutStyle? strutStyle;
  final TextAlign? textAlign;
  final TextDirection? textDirection;
  final Locale? locale;
  final bool? softWrap;
  final TextOverflow? overflow;
  final TextScaler? textScaler;
  final int? maxLines;
  final String? semanticsLabel;
  final TextWidthBasis? textWidthBasis;
  final TextHeightBehavior? textHeightBehavior;
  final Color? selectionColor;

  static final RegExp _asciiLetters = RegExp(r'[A-Za-z]');

  bool _shouldTranslate(String input, String localeCode) {
    if (localeCode == 'en') return false;

    final trimmed = input.trim();
    if (trimmed.isEmpty) return false;

    // Skip non-linguistic content and IDs/codes.
    if (!_asciiLetters.hasMatch(trimmed)) return false;
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return false;
    }
    if (trimmed.contains('@') || trimmed.startsWith('+')) return false;

    return true;
  }

  Text _buildText(String value) {
    return Text(
      value,
      style: style,
      strutStyle: strutStyle,
      textAlign: textAlign,
      textDirection: textDirection,
      locale: locale,
      softWrap: softWrap,
      overflow: overflow,
      textScaler: textScaler,
      maxLines: maxLines,
      semanticsLabel: semanticsLabel,
      textWidthBasis: textWidthBasis,
      textHeightBehavior: textHeightBehavior,
      selectionColor: selectionColor,
    );
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final languageCode = localizations.locale.languageCode;

    final bundledTranslation = localizations.tryTranslateLiteral(data);
    if (bundledTranslation != null) {
      return _buildText(bundledTranslation);
    }

    if (!_shouldTranslate(data, languageCode)) {
      return _buildText(data);
    }

    final cached =
        TranslationService().getCachedTranslation(data, to: languageCode);
    if (cached != null && cached.isNotEmpty) {
      return _buildText(cached);
    }

    return FutureBuilder<String>(
      future: TranslationService().translateText(data, to: languageCode),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done &&
            !snapshot.hasData) {
          // Preserve layout without briefly showing English text.
          return Opacity(opacity: 0, child: _buildText(data));
        }

        final translated = snapshot.data ?? data;
        return _buildText(translated);
      },
    );
  }
}
