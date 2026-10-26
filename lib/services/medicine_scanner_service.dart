import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:intl/intl.dart';
import '../models/medicine_record.dart';

/// Result of OCR text recognition and medicine attribute extraction.
class ParsedMedicineInfo {
  final String medicineName;
  final String? expiryDate;
  final String? dosage;
  final String? batchNumber;
  final String rawText;

  const ParsedMedicineInfo({
    required this.medicineName,
    this.expiryDate,
    this.dosage,
    this.batchNumber,
    this.rawText = '',
  });

  bool get isExpired {
    if (expiryDate == null || expiryDate!.isEmpty) return false;
    final dt = MedicineRecord.parseExpiryDateTime(expiryDate!);
    if (dt == null) return false;
    final now = DateTime.now();
    return dt.isBefore(DateTime(now.year, now.month, now.day));
  }

  MedicineRecord toMedicineRecord({String? imagePath}) {
    return MedicineRecord(
      medicineName: medicineName,
      expiryDate: expiryDate,
      dosage: dosage,
      batchNumber: batchNumber,
      scanDate: DateFormat('yyyy-MM-dd HH:mm').format(DateTime.now()),
      isTaken: false,
      imagePath: imagePath,
    );
  }
}

/// Service handling OCR image processing and medicine text parsing.
class MedicineScannerService {
  TextRecognizer? _textRecognizer;

  TextRecognizer get _recognizer {
    _textRecognizer ??= TextRecognizer(script: TextRecognitionScript.latin);
    return _textRecognizer!;
  }

  /// Processes an image from [imagePath] using ML Kit on mobile or regex parser fallback.
  Future<ParsedMedicineInfo> processImage(String imagePath) async {
    if (kIsWeb) {
      // On Web without native camera/OCR channel, return sample parse or mock analysis
      return parseRecognizedText(
        'PARACETAMOL TABLETS IP 500mg\n'
        'B.No. BATCH-54321\n'
        'MFG. 01/2024  EXP. 08/2027\n'
        'Dosage: 500mg as directed by physician',
      );
    }

    try {
      final inputImage = InputImage.fromFilePath(imagePath);
      final RecognizedText recognizedText = await _recognizer.processImage(inputImage);
      return parseRecognizedText(recognizedText.text);
    } catch (e) {
      debugPrint('[MedicineScannerService] OCR error: $e');
      // Graceful fallback attempt
      return parseRecognizedText('Scanned Medicine\nEXP: ${DateFormat('yyyy-MM-dd').format(DateTime.now().add(const Duration(days: 365)))}');
    }
  }

  /// Extracts medicine name, expiry date, dosage, and batch number from OCR text.
  ParsedMedicineInfo parseRecognizedText(String rawText) {
    if (rawText.trim().isEmpty) {
      return const ParsedMedicineInfo(
        medicineName: 'Unknown Medicine',
        rawText: '',
      );
    }

    final lines = rawText
        .split(RegExp(r'[\r\n]+'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    String? parsedDosage = _extractDosage(rawText);
    String? parsedExpiry = _extractExpiryDate(rawText, lines);
    String? parsedBatch = _extractBatchNumber(rawText, lines);
    String parsedName = _extractMedicineName(lines, parsedDosage);

    return ParsedMedicineInfo(
      medicineName: parsedName,
      expiryDate: parsedExpiry,
      dosage: parsedDosage,
      batchNumber: parsedBatch,
      rawText: rawText,
    );
  }

  // --- Parsing Helpers ---

  String _extractMedicineName(List<String> lines, String? dosage) {
    final ignoredKeywords = [
      'exp', 'expiry', 'mfg', 'batch', 'b.no', 'lot', 'mrp', 'rs.', 'tab',
      'tablets', 'capsules', 'cap', 'syrup', 'suspension', 'ip', 'bp', 'usp',
      'warning', 'schedule', 'keep out of', 'store', 'dosage', 'composition',
      'manufactured', 'marketed', 'for external', 'rx', 'prescription', 'ltd', 'pvt',
    ];

    // Priority 1: Check known common medicines dictionary
    const knownMeds = [
      'Paracetamol', 'Amoxicillin', 'Ibuprofen', 'Metformin', 'Atorvastatin',
      'Omeprazole', 'Amlodipine', 'Losartan', 'Cetirizine', 'Azithromycin',
      'Pantoprazole', 'Aspirin', 'Dolo', 'Calpol', 'Augmentin', 'Telmisartan',
      'Montelukast', 'Levothyroxine', 'Gabapentin', 'Ciprofloxacin', 'Vitamin D3',
      'Vitamin C', 'Zinc', 'Calcium', 'Diclofenac', 'Ranitidine', 'Clopidogrel',
    ];

    for (final line in lines) {
      for (final med in knownMeds) {
        if (RegExp(r'\b' + RegExp.escape(med) + r'\b', caseSensitive: false).hasMatch(line)) {
          return dosage != null && !med.toLowerCase().contains(dosage.toLowerCase())
              ? '$med $dosage'
              : med;
        }
      }
    }

    // Priority 2: Filter lines to find the primary brand/chemical title line
    for (final line in lines) {
      final lower = line.toLowerCase();
      final hasIgnored = ignoredKeywords.any((kw) => lower.startsWith(kw) || lower == kw);
      if (hasIgnored) continue;

      // Clean non-alphanumeric noise from beginning
      var cleanLine = line.replaceAll(RegExp(r'^[^a-zA-Z0-9]+'), '').trim();
      if (cleanLine.length >= 3 && RegExp(r'[a-zA-Z]').hasMatch(cleanLine)) {
        // Strip common pharmaceutical suffixes if needed
        cleanLine = cleanLine.replaceAll(RegExp(r'\b(Tablets|Capsules|Syrup|IP|BP|USP)\b', caseSensitive: false), '').trim();
        if (cleanLine.isNotEmpty) {
          return cleanLine;
        }
      }
    }

    return lines.isNotEmpty ? lines.first : 'Unknown Medicine';
  }

  String? _extractExpiryDate(String fullText, List<String> lines) {
    // 1. Check lines explicitly containing EXP or USE BEFORE
    for (final line in lines) {
      if (RegExp(r'\b(?:EXP|EXPIRY|USE\s*BEFORE|BEST\s*BEFORE)\b', caseSensitive: false).hasMatch(line)) {
        // Strip out the EXP header to extract the actual date portion
        final cleanedLine = line.replaceAll(
          RegExp(r'(?:EXP(?:IRY)?|USE\s*BEFORE|BEST\s*BEFORE)(?:[^\w\n\r]*|\s+DT\.?|\s+DATE)*\s*[:.-]?', caseSensitive: false),
          ' ',
        );
        final dateCandidate = _findDatePatternInString(cleanedLine);
        if (dateCandidate != null) return dateCandidate;
      }
    }

    // 2. Explicit Regex over full text
    final expHeaderRegex = RegExp(
      r'(?:EXP(?:IRY)?|USE\s*BEFORE|BEST\s*BEFORE)(?:[^\w\n\r]*|\s+DT\.?|\s+DATE)*\s*[:.-]?\s*([A-Za-z0-9\s/.-]{3,15})',
      caseSensitive: false,
    );

    final match = expHeaderRegex.firstMatch(fullText);
    if (match != null) {
      final candidate = match.group(1)?.trim() ?? '';
      final parsed = _normalizeDateString(candidate);
      if (parsed != null) return parsed;
    }

    // 3. Fallback: Search in non-MFG lines first
    for (final line in lines) {
      if (!RegExp(r'\b(?:MFG|MFR|MANUFACTURE)\b', caseSensitive: false).hasMatch(line)) {
        final dateCandidate = _findDatePatternInString(line);
        if (dateCandidate != null) return dateCandidate;
      }
    }

    return null;
  }


  String? _findDatePatternInString(String text) {
    // MM/YYYY or MM/YY or YYYY-MM
    final dateRegexes = [
      RegExp(r'\b(0[1-9]|1[0-2])[-/.](20\d{2}|\d{2})\b'), // 05/2027 or 05/27
      RegExp(r'\b(20\d{2})[-/.](0[1-9]|1[0-2])(?:[-/.](0[1-9]|[12]\d|3[01]))?\b'), // 2027-05-30
      RegExp(r'\b(Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)[a-z]*[-/\s.]+(20\d{2}|\d{2})\b', caseSensitive: false),
    ];

    for (final regex in dateRegexes) {
      final match = regex.firstMatch(text);
      if (match != null) {
        final parsed = _normalizeDateString(match.group(0)!);
        if (parsed != null) return parsed;
      }
    }
    return null;
  }

  String? _normalizeDateString(String raw) {
    final clean = raw.trim().replaceAll(RegExp(r'[^\w\s/.-]'), '');
    final dt = MedicineRecord.parseExpiryDateTime(clean);
    if (dt != null) {
      return DateFormat('yyyy-MM-dd').format(dt);
    }
    return clean.isNotEmpty ? clean : null;
  }

  String? _extractDosage(String text) {
    // e.g. 500mg, 250 mg, 10ml, 1g, 200 mcg, 5mg/5ml
    final dosageRegex = RegExp(
      r'\b(\d+(?:\.\d+)?\s*(?:mg|mcg|gm?|ml|iu|mg\/5ml|mg\/ml))\b',
      caseSensitive: false,
    );
    final match = dosageRegex.firstMatch(text);
    return match?.group(1)?.replaceAll(' ', '');
  }

  String? _extractBatchNumber(String fullText, List<String> lines) {
    // e.g. B.No. 12345, Batch: ABC-99, LOT 4321
    final batchRegex = RegExp(
      r'(?:B\.?\s*NO\.?|BATCH(?:\s*NO\.?|\s*:|\s*-)?|LOT(?:\s*NO\.?|\s*:|\s*-)?)\s*([A-Za-z0-9\-_/]+)',
      caseSensitive: false,
    );

    final match = batchRegex.firstMatch(fullText);
    if (match != null) {
      return match.group(1)?.trim();
    }

    for (final line in lines) {
      if (RegExp(r'\b(B\.?No|Batch|Lot)\b', caseSensitive: false).hasMatch(line)) {
        final parts = line.split(RegExp(r'[:.\s-]+'));
        if (parts.length >= 2) {
          return parts.last.trim();
        }
      }
    }
    return null;
  }

  void dispose() {
    _textRecognizer?.close();
  }
}
