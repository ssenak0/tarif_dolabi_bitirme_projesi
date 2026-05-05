import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

import 'package:tarif_dolabi/models/recipe_model.dart';
import 'package:tarif_dolabi/utils/ingredient_localizer.dart';

class AiChefScreen extends StatefulWidget {
  final List<Recipe> recipes;
  final List<String> inventoryNames;
  final Function(List<String>) onAnalysisComplete;
  final Future<void> Function()? onRefreshRecipes;

  const AiChefScreen({
    super.key,
    required this.recipes,
    required this.inventoryNames,
    required this.onAnalysisComplete,
    this.onRefreshRecipes,
  });

  @override
  State<AiChefScreen> createState() => _AiChefScreenState();
}

class _AiChefScreenState extends State<AiChefScreen> {
  Interpreter? _interpreter;
  List<String> _labels = [];
  File? _image;
  bool _isModelLoaded = false;
  bool _isAnalyzing = false;
  bool _isRefreshingRecipes = false;

  static const _pageBackground = Color(0xFFFCF9F8);
  static const _surfaceColor = Colors.white;
  static const _primaryGreen = Color(0xFF0D631B);
  static const _softGreen = Color(0xFFEFF8ED);
  static const _softBorder = Color(0xFFDCEBD8);
  static const _textMuted = Color(0xFF6E776F);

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
      await _runInference(_image!);
    }
  }

  Future<void> _runInference(File imageFile) async {
    if (_interpreter == null) return;

    final bytes = imageFile.readAsBytesSync();
    final decodedImage = img.decodeImage(bytes);
    if (decodedImage == null) return;

    final resizedImage = img.copyResize(decodedImage, width: 640, height: 640);

    final input = Float32List(1 * 640 * 640 * 3);
    var bufferIndex = 0;
    for (var y = 0; y < 640; y++) {
      for (var x = 0; x < 640; x++) {
        final pixel = resizedImage.getPixel(x, y);
        input[bufferIndex++] = pixel.r / 255.0;
        input[bufferIndex++] = pixel.g / 255.0;
        input[bufferIndex++] = pixel.b / 255.0;
      }
    }

    final outputShape = _interpreter!.getOutputTensors().first.shape;
    final output = {
      0: List.filled(
        outputShape.reduce((a, b) => a * b),
        0.0,
      ).reshape(outputShape),
    };

    _interpreter!.runForMultipleInputs([
      input.reshape([1, 640, 640, 3]),
    ], output);

    final foundLabels = <String>[];
    final results = output[0] as List;

    for (var i = 0; i < outputShape[2]; i++) {
      var maxScore = 0.0;
      var classId = -1;
      for (var j = 4; j < outputShape[1]; j++) {
        final score = results[0][j][i] as double;
        if (score > maxScore) {
          maxScore = score;
          classId = j - 4;
        }
      }
      if (maxScore > 0.45 && classId < _labels.length) {
        final label = IngredientLocalizer.localize(_labels[classId]);
        if (!foundLabels.contains(label)) foundLabels.add(label);
      }
    }

    if (mounted) setState(() => _isAnalyzing = false);
    if (foundLabels.isNotEmpty) {
      widget.onAnalysisComplete(foundLabels);
    }
  }

  Future<void> _refreshRecipes() async {
    if (widget.onRefreshRecipes == null || widget.inventoryNames.isEmpty) {
      return;
    }

    setState(() => _isRefreshingRecipes = true);
    try {
      await widget.onRefreshRecipes!.call();
    } finally {
      if (mounted) setState(() => _isRefreshingRecipes = false);
    }
  }

  void _showRecipeDetails(Recipe recipe) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          height: MediaQuery.of(context).size.height * 0.82,
          decoration: const BoxDecoration(
            color: _pageBackground,
            borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              children: [
                const SizedBox(height: 12),
                Container(
                  width: 48,
                  height: 5,
                  decoration: BoxDecoration(
                    color: Colors.black12,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: SizedBox(
                          height: 220,
                          child: _buildRecipeImage(recipe),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        recipe.title,
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF171C18),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        recipe.summary,
                        style: const TextStyle(
                          fontSize: 15,
                          height: 1.5,
                          color: _textMuted,
                        ),
                      ),
                      const SizedBox(height: 22),
                      _buildDetailSection(
                        title: 'Kullanılacak Malzemeler',
                        content: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: recipe.ingredients
                              .map(
                                (ingredient) => Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: Text(
                                    '• $ingredient',
                                    style: const TextStyle(
                                      fontSize: 16,
                                      height: 1.4,
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                      ),
                      const SizedBox(height: 18),
                      _buildDetailSection(
                        title: 'Hazırlanışı',
                        content: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: recipe.steps
                              .asMap()
                              .entries
                              .map(
                                (entry) => Padding(
                                  padding: const EdgeInsets.only(bottom: 14),
                                  child: Text(
                                    '${entry.key + 1}. ${entry.value}',
                                    style: const TextStyle(
                                      fontSize: 16,
                                      height: 1.5,
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildDetailSection({required String title, required Widget content}) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _surfaceColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFE8ECE7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: _primaryGreen,
            ),
          ),
          const SizedBox(height: 14),
          content,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _pageBackground,
      appBar: AppBar(
        backgroundColor: _pageBackground,
        elevation: 0,
        centerTitle: false,
        title: const Text(
          'Tarif Dolabı',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: Color(0xFF14631F),
          ),
        ),
        actions: [
          IconButton(
            onPressed: () {},
            icon: const Icon(Icons.notifications_none_rounded),
          ),
        ],
      ),
      body: widget.recipes.isEmpty
          ? _buildScannerView()
          : _buildRecipeListView(),
    );
  }

  Widget _buildScannerView() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          _buildHeroIntro(),
          const SizedBox(height: 24),
          _buildImagePickerArea(),
          const SizedBox(height: 28),
          const Text(
            'Henüz bir tarif üretilmedi.',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 20),
          ),
          const SizedBox(height: 10),
          const Text(
            'Dolabını buradan tarayabilir veya envanter sekmesinden mevcut ürünlerinle tarif üretebilirsin.',
            textAlign: TextAlign.center,
            style: TextStyle(color: _textMuted, height: 1.5),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroIntro() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          colors: [Color(0xFFEAF7E8), Colors.white],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.auto_awesome_rounded, color: _primaryGreen),
              SizedBox(width: 10),
              Text(
                'YZ Şef Önerileri',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF171C18),
                ),
              ),
            ],
          ),
          SizedBox(height: 12),
          Text(
            'Dolabındaki malzemelerle hazırlanabilecek tarifleri burada modern kartlar halinde göreceksin.',
            style: TextStyle(color: _textMuted, height: 1.5),
          ),
        ],
      ),
    );
  }

  Widget _buildImagePickerArea() {
    return Stack(
      alignment: Alignment.center,
      children: [
        GestureDetector(
          onTap: _isModelLoaded && !_isAnalyzing ? _pickImage : null,
          child: Container(
            height: 280,
            width: double.infinity,
            decoration: BoxDecoration(
              color: _isModelLoaded ? _surfaceColor : Colors.grey[100],
              borderRadius: BorderRadius.circular(30),
              border: Border.all(color: _softBorder),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: !_isModelLoaded
                ? const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(color: _primaryGreen),
                        SizedBox(height: 10),
                        Text(
                          'Model hazırlanıyor...',
                          style: TextStyle(color: _textMuted, fontSize: 12),
                        ),
                      ],
                    ),
                  )
                : _image == null
                ? const Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.add_photo_alternate_rounded,
                        size: 64,
                        color: _primaryGreen,
                      ),
                      SizedBox(height: 16),
                      Text(
                        'Buzdolabını Tara',
                        style: TextStyle(
                          color: _primaryGreen,
                          fontWeight: FontWeight.w700,
                          fontSize: 18,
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
                    'YZ analiz ediyor...',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildRecipeListView() {
    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 28),
      children: [
        _buildHeroIntro(),
        const SizedBox(height: 18),
        ...widget.recipes.map(_buildRecipeCard),
        const SizedBox(height: 10),
        _buildRefreshCard(),
      ],
    );
  }

  Widget _buildRecipeCard(Recipe recipe) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: _surfaceColor,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                SizedBox(
                  height: 170,
                  width: double.infinity,
                  child: _buildRecipeImage(recipe),
                ),
                Positioned(
                  top: 12,
                  right: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.access_time_rounded, size: 14),
                        const SizedBox(width: 4),
                        Text(
                          '${recipe.cookTimeMinutes} dk',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    recipe.title,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF171C18),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    recipe.summary,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: _textMuted,
                      fontSize: 14,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'KULLANILAN MALZEMELER',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                      color: _textMuted,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: recipe.matchedIngredients
                        .take(4)
                        .map(_buildIngredientChip)
                        .toList(),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () => _showRecipeDetails(recipe),
                      icon: const Icon(Icons.soup_kitchen_outlined, size: 18),
                      label: Text(recipe.actionLabel),
                      style: FilledButton.styleFrom(
                        backgroundColor: _primaryGreen,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                        ),
                        textStyle: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildIngredientChip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: _softGreen,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: _softBorder),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: _primaryGreen,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  Widget _buildRefreshCard() {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: const Color(0xFFF4F1EF),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.auto_awesome_rounded, color: _primaryGreen),
          ),
          const SizedBox(height: 16),
          const Text(
            'Daha fazla fikir mi arıyorsun?',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 10),
          const Text(
            'Yapay zeka şefimiz dolabındaki malzemelerle yeni ve yaratıcı kombinasyonlar oluşturabilir.',
            style: TextStyle(color: _textMuted, height: 1.5),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 18),
          OutlinedButton.icon(
            onPressed: _isRefreshingRecipes ? null : _refreshRecipes,
            icon: _isRefreshingRecipes
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh_rounded),
            label: const Text('Yeni Tarif Üret'),
            style: OutlinedButton.styleFrom(
              foregroundColor: _primaryGreen,
              side: const BorderSide(color: _primaryGreen),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
              ),
              textStyle: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecipeImage(Recipe recipe) {
    if (recipe.imageBytes != null && recipe.imageBytes!.isNotEmpty) {
      return Image.memory(recipe.imageBytes!, fit: BoxFit.cover);
    }

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF50331F), Color(0xFFCB8B48), Color(0xFFFFE1B1)],
          begin: Alignment.bottomLeft,
          end: Alignment.topRight,
        ),
      ),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.restaurant_menu_rounded,
                color: Colors.white,
                size: 42,
              ),
              const SizedBox(height: 12),
              Text(
                recipe.title,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
