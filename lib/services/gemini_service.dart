import 'dart:convert';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:tarif_dolabi/models/recipe_model.dart';

class GeminiService {
  final String _apiKey = dotenv.env['GEMINI_API_KEY'] ?? '';

  Future<List<Recipe>> generateRecipe(List<String> ingredients) async {
    if (_apiKey.isEmpty) return [];

    try {
      // HATA ÇÖZÜMÜ: v1 sürümünü zorunlu kılıyoruz veya varsayılan yapılandırmayı kullanıyoruz
      final model = GenerativeModel(
        model: 'gemini-2.5-flash', // Model adının doğruluğundan emin ol
        apiKey: _apiKey,
        generationConfig: GenerationConfig(
          responseMimeType: 'application/json', // SWIFT'teki JSON zorunluluğu
          responseSchema: Schema.object(
            properties: {
              'recipes': Schema.array(
                items: Schema.object(
                  properties: {
                    'title': Schema.string(),
                    'ingredients': Schema.array(items: Schema.string()),
                    'steps': Schema.array(items: Schema.string()),
                  },
                  requiredProperties: ['title', 'ingredients', 'steps'],
                ),
              ),
            },
            requiredProperties: ['recipes'],
          ),
        ),
      );

      final prompt =
          "Elimde şu malzemeler var: ${ingredients.join(", ")}. Bana 2 farklı yemek tarifi üret.";

      final content = [Content.text(prompt)];
      final response = await model.generateContent(content);

      if (response.text != null) {
        final Map<String, dynamic> decodedJson = jsonDecode(response.text!);
        final List<dynamic> recipesJson = decodedJson['recipes'];
        return recipesJson.map((json) => Recipe.fromJson(json)).toList();
      }
      return [];
    } catch (e) {
      print("❌ Gemini Hatası: $e");
      return [];
    }
  }
}
