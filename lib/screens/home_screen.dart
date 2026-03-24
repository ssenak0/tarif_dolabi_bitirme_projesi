import 'package:flutter/material.dart';
import 'package:tarif_dolabi/models/food_item.dart';

class HomeScreen extends StatelessWidget {
  final List<FoodItem> items;
  const HomeScreen({super.key, required this.items});

  @override
  Widget build(BuildContext context) {
    // Kritik ürünleri filtrele (Tazeliği %40'ın altındakiler)
    final criticalItems = items.where((item) => item.freshness < 0.4).toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      body: CustomScrollView(
        slivers: [
          // Üst Başlık Alanı
          SliverAppBar(
            expandedHeight: 120.0,
            floating: false,
            pinned: true,
            backgroundColor: Colors.green[800],
            flexibleSpace: const FlexibleSpaceBar(
              title: Text(
                "Hoş Geldin, Sena! 👩‍💻",
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              titlePadding: EdgeInsets.only(left: 20, bottom: 16),
            ),
          ),

          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. Günün Tarifi Kartı (Vizyoner Tasarım)
                  _buildDailyInspirationCard(),
                  const SizedBox(height: 25),

                  // 2. Mutfak Özeti (İstatistikler)
                  _buildKitchenSummary(),
                  const SizedBox(height: 25),

                  // 3. Kritik Ürünler Bölümü
                  const Text(
                    "Önce Bunları Tüket! ⚠️",
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  _buildCriticalList(criticalItems),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDailyInspirationCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.orange.shade300, Colors.orange.shade600],
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.orange.withValues(alpha: 0.3),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.lightbulb_outline, color: Colors.white, size: 30),
          SizedBox(height: 15),
          Text(
            "Günün İlhamı",
            style: TextStyle(color: Colors.white70, fontSize: 14),
          ),
          Text(
            "Sebzeli İtalyan Makarnası",
            style: TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(height: 10),
          Text(
            "Dolabındaki mısır ve mantarları değerlendirmek için harika bir gün!",
            style: TextStyle(color: Colors.white, fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _buildKitchenSummary() {
    return Row(
      children: [
        _summaryBox("Toplam", "${items.length}", Colors.blue),
        const SizedBox(width: 15),
        _summaryBox(
          "Taze",
          "${items.where((e) => e.freshness > 0.7).length}",
          Colors.green,
        ),
        const SizedBox(width: 15),
        _summaryBox(
          "Kritik",
          "${items.where((e) => e.freshness < 0.4).length}",
          Colors.red,
        ),
      ],
    );
  }

  Widget _summaryBox(String title, String value, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            Text(
              title,
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCriticalList(List<FoodItem> criticalItems) {
    if (criticalItems.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.green.shade50,
          borderRadius: BorderRadius.circular(15),
        ),
        child: const Row(
          children: [
            Icon(Icons.check_circle, color: Colors.green),
            SizedBox(width: 10),
            Text(
              "Harika! Hiçbir ürün kritik değil.",
              style: TextStyle(color: Colors.green),
            ),
          ],
        ),
      );
    }
    return Column(
      children: criticalItems
          .map(
            (item) => Card(
              margin: const EdgeInsets.only(bottom: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
              ),
              child: ListTile(
                leading: const Icon(
                  Icons.warning_amber_rounded,
                  color: Colors.red,
                ),
                title: Text(
                  item.name.toUpperCase(),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: const Text("Son 2 gün!"),
                trailing: const Icon(Icons.chevron_right),
              ),
            ),
          )
          .toList(),
    );
  }
}
