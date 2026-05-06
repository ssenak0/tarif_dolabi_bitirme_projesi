import 'package:flutter/material.dart';

class FoodItem {
  final String name;
  final String category;
  final double freshness; // 0.0 - 1.0 arası
  final DateTime addedDate;
  final String? imagePath;

  FoodItem({
    required this.name,
    this.category = "Genel",
    this.freshness = 1.0,
    DateTime? addedDate,
    this.imagePath,
  }) : addedDate = addedDate ?? DateTime.now();

  // Tazelik durumuna göre renk döndüren yardımcı fonksiyon
  Color get statusColor {
    if (freshness > 0.7) return Colors.green;
    if (freshness > 0.3) return Colors.orange;
    return Colors.red;
  }

  // UI'da görünecek durum metni (Tazelik oranına göre)
  String get statusText {
    if (freshness > 0.7) return "TAZE";
    if (freshness > 0.3) return "TÜKETİLMELİ";
    return "KRİTİK";
  }

  String get storageLabel {
    final normalized = name.toLowerCase();

    const produceItems = {
      'elma',
      'muz',
      'çilek',
      'kivi',
      'limon',
      'portakal',
      'domates',
      'salatalık',
      'marul',
      'lahana',
      'havuç',
      'brokoli',
      'mantar',
      'mısır',
      'soğan',
      'yeşil fasulye',
      'biber',
      'patates',
    };

    const dairyItems = {'süt', 'yoğurt', 'peynir', 'yumurta'};
    const pantryItems = {'şeker', 'ekmek', 'sarımsak'};

    if (produceItems.contains(normalized)) return 'Sebze Bölmesi';
    if (dairyItems.contains(normalized)) return 'Soğuk Raf';
    if (pantryItems.contains(normalized)) return 'Kiler';
    return category;
  }
}
