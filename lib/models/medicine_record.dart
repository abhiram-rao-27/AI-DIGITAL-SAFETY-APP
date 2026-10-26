import 'package:intl/intl.dart';

/// Data model representing a scanned medicine strip record.
class MedicineRecord {
  final int? id;
  final String medicineName;
  final String? expiryDate;
  final String? dosage;
  final String? batchNumber;
  final String scanDate;
  final bool isTaken;
  final String? imagePath;

  const MedicineRecord({
    this.id,
    required this.medicineName,
    this.expiryDate,
    this.dosage,
    this.batchNumber,
    required this.scanDate,
    this.isTaken = false,
    this.imagePath,
  });

  /// Determines if the medicine is past its expiration date.
  bool get isExpired {
    if (expiryDate == null || expiryDate!.trim().isEmpty) return false;
    final parsed = parseExpiryDateTime(expiryDate!);
    if (parsed == null) return false;
    final now = DateTime.now();
    return parsed.isBefore(DateTime(now.year, now.month, now.day));
  }

  /// Determines if the medicine will expire within the next 30 days.
  bool get isExpiringSoon {
    if (expiryDate == null || expiryDate!.trim().isEmpty || isExpired) return false;
    final parsed = parseExpiryDateTime(expiryDate!);
    if (parsed == null) return false;
    final now = DateTime.now();
    final difference = parsed.difference(now).inDays;
    return difference >= 0 && difference <= 30;
  }

  /// Parses diverse date formats into a [DateTime] object.
  static DateTime? parseExpiryDateTime(String raw) {
    final clean = raw.trim();
    if (clean.isEmpty) return null;

    // ISO format: 2027-06-30 or 2027-06
    final isoRegex = RegExp(r'^(\d{4})[-/.](\d{1,2})(?:[-/.](\d{1,2}))?');
    final isoMatch = isoRegex.firstMatch(clean);
    if (isoMatch != null) {
      final year = int.tryParse(isoMatch.group(1) ?? '') ?? 2000;
      final month = int.tryParse(isoMatch.group(2) ?? '') ?? 1;
      final day = int.tryParse(isoMatch.group(3) ?? '') ?? _daysInMonth(year, month);
      return DateTime(year, month, day, 23, 59, 59);
    }

    // MM/YYYY or MM/YY: 06/2027 or 06/27 or 6/27
    final mmyyRegex = RegExp(r'^(\d{1,2})[-/.](\d{2,4})$');
    final mmyyMatch = mmyyRegex.firstMatch(clean);
    if (mmyyMatch != null) {
      final month = int.tryParse(mmyyMatch.group(1) ?? '') ?? 1;
      var year = int.tryParse(mmyyMatch.group(2) ?? '') ?? 2000;
      if (year < 100) {
        year += 2000;
      }
      return DateTime(year, month, _daysInMonth(year, month), 23, 59, 59);
    }

    // DD/MM/YYYY or DD-MM-YYYY
    final ddmmyyRegex = RegExp(r'^(\d{1,2})[-/.](\d{1,2})[-/.](\d{2,4})$');
    final ddmmyyMatch = ddmmyyRegex.firstMatch(clean);
    if (ddmmyyMatch != null) {
      final day = int.tryParse(ddmmyyMatch.group(1) ?? '') ?? 1;
      final month = int.tryParse(ddmmyyMatch.group(2) ?? '') ?? 1;
      var year = int.tryParse(ddmmyyMatch.group(3) ?? '') ?? 2000;
      if (year < 100) {
        year += 2000;
      }
      return DateTime(year, month, day, 23, 59, 59);
    }

    // Mon YYYY: e.g. Jun 2027, Dec 2026
    try {
      final dateFormat = DateFormat('MMM yyyy');
      final dt = dateFormat.parseLoose(clean);
      return DateTime(dt.year, dt.month, _daysInMonth(dt.year, dt.month), 23, 59, 59);
    } catch (_) {}

    return null;
  }

  static int _daysInMonth(int year, int month) {
    if (month == 2) {
      final isLeap = (year % 4 == 0 && year % 100 != 0) || (year % 400 == 0);
      return isLeap ? 29 : 28;
    }
    const days30 = [4, 6, 9, 11];
    return days30.contains(month) ? 30 : 31;
  }

  /// Converts to Map for SQLite database storage.
  Map<String, dynamic> toMap() {
    final map = <String, dynamic>{
      'medicine_name': medicineName,
      'expiry_date': expiryDate,
      'dosage': dosage,
      'batch_number': batchNumber,
      'scan_date': scanDate,
      'is_taken': isTaken ? 1 : 0,
      'image_path': imagePath,
    };
    if (id != null) {
      map['id'] = id;
    }
    return map;
  }

  /// Instantiates a [MedicineRecord] from a database row Map.
  factory MedicineRecord.fromMap(Map<String, dynamic> map) {
    return MedicineRecord(
      id: map['id'] as int?,
      medicineName: (map['medicine_name'] ?? map['medicineName'] ?? 'Unknown Medicine') as String,
      expiryDate: (map['expiry_date'] ?? map['expiryDate']) as String?,
      dosage: map['dosage'] as String?,
      batchNumber: (map['batch_number'] ?? map['batchNumber']) as String?,
      scanDate: (map['scan_date'] ?? map['scanDate'] ?? DateFormat('yyyy-MM-dd HH:mm').format(DateTime.now())) as String,
      isTaken: (map['is_taken'] == 1 || map['is_taken'] == true || map['isTaken'] == true),
      imagePath: (map['image_path'] ?? map['imagePath']) as String?,
    );
  }

  Map<String, dynamic> toJson() => toMap();

  factory MedicineRecord.fromJson(Map<String, dynamic> json) => MedicineRecord.fromMap(json);

  MedicineRecord copyWith({
    int? id,
    String? medicineName,
    String? expiryDate,
    String? dosage,
    String? batchNumber,
    String? scanDate,
    bool? isTaken,
    String? imagePath,
  }) {
    return MedicineRecord(
      id: id ?? this.id,
      medicineName: medicineName ?? this.medicineName,
      expiryDate: expiryDate ?? this.expiryDate,
      dosage: dosage ?? this.dosage,
      batchNumber: batchNumber ?? this.batchNumber,
      scanDate: scanDate ?? this.scanDate,
      isTaken: isTaken ?? this.isTaken,
      imagePath: imagePath ?? this.imagePath,
    );
  }
}
