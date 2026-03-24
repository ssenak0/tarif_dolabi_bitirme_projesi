import 'package:flutter/material.dart';
import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image/image.dart' as img;
import 'dart:io';
import 'dart:typed_data';

import 'package:tarif_dolabi/models/food_item.dart';
import 'package:tarif_dolabi/services/gemini_service.dart';
import 'package:tarif_dolabi/models/recipe_model.dart';

class InventoryScreen extends StatefulWidget {
  final List<FoodItem> items;
  final Function(List<String>) onNewDetections;
  // YENİ: Üretilen tarifleri MainNavigation'a gönderen callback
  final Function(List<Recipe>) onRecipesGenerated;

  const InventoryScreen({
    super.key,
    required this.items,
    required this.onNewDetections,
    required this.onRecipesGenerated, // Constructor'a eklendi
  });

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  final GeminiService _geminiService = GeminiService();
  Interpreter? _interpreter;
  List<String> _labels = [];
  bool _isAnalyzing = false;

  @override
  void initState() {
    super.initState();
    _loadModelAndLabels();
  }

  Future<void> _loadModelAndLabels() async {
    try {
      _interpreter = await Interpreter.fromAsset(
        'assets/models/best_float32.tflite',
      );
      final labelsData = await DefaultAssetBundle.of(
        context,
      ).loadString('assets/models/labels.txt');
      _labels = labelsData
          .split('\n')
          .where((s) => s.isNotEmpty)
          .map((s) => s.trim())
          .toList();
      debugPrint("✅ Model Başarıyla Yüklendi.");
    } catch (e) {
      debugPrint("❌ Model Yükleme Hatası: $e");
    }
  }

  Future<void> _pickAndAnalyze() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery);

    if (pickedFile != null) {
      setState(() => _isAnalyzing = true);
      await _runInference(File(pickedFile.path));
    }
  }

  Future<void> _runInference(File imageFile) async {
    if (_interpreter == null) return;

    final bytes = await imageFile.readAsBytes();
    final decodedImage = img.decodeImage(bytes);
    if (decodedImage == null) return;

    final resizedImage = img.copyResize(decodedImage, width: 640, height: 640);

    var input = Float32List(1 * 640 * 640 * 3);
    var bufferIndex = 0;
    for (var y = 0; y < 640; y++) {
      for (var x = 0; x < 640; x++) {
        var pixel = resizedImage.getPixel(x, y);
        input[bufferIndex++] = pixel.r / 255.0;
        input[bufferIndex++] = pixel.g / 255.0;
        input[bufferIndex++] = pixel.b / 255.0;
      }
    }

    var outputShape = _interpreter!.getOutputTensors().first.shape;
    var output = {
      0: List.filled(
        outputShape.reduce((a, b) => a * b),
        0.0,
      ).reshape(outputShape),
    };
    _interpreter!.runForMultipleInputs([
      input.reshape([1, 640, 640, 3]),
    ], output);

    List<String> foundLabels = [];
    var results = output[0] as List;
    for (var i = 0; i < outputShape[2]; i++) {
      double maxScore = 0.0;
      int classId = -1;
      for (var j = 4; j < outputShape[1]; j++) {
        double score = results[0][j][i];
        if (score > maxScore) {
          maxScore = score;
          classId = j - 4;
        }
      }
      if (maxScore > 0.45 && classId < _labels.length) {
        String label = _labels[classId];
        if (!foundLabels.contains(label)) foundLabels.add(label);
      }
    }

    if (mounted) setState(() => _isAnalyzing = false);
    if (foundLabels.isNotEmpty) {
      widget.onNewDetections(foundLabels);
    }
  }

  // GÜNCELLEME: Tarif üretilince sekmeyi değiştiren yapı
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
    Navigator.pop(context); // Loading'i kapat

    // Modal açmak yerine veriyi MainNavigationScreen'e (parent) gönderiyoruz
    if (recipes.isNotEmpty) {
      widget.onRecipesGenerated(recipes);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Tarif oluşturulamadı, lütfen tekrar deneyin."),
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
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 15,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Stack(
            children: [
              Positioned(
                right: -10,
                top: -10,
                child: Icon(
                  Icons.psychology_alt_outlined,
                  size: 100,
                  color: Colors.amber.withValues(alpha: 0.2),
                ),
              ),
              const Padding(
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
                      "Yapay zeka ile envanteri güncelle",
                      style: TextStyle(fontSize: 12, color: Colors.amber),
                    ),
                  ],
                ),
              ),
            ],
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
            leading: Icon(Icons.restaurant, color: item.statusColor),
            title: Text(
              item.name.toUpperCase(),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: item.statusColor.withValues(alpha: 0.1),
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
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, -5),
          ),
        ],
      ),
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
          elevation: 0,
        ),
      ),
    );
  }

  Widget _buildLoadingOverlay() {
    return Container(
      color: Colors.black.withValues(alpha: 0.5),
      child: const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: Colors.white),
            SizedBox(height: 20),
            Text(
              "YZ Mutfak Analiz Ediyor...",
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
