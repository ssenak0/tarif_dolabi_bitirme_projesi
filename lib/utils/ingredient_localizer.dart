class IngredientLocalizer {
  static const Map<String, String> _translations = {
    'apple': 'Elma',
    'banana': 'Muz',
    'beans': 'Fasulye',
    'bread': 'Ekmek',
    'broccoli': 'Brokoli',
    'cabbage': 'Lahana',
    'carrot': 'Havuç',
    'cheese': 'Peynir',
    'chicken': 'Tavuk',
    'corn': 'Mısır',
    'cucumber': 'Salatalık',
    'egg': 'Yumurta',
    'eggs': 'Yumurta',
    'garlic': 'Sarımsak',
    'green_beans': 'Yeşil Fasulye',
    'kiwi': 'Kivi',
    'lemon': 'Limon',
    'lettuce': 'Marul',
    'milk': 'Süt',
    'mushroom': 'Mantar',
    'mushrooms': 'Mantar',
    'onion': 'Soğan',
    'orange': 'Portakal',
    'pepper': 'Biber',
    'potato': 'Patates',
    'strawberry': 'Çilek',
    'sugar': 'Şeker',
    'tomato': 'Domates',
    'tomatoes': 'Domates',
    'yogurt': 'Yoğurt',
  };

  static String localize(String rawLabel) {
    final normalized = rawLabel.trim().toLowerCase().replaceAll(' ', '_');
    if (normalized.isEmpty) return rawLabel;

    final direct = _translations[normalized];
    if (direct != null) return direct;

    final spaced = normalized.replaceAll('_', ' ');
    return spaced
        .split(' ')
        .where((word) => word.isNotEmpty)
        .map(_capitalize)
        .join(' ');
  }

  static List<String> localizeAll(Iterable<String> labels) {
    final seen = <String>{};
    final localized = <String>[];

    for (final label in labels) {
      final value = localize(label);
      if (seen.add(value.toLowerCase())) {
        localized.add(value);
      }
    }
    return localized;
  }

  static String _capitalize(String value) {
    if (value.isEmpty) return value;
    return value[0].toUpperCase() + value.substring(1);
  }
}
