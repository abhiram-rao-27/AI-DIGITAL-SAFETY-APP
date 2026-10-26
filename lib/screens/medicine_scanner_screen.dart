import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:provider/provider.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:image_picker/image_picker.dart';
import '../theme/app_theme.dart';
import '../services/voice_service.dart';
import '../services/database_service.dart';
import '../services/medicine_scanner_service.dart';
import '../models/medicine_record.dart';
import '../providers/medication_provider.dart';

class MedicineScannerScreen extends StatefulWidget {
  final MedicineScannerService? scannerService;
  final DatabaseService? databaseService;
  final VoiceService? voiceService;

  const MedicineScannerScreen({
    super.key,
    this.scannerService,
    this.databaseService,
    this.voiceService,
  });

  @override
  State<MedicineScannerScreen> createState() => _MedicineScannerScreenState();
}

class _MedicineScannerScreenState extends State<MedicineScannerScreen>
    with SingleTickerProviderStateMixin {
  late final MedicineScannerService _scannerService;
  late final DatabaseService _databaseService;
  late final VoiceService _voiceService;
  late final ImagePicker _imagePicker;
  late final AnimationController _laserAnimationController;

  bool _isScanning = false;
  bool _showResult = false;
  MedicineRecord? _currentRecord;
  MedicineRecord? _duplicateMatch;
  bool _markedAsTakenForToday = false;
  String? _matchedVaultMedName;
  List<MedicineRecord> _savedRecords = [];
  bool _isLoadingRecords = true;

  // Preset sample medicines for quick testing and accessibility
  final List<Map<String, String>> _sampleMedicines = [
    {
      'title': '💊 Paracetamol 500mg',
      'name': 'Paracetamol 500mg',
      'dosage': '500mg',
      'expiry': '2027-08-30',
      'batch': 'BATCH-54321',
    },
    {
      'title': '⚠️ Amoxicillin 250mg (Expired)',
      'name': 'Amoxicillin 250mg',
      'dosage': '250mg',
      'expiry': '2024-05-15',
      'batch': 'AMX-9988',
    },
    {
      'title': '🩸 Aspirin 75mg',
      'name': 'Aspirin 75mg',
      'dosage': '75mg',
      'expiry': '2028-01-10',
      'batch': 'ASP-1020',
    },
    {
      'title': '⚡ Vitamin D3 60K',
      'name': 'Vitamin D3 60K',
      'dosage': '60000 IU',
      'expiry': '2027-12-31',
      'batch': 'VIT-7744',
    },
    {
      'title': '🧪 Ibuprofen 200mg',
      'name': 'Ibuprofen 200mg',
      'dosage': '200mg',
      'expiry': '2026-10-15',
      'batch': 'IBU-3321',
    },
  ];

  @override
  void initState() {
    super.initState();
    _scannerService = widget.scannerService ?? MedicineScannerService();
    _databaseService = widget.databaseService ?? DatabaseService();
    _voiceService = widget.voiceService ?? VoiceService();
    _imagePicker = ImagePicker();

    _laserAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);

    _loadHistoryRecords();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      try {
        Provider.of<MedicationProvider>(context, listen: false).loadTodayMedications();
      } catch (_) {}
    });
  }

  @override
  void dispose() {
    _laserAnimationController.dispose();
    super.dispose();
  }

  Future<void> _loadHistoryRecords() async {
    try {
      final records = await _databaseService.getAllMedicineRecords();
      if (mounted) {
        setState(() {
          _savedRecords = records;
          _isLoadingRecords = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoadingRecords = false);
      }
    }
  }

  /// Initiates camera capture or simulated OCR processing.
  Future<void> _captureAndScan({ImageSource source = ImageSource.camera}) async {
    if (_isScanning) return;

    // Check if on web with camera vs gallery
    try {
      XFile? pickedFile;
      if (!kIsWeb) {
        pickedFile = await _imagePicker.pickImage(
          source: source,
          preferredCameraDevice: CameraDevice.rear,
          imageQuality: 90,
        );
        if (pickedFile == null) return;
      }

      setState(() {
        _isScanning = true;
        _showResult = false;
        _currentRecord = null;
        _duplicateMatch = null;
      });

      _voiceService.speak('Scanning medicine strip. Please hold steady.');

      ParsedMedicineInfo parsed;
      if (pickedFile != null) {
        parsed = await _scannerService.processImage(pickedFile.path);
      } else {
        // Web / Sim fallback
        await Future.delayed(const Duration(milliseconds: 1200));
        parsed = await _scannerService.processImage('');
      }

      final record = parsed.toMedicineRecord(imagePath: pickedFile?.path);
      await _displayScanResult(record);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isScanning = false);
      _voiceService.speak('Could not read medicine text. Please try again or enter details manually.');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Scan error: $e'),
          backgroundColor: AppTheme.gentleCoral,
        ),
      );
    }
  }

  /// Processes structured record and checks for expiry and duplicates in DB.
  Future<void> _displayScanResult(MedicineRecord record) async {
    MedicationProvider? medProvider;
    try {
      if (mounted) {
        medProvider = Provider.of<MedicationProvider>(context, listen: false);
      }
    } catch (_) {
      medProvider = null;
    }

    MedicineRecord? duplicate;
    MedicineRecord finalizedRecord = record;
    bool markedTakenForToday = false;
    String? matchedVaultName;

    try {
      duplicate = await _databaseService.findRecentDuplicateMedicine(
        record.medicineName,
        window: const Duration(hours: 24),
      );

      final insertedId = await _databaseService.insertMedicineRecord(record);
      finalizedRecord = record.copyWith(id: insertedId);

      // Check if scanned medicine matches any medicine in user's Emergency Vault list
      try {
        if (medProvider != null) {
          if (medProvider.vaultMedications.isEmpty) {
            await medProvider.loadTodayMedications();
          }
          matchedVaultName = medProvider.findMatchingVaultMedicine(record.medicineName);
          if (matchedVaultName != null) {
            await medProvider.markAsTaken(matchedVaultName);
            if (matchedVaultName.toLowerCase() != record.medicineName.toLowerCase()) {
              await medProvider.markAsTaken(record.medicineName);
            }
            await _databaseService.updateMedicineTakenStatus(insertedId, true);
            finalizedRecord = finalizedRecord.copyWith(isTaken: true);
            markedTakenForToday = true;
          }
        }
      } catch (e) {
        debugPrint('[MedicineScannerScreen] Provider matching notice: $e');
      }

      await _loadHistoryRecords();
    } catch (e) {
      debugPrint('[MedicineScannerScreen] DB storage notice: $e');
    }

    if (!mounted) return;

    setState(() {
      _isScanning = false;
      _currentRecord = finalizedRecord;
      _duplicateMatch = duplicate;
      _markedAsTakenForToday = markedTakenForToday;
      _matchedVaultMedName = matchedVaultName;
      _showResult = true;
    });

    // Voice announcement
    try {
      if (finalizedRecord.isExpired) {
        _voiceService.speak(
          'Warning! Expired medicine detected. ${finalizedRecord.medicineName} expired on ${finalizedRecord.expiryDate}. Do not consume.',
        );
      } else if (markedTakenForToday) {
        _voiceService.speak(
          'Medicine scan complete. ${finalizedRecord.medicineName} matches your scheduled medication ${matchedVaultName ?? ""} and has been marked as taken for today.',
        );
      } else if (duplicate != null) {
        _voiceService.speak(
          'Notice: ${finalizedRecord.medicineName} was already scanned recently. Expiry date is ${finalizedRecord.expiryDate ?? "not listed"}.',
        );
      } else {
        _voiceService.speak(
          'Medicine scan complete. ${finalizedRecord.medicineName}. Valid medicine. Expiry date is ${finalizedRecord.expiryDate ?? "not listed"}.',
        );
      }
    } catch (_) {}
  }


  /// Applies a quick test medicine preset.
  void _applySampleMedicine(Map<String, String> sample) {
    final record = MedicineRecord(
      medicineName: sample['name']!,
      dosage: sample['dosage'],
      expiryDate: sample['expiry'],
      batchNumber: sample['batch'],
      scanDate: DateFormat('yyyy-MM-dd HH:mm').format(DateTime.now()),
    );
    _displayScanResult(record);
  }

  void _rescan() {
    setState(() {
      _showResult = false;
      _currentRecord = null;
      _duplicateMatch = null;
      _markedAsTakenForToday = false;
      _matchedVaultMedName = null;
    });
  }

  Future<void> _markAsTaken() async {
    if (_currentRecord?.id == null) return;
    MedicationProvider? medProvider;
    try {
      if (mounted) {
        medProvider = Provider.of<MedicationProvider>(context, listen: false);
      }
    } catch (_) {
      medProvider = null;
    }
    await _databaseService.updateMedicineTakenStatus(_currentRecord!.id!, true);
    try {
      if (medProvider != null) {
        await medProvider.markAsTaken(_currentRecord!.medicineName);
      }
    } catch (_) {}
    await _loadHistoryRecords();

    if (!mounted) return;
    setState(() {
      _currentRecord = _currentRecord!.copyWith(isTaken: true);
      _markedAsTakenForToday = true;
    });

    _voiceService.speak('Marked ${_currentRecord!.medicineName} as taken.');
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('✅ Marked as taken!'),
        backgroundColor: AppTheme.softMint,
        duration: Duration(seconds: 3),
      ),
    );
  }

  Future<void> _addToVault() async {
    if (_currentRecord == null) return;
    final success = await _databaseService.addMedicineToEmergencyVault(_currentRecord!.medicineName);
    
    if (!mounted) return;
    if (success) {
      try {
        Provider.of<MedicationProvider>(context, listen: false).loadTodayMedications();
      } catch (_) {}
      _voiceService.speak('Added ${_currentRecord!.medicineName} to Emergency Vault.');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('🛡️ "${_currentRecord!.medicineName}" saved to Emergency Vault!'),
          backgroundColor: AppTheme.calmBlue,
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  void _showManualEntryDialog() {
    final nameCtrl = TextEditingController();
    final dosageCtrl = TextEditingController();
    final expiryCtrl = TextEditingController();
    final batchCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.medication_liquid_rounded, color: AppTheme.calmBlue, size: 28),
            SizedBox(width: 10),
            Text(
              'Enter Medicine',
              style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.charcoal),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Medicine Name *',
                  hintText: 'e.g. Paracetamol, Dolo, Calpol',
                  prefixIcon: Icon(Icons.medication),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: dosageCtrl,
                decoration: const InputDecoration(
                  labelText: 'Dosage',
                  hintText: 'e.g. 500mg, 10ml',
                  prefixIcon: Icon(Icons.scale),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: expiryCtrl,
                decoration: const InputDecoration(
                  labelText: 'Expiry Date (YYYY-MM-DD or MM/YY)',
                  hintText: 'e.g. 2027-06-30 or 06/27',
                  prefixIcon: Icon(Icons.calendar_today),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: batchCtrl,
                decoration: const InputDecoration(
                  labelText: 'Batch Number',
                  hintText: 'e.g. B-12345',
                  prefixIcon: Icon(Icons.qr_code),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel', style: TextStyle(fontSize: 16)),
          ),
          ElevatedButton(
            onPressed: () {
              final name = nameCtrl.text.trim();
              if (name.isEmpty) return;
              Navigator.of(ctx).pop();

              final record = MedicineRecord(
                medicineName: name,
                dosage: dosageCtrl.text.trim().isNotEmpty ? dosageCtrl.text.trim() : null,
                expiryDate: expiryCtrl.text.trim().isNotEmpty ? expiryCtrl.text.trim() : null,
                batchNumber: batchCtrl.text.trim().isNotEmpty ? batchCtrl.text.trim() : null,
                scanDate: DateFormat('yyyy-MM-dd HH:mm').format(DateTime.now()),
              );
              _displayScanResult(record);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.calmBlue,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            ),
            child: const Text('Save & Check', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.creamWhite,
      appBar: AppBar(
        backgroundColor: AppTheme.calmBlue,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white, size: 28),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Text(
          '💊 ${tr('scan_medicine')}',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 22,
          ),
        ),
        centerTitle: true,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_note, color: Colors.white, size: 30),
            tooltip: 'Enter medicine manually',
            onPressed: _showManualEntryDialog,
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            // Camera / Viewfinder Viewport
            _buildCameraViewport(),

            // Primary Scan Actions (Elderly-Friendly Large Buttons)
            _buildActionButtons(),

            // Quick Preset Samples Carousel
            _buildQuickPresetsSection(),

            // Scanned Result Card
            if (_showResult && _currentRecord != null)
              _buildResultCard(_currentRecord!),

            // Previously Scanned Medicines History Accordion
            _buildHistoryAccordion(),

            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  Widget _buildCameraViewport() {
    return Container(
      width: double.infinity,
      height: 280,
      color: const Color(0xFF1E242B),
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (_isScanning)
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: const [
                CircularProgressIndicator(
                  color: AppTheme.softMint,
                  strokeWidth: 4,
                ),
                SizedBox(height: 20),
                Text(
                  '🔍 Reading medicine details...',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 6),
                Text(
                  'Extracting Name, Expiry & Dosage',
                  style: TextStyle(color: AppTheme.lightGray, fontSize: 14),
                ),
              ],
            )
          else
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: const [
                Icon(
                  Icons.document_scanner_rounded,
                  color: Colors.white70,
                  size: 68,
                ),
                SizedBox(height: 12),
                Text(
                  'Align medicine strip inside frame',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Make sure expiry date & name are clearly visible',
                  style: TextStyle(color: AppTheme.softGray, fontSize: 13),
                ),
              ],
            ),

          // Corner Brackets Overlay
          _buildCornerBrackets(),

          // Animated Laser Line
          if (!_isScanning)
            AnimatedBuilder(
              animation: _laserAnimationController,
              builder: (context, child) {
                return Positioned(
                  top: 30 + (_laserAnimationController.value * 210),
                  left: 40,
                  right: 40,
                  child: Container(
                    height: 3,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          AppTheme.softMint.withValues(alpha: 0.1),
                          AppTheme.softMint,
                          AppTheme.softMint.withValues(alpha: 0.1),
                        ],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppTheme.softMint.withValues(alpha: 0.6),
                          blurRadius: 8,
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
    );
  }

  Widget _buildCornerBrackets() {
    const size = 32.0;
    const thickness = 5.0;
    const bracketColor = AppTheme.softMint;

    return IgnorePointer(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        child: Stack(
          children: [
            // Top Left
            Positioned(
              top: 0,
              left: 0,
              child: Container(width: size, height: thickness, color: bracketColor),
            ),
            Positioned(
              top: 0,
              left: 0,
              child: Container(width: thickness, height: size, color: bracketColor),
            ),
            // Top Right
            Positioned(
              top: 0,
              right: 0,
              child: Container(width: size, height: thickness, color: bracketColor),
            ),
            Positioned(
              top: 0,
              right: 0,
              child: Container(width: thickness, height: size, color: bracketColor),
            ),
            // Bottom Left
            Positioned(
              bottom: 0,
              left: 0,
              child: Container(width: size, height: thickness, color: bracketColor),
            ),
            Positioned(
              bottom: 0,
              left: 0,
              child: Container(width: thickness, height: size, color: bracketColor),
            ),
            // Bottom Right
            Positioned(
              bottom: 0,
              right: 0,
              child: Container(width: size, height: thickness, color: bracketColor),
            ),
            Positioned(
              bottom: 0,
              right: 0,
              child: Container(width: thickness, height: size, color: bracketColor),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionButtons() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        children: [
          // Primary Large Camera Scan Button (Min 56px height)
          SizedBox(
            width: double.infinity,
            height: 56,
            child: ElevatedButton.icon(
              onPressed: _isScanning ? null : () => _captureAndScan(source: ImageSource.camera),
              icon: const Icon(Icons.camera_alt, size: 28),
              label: const Text(
                'Scan Medicine Strip',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.calmBlue,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                elevation: 3,
              ),
            ),
          ),
          const SizedBox(height: 10),

          // Secondary Row: Upload Photo & Manual Input
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _isScanning ? null : () => _captureAndScan(source: ImageSource.gallery),
                  icon: const Icon(Icons.photo_library, size: 22, color: AppTheme.charcoal),
                  label: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'Upload Photo',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppTheme.charcoal),
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    side: const BorderSide(color: AppTheme.softGray),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _showManualEntryDialog,
                  icon: const Icon(Icons.keyboard, size: 22, color: AppTheme.calmBlue),
                  label: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'Enter Manually',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppTheme.calmBlue),
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    side: const BorderSide(color: AppTheme.calmBlue),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildQuickPresetsSection() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '⚡ Quick Test Samples (Tap to Verify):',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: AppTheme.charcoal,
            ),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _sampleMedicines.map((sample) {
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ActionChip(
                    label: Text(
                      sample['title']!,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    backgroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                      side: const BorderSide(color: AppTheme.lightGray),
                    ),
                    onPressed: () => _applySampleMedicine(sample),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResultCard(MedicineRecord record) {
    final isExpired = record.isExpired;
    final isDuplicate = _duplicateMatch != null;

    return Container(
      padding: const EdgeInsets.all(20),
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isExpired ? AppTheme.gentleCoral : AppTheme.softMint,
          width: 2.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: Title & Voice Speak
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  record.medicineName,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.charcoal,
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.volume_up, color: AppTheme.calmBlue, size: 30),
                tooltip: 'Read details aloud',
                onPressed: () {
                  final status = isExpired ? 'Expired. Do not take!' : 'Valid and safe.';
                  _voiceService.speak(
                    '${record.medicineName}. Status: $status. Expiry date: ${record.expiryDate ?? "Not specified"}. Dosage: ${record.dosage ?? "As prescribed"}.',
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Validity Badge
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: isExpired ? AppTheme.gentleCoral : AppTheme.softMint,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(
                  isExpired ? Icons.warning_rounded : Icons.check_circle_rounded,
                  color: Colors.white,
                  size: 24,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isExpired
                        ? '⚠️ WARNING: EXPIRED MEDICINE (Do Not Take!)'
                        : '✅ Medicine is Valid (Safe to Take)',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Visual confirmation when marked as taken for today
          if (_markedAsTakenForToday) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFE8F5E9),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.softMint, width: 2),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: const BoxDecoration(
                      color: AppTheme.softMint,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.check_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Marked as taken for today',
                          style: TextStyle(
                            color: Color(0xFF1B5E20),
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                        if (_matchedVaultMedName != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            'Matched scheduled medicine: "$_matchedVaultMedName"',
                            style: const TextStyle(
                              color: Color(0xFF2E7D32),
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],

          // Duplicate Scan Notice Banner
          if (isDuplicate) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: AppTheme.goldenYellow.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppTheme.goldenYellow),
              ),
              child: Row(
                children: [
                  const Icon(Icons.info_outline, color: AppTheme.charcoal, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Notice: Scanned previously on ${_duplicateMatch?.scanDate ?? "recently"}.',
                      style: const TextStyle(
                        color: AppTheme.charcoal,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 16),

          // Details List
          _buildInfoLine('Dosage', record.dosage ?? 'As prescribed'),
          _buildInfoLine('Expiry Date', record.expiryDate ?? 'Not specified'),
          _buildInfoLine('Batch No.', record.batchNumber ?? 'N/A'),
          _buildInfoLine('Scanned At', record.scanDate),

          const SizedBox(height: 20),

          // Action Buttons: Rescan, Mark Taken, Save to Vault
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < 340) {
                return Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _rescan,
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            child: const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text('Rescan', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: record.isTaken ? null : _markAsTaken,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.softMint,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                record.isTaken ? 'Taken ✓' : 'Mark Taken',
                                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _addToVault,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.calmBlue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'Add to Vault',
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _rescan,
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('Rescan', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: record.isTaken ? null : _markAsTaken,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.softMint,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          record.isTaken ? 'Taken ✓' : 'Mark Taken',
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _addToVault,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.calmBlue,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'Add Vault',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildInfoLine(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: AppTheme.softGray,
                fontSize: 14,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                color: AppTheme.charcoal,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryAccordion() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Card(
        color: Colors.white,
        elevation: 1,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: ExpansionTile(
          initiallyExpanded: false,
          leading: const Icon(Icons.history_rounded, color: AppTheme.calmBlue, size: 26),
          title: Text(
            '📋 Previously Scanned (${_savedRecords.length})',
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 17,
              color: AppTheme.charcoal,
            ),
          ),
          children: [
            if (_isLoadingRecords)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_savedRecords.isEmpty)
              const Padding(
                padding: EdgeInsets.all(20),
                child: Text(
                  'No medicines scanned yet. Scan a medicine strip above to get started.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppTheme.softGray, fontSize: 14),
                ),
              )
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _savedRecords.length,
                separatorBuilder: (context, index) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final item = _savedRecords[index];
                  final isExpired = item.isExpired;

                  return ListTile(
                    leading: CircleAvatar(
                      backgroundColor: isExpired
                          ? AppTheme.gentleCoral.withValues(alpha: 0.15)
                          : AppTheme.softMint.withValues(alpha: 0.15),
                      child: Icon(
                        isExpired ? Icons.warning_amber_rounded : Icons.medication,
                        color: isExpired ? AppTheme.gentleCoral : AppTheme.softMint,
                      ),
                    ),
                    title: Text(
                      item.medicineName,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    subtitle: Text(
                      'Expiry: ${item.expiryDate ?? "N/A"} • Scanned: ${item.scanDate.split(" ").first}',
                      style: const TextStyle(fontSize: 13),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: item.isTaken
                                ? AppTheme.calmBlue
                                : (isExpired ? AppTheme.gentleCoral : AppTheme.softMint),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            item.isTaken ? 'Taken' : (isExpired ? 'Expired' : 'Valid'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline, size: 20, color: AppTheme.softGray),
                          onPressed: () async {
                            if (item.id != null) {
                              await _databaseService.deleteMedicineRecord(item.id!);
                              await _loadHistoryRecords();
                            }
                          },
                        ),
                      ],
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}
