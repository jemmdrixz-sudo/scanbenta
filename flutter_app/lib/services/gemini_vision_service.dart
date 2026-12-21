import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

class RecognitionCandidate {
  const RecognitionCandidate({
    required this.name,
    required this.brand,
    required this.size,
    required this.barcode,
  });

  final String name;
  final String brand;
  final String size;
  final String barcode;
}

class GeminiVisionService {
  GeminiVisionService({http.Client? client}) : _client = client ?? http.Client();

  static const apiKey = String.fromEnvironment('GEMINI_API_KEY');
  static const model = 'gemini-2.0-flash';

  final http.Client _client;

  bool get isConfigured => apiKey.isNotEmpty;

  Future<RecognitionCandidate?> identify(File imageFile) async {
    if (!isConfigured) return null;

    final bytes = await imageFile.readAsBytes();
    final extension = imageFile.path.toLowerCase();
    final mimeType = extension.endsWith('.png') ? 'image/png' : 'image/jpeg';
    final uri = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/'
      '$model:generateContent?key=${Uri.encodeQueryComponent(apiKey)}',
    );

    final response = await _client
        .post(
          uri,
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode({
            'contents': [
              {
                'parts': [
                  {
                    'text': 'Identify the single packaged grocery product in the '
                        'center of this photo. Reply only as JSON with string '
                        'keys name, brand, size, barcode. Do not guess a price. '
                        'If a field cannot be read, use an empty string.',
                  },
                  {
                    'inline_data': {
                      'mime_type': mimeType,
                      'data': base64Encode(bytes),
                    },
                  },
                ],
              },
            ],
            'generationConfig': {
              'temperature': 0.1,
              'responseMimeType': 'application/json',
              'maxOutputTokens': 128,
            },
          }),
        )
        .timeout(const Duration(seconds: 20));

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw HttpException('Gemini request failed (${response.statusCode})');
    }

    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    final candidates = decoded['candidates'] as List<dynamic>? ?? [];
    if (candidates.isEmpty) return null;
    final content = candidates.first['content'] as Map<String, dynamic>?;
    final parts = content?['parts'] as List<dynamic>? ?? [];
    final text = parts
        .whereType<Map<String, dynamic>>()
        .map((part) => part['text'] as String? ?? '')
        .firstWhere((value) => value.isNotEmpty, orElse: () => '');
    if (text.isEmpty) return null;

    final start = text.indexOf('{');
    final end = text.lastIndexOf('}');
    if (start < 0 || end <= start) return null;
    final product = jsonDecode(text.substring(start, end + 1))
        as Map<String, dynamic>;
    final name = (product['name'] as String? ?? '').trim();
    if (name.isEmpty) return null;

    return RecognitionCandidate(
      name: name,
      brand: (product['brand'] as String? ?? '').trim(),
      size: (product['size'] as String? ?? '').trim(),
      barcode: (product['barcode'] as String? ?? '').trim(),
    );
  }
}