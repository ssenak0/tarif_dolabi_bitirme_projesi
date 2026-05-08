import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

import 'package:tarif_dolabi/models/food_item.dart';
import 'package:tarif_dolabi/models/recipe_model.dart';
import 'package:tarif_dolabi/services/gemini_service.dart';
import 'package:tarif_dolabi/utils/ingredient_localizer.dart';

class InventoryScreen extends StatefulWidget {
  final List<FoodItem> items;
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

  static const _pageBackground = Color(0xFFFCF9F8);
  static const _surface = Colors.white;
  static const _primary = Color(0xFF0D631B);
  static const _headline = Color(0xFF171C18);
  static const _muted = Color(0xFF6E776F);

  @override
  void initState() {
    super.initState();
    _loadAllModels();
  }

  Future<void> _loadAllModels() async {
    try {
      _yoloInterpreter = await Interpreter.fromAsset(
        'assets/models/best_float32.tflite',
      );
      _freshnessInterpreter = await Interpreter.fromAsset(
        'assets/models/tarif_dolabi_freshness.tflite',
      );

      final labelsData = await rootBundle.loadString(
        'assets/models/labels.txt',
      );
      _labels = labelsData
          .split('\n')
          .where((s) => s.isNotEmpty)
          .map((s) => s.trim())
          .toList();

      debugPrint('✅ Tüm AI Modelleri Başarıyla Hazırlandı.');
    } catch (e) {
      debugPrint('❌ Modeller Yüklenirken Hata Oluştu: $e');
    }
  }

  Future<double> _getFreshnessScore(img.Image originalImage) async {
    if (_freshnessInterpreter == null) return 0.8;

    final resized = img.copyResize(originalImage, width: 224, height: 224);
    final input = Float32List(1 * 224 * 224 * 3);
    var pixelIndex = 0;

    for (var y = 0; y < 224; y++) {
      for (var x = 0; x < 224; x++) {
        final pixel = resized.getPixel(x, y);
        input[pixelIndex++] = pixel.r.toDouble();
        input[pixelIndex++] = pixel.g.toDouble();
        input[pixelIndex++] = pixel.b.toDouble();
      }
    }

    final output = List.filled(1, 0.0).reshape([1, 1]);
    _freshnessInterpreter!.run(input.reshape([1, 224, 224, 3]), output);
    return output[0][0];
  }

  Future<void> _pickAndAnalyze() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery);

    if (pickedFile == null) return;

    setState(() => _isAnalyzing = true);
    final imageFile = File(pickedFile.path);

    try {
      final bytes = await imageFile.readAsBytes();
      final decodedImage = img.decodeImage(bytes);
      if (decodedImage == null) {
        if (mounted) setState(() => _isAnalyzing = false);
        return;
      }

      final yoloResized = img.copyResize(decodedImage, width: 640, height: 640);
      final yoloInput = Float32List(1 * 640 * 640 * 3);
      var bufferIndex = 0;
      for (var y = 0; y < 640; y++) {
        for (var x = 0; x < 640; x++) {
          final pixel = yoloResized.getPixel(x, y);
          yoloInput[bufferIndex++] = pixel.r / 255.0;
          yoloInput[bufferIndex++] = pixel.g / 255.0;
          yoloInput[bufferIndex++] = pixel.b / 255.0;
        }
      }

      final outputShape = _yoloInterpreter!.getOutputTensors().first.shape;
      final yoloOutput = {
        0: List.filled(
          outputShape.reduce((a, b) => a * b),
          0.0,
        ).reshape(outputShape),
      };

      _yoloInterpreter!.runForMultipleInputs([
        yoloInput.reshape([1, 640, 640, 3]),
      ], yoloOutput);

      final foundLabels = <String>[];
      final results = yoloOutput[0] as List;
      for (var i = 0; i < outputShape[2]; i++) {
        var maxScore = 0.0;
        var classId = -1;
        for (var j = 4; j < outputShape[1]; j++) {
          if (results[0][j][i] > maxScore) {
            maxScore = results[0][j][i];
            classId = j - 4;
          }
        }
        if (maxScore > 0.25 && classId < _labels.length) {
          final label = IngredientLocalizer.localize(_labels[classId]);
          if (!foundLabels.contains(label)) foundLabels.add(label);
        }
      }

      final freshnessScore = await _getFreshnessScore(decodedImage);
      debugPrint('✅ Analiz Başarılı: $freshnessScore');

      if (!mounted) return;
      setState(() => _isAnalyzing = false);

      if (foundLabels.isNotEmpty) {
        widget.onNewDetections(
          foundLabels,
          imageFile.path,
          1.0 - freshnessScore,
        );
      }
    } catch (e) {
      debugPrint('❌ Analiz Hatası: $e');
      if (!mounted) return;
      setState(() => _isAnalyzing = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Analiz sırasında hata: $e')));
    }
  }

  Future<void> _generateAIRecipe() async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(
        child: Card(
          child: Padding(
            padding: EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(color: _primary),
                SizedBox(height: 15),
                Text('Gemini Şef tarifini hazırlıyor...'),
              ],
            ),
          ),
        ),
      ),
    );

    final ingredientNames = widget.items.map((e) => e.name).toList();
    final criticalIngredients = widget.items
        .where((e) => e.freshness < 0.4)
        .map((e) => e.name)
        .toSet()
        .toList();
    final recipes = await _geminiService.generateRecipe(
      ingredientNames,
      criticalIngredients: criticalIngredients,
    );

    if (!mounted) return;
    Navigator.pop(context);

    if (recipes.isNotEmpty) {
      widget.onRecipesGenerated(recipes);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _geminiService.lastErrorMessage ??
                'Tarif oluşturulamadı, lütfen tekrar deneyin.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _pageBackground,
      appBar: AppBar(
        backgroundColor: _pageBackground,
        elevation: 0,
        centerTitle: true,
        leadingWidth: 86,
        leading: Padding(
          padding: const EdgeInsets.only(left: 18),
          child: CircleAvatar(
            radius: 22,
            backgroundColor: const Color(0xFFE7EEE6),
            child: Icon(
              Icons.kitchen_rounded,
              color: Colors.green.shade800,
              size: 24,
            ),
          ),
        ),
        title: const Text(
          'Tarif Dolabı',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: _primary,
            fontSize: 28,
          ),
        ),
        actions: [
          IconButton(
            onPressed: () {},
            icon: const Icon(
              Icons.notifications_none_rounded,
              color: Color(0xFF3F4A3F),
              size: 30,
            ),
          ),
          const SizedBox(width: 10),
        ],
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
    return SafeArea(
      top: false,
      child: Stack(
        children: [
          SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 160),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildScannerHero(),
                const SizedBox(height: 30),
                _buildInventoryHeader(),
                const SizedBox(height: 14),
                _buildInventoryList(),
              ],
            ),
          ),
          if (widget.items.isNotEmpty)
            Positioned(
              left: 20,
              right: 20,
              bottom: 20,
              child: _buildChefButton(),
            ),
        ],
      ),
    );
  }

  Widget _buildScannerHero() {
    return GestureDetector(
      onTap: _pickAndAnalyze,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(34),
          gradient: LinearGradient(
            colors: [Colors.green.shade800, Colors.green.shade600],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.green.withValues(alpha: 0.24),
              blurRadius: 28,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Column(
          children: [
            Container(
              width: 106,
              height: 106,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
              ),
              child: const Icon(
                Icons.camera_alt_outlined,
                color: Colors.white,
                size: 44,
              ),
            ),
            const SizedBox(height: 22),
            const Text(
              'Buzdolabını Fotoğrafla',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white,
                fontSize: 26,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Yapay zeka malzemelerini tanıyıp anında tarifler önersin.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white, fontSize: 15, height: 1.5),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInventoryHeader() {
    return Row(
      children: [
        const Expanded(
          child: Text(
            'Taze Envanter',
            style: TextStyle(
              color: _headline,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        TextButton(
          onPressed: () {},
          child: const Text(
            'Tümünü Gör',
            style: TextStyle(
              color: _primary,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildInventoryList() {
    if (widget.items.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 34),
        decoration: BoxDecoration(
          color: _surface,
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: const Text(
          'Envanter şu an boş. Yeni bir fotoğraf yükleyip ürünleri ekleyebilirsin.',
          textAlign: TextAlign.center,
          style: TextStyle(color: _muted, fontSize: 15, height: 1.5),
        ),
      );
    }

    final groupedItems = _groupItems(widget.items);

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: groupedItems.length,
      itemBuilder: (context, index) {
        return _buildInventoryCard(groupedItems[index]);
      },
    );
  }

  List<_InventorySummary> _groupItems(List<FoodItem> items) {
    final grouped = <String, List<FoodItem>>{};
    for (final item in items) {
      grouped.putIfAbsent(item.name.toLowerCase(), () => []).add(item);
    }

    final summaries = grouped.values.map((group) {
      group.sort((a, b) => b.addedDate.compareTo(a.addedDate));
      final latest = group.first;
      final averageFreshness =
          group.map((item) => item.freshness).reduce((a, b) => a + b) /
          group.length;

      return _InventorySummary(
        name: latest.name,
        imagePath: latest.imagePath,
        freshness: averageFreshness,
        storageLabel: latest.storageLabel,
        count: group.length,
      );
    }).toList();

    summaries.sort((a, b) => a.name.compareTo(b.name));
    return summaries;
  }

  Widget _buildInventoryCard(_InventorySummary item) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          _buildInventoryImage(item),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  style: const TextStyle(
                    color: _headline,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${item.quantityText} • ${item.storageLabel}',
                  style: const TextStyle(
                    color: _muted,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          _buildStatusChip(item),
        ],
      ),
    );
  }

  Widget _buildInventoryImage(_InventorySummary item) {
    final avatar = item.imagePath != null
        ? ClipOval(
            child: Image.file(
              File(item.imagePath!),
              width: 60,
              height: 60,
              fit: BoxFit.cover,
            ),
          )
        : Icon(Icons.restaurant_rounded, color: item.statusColor, size: 28);

    return Container(
      width: 72,
      height: 72,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F3F1),
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFFF0ECE8)),
      ),
      child: Center(child: avatar),
    );
  }

  Widget _buildStatusChip(_InventorySummary item) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: item.statusColor.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        item.statusText,
        style: TextStyle(
          color: item.statusColor,
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _buildChefButton() {
    return DecoratedBox(
      decoration: BoxDecoration(
        boxShadow: [
          BoxShadow(
            color: Colors.green.withValues(alpha: 0.24),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: FilledButton.icon(
        onPressed: _generateAIRecipe,
        icon: const Icon(Icons.auto_awesome_rounded, size: 22),
        label: const Text('Ne Pişirmeliyim?'),
        style: FilledButton.styleFrom(
          backgroundColor: Colors.green.shade800,
          foregroundColor: Colors.white,
          minimumSize: const Size(double.infinity, 72),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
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
            SizedBox(height: 15),
            Text(
              'Görsel analiz ediliyor...',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InventorySummary {
  final String name;
  final String? imagePath;
  final double freshness;
  final String storageLabel;
  final int count;

  const _InventorySummary({
    required this.name,
    required this.imagePath,
    required this.freshness,
    required this.storageLabel,
    required this.count,
  });

  Color get statusColor {
    if (freshness > 0.7) return const Color(0xFF2E9E45);
    if (freshness > 0.3) return const Color(0xFFF08A18);
    return const Color(0xFFD94A44);
  }

  String get statusText {
    if (freshness > 0.7) return 'TAZE';
    if (freshness > 0.3) return 'YAKINDA';
    return 'KRİTİK';
  }

  String get quantityText =>
      count == 1 ? '1 adet tespit' : '$count adet tespit';
}
