import 'package:flutter/material.dart';
import 'package:tarif_dolabi/models/food_item.dart';
import 'package:tarif_dolabi/models/recipe_model.dart'; // Tarif modelini ekledik

class HomeScreen extends StatelessWidget {
  final List<FoodItem> items;
  final List<Recipe> recipes; // 1. BURASI: Üretilen tarifleri de alıyoruz
  final Function(int)
  onTabChange; // 2. BURASI: "Pişir" deyince sekmeyi değiştirmek için

  const HomeScreen({
    super.key,
    required this.items,
    required this.recipes, // Parametre olarak ekledik
    required this.onTabChange, // Fonksiyonu ekledik
  });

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
                  // GÜNCELLENEN KISIM: Kaydırmalı Tarif Kartları
                  _buildDailyInspirationCarousel(),
                  const SizedBox(height: 25),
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

  // YENİ WIDGET: Kaydırmalı Tarif Kartı Yapısı
  Widget _buildDailyInspirationCarousel() {
    // Eğer henüz tarif üretilmemişse eski sabit tasarımı veya boş hali gösterelim
    if (recipes.isEmpty) {
      return _emptyInspirationCard();
    }

    return SizedBox(
      height: 250, // Kart yüksekliği
      child: PageView.builder(
        itemCount: recipes.length,
        controller: PageController(
          viewportFraction: 0.95,
        ), // Yan kartların ucu gözüksün
        itemBuilder: (context, index) {
          final recipe = recipes[index];
          return _buildRecipeCard(recipe);
        },
      ),
    );
  }

  // TEKİL TARİF KARTI TASARIMI
  Widget _buildRecipeCard(Recipe recipe) {
    return Container(
      margin: const EdgeInsets.only(right: 15),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.orange.shade300, Colors.orange.shade600],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.orange.withOpacity(0.3),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Icon(
                Icons.lightbulb_outline,
                color: Colors.white,
                size: 28,
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  "Günün İlhamı",
                  style: TextStyle(color: Colors.white, fontSize: 11),
                ),
              ),
            ],
          ),
          const SizedBox(height: 15),
          Text(
            recipe.title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 8),
          const Text(
            "Dolabındaki malzemeleri değerlendirmek için harika bir seçim!",
            style: TextStyle(color: Colors.white, fontSize: 13),
            maxLines: 2,
          ),
          const Spacer(),
          // YEŞİL PİŞİR BUTONU
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => onTabChange(2), // 2. index YZ Şef sayfası
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green[700],
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                "PİŞİR",
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Tarif yoksa gösterilecek varsayılan kart
  Widget _emptyInspirationCard() {
    return Container(
      width: double.infinity,
      height: 180,
      decoration: BoxDecoration(
        color: Colors.grey[200],
        borderRadius: BorderRadius.circular(24),
      ),
      child: const Center(
        child: Text(
          "Henüz bir tarif önerisi yok.\nYZ Şef ekranından tarama yap!",
          textAlign: TextAlign.center,
        ),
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
                  item.name,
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
