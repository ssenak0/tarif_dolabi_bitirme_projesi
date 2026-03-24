import 'package:flutter/material.dart';
import 'package:tarif_dolabi/screens/home_screen.dart';
import 'package:tarif_dolabi/screens/inventory_screen.dart';
import 'package:tarif_dolabi/screens/ai_chef_screen.dart';
import 'package:tarif_dolabi/models/food_item.dart';
import 'package:tarif_dolabi/models/recipe_model.dart'; // Recipe modeli için ekledik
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

  // MERKEZİ VERİLER: Tüm uygulama bu listelerden beslenir
  final List<FoodItem> _myInventory = [];
  List<Recipe> _latestRecipes = []; // YZ Şef sayfasında görünecek tarifler

  // 1. ENVANTER GÜNCELLEME: Analizden gelen isimleri listeye ekler
  void _syncInventory(List<String> detectedNames) {
    setState(() {
      for (var name in detectedNames) {
        bool alreadyExists = _myInventory.any(
          (item) => item.name.toLowerCase() == name.toLowerCase(),
        );

        if (!alreadyExists) {
          _myInventory.add(FoodItem(name: name));
        }
      }
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text("${detectedNames.length} yeni ürün güncellendi!"),
        backgroundColor: Colors.green[700],
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // 2. TARİF YÖNETİMİ: Gemini'den gelen tarifleri alır ve sekmeyi değiştirir
  void _handleRecipesGenerated(List<Recipe> recipes) {
    setState(() {
      _latestRecipes = recipes; // Tarifleri merkezi listeye kaydet
      _selectedIndex = 2; // Otomatik olarak YZ Şef (Index 2) sekmesine geç
    });
  }

  @override
  Widget build(BuildContext context) {
    // Sekmelerin listesi (Buradaki sıralama BottomNavigationBar ile aynı olmalı)
    final List<Widget> screens = [
      HomeScreen(items: _myInventory),
      InventoryScreen(
        items: _myInventory,
        onNewDetections: _syncInventory,
        onRecipesGenerated: _handleRecipesGenerated, // Yeni callback bağlantısı
      ),
      AiChefScreen(
        onAnalysisComplete: _syncInventory,
        recipes: _latestRecipes, // Üretilen tarifleri buraya gönderiyoruz
      ),
    ];

    return Scaffold(
      // IndexedStack sayesinde sekmeler arası geçişte veriler kaybolmaz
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
