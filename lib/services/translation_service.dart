// services/translation_service.dart
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';

class TranslationService {
  static const String _apiKey = 'AIzaSyDW9ZjYVNkQYB_65siZ1ZEg8TOELaroPYE';
  static const String _baseUrl =
      'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.0-flash-lite:generateContent';

  static const Map<String, String> languages = {
    'zu': 'Zulu',
    'xh': 'Xhosa',
    'af': 'Afrikaans',
    'sp': 'Sepedi',
    'en': 'English',
  };

  static final Map<String, Map<String, String>> _translationCache = {};

  static Future<String> translateText(String text, String targetLanguage) async {
    try {
      final cacheKey = '${text.hashCode}_$targetLanguage';
      if (_translationCache.containsKey(cacheKey)) {
        return _translationCache[cacheKey]![targetLanguage] ?? text;
      }

      final prompt = '''
Translate the following text to ${languages[targetLanguage] ?? targetLanguage}.
Only return the translated text without any additional explanation or formatting.
Preserve any hashtags (#), mentions (@), emojis, and line breaks exactly as they appear.

Text to translate:
$text

Translation:''';

      final response = await http.post(
        Uri.parse('$_baseUrl?key=$_apiKey'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'contents': [
            {
              'parts': [
                {'text': prompt}
              ]
            }
          ],
          'generationConfig': {
            'temperature': 0.3,
            'maxOutputTokens': 1000,
          }
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final translatedText =
            data['candidates'][0]['content']['parts'][0]['text'].toString().trim();

        _translationCache[cacheKey] = {targetLanguage: translatedText};
        return translatedText;
      } else {
        throw Exception('Translation failed: ${response.statusCode}');
      }
    } catch (e) {
      rethrow;
    }
  }

  static void showTranslationDialog(
    BuildContext context, {
    required String text,
    required Function(String translatedText, String languageName) onTranslated,
  }) {
    showDialog(
      context: context,
      barrierColor: Colors.black26,
      builder: (context) => Center(
        child: Material(
          color: Colors.transparent,
          child: CompactTranslationMenu(
            text: text,
            onTranslated: onTranslated,
          ),
        ),
      ),
    );
  }

  static void clearCache() {
    _translationCache.clear();
  }
}

class CompactTranslationMenu extends StatefulWidget {
  final String text;
  final Function(String translatedText, String languageName) onTranslated;

  const CompactTranslationMenu({
    Key? key,
    required this.text,
    required this.onTranslated,
  }) : super(key: key);

  @override
  State<CompactTranslationMenu> createState() => _CompactTranslationMenuState();
}

class _CompactTranslationMenuState extends State<CompactTranslationMenu> {
  bool _isTranslating = false;
  String? _error;

  Future<void> _translate(String langCode, String langName) async {
    setState(() {
      _isTranslating = true;
      _error = null;
    });

    try {
      final translatedText =
          await TranslationService.translateText(widget.text, langCode);
      if (mounted) {
        Navigator.pop(context);
        widget.onTranslated(translatedText, langName);
      }
    } catch (e) {
      setState(() {
        _error = 'Translation failed';
        _isTranslating = false;
      });
      Future.delayed(const Duration(seconds: 3), () {
        if (mounted) setState(() => _error = null);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      width: 220,
      constraints: const BoxConstraints(maxHeight: 350),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: theme.cardColor,
        border: Border.all(color: isDark ? Colors.grey.shade700 : Colors.grey.shade400, width: 1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(Icons.translate, color: theme.colorScheme.primary, size: 18),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Translate to',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: theme.textTheme.bodyMedium?.color,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),

          if (_error != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              margin: const EdgeInsets.symmetric(vertical: 4),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.red.shade300),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Row(
                children: [
                  Icon(Icons.error_outline, color: Colors.red.shade700, size: 16),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      _error!,
                      style: TextStyle(color: Colors.red.shade700, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),

          if (_isTranslating)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Column(
                children: [
                  SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Translating...',
                    style: TextStyle(fontSize: 12, color: theme.textTheme.bodySmall?.color),
                  ),
                ],
              ),
            )
          else
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: TranslationService.languages.entries
                      .map((entry) => _buildLanguageOption(entry.value))
                      .toList(),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildLanguageOption(String langName) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return InkWell(
      onTap: () {
        final code = TranslationService.languages.entries
            .firstWhere((e) => e.value == langName)
            .key;
        _translate(code, langName);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        child: Row(
          children: [
            Expanded(
              child: Text(
                langName,
                style: TextStyle(fontSize: 13, color: theme.textTheme.bodyMedium?.color),
              ),
            ),
            Icon(Icons.arrow_forward_ios, size: 12, color: isDark ? Colors.grey.shade500 : Colors.grey.shade600),
          ],
        ),
      ),
    );
  }
}
