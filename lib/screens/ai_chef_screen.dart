import 'package:flutter/material.dart';
import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image/image.dart' as img;
import 'dart:io';
import 'dart:typed_data';

import 'package:tarif_dolabi/models/recipe_model.dart';

class AiChefScreen extends StatefulWidget {
  final List<Recipe> recipes; // Main'den gelen tarifler
  final Function(List<String>) onAnalysisComplete;

  const AiChefScreen({
    super.key,
    required this.recipes,
    required this.onAnalysisComplete,
  });

  @override
  State<AiChefScreen> createState() => _AiChefScreenState();
}

class _AiChefScreenState extends State<AiChefScreen> {
  // --- TFLite & Analiz Değişkenleri ---
  Interpreter? _interpreter;
  List<String> _labels = [];
  File? _image;
  bool _isModelLoaded = false;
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
      if (!mounted) return;

      final labelsData = await DefaultAssetBundle.of(
        context,
      ).loadString('assets/models/labels.txt');
      _labels = labelsData
          .split('\n')
          .where((s) => s.isNotEmpty)
          .map((s) => s.trim())
          .toList();

      setState(() => _isModelLoaded = true);
      debugPrint("✅ YZ Şef: Model ve ${_labels.length} etiket hazır.");
    } catch (e) {
      debugPrint("❌ YZ Şef Yükleme Hatası: $e");
    }
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery);

    if (pickedFile != null) {
      setState(() {
        _image = File(pickedFile.path);
        _isAnalyzing = true;
      });
      _runInference(_image!);
    }
  }

  Future<void> _runInference(File imageFile) async {
    if (_interpreter == null) return;

    final bytes = imageFile.readAsBytesSync();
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
      widget.onAnalysisComplete(foundLabels);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: Text(
          widget.recipes.isEmpty ? "YZ Mutfak Tarama" : "YZ Şef'in Tarifleri",
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
      ),
      // Eğer tarif varsa listeyi göster, yoksa tarama ekranını göster
      body: widget.recipes.isEmpty
          ? _buildScannerView()
          : _buildRecipeListView(),
    );
  }

  // --- GÖRÜNÜM 1: TARAMA EKRANI (Tarif yoksa çalışır) ---
  Widget _buildScannerView() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const SizedBox(height: 20),
          _buildImagePickerArea(),
          const SizedBox(height: 40),
          const Text(
            "Henüz bir tarif üretilmedi.",
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),
          const SizedBox(height: 10),
          const Text(
            "İstersen dolabını buradan tarayabilir\nveya envanterine gidip 'Ne Pişirmeliyim?'e basabilirsin.",
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey),
          ),
        ],
      ),
    );
  }

  Widget _buildImagePickerArea() {
    return Center(
      child: Stack(
        alignment: Alignment.center,
        children: [
          GestureDetector(
            // MODEL YÜKLENMEDİYSE TIKLAMAYI KAPATIYORUZ (Güvenlik)
            onTap: _isModelLoaded && !_isAnalyzing ? _pickImage : null,
            child: Container(
              height: 280,
              width: double.infinity,
              decoration: BoxDecoration(
                color: _isModelLoaded ? Colors.white : Colors.grey[100],
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: Colors.green.withValues(alpha: 0.2)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 15,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: !_isModelLoaded
                  ? const Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularProgressIndicator(color: Colors.green),
                          SizedBox(height: 10),
                          Text(
                            "Model Hazırlanıyor...",
                            style: TextStyle(color: Colors.grey, fontSize: 12),
                          ),
                        ],
                      ),
                    )
                  : _image == null
                  ? const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.add_a_photo_rounded,
                          size: 60,
                          color: Colors.green,
                        ),
                        SizedBox(height: 15),
                        Text(
                          "Buzdolabını Tara",
                          style: TextStyle(
                            color: Colors.green,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    )
                  : ClipRRect(
                      borderRadius: BorderRadius.circular(30),
                      child: Image.file(_image!, fit: BoxFit.cover),
                    ),
            ),
          ),
          // Analiz yapılıyorsa üzerine koyu bir katman ve loading ekle
          if (_isAnalyzing)
            Container(
              height: 280,
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.black45,
                borderRadius: BorderRadius.circular(30),
              ),
              child: const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: Colors.white),
                    SizedBox(height: 15),
                    Text(
                      "YZ Analiz Ediyor...",
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  // --- GÖRÜNÜM 2: TARİF LİSTESİ (Tarif varsa çalışır) ---
  Widget _buildRecipeListView() {
    return ListView.builder(
      padding: const EdgeInsets.all(20),
      itemCount: widget.recipes.length,
      itemBuilder: (context, index) {
        final recipe = widget.recipes[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 20),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(25),
          ),
          elevation: 4,
          child: ExpansionTile(
            leading: const CircleAvatar(
              backgroundColor: Colors.orangeAccent,
              child: Icon(Icons.auto_awesome, color: Colors.white, size: 18),
            ),
            title: Text(
              recipe.title,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            children: [
              Padding(
                padding: const EdgeInsets.all(20.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "🛒 Malzemeler",
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.orange,
                      ),
                    ),
                    const Divider(),
                    ...recipe.ingredients.map(
                      (i) => Text("• $i", style: const TextStyle(height: 1.5)),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      "👨‍🍳 Hazırlanışı",
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.green,
                      ),
                    ),
                    const Divider(),
                    ...recipe.steps.asMap().entries.map(
                      (e) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4.0),
                        child: Text(
                          "${e.key + 1}. ${e.value}",
                          style: const TextStyle(height: 1.5),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
