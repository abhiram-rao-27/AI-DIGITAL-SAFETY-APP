import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/medication_history.dart';
import '../services/database_service.dart';

enum DayMedicationStatus {
  allTaken,       // Green
  partiallyTaken, // Yellow
  noneTaken,      // Red
  noScheduled,    // Gray
  future,         // Gray / upcoming
}

class MedicationProvider extends ChangeNotifier {
  final DatabaseService _databaseService;

  MedicationProvider({DatabaseService? databaseService})
      : _databaseService = databaseService ?? DatabaseService();

  List<String> _vaultMedications = [];
  Map<String, MedicationHistoryRecord> _todayRecords = {};
  Map<String, List<MedicationHistoryRecord>> _historyByDate = {};
  bool _isLoading = false;

  List<String> get vaultMedications => List.unmodifiable(_vaultMedications);
  Map<String, MedicationHistoryRecord> get todayRecords => _todayRecords;
  Map<String, List<MedicationHistoryRecord>> get historyByDate => _historyByDate;
  bool get isLoading => _isLoading;

  int get totalMedicationsCount => _vaultMedications.length;

  int get takenTodayCount {
    return _vaultMedications.where((m) => isTakenToday(m)).length;
  }

  double get todayProgress {
    if (totalMedicationsCount == 0) return 0.0;
    return takenTodayCount / totalMedicationsCount;
  }

  String get todayDateStr => DateFormat('yyyy-MM-dd').format(DateTime.now());

  /// Checks if a vault medication is marked as taken today.
  bool isTakenToday(String medicineName) {
    final clean = medicineName.trim().toLowerCase();
    final record = _todayRecords[clean];
    return record != null && record.isTaken;
  }

  /// Initial load or refresh: loads medications from Emergency Vault and today's statuses.
  Future<void> loadTodayMedications() async {
    _isLoading = true;
    notifyListeners();

    try {
      // 1. Fetch medications from Emergency Vault
      final emergencyData = await _databaseService.getEmergencyInfo();
      if (emergencyData != null && emergencyData['medications'] != null) {
        final rawMeds = emergencyData['medications'] as String;
        _vaultMedications = rawMeds
            .split(',')
            .map((m) => m.trim())
            .where((m) => m.isNotEmpty)
            .toList();
      } else {
        _vaultMedications = [];
      }

      // 2. Fetch today's records
      final todayList = await _databaseService.getMedicationHistoryForDate(todayDateStr);
      final newTodayRecords = <String, MedicationHistoryRecord>{};
      for (final rec in todayList) {
        newTodayRecords[rec.medicineName.trim().toLowerCase()] = rec;
      }
      _todayRecords = newTodayRecords;

      // 3. Preload current month history for calendar
      await fetchHistoryForMonth(DateTime.now(), shouldNotify: false);
    } catch (e) {
      debugPrint('[MedicationProvider] loadTodayMedications error: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Marks a medication as taken for a specific date (defaults to today).
  Future<void> markAsTaken(String medicineName, {String? date}) async {
    final targetDate = date ?? todayDateStr;
    final cleanName = medicineName.trim();
    if (cleanName.isEmpty) return;

    final record = MedicationHistoryRecord(
      date: targetDate,
      medicineName: cleanName,
      status: 'taken',
    );

    await _databaseService.saveMedicationHistoryRecord(record);

    // Update in-memory today records if date matches today
    if (targetDate == todayDateStr) {
      _todayRecords[cleanName.toLowerCase()] = record;
    }

    // Update _historyByDate
    _updateInMemoryHistory(targetDate, record);

    notifyListeners();
  }

  /// Marks a medication as missed for a specific date (defaults to today).
  Future<void> markAsMissed(String medicineName, {String? date}) async {
    final targetDate = date ?? todayDateStr;
    final cleanName = medicineName.trim();
    if (cleanName.isEmpty) return;

    final record = MedicationHistoryRecord(
      date: targetDate,
      medicineName: cleanName,
      status: 'missed',
    );

    await _databaseService.saveMedicationHistoryRecord(record);

    if (targetDate == todayDateStr) {
      _todayRecords[cleanName.toLowerCase()] = record;
    }

    _updateInMemoryHistory(targetDate, record);

    notifyListeners();
  }

  /// Toggles between taken and missed for a medicine on a given date.
  Future<void> toggleStatus(String medicineName, {String? date}) async {
    final targetDate = date ?? todayDateStr;
    final cleanName = medicineName.trim();
    final isCurrentlyTaken = targetDate == todayDateStr
        ? isTakenToday(cleanName)
        : (getStatusForDayAndMedicine(targetDate, cleanName) == 'taken');

    if (isCurrentlyTaken) {
      await markAsMissed(cleanName, date: targetDate);
    } else {
      await markAsTaken(cleanName, date: targetDate);
    }
  }

  /// Helper to get status string for a given date and medicine name.
  String getStatusForDayAndMedicine(String dateStr, String medicineName) {
    final records = _historyByDate[dateStr] ?? [];
    final match = records.firstWhere(
      (r) => r.medicineName.trim().toLowerCase() == medicineName.trim().toLowerCase(),
      orElse: () => MedicationHistoryRecord(
        date: dateStr,
        medicineName: medicineName,
        status: 'missed',
      ),
    );
    return match.status;
  }

  /// Fetches medication history for an entire month for the calendar.
  Future<void> fetchHistoryForMonth(DateTime month, {bool shouldNotify = true}) async {
    try {
      final start = DateTime(month.year, month.month, 1);
      final nextMonth = DateTime(month.year, month.month + 1, 1);
      final end = nextMonth.subtract(const Duration(days: 1));

      final startStr = DateFormat('yyyy-MM-dd').format(start);
      final endStr = DateFormat('yyyy-MM-dd').format(end);

      final records = await _databaseService.getMedicationHistoryRange(startStr, endStr);

      final map = Map<String, List<MedicationHistoryRecord>>.from(_historyByDate);
      // Clear entries for this month range to refresh cleanly
      for (var d = start; !d.isAfter(end); d = d.add(const Duration(days: 1))) {
        map.remove(DateFormat('yyyy-MM-dd').format(d));
      }

      for (final rec in records) {
        final list = map.putIfAbsent(rec.date, () => []);
        // Avoid duplicate entries for same medicine on same date
        final existingIdx = list.indexWhere(
          (r) => r.medicineName.trim().toLowerCase() == rec.medicineName.trim().toLowerCase(),
        );
        if (existingIdx != -1) {
          list[existingIdx] = rec;
        } else {
          list.add(rec);
        }
      }

      _historyByDate = map;
      if (shouldNotify) {
        notifyListeners();
      }
    } catch (e) {
      debugPrint('[MedicationProvider] fetchHistoryForMonth error: $e');
    }
  }

  /// Computes day medication status for calendar day styling.
  DayMedicationStatus getDayStatus(DateTime day) {
    if (_vaultMedications.isEmpty) {
      return DayMedicationStatus.noScheduled;
    }

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final targetDay = DateTime(day.year, day.month, day.day);

    final dateStr = DateFormat('yyyy-MM-dd').format(day);
    final records = _historyByDate[dateStr] ?? [];

    int takenCount = 0;
    for (final med in _vaultMedications) {
      final isTaken = records.any((r) =>
          r.medicineName.trim().toLowerCase() == med.trim().toLowerCase() &&
          r.isTaken);
      if (isTaken) {
        takenCount++;
      }
    }

    if (takenCount == _vaultMedications.length && _vaultMedications.isNotEmpty) {
      return DayMedicationStatus.allTaken;
    } else if (takenCount > 0) {
      return DayMedicationStatus.partiallyTaken;
    } else {
      if (targetDay.isAfter(today)) {
        return DayMedicationStatus.future;
      }
      return DayMedicationStatus.noneTaken;
    }
  }

  /// Checks if a scanned medicine name matches any medicine in user's Emergency Vault list.
  /// Performs case-insensitive matching with substring / token support.
  String? findMatchingVaultMedicine(String scannedName) {
    final cleanScanned = scannedName.trim().toLowerCase();
    if (cleanScanned.isEmpty) return null;

    for (final vaultMed in _vaultMedications) {
      final cleanVault = vaultMed.trim().toLowerCase();
      if (cleanVault.isEmpty) continue;

      // Exact match
      if (cleanVault == cleanScanned) {
        return vaultMed;
      }
      // Substring match: e.g. "Paracetamol" in "Paracetamol 500mg" or vice versa
      if (cleanScanned.contains(cleanVault) || cleanVault.contains(cleanScanned)) {
        return vaultMed;
      }
      // Word token match: e.g. "Dolo" in "Dolo 650"
      final scannedTokens = cleanScanned.split(RegExp(r'[\s\-]+'));
      final vaultTokens = cleanVault.split(RegExp(r'[\s\-]+'));
      final hasOverlap = scannedTokens.any(
        (t) => t.length > 2 && vaultTokens.contains(t),
      );
      if (hasOverlap) {
        return vaultMed;
      }
    }
    return null;
  }

  void _updateInMemoryHistory(String dateStr, MedicationHistoryRecord record) {
    final list = _historyByDate.putIfAbsent(dateStr, () => []);
    final idx = list.indexWhere(
      (r) => r.medicineName.trim().toLowerCase() == record.medicineName.trim().toLowerCase(),
    );
    if (idx != -1) {
      list[idx] = record;
    } else {
      list.add(record);
    }
  }
}
