import 'package:flutter/material.dart';
import 'package:tarif_dolabi/screens/home_screen.dart';
import 'package:tarif_dolabi/screens/inventory_screen.dart';
import 'package:tarif_dolabi/screens/ai_chef_screen.dart';
import 'package:tarif_dolabi/models/food_item.dart';
import 'package:tarif_dolabi/models/recipe_model.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await dotenv.load(fileName: ".env");
    debugPrint("✅ .env başarıyla yüklendi");
  } catch (e) {
    debugPrint("❌ .env dosyası yüklenemedi: $e");
  }
  runApp(const TarifDolabiApp());
}

class TarifDolabiApp extends StatelessWidget {
  const TarifDolabiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Tarif Dolabı',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.green),
        scaffoldBackgroundColor: const Color(0xFFF8F9FA),
        useMaterial3: true,
      ),
      home: const MainNavigationScreen(),
    );
  }
}

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  int _selectedIndex = 1; // Başlangıç sekmesi: Envanter

  // MERKEZİ VERİLER
  final List<FoodItem> _myInventory = [];
  List<Recipe> _latestRecipes = [];

  // --- KRİTİK GÜNCELLEME ---
  // Artık hem isim listesini hem de fotoğraf yolunu (isteğe bağlı) alıyor
  void _syncInventory(
    List<String> detectedNames,
    String? imagePath, [
    double? freshness,
  ]) {
    debugPrint("📥 Gelen Veri -> İsimler: $detectedNames, Skor: $freshness");
    setState(() {
      for (var name in detectedNames) {
        // Not: Aynı isimli ürün varsa bile yeni analizi ekleyebiliriz (opsiyonel)
        _myInventory.add(
          FoodItem(
            name: name,
            imagePath: imagePath,
            freshness:
                freshness ?? 0.8, // Modelden gelen skoru buraya bağlıyoruz
          ),
        );
      }
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text("${detectedNames.length} ürün analiz edildi!"),
        backgroundColor: Colors.green[700],
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _handleRecipesGenerated(List<Recipe> recipes) {
    setState(() {
      _latestRecipes = recipes;
      _selectedIndex = 2; // YZ Şef sekmesine geç
    });
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> screens = [
      HomeScreen(
        items: _myInventory,
        recipes: _latestRecipes, // Gemini'den gelen tarifler
        onTabChange: (index) {
          setState(() {
            _selectedIndex = index; // Sekmeyi değiştir
          });
        },
      ),
      InventoryScreen(
        items: _myInventory,
        onNewDetections: (names, path, score) =>
            _syncInventory(names, path, score),
        onRecipesGenerated: _handleRecipesGenerated,
      ),
      AiChefScreen(
        // Buradaki hata da imagePath'i opsiyonel yaparak çözüldü
        onAnalysisComplete: (names) => _syncInventory(names, null),
        recipes: _latestRecipes,
      ),
    ];

    return Scaffold(
      body: IndexedStack(index: _selectedIndex, children: screens),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: (index) {
          setState(() {
            _selectedIndex = index;
          });
        },
        type: BottomNavigationBarType.fixed,
        selectedItemColor: Colors.green[800],
        unselectedItemColor: Colors.grey[600],
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            activeIcon: Icon(Icons.home),
            label: 'Ana Sayfa',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.kitchen_outlined),
            activeIcon: Icon(Icons.kitchen),
            label: 'Envanter',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.psychology_outlined),
            activeIcon: Icon(Icons.psychology),
            label: 'YZ Şef',
          ),
        ],
      ),
    );
  }
}
