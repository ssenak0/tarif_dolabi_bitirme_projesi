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
}
