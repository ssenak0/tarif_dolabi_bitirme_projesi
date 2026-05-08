import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:tarif_dolabi/models/recipe_model.dart';

class GeminiService {
  final String _apiKey = dotenv.env['GEMINI_API_KEY'] ?? '';
  String? lastErrorMessage;

  Future<List<Recipe>> generateRecipe(
    List<String> ingredients, {
    List<String> criticalIngredients = const [],
  }) async {
    if (_apiKey.isEmpty || ingredients.isEmpty) return [];

    try {
      final criticalText = criticalIngredients.isEmpty
          ? 'Kritik olarak işaretlenmiş ürün yok.'
          : 'Kritik ürünler: ${criticalIngredients.join(", ")}.';

      final prompt =
          '''
Kullanıcının envanterinde şu malzemeler var: ${ingredients.join(", ")}.
$criticalText

Görevin:
- Toplam 10 ile 12 arasında tarif öner.
- Tarifleri şu kategorilere dağıt:
  1. hizli_tarifler: 15 dakika ve altı 2 veya 3 tarif
  2. kritik_tarifler: kritik ürün varsa o ürünleri önceliklendiren 1 veya 2 tarif
  3. sadece_elinde: yalnızca kullanıcının elindeki malzemelerle yapılabilen 2 veya 3 tarif
  4. diyet_tarifler: salata, hafif bowl veya düşük kalorili 2 veya 3 tarif
  5. genel: kullanıcının malzemelerini kullanan ama gerekirse birkaç ek malzeme de isteyen 2 veya 3 tarif
- Tarif isimleri Türkçe olsun.
- Açıklamalar Türkçe olsun ve 1 kısa paragraf şeklinde yazılsın.
- Adımlar kısa, net ve uygulanabilir olsun.
- Her tarif için category alanını şu değerlerden biri olarak ver: hizli_tarifler, kritik_tarifler, sadece_elinde, diyet_tarifler, genel.
- matchedIngredients alanında özellikle kullanıcının envanterindeki malzemelerden gerçekten kullanılanları yaz.
- ingredients alanında tarif için gereken tüm malzemeleri yazabilirsin, ama envanterde olanlara öncelik ver.
- sadece_elinde kategorisindeki tariflerde ingredients alanında envanter dışında hiçbir ürün olmasın.
- hizli_tarifler kategorisindeki tariflerde cookTimeMinutes en fazla 15 olsun.
- kritik_tarifler kategorisinde kritik ürün varsa en az 1 tarif kesin üret. Kritik ürün yoksa bu kategoriyi boş bırakabilirsin.
- diyet_tarifler kategorisindeki tarifler hafif ve mümkünse salata tarzı olsun.
- cookTimeMinutes alanı gerçekçi bir sayı olsun.
- actionLabel yalnızca PİŞİR veya HAZIRLA olsun.
- imagePrompt alanını İngilizce yaz ve yalnızca yemek görseli üretimine uygun kısa ama net bir prompt ver.
- imagePrompt içinde tabak sunumu, ışık, açı ve iştah açıcı görünüm belirt.
- Tarifler birbirinden belirgin şekilde farklı olsun.
- Aynı tarifi küçük isim farklarıyla tekrar etme.
- Çıktıyı yalnızca JSON olarak ver.
''';

      lastErrorMessage = null;
      final responseText = await _generateRecipesJsonWithRetry(prompt);
      if (responseText == null || responseText.trim().isEmpty) {
        lastErrorMessage ??=
            'Tarif servisi şu anda yanıt vermiyor. Birkaç dakika sonra tekrar dene.';
        return [];
      }

      final decodedJson = jsonDecode(responseText) as Map<String, dynamic>;
      final recipesJson = decodedJson['recipes'] as List<dynamic>? ?? [];

      final recipes = recipesJson
          .map((json) => Recipe.fromJson(json as Map<String, dynamic>))
          .toList();

      final enrichedRecipes = await Future.wait(
        recipes.map(_attachRecipeImage),
      );
      return enrichedRecipes;
    } catch (e) {
      lastErrorMessage ??= _friendlyErrorMessage(e);
      debugPrint("❌ Gemini Hatası: $e");
      return [];
    }
  }

  Future<String?> _generateRecipesJsonWithRetry(String prompt) async {
    final textModels = ['gemini-2.5-flash', 'gemini-2.5-flash-lite'];

    for (final modelName in textModels) {
      for (var attempt = 1; attempt <= 3; attempt++) {
        try {
          final textModel = GenerativeModel(
            model: modelName,
            apiKey: _apiKey,
            generationConfig: GenerationConfig(
              responseMimeType: 'application/json',
              responseSchema: Schema.object(
                properties: {
                  'recipes': Schema.array(
                    items: Schema.object(
                      properties: {
                        'title': Schema.string(),
                        'summary': Schema.string(),
                        'category': Schema.string(),
                        'ingredients': Schema.array(items: Schema.string()),
                        'matchedIngredients': Schema.array(
                          items: Schema.string(),
                        ),
                        'steps': Schema.array(items: Schema.string()),
                        'cookTimeMinutes': Schema.integer(),
                        'actionLabel': Schema.string(),
                        'imagePrompt': Schema.string(),
                      },
                      requiredProperties: [
                        'title',
                        'summary',
                        'category',
                        'ingredients',
                        'matchedIngredients',
                        'steps',
                        'cookTimeMinutes',
                        'actionLabel',
                        'imagePrompt',
                      ],
                    ),
                  ),
                },
                requiredProperties: ['recipes'],
              ),
            ),
          );

          final response = await textModel.generateContent([
            Content.text(prompt),
          ]);
          if (response.text != null && response.text!.trim().isNotEmpty) {
            return response.text!;
          }
        } catch (e) {
          debugPrint(
            '🟡 Tarif üretimi başarısız. Model: $modelName, deneme: $attempt, hata: $e',
          );

          if (_isBusyError(e) && attempt < 3) {
            await Future.delayed(Duration(seconds: attempt * 2));
            continue;
          }

          if (!_isBusyError(e)) {
            lastErrorMessage = _friendlyErrorMessage(e);
            break;
          }

          lastErrorMessage =
              'Gemini şu anda yoğun görünüyor. Birkaç saniye bekleyip tekrar deneyebilirsin.';
        }
      }
    }

    return null;
  }

  Future<Recipe> _attachRecipeImage(Recipe recipe) async {
    try {
      final imageResult = await _generateRecipeImage(recipe);
      if (imageResult == null) return recipe;

      return recipe.copyWith(
        imageBytes: imageResult.bytes,
        imageMimeType: imageResult.mimeType,
      );
    } catch (e) {
      debugPrint("🟡 Görsel üretilemedi (${recipe.title}): $e");
      return recipe;
    }
  }

  Future<_GeneratedImage?> _generateRecipeImage(Recipe recipe) async {
    final client = HttpClient();
    try {
      final request = await client.postUrl(
        Uri.parse(
          'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash-image:generateContent',
        ),
      );

      request.headers.set('x-goog-api-key', _apiKey);
      request.headers.contentType = ContentType.json;

      final body = jsonEncode({
        'contents': [
          {
            'parts': [
              {
                'text': recipe.imagePrompt.isNotEmpty
                    ? recipe.imagePrompt
                    : _fallbackImagePrompt(recipe),
              },
            ],
          },
        ],
        'generationConfig': {
          'responseModalities': ['Image'],
          'imageConfig': {'aspectRatio': '16:9'},
        },
      });

      request.write(body);
      final response = await request.close();
      final responseBody = await response.transform(utf8.decoder).join();

      if (response.statusCode < 200 || response.statusCode >= 300) {
        debugPrint(
          '🟡 Görsel API yanıtı başarısız (${response.statusCode}): $responseBody',
        );
        return null;
      }

      final decoded = jsonDecode(responseBody) as Map<String, dynamic>;
      final candidates = decoded['candidates'] as List<dynamic>? ?? [];

      for (final candidate in candidates) {
        final content =
            (candidate as Map<String, dynamic>)['content']
                as Map<String, dynamic>?;
        final parts = content?['parts'] as List<dynamic>? ?? [];

        for (final part in parts) {
          final partMap = part as Map<String, dynamic>;
          final inlineData =
              (partMap['inlineData'] ?? partMap['inline_data'])
                  as Map<String, dynamic>?;

          final data = inlineData?['data'] as String?;
          final mimeType =
              (inlineData?['mimeType'] ?? inlineData?['mime_type']) as String?;

          if (data != null && data.isNotEmpty) {
            return _GeneratedImage(
              bytes: base64Decode(data),
              mimeType: mimeType ?? 'image/png',
            );
          }
        }
      }
    } finally {
      client.close();
    }

    return null;
  }

  String _fallbackImagePrompt(Recipe recipe) {
    return 'A premium food photo of ${recipe.title}, plated beautifully, soft natural lighting, top-down angle, appetizing texture, realistic culinary styling, clean background.';
  }

  bool _isBusyError(Object error) {
    final message = error.toString().toLowerCase();
    return message.contains('503') ||
        message.contains('unavailable') ||
        message.contains('high demand') ||
        message.contains('overloaded');
  }

  String _friendlyErrorMessage(Object error) {
    if (_isBusyError(error)) {
      return 'Gemini sunucusu şu anda yoğun. Lütfen biraz bekleyip tekrar dene.';
    }

    final message = error.toString().toLowerCase();
    if (message.contains('api key') || message.contains('permission')) {
      return 'Gemini API anahtarıyla ilgili bir sorun var. .env dosyasını kontrol et.';
    }

    return 'Tarif oluşturulurken beklenmeyen bir hata oluştu.';
  }
}

class _GeneratedImage {
  final Uint8List bytes;
  final String mimeType;

  _GeneratedImage({required this.bytes, required this.mimeType});
}
