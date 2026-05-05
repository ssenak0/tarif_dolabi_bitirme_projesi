import 'package:flutter/material.dart';
import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image/image.dart' as img;
import 'dart:io';
import 'dart:typed_data';

import 'package:tarif_dolabi/models/food_item.dart';
import 'package:tarif_dolabi/services/gemini_service.dart';
import 'package:tarif_dolabi/models/recipe_model.dart';
import 'package:tarif_dolabi/utils/ingredient_localizer.dart';

class InventoryScreen extends StatefulWidget {
  final List<FoodItem> items;
  // Callback artık 3 parametre alıyor: İsimler, Resim Yolu, Tazelik Skoru
  final Function(List<String>, String?, double) onNewDetections;
  final Function(List<Recipe>) onRecipesGenerated;

  const InventoryScreen({
    super.key,
    required this.items,
    required this.onNewDetections,
    required this.onRecipesGenerated,
  });

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  final GeminiService _geminiService = GeminiService();
  Interpreter? _yoloInterpreter;
  Interpreter? _freshnessInterpreter;
  List<String> _labels = [];
  bool _isAnalyzing = false;

  @override
  void initState() {
    super.initState();
    _loadAllModels();
  }

  Future<void> _loadAllModels() async {
    try {
      // 1. Nesne Tespit Modeli (YOLO)
      _yoloInterpreter = await Interpreter.fromAsset(
        'assets/models/best_float32.tflite',
      );

      // 2. Tazelik Analiz Modeli (299x299 Girişli)
      _freshnessInterpreter = await Interpreter.fromAsset(
        'assets/models/tarif_dolabi_freshness.tflite',
      );

      // Etiketleri Yükle
      final labelsData = await DefaultAssetBundle.of(
        context,
      ).loadString('assets/models/labels.txt');
      _labels = labelsData
          .split('\n')
          .where((s) => s.isNotEmpty)
          .map((s) => s.trim())
          .toList();

      debugPrint("✅ Tüm AI Modelleri Başarıyla Hazırlandı.");
    } catch (e) {
      debugPrint("❌ Modeller Yüklenirken Hata Oluştu: $e");
    }
  }

  // TAZELİK HESAPLAMA (299x299 Giriş Katmanı)
  Future<double> _getFreshnessScore(img.Image originalImage) async {
    if (_freshnessInterpreter == null) return 0.8;

    // Resmi 299x299 boyutuna indirge
    final resized = img.copyResize(originalImage, width: 224, height: 224);
    var input = Float32List(1 * 224 * 224 * 3);
    var pixelIndex = 0;

    // inventory_screen.dart içindeki döngüyü buna çevir:
    for (var y = 0; y < 224; y++) {
      // 224 yaptık!
      for (var x = 0; x < 224; x++) {
        var pixel = resized.getPixel(x, y);
        input[pixelIndex++] = pixel.r.toDouble(); // Bölme yok!
        input[pixelIndex++] = pixel.g.toDouble();
        input[pixelIndex++] = pixel.b.toDouble();
      }
    }

    // Çıktı: [Taze, Çürük] olasılıkları varsayımıyla
    var output = List.filled(1 * 1, 0.0).reshape([1, 1]);
    _freshnessInterpreter!.run(input.reshape([1, 224, 224, 3]), output);

    // İlk index taze olma olasılığıdır (Eğittiğin modele göre 0 veya 1 olabilir)
    return output[0][0];
  }

  Future<void> _pickAndAnalyze() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery);

    if (pickedFile == null) return; // Seçim iptal edildiyse çık

    setState(() => _isAnalyzing = true);
    final File imageFile = File(pickedFile.path);

    try {
      final bytes = await imageFile.readAsBytes();
      final decodedImage = img.decodeImage(bytes);
      if (decodedImage == null) {
        if (mounted) setState(() => _isAnalyzing = false);
        return;
      }

      // --- 1. YOLO ANALİZİ (640x640) ---
      final yoloResized = img.copyResize(decodedImage, width: 640, height: 640);
      var yoloInput = Float32List(1 * 640 * 640 * 3);
      var bufferIndex = 0;
      for (var y = 0; y < 640; y++) {
        for (var x = 0; x < 640; x++) {
          var pixel = yoloResized.getPixel(x, y);
          yoloInput[bufferIndex++] = pixel.r / 255.0;
          yoloInput[bufferIndex++] = pixel.g / 255.0;
          yoloInput[bufferIndex++] = pixel.b / 255.0;
        }
      }

      var outputShape = _yoloInterpreter!.getOutputTensors().first.shape;
      var yoloOutput = {
        0: List.filled(
          outputShape.reduce((a, b) => a * b),
          0.0,
        ).reshape(outputShape),
      };

      _yoloInterpreter!.runForMultipleInputs([
        yoloInput.reshape([1, 640, 640, 3]),
      ], yoloOutput);

      List<String> foundLabels = [];
      var results = yoloOutput[0] as List;
      for (var i = 0; i < outputShape[2]; i++) {
        double maxScore = 0.0;
        int classId = -1;
        for (var j = 4; j < outputShape[1]; j++) {
          if (results[0][j][i] > maxScore) {
            maxScore = results[0][j][i];
            classId = j - 4;
          }
        }
        if (maxScore > 0.25 && classId < _labels.length) {
          String label = IngredientLocalizer.localize(_labels[classId]);
          if (!foundLabels.contains(label)) foundLabels.add(label);
        }
      }

      // --- 2. TAZELİK ANALİZİ ---
      double freshnessScore = await _getFreshnessScore(decodedImage);
      debugPrint("✅ Analiz Başarılı: $freshnessScore");

      // --- 3. FİNAL: EKRANI KAPAT VE VERİLERİ GÖNDER ---
      if (mounted) {
        setState(() {
          _isAnalyzing = false; // Gri perdeyi kapatan sihirli satır burası!
        });

        if (foundLabels.isNotEmpty) {
          // Bulunan etiketleri, resim yolunu ve tazelik skorunu main.dart'a gönderiyoruz
          widget.onNewDetections(
            foundLabels,
            imageFile.path,
            1.0 - freshnessScore,
          );
        }
      }
    } catch (e) {
      debugPrint("❌ Analiz Hatası: $e");
      if (mounted) setState(() => _isAnalyzing = false);

      // Kullanıcıya hata bildirimi
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text("Analiz sırasında hata: $e")));
      }
    }
  }

  // GEMINI TARİF ÜRETİMİ
  Future<void> _generateAIRecipe() async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(
        child: Card(
          child: Padding(
            padding: EdgeInsets.all(20.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(color: Colors.green),
                SizedBox(height: 15),
                Text("Gemini Şef tarifini hazırlıyor..."),
              ],
            ),
          ),
        ),
      ),
    );

    final ingredientNames = widget.items.map((e) => e.name).toList();
    final recipes = await _geminiService.generateRecipe(ingredientNames);

    if (!mounted) return;
    Navigator.pop(context);

    if (recipes.isNotEmpty) {
      widget.onRecipesGenerated(recipes);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _geminiService.lastErrorMessage ??
                "Tarif oluşturulamadı, lütfen tekrar deneyin.",
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: const Text(
          "Tarif Dolabı",
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: false,
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: Stack(
        children: [
          _buildMainLayout(),
          if (_isAnalyzing) _buildLoadingOverlay(),
        ],
      ),
    );
  }

  Widget _buildMainLayout() {
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildYellowScannerButton(),
                const SizedBox(height: 25),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 20),
                  child: Text(
                    "Taze Envanter",
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(height: 15),
                _buildInventoryList(),
              ],
            ),
          ),
        ),
        if (widget.items.isNotEmpty) _buildChefButton(),
      ],
    );
  }

  Widget _buildYellowScannerButton() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20.0),
      child: GestureDetector(
        onTap: _pickAndAnalyze,
        child: Container(
          height: 140,
          width: double.infinity,
          decoration: BoxDecoration(
            color: const Color(0xFFFFF9C4),
            borderRadius: BorderRadius.circular(28),
            boxShadow: [
              BoxShadow(
                color: Colors.black12,
                blurRadius: 15,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: const Padding(
            padding: EdgeInsets.all(25.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.camera_alt, color: Colors.amber, size: 30),
                SizedBox(height: 12),
                Text(
                  "Buzdolabını Fotoğrafla",
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.amber,
                  ),
                ),
                Text(
                  "Yapay zeka ile tazelik analizi yap",
                  style: TextStyle(fontSize: 12, color: Colors.amber),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInventoryList() {
    if (widget.items.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(40.0),
          child: Text(
            "Envanter boş. Hadi tara!",
            style: TextStyle(color: Colors.grey),
          ),
        ),
      );
    }
    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: widget.items.length,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      itemBuilder: (context, index) {
        final item = widget.items[index];
        return Card(
          elevation: 0,
          color: Colors.white,
          margin: const EdgeInsets.only(bottom: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          child: ListTile(
            leading: item.imagePath != null
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.file(
                      File(item.imagePath!),
                      width: 50,
                      height: 50,
                      fit: BoxFit.cover,
                    ),
                  )
                : Icon(Icons.restaurant, color: item.statusColor),
            title: Text(
              item.name,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: item.statusColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                item.statusText,
                style: TextStyle(
                  color: item.statusColor,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildChefButton() {
    return Padding(
      padding: const EdgeInsets.all(20.0),
      child: ElevatedButton.icon(
        onPressed: _generateAIRecipe,
        icon: const Icon(Icons.auto_awesome),
        label: const Text("Ne Pişirmeliyim?"),
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.green[800],
          foregroundColor: Colors.white,
          minimumSize: const Size(double.infinity, 60),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
      ),
    );
  }

  Widget _buildLoadingOverlay() {
    return Container(
      color: Colors.black54,
      child: const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: Colors.white),
            SizedBox(height: 20),
            Text(
              "Analiz ediliyor...",
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
