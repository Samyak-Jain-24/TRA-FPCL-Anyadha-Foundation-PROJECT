import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:tra_fpcl_app/services/language_service.dart';
import 'package:tra_fpcl_app/widgets/text_localized.dart';

Future<void> showLanguagePickerSheet(BuildContext context) async {
  final languageService = context.read<LanguageService>();
  final currentCode = languageService.locale.languageCode;

  await showModalBottomSheet(
    context: context,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (sheetCtx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 8),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey[300],
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 8),
          const ListTile(
            leading: Icon(Icons.language_outlined),
            title: TextLocalized(
              'Language',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.translate),
            title: const TextLocalized('English'),
            trailing: currentCode == 'en'
                ? const Icon(Icons.check, color: Color(0xFF16A34A))
                : null,
            onTap: () async {
              await languageService.setLanguage('en');
              if (sheetCtx.mounted) Navigator.pop(sheetCtx);
            },
          ),
          ListTile(
            leading: const Icon(Icons.translate),
            title: const TextLocalized('తెలుగు'),
            trailing: currentCode == 'te'
                ? const Icon(Icons.check, color: Color(0xFF16A34A))
                : null,
            onTap: () async {
              await languageService.setLanguage('te');
              if (sheetCtx.mounted) Navigator.pop(sheetCtx);
            },
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}
