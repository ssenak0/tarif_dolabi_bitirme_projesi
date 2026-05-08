import 'package:flutter/material.dart';
import 'package:tarif_dolabi/screens/home_screen.dart';
import 'package:tarif_dolabi/screens/inventory_screen.dart';
import 'package:tarif_dolabi/screens/ai_chef_screen.dart';
import 'package:tarif_dolabi/models/food_item.dart';
import 'package:tarif_dolabi/models/recipe_model.dart';
import 'package:tarif_dolabi/services/gemini_service.dart';
import 'package:tarif_dolabi/utils/ingredient_localizer.dart';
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
  final GeminiService _geminiService = GeminiService();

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
    final localizedNames = IngredientLocalizer.localizeAll(detectedNames);
    debugPrint("📥 Gelen Veri -> İsimler: $localizedNames, Skor: $freshness");
    setState(() {
      for (var name in localizedNames) {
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
        content: Text("${localizedNames.length} ürün analiz edildi!"),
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

  Future<void> _regenerateRecipes() async {
    final ingredientNames = _myInventory.map((e) => e.name).toSet().toList();
    if (ingredientNames.isEmpty) return;
    final criticalIngredients = _myInventory
        .where((e) => e.freshness < 0.4)
        .map((e) => e.name)
        .toSet()
        .toList();

    final recipes = await _geminiService.generateRecipe(
      ingredientNames,
      criticalIngredients: criticalIngredients,
    );
    if (!mounted) return;

    if (recipes.isNotEmpty) {
      _handleRecipesGenerated(recipes);
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Yeni tarifler üretilemedi. Lütfen tekrar deneyin.'),
      ),
    );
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
        onAnalysisComplete: (names) => _syncInventory(names, null),
        recipes: _latestRecipes,
        inventoryNames: _myInventory.map((e) => e.name).toSet().toList(),
        onRefreshRecipes: _regenerateRecipes,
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
