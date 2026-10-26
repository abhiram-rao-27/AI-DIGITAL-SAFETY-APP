import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../theme/app_theme.dart';
import '../services/voice_service.dart';
import '../services/open_food_facts_service.dart';

class FoodScannerScreen extends StatefulWidget {
  final OpenFoodFactsService? foodService;
  const FoodScannerScreen({super.key, this.foodService});

  @override
  State<FoodScannerScreen> createState() => _FoodScannerScreenState();
}

class _FoodScannerScreenState extends State<FoodScannerScreen>
    with SingleTickerProviderStateMixin {
  late final OpenFoodFactsService _foodService;
  late final VoiceService _voiceService;
  late final TextEditingController _barcodeInputController;
  late final AnimationController _scanAnimationController;

  MobileScannerController? _scannerController;
  bool _cameraInitialized = false;
  bool _cameraError = false;
  String _cameraErrorMessage = '';

  bool _isLoading = false;
  bool _flashEnabled = false;
  bool _showResult = false;
  String? _errorMessage;
  FoodProduct? _scannedProduct;
  String _scanDate = '';

  // Preset popular test barcodes for rapid testing on Web / Simulators / Devices
  final List<Map<String, String>> _sampleProducts = [
    {'name': '🍪 Cookies', 'code': '737628064502'},
    {'name': '🍫 Nutella', 'code': '3017620422003'},
    {'name': '🥤 Coca-Cola', 'code': '5449000000996'},
    {'name': '🧃 Fruit Juice', 'code': '3250390002885'},
    {'name': '🥛 Milk', 'code': '3274080005003'},
    {'name': '❓ Invalid Item', 'code': '0000000000000'},
  ];

  @override
  void initState() {
    super.initState();
    _foodService = widget.foodService ?? OpenFoodFactsService();
    _voiceService = VoiceService();
    _barcodeInputController = TextEditingController();

    _scanAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);

    _initScanner();
  }

  void _initScanner() {
    try {
      _scannerController = MobileScannerController(
        autoStart: true,
        detectionSpeed: DetectionSpeed.normal,
        facing: CameraFacing.back,
        torchEnabled: false,
      );
      _cameraInitialized = true;
    } catch (e) {
      debugPrint('[FoodScannerScreen] Scanner init notice: $e');
      _cameraError = true;
      _cameraErrorMessage = e.toString();
    }
  }

  @override
  void dispose() {
    _scanAnimationController.dispose();
    _barcodeInputController.dispose();
    try {
      _scannerController?.dispose();
    } catch (e) {
      debugPrint('[FoodScannerScreen] Error disposing scanner: $e');
    }
    super.dispose();
  }

  /// Processes barcode from camera scan, manual input, or quick test pills.
  Future<void> _processBarcode(String barcode) async {
    final cleanBarcode = barcode.trim();
    if (cleanBarcode.isEmpty || _isLoading) return;

    // Dismiss keyboard if open
    FocusScope.of(context).unfocus();

    setState(() {
      _isLoading = true;
      _showResult = false;
      _errorMessage = null;
      _scannedProduct = null;
    });

    _voiceService.speak('Searching for food product details...');

    try {
      final product = await _foodService.fetchProduct(cleanBarcode);

      if (!mounted) return;

      if (product != null) {
        setState(() {
          _scannedProduct = product;
          _isLoading = false;
          _showResult = true;
          _errorMessage = null;
          _scanDate = DateFormat('yyyy-MM-dd').format(DateTime.now());
        });

        final grade = product.nutritionGrade != null
            ? 'Nutrition grade ${product.nutritionGrade!.toUpperCase()}'
            : 'Nutrition grade not available';
        _voiceService.speak('Found ${product.productName}. $grade.');
      } else {
        setState(() {
          _scannedProduct = null;
          _isLoading = false;
          _showResult = true;
          _errorMessage = 'Product not found. Please try again.';
        });

        _voiceService.speak('Product not found. Please try again.');

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Product not found. Please try again.'),
              backgroundColor: AppTheme.gentleCoral,
              duration: Duration(seconds: 3),
            ),
          );
        }
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _showResult = true;
        _errorMessage = 'Error fetching product. Please check connection and try again.';
      });
      _voiceService.speak('Error fetching product. Please try again.');
    }
  }

  Future<void> _toggleFlash() async {
    if (_scannerController == null) return;
    try {
      await _scannerController!.toggleTorch();
      setState(() {
        _flashEnabled = !_flashEnabled;
      });
    } catch (e) {
      debugPrint('[FoodScannerScreen] Torch not available on this platform: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Flashlight is not available on this device/browser.'),
            duration: Duration(seconds: 2),
          ),
        );
      }
    }
  }

  void _resetScan() {
    setState(() {
      _showResult = false;
      _isLoading = false;
      _scannedProduct = null;
      _errorMessage = null;
    });
    _barcodeInputController.clear();
  }

  void _showManualBarcodeDialog() {
    final TextEditingController dialogController =
        TextEditingController(text: _barcodeInputController.text);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.qr_code, color: AppTheme.calmBlue),
            SizedBox(width: 8),
            Text(
              'Enter Barcode',
              style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.charcoal),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Type or paste any food product barcode number:',
              style: TextStyle(color: AppTheme.softGray, fontSize: 14),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: dialogController,
              autofocus: true,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Barcode Number',
                hintText: 'e.g. 737628064502 or 3017620422003',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.numbers),
              ),
              onSubmitted: (val) {
                Navigator.of(ctx).pop();
                if (val.trim().isNotEmpty) {
                  _processBarcode(val.trim());
                }
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final code = dialogController.text.trim();
              Navigator.of(ctx).pop();
              if (code.isNotEmpty) {
                _processBarcode(code);
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.calmBlue,
              foregroundColor: Colors.white,
            ),
            child: const Text('Fetch Product'),
          ),
        ],
      ),
    );
  }

  Color _getGradeColor(String? grade) {
    switch (grade?.toLowerCase()) {
      case 'a':
        return const Color(0xFF1E824C);
      case 'b':
        return const Color(0xFF4CAF50);
      case 'c':
        return const Color(0xFFFFB300);
      case 'd':
        return const Color(0xFFFF9800);
      case 'e':
        return const Color(0xFFE53935);
      default:
        return AppTheme.softGray;
    }
  }

  String _getGradeLabel(String? grade) {
    if (grade == null || grade.isEmpty) {
      return 'GRADE N/A';
    }
    return 'NUTRI-SCORE ${grade.toUpperCase()}';
  }

  String _getSafetySummary(String? grade) {
    switch (grade?.toLowerCase()) {
      case 'a':
        return '🌟 Excellent nutritional quality';
      case 'b':
        return '✅ Good nutritional balance';
      case 'c':
        return '⚖️ Moderate nutritional quality';
      case 'd':
        return '⚠️ Consume in moderation (higher sugar/fat)';
      case 'e':
        return '⛔ Low nutritional quality (limit intake)';
      default:
        return 'ℹ️ Nutritional details provided below';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.creamWhite,
      appBar: AppBar(
        backgroundColor: AppTheme.calmBlue,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Text(
          '📷 ${tr('scan_food')}',
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.keyboard, color: Colors.white),
            tooltip: 'Enter barcode manually',
            onPressed: _showManualBarcodeDialog,
          ),
        ],
      ),
      body: Stack(
        children: [
          Column(
            children: [
              // Top Manual Barcode Quick Search Bar
              Container(
                color: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _barcodeInputController,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          hintText: 'Enter food barcode (e.g. 737628064502)',
                          prefixIcon: const Icon(Icons.qr_code_scanner, color: AppTheme.calmBlue),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          filled: true,
                          fillColor: AppTheme.creamWhite,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                          suffixIcon: _barcodeInputController.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear, size: 18),
                                  onPressed: () {
                                    setState(() {
                                      _barcodeInputController.clear();
                                    });
                                  },
                                )
                              : null,
                        ),
                        onChanged: (text) => setState(() {}),
                        onSubmitted: (val) {
                          if (val.trim().isNotEmpty) {
                            _processBarcode(val.trim());
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: () {
                        final text = _barcodeInputController.text.trim();
                        if (text.isNotEmpty) {
                          _processBarcode(text);
                        } else {
                          _showManualBarcodeDialog();
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.calmBlue,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text('Search', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
              ),

              // Scanner Viewport Area
              Expanded(
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // Camera / Scanner View with graceful web & error fallback
                    if (_cameraInitialized && !_cameraError && _scannerController != null)
                      MobileScanner(
                        controller: _scannerController!,
                        errorBuilder: (context, error) {
                          return _buildCameraFallback(error.errorDetails?.message ?? error.toString());
                        },
                        placeholderBuilder: (context) {
                          return _buildCameraPlaceholder();
                        },
                        onDetect: (BarcodeCapture capture) {
                          if (_isLoading || _showResult) return;
                          final List<Barcode> barcodes = capture.barcodes;
                          for (final barcode in barcodes) {
                            if (barcode.rawValue != null && barcode.rawValue!.isNotEmpty) {
                              _processBarcode(barcode.rawValue!);
                              break;
                            }
                          }
                        },
                      )
                    else
                      _buildCameraFallback(_cameraErrorMessage),

                    // Viewfinder Scan Frame & Laser Line
                    _buildViewfinderOverlay(),

                    // Floating Hint
                    Positioned(
                      bottom: 16,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          'Point camera at barcode or tap a quick test below',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Quick Test Sample Chips Carousel
              Container(
                color: Colors.white,
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '⚡ Quick Test Samples (Tap to Scan):',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: AppTheme.charcoal,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: _sampleProducts.map((sample) {
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ActionChip(
                              label: Text(sample['name']!),
                              avatar: const Icon(Icons.fastfood, size: 16, color: AppTheme.calmBlue),
                              backgroundColor: AppTheme.creamWhite,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                                side: const BorderSide(color: AppTheme.softGray, width: 0.5),
                              ),
                              onPressed: () {
                                _barcodeInputController.text = sample['code']!;
                                _processBarcode(sample['code']!);
                              },
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                ),
              ),

              // Bottom Actions Bar
              Container(
                color: Colors.white,
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
                child: Row(
                  children: [
                    // Flash / Torch Toggle
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _toggleFlash,
                        icon: Icon(
                          _flashEnabled ? Icons.flash_on : Icons.flash_off,
                          color: _flashEnabled ? AppTheme.goldenYellow : AppTheme.charcoal,
                        ),
                        label: Text(
                          _flashEnabled ? 'Flash ON' : 'Flash OFF',
                          style: TextStyle(
                            color: _flashEnabled ? AppTheme.goldenYellow : AppTheme.charcoal,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          side: BorderSide(
                            color: _flashEnabled ? AppTheme.goldenYellow : AppTheme.softGray,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    // Test / Manual Barcode Trigger
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _showManualBarcodeDialog,
                        icon: const Icon(Icons.edit_note, size: 20),
                        label: const Text(
                          'Enter Code',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.calmBlue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          // Loading Progress Indicator Overlay
          if (_isLoading)
            Container(
              color: Colors.black.withValues(alpha: 0.75),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.2),
                        blurRadius: 16,
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: const [
                      CircularProgressIndicator(
                        color: AppTheme.calmBlue,
                        strokeWidth: 4,
                      ),
                      SizedBox(height: 20),
                      Text(
                        'Fetching Food Details...',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.charcoal,
                        ),
                      ),
                      SizedBox(height: 6),
                      Text(
                        'Checking Open Food Facts database',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppTheme.softGray,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          // Result Bottom Sheet Overlay
          if (_showResult)
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.8,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.25),
                      blurRadius: 20,
                      offset: const Offset(0, -4),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Sheet Drag Bar & Close Header
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Icon(
                                _scannedProduct != null
                                    ? Icons.verified
                                    : Icons.warning_amber_rounded,
                                color: _scannedProduct != null
                                    ? AppTheme.softMint
                                    : AppTheme.gentleCoral,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                _scannedProduct != null ? 'Product Details' : 'Scan Notice',
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.charcoal,
                                ),
                              ),
                            ],
                          ),
                          IconButton(
                            icon: const Icon(Icons.close, size: 24, color: AppTheme.charcoal),
                            onPressed: _resetScan,
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1),

                    // Sheet Body
                    Flexible(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(16),
                        child: _scannedProduct != null
                            ? _buildProductSuccessContent(_scannedProduct!)
                            : _buildProductNotFoundContent(),
                      ),
                    ),

                    // Sheet Bottom Action Button
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton(
                          onPressed: _resetScan,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.calmBlue,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: Text(
                            _scannedProduct != null ? 'Scan Another Item' : 'Try Again',
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                        ),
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

  Widget _buildProductSuccessContent(FoodProduct product) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Product Name & Voice readout
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                product.productName,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.charcoal,
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.volume_up, color: AppTheme.calmBlue, size: 28),
              tooltip: 'Speak product details',
              onPressed: () {
                final grade = product.nutritionGrade != null
                    ? 'Nutrition grade ${product.nutritionGrade!.toUpperCase()}'
                    : 'Nutrition grade not available';
                _voiceService.speak('${product.productName}. $grade.');
              },
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Nutri-Score Grade & Barcode Badge
        Wrap(
          spacing: 12,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: _getGradeColor(product.nutritionGrade),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                _getGradeLabel(product.nutritionGrade),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ),
            if (product.barcode.isNotEmpty)
              Text(
                'Barcode: ${product.barcode}',
                style: const TextStyle(
                  color: AppTheme.softGray,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
          ],
        ),

        const SizedBox(height: 12),

        // Safety / Health Summary banner
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: _getGradeColor(product.nutritionGrade).withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: _getGradeColor(product.nutritionGrade).withValues(alpha: 0.4),
            ),
          ),
          child: Text(
            _getSafetySummary(product.nutritionGrade),
            style: TextStyle(
              color: _getGradeColor(product.nutritionGrade),
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
        ),

        const SizedBox(height: 16),

        const Text(
          'Nutritional Breakdown (per 100g):',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 15,
            color: AppTheme.charcoal,
          ),
        ),
        const SizedBox(height: 10),

        // Nutrients Grid
        GridView.count(
          crossAxisCount: 2,
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          childAspectRatio: 2.1,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            _buildNutrientCard(
              'Calories',
              product.energyKcal != null ? '${product.energyKcal!.toStringAsFixed(0)} kcal' : 'N/A',
              Icons.local_fire_department,
              AppTheme.warmPeach,
            ),
            _buildNutrientCard(
              'Sugars',
              product.sugars != null ? '${product.sugars!.toStringAsFixed(1)} g' : 'N/A',
              Icons.cake,
              AppTheme.gentleCoral,
            ),
            _buildNutrientCard(
              'Fat',
              product.fat != null ? '${product.fat!.toStringAsFixed(1)} g' : 'N/A',
              Icons.opacity,
              AppTheme.goldenYellow,
            ),
            _buildNutrientCard(
              'Saturated Fat',
              product.saturatedFat != null ? '${product.saturatedFat!.toStringAsFixed(1)} g' : 'N/A',
              Icons.warning_amber,
              AppTheme.warmPeach,
            ),
            _buildNutrientCard(
              'Protein',
              product.proteins != null ? '${product.proteins!.toStringAsFixed(1)} g' : 'N/A',
              Icons.fitness_center,
              AppTheme.softMint,
            ),
            _buildNutrientCard(
              'Salt',
              product.salt != null ? '${product.salt!.toStringAsFixed(2)} g' : 'N/A',
              Icons.grain,
              AppTheme.calmBlue,
            ),
          ],
        ),

        if (_scanDate.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            'Scanned on $_scanDate',
            style: const TextStyle(color: AppTheme.softGray, fontSize: 12),
          ),
        ],
      ],
    );
  }

  Widget _buildProductNotFoundContent() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const SizedBox(height: 12),
        const Icon(
          Icons.sentiment_dissatisfied_outlined,
          size: 64,
          color: AppTheme.gentleCoral,
        ),
        const SizedBox(height: 16),
        Text(
          _errorMessage ?? 'Product not found. Please try again.',
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: AppTheme.charcoal,
          ),
        ),
        const SizedBox(height: 10),
        const Text(
          'We could not locate this item in the Open Food Facts database. Please ensure the barcode number is correct, or try one of the quick test samples below.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppTheme.softGray, fontSize: 14, height: 1.4),
        ),
        const SizedBox(height: 18),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: _sampleProducts.take(3).map((sample) {
            return ElevatedButton.icon(
              onPressed: () {
                _barcodeInputController.text = sample['code']!;
                _processBarcode(sample['code']!);
              },
              icon: const Icon(Icons.fastfood, size: 16),
              label: Text('Test ${sample['name']}'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.creamWhite,
                foregroundColor: AppTheme.charcoal,
                elevation: 0,
                side: const BorderSide(color: AppTheme.calmBlue),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildNutrientCard(String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.creamWhite,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.lightGray),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: color.withValues(alpha: 0.2),
            child: Icon(icon, size: 18, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 11,
                    color: AppTheme.softGray,
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.charcoal,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildViewfinderOverlay() {
    return IgnorePointer(
      child: Center(
        child: Container(
          width: 260,
          height: 200,
          decoration: BoxDecoration(
            border: Border.all(color: AppTheme.goldenYellow.withValues(alpha: 0.8), width: 2),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Stack(
            children: [
              // Animated laser scanner beam
              AnimatedBuilder(
                animation: _scanAnimationController,
                builder: (context, child) {
                  return Positioned(
                    top: _scanAnimationController.value * 180,
                    left: 0,
                    right: 0,
                    child: Container(
                      height: 3,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            AppTheme.goldenYellow.withValues(alpha: 0.1),
                            AppTheme.goldenYellow,
                            AppTheme.goldenYellow.withValues(alpha: 0.1),
                          ],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: AppTheme.goldenYellow.withValues(alpha: 0.6),
                            blurRadius: 6,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCameraPlaceholder() {
    return Container(
      color: Colors.black87,
      child: const Center(
        child: CircularProgressIndicator(color: AppTheme.goldenYellow),
      ),
    );
  }

  Widget _buildCameraFallback(String error) {
    return Container(
      color: const Color(0xFF1E242B),
      padding: const EdgeInsets.all(24),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.camera_alt_outlined, color: AppTheme.goldenYellow, size: 56),
            const SizedBox(height: 12),
            const Text(
              'Barcode Scanner Active',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Use the search bar above or choose a test sample below to scan instantly.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.lightGray,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}