import 'dart:typed_data';

class Recipe {
  final String title;
  final String summary;
  final String category;
  final List<String> ingredients;
  final List<String> matchedIngredients;
  final List<String> steps;
  final int cookTimeMinutes;
  final String actionLabel;
  final String imagePrompt;
  final Uint8List? imageBytes;
  final String? imageMimeType;

  Recipe({
    required this.title,
    required this.summary,
    required this.category,
    required this.ingredients,
    required this.matchedIngredients,
    required this.steps,
    required this.cookTimeMinutes,
    required this.actionLabel,
    required this.imagePrompt,
    this.imageBytes,
    this.imageMimeType,
  });

  factory Recipe.fromJson(Map<String, dynamic> json) {
    return Recipe(
      title: json['title'] ?? '',
      summary: json['summary'] ?? '',
      category: json['category'] ?? 'genel',
      ingredients: List<String>.from(json['ingredients'] ?? const []),
      matchedIngredients: List<String>.from(
        json['matchedIngredients'] ?? json['ingredients'] ?? const [],
      ),
      steps: List<String>.from(json['steps'] ?? const []),
      cookTimeMinutes: json['cookTimeMinutes'] is int
          ? json['cookTimeMinutes']
          : int.tryParse('${json['cookTimeMinutes'] ?? ''}') ?? 20,
      actionLabel: (json['actionLabel'] ?? '').toString().trim().isEmpty
          ? 'PİŞİR'
          : json['actionLabel'].toString().trim().toUpperCase(),
      imagePrompt: json['imagePrompt'] ?? '',
      imageBytes: json['imageBytes'],
      imageMimeType: json['imageMimeType'],
    );
  }

  Recipe copyWith({
    String? title,
    String? summary,
    String? category,
    List<String>? ingredients,
    List<String>? matchedIngredients,
    List<String>? steps,
    int? cookTimeMinutes,
    String? actionLabel,
    String? imagePrompt,
    Uint8List? imageBytes,
    String? imageMimeType,
  }) {
    return Recipe(
      title: title ?? this.title,
      summary: summary ?? this.summary,
      category: category ?? this.category,
      ingredients: ingredients ?? this.ingredients,
      matchedIngredients: matchedIngredients ?? this.matchedIngredients,
      steps: steps ?? this.steps,
      cookTimeMinutes: cookTimeMinutes ?? this.cookTimeMinutes,
      actionLabel: actionLabel ?? this.actionLabel,
      imagePrompt: imagePrompt ?? this.imagePrompt,
      imageBytes: imageBytes ?? this.imageBytes,
      imageMimeType: imageMimeType ?? this.imageMimeType,
    );
  }
}
