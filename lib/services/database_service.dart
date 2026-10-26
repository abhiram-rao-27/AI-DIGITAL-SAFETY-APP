import 'dart:convert';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb, debugPrint;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart';
import 'package:intl/intl.dart';
import '../models/medicine_record.dart';
import '../models/medication_reminder.dart';
import '../models/medication_history.dart';
import '../models/flagged_message.dart';

class DatabaseService {
  static final DatabaseService _instance = DatabaseService._internal();
  factory DatabaseService() => _instance;
  DatabaseService._internal();

  static Database? _database;

  Future<Database?> get database async {
    if (kIsWeb) return null;
    try {
      if (Platform.environment.containsKey('FLUTTER_TEST')) return null;
    } catch (_) {}

    if (_database != null) return _database!;
    try {
      _database = await _initDatabase();
      return _database!;
    } catch (e) {
      debugPrint('[DatabaseService] SQLite init notice (using local storage fallback): $e');
      return null;
    }
  }


  Future<Database> _initDatabase() async {
    final documentsDirectory = await getApplicationDocumentsDirectory();
    final pathStr = join(documentsDirectory.path, 'digital_guardian.db');
    return await openDatabase(
      pathStr,
      version: 5,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE emergency_info (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        blood_group TEXT,
        allergies TEXT,
        medications TEXT,
        medical_conditions TEXT,
        organ_donor INTEGER,
        special_notes TEXT,
        contact1_name TEXT,
        contact1_phone TEXT,
        contact2_name TEXT,
        contact2_phone TEXT,
        contact3_name TEXT,
        contact3_phone TEXT,
        updated_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE medicine_records (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        medicine_name TEXT NOT NULL,
        expiry_date TEXT,
        dosage TEXT,
        batch_number TEXT,
        scan_date TEXT,
        is_taken INTEGER DEFAULT 0,
        image_path TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE reminders (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        medicine_name TEXT NOT NULL,
        hour INTEGER NOT NULL,
        minute INTEGER NOT NULL,
        notification_id INTEGER NOT NULL,
        is_active INTEGER DEFAULT 1
      )
    ''');

    await db.execute('''
      CREATE TABLE medication_history (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT NOT NULL,
        medicine_name TEXT NOT NULL,
        status TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE flagged_messages (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        sender TEXT NOT NULL,
        content TEXT NOT NULL,
        timestamp INTEGER NOT NULL,
        flagged_keyword TEXT,
        package_name TEXT,
        created_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE trusted_contacts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE
      )
    ''');
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS medicine_records (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          medicine_name TEXT NOT NULL,
          expiry_date TEXT,
          dosage TEXT,
          batch_number TEXT,
          scan_date TEXT,
          is_taken INTEGER DEFAULT 0,
          image_path TEXT
        )
      ''');
    }
    if (oldVersion < 3) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS reminders (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          medicine_name TEXT NOT NULL,
          hour INTEGER NOT NULL,
          minute INTEGER NOT NULL,
          notification_id INTEGER NOT NULL,
          is_active INTEGER DEFAULT 1
        )
      ''');
    }
    if (oldVersion < 4) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS medication_history (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          date TEXT NOT NULL,
          medicine_name TEXT NOT NULL,
          status TEXT NOT NULL
        )
      ''');
    }
    if (oldVersion < 5) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS flagged_messages (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          sender TEXT NOT NULL,
          content TEXT NOT NULL,
          timestamp INTEGER NOT NULL,
          flagged_keyword TEXT,
          package_name TEXT,
          created_at TEXT
        )
      ''');
      await db.execute('''
        CREATE TABLE IF NOT EXISTS trusted_contacts (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          name TEXT NOT NULL UNIQUE
        )
      ''');
    }
  }

  // ================= EMERGENCY INFO =================

  // Save or update emergency info
  Future<int> saveEmergencyInfo(Map<String, dynamic> data) async {
    data['updated_at'] = DateTime.now().toIso8601String();

    try {
      final db = await database;
      if (db != null) {
        List<Map<String, dynamic>> result = await db.query('emergency_info');
        if (result.isEmpty) {
          return await db.insert('emergency_info', data);
        } else {
          return await db.update(
            'emergency_info',
            data,
            where: 'id = ?',
            whereArgs: [result.first['id']],
          );
        }
      }
    } catch (_) {}

    final prefs = await SharedPreferences.getInstance();
    data['id'] = 1;
    await prefs.setString('emergency_info', jsonEncode(data));
    return 1;
  }

  // Get emergency info
  Future<Map<String, dynamic>?> getEmergencyInfo() async {
    try {
      final db = await database;
      if (db != null) {
        List<Map<String, dynamic>> result = await db.query('emergency_info');
        if (result.isNotEmpty) return result.first;
      }
    } catch (_) {}

    final prefs = await SharedPreferences.getInstance();
    final jsonString = prefs.getString('emergency_info');
    if (jsonString == null || jsonString.isEmpty) return null;
    return jsonDecode(jsonString) as Map<String, dynamic>;
  }

  /// Appends a scanned medicine to the Emergency Vault's medications list.
  Future<bool> addMedicineToEmergencyVault(String medicineName) async {
    try {
      final cleanName = medicineName.trim();
      if (cleanName.isEmpty) return false;

      final info = await getEmergencyInfo() ?? <String, dynamic>{};
      final existingMedications = (info['medications'] as String? ?? '').trim();

      final medList = existingMedications.isEmpty
          ? <String>[]
          : existingMedications.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

      final alreadyExists = medList.any((m) => m.toLowerCase() == cleanName.toLowerCase());
      if (!alreadyExists) {
        medList.add(cleanName);
        info['medications'] = medList.join(', ');
        await saveEmergencyInfo(info);
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  // ================= MEDICINE RECORDS =================

  /// Inserts a new medicine record into the database.
  Future<int> insertMedicineRecord(MedicineRecord record) async {
    try {
      final db = await database;
      if (db != null) {
        return await db.insert('medicine_records', record.toMap());
      }
    } catch (_) {}

    final list = await getAllMedicineRecords();
    final newId = list.isEmpty
        ? 1
        : ((list.map((m) => m.id ?? 0).fold<int>(0, (a, b) => a > b ? a : b)) + 1);
    final newRecord = record.copyWith(id: newId);
    list.insert(0, newRecord);

    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(list.map((m) => m.toMap()).toList());
    await prefs.setString('medicine_records', encoded);
    return newId;
  }

  /// Retrieves all medicine records, newest scans first.
  Future<List<MedicineRecord>> getAllMedicineRecords() async {
    try {
      final db = await database;
      if (db != null) {
        final results = await db.query('medicine_records', orderBy: 'id DESC');
        return results.map((row) => MedicineRecord.fromMap(row)).toList();
      }
    } catch (_) {}

    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('medicine_records');
    if (raw == null || raw.isEmpty) return [];
    try {
      final List<dynamic> decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .map((item) => MedicineRecord.fromMap(item as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  /// Updates an existing medicine record.
  Future<int> updateMedicineRecord(MedicineRecord record) async {
    if (record.id == null) return 0;

    try {
      final db = await database;
      if (db != null) {
        return await db.update(
          'medicine_records',
          record.toMap(),
          where: 'id = ?',
          whereArgs: [record.id],
        );
      }
    } catch (_) {}

    final list = await getAllMedicineRecords();
    final index = list.indexWhere((m) => m.id == record.id);
    if (index != -1) {
      list[index] = record;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('medicine_records', jsonEncode(list.map((m) => m.toMap()).toList()));
      return 1;
    }
    return 0;
  }

  /// Toggles the 'is_taken' status of a medicine record.
  Future<int> updateMedicineTakenStatus(int id, bool isTaken) async {
    try {
      final db = await database;
      if (db != null) {
        return await db.update(
          'medicine_records',
          {'is_taken': isTaken ? 1 : 0},
          where: 'id = ?',
          whereArgs: [id],
        );
      }
    } catch (_) {}

    final list = await getAllMedicineRecords();
    final index = list.indexWhere((m) => m.id == id);
    if (index != -1) {
      list[index] = list[index].copyWith(isTaken: isTaken);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('medicine_records', jsonEncode(list.map((m) => m.toMap()).toList()));
      return 1;
    }
    return 0;
  }

  /// Deletes a medicine record by its ID.
  Future<int> deleteMedicineRecord(int id) async {
    try {
      final db = await database;
      if (db != null) {
        return await db.delete(
          'medicine_records',
          where: 'id = ?',
          whereArgs: [id],
        );
      }
    } catch (_) {}

    final list = await getAllMedicineRecords();
    final beforeCount = list.length;
    list.removeWhere((m) => m.id == id);
    if (list.length < beforeCount) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('medicine_records', jsonEncode(list.map((m) => m.toMap()).toList()));
      return 1;
    }
    return 0;
  }

  /// Finds if a medicine with the same name was scanned recently within [window].
  Future<MedicineRecord?> findRecentDuplicateMedicine(
    String medicineName, {
    Duration window = const Duration(hours: 24),
  }) async {
    final cleanName = medicineName.trim().toLowerCase();
    if (cleanName.isEmpty) return null;

    final records = await getAllMedicineRecords();
    final now = DateTime.now();

    for (final record in records) {
      if (record.medicineName.trim().toLowerCase() == cleanName) {
        final scanDt = DateTime.tryParse(record.scanDate);
        if (scanDt != null) {
          final diff = now.difference(scanDt);
          if (diff >= Duration.zero && diff <= window) {
            return record;
          }
        } else {
          return record;
        }
      }
    }
    return null;
  }

  // ================= MEDICATION REMINDERS =================

  /// Inserts or updates a reminder for a medicine.
  Future<int> insertReminder(MedicationReminder reminder) async {
    try {
      final db = await database;
      if (db != null) {
        // Check if a reminder for this medicine already exists
        final existing = await db.query(
          'reminders',
          where: 'medicine_name = ?',
          whereArgs: [reminder.medicineName],
        );
        if (existing.isNotEmpty) {
          final existingId = existing.first['id'] as int;
          await db.update(
            'reminders',
            reminder.toMap(),
            where: 'id = ?',
            whereArgs: [existingId],
          );
          return existingId;
        } else {
          return await db.insert('reminders', reminder.toMap());
        }
      }
    } catch (_) {}

    final list = await getAllReminders();
    final index = list.indexWhere(
      (r) => r.medicineName.toLowerCase() == reminder.medicineName.toLowerCase(),
    );
    int assignedId;
    if (index != -1) {
      assignedId = list[index].id ?? 1;
      list[index] = reminder.copyWith(id: assignedId);
    } else {
      assignedId = list.isEmpty
          ? 1
          : ((list.map((r) => r.id ?? 0).fold<int>(0, (a, b) => a > b ? a : b)) + 1);
      list.add(reminder.copyWith(id: assignedId));
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'medication_reminders',
      jsonEncode(list.map((r) => r.toMap()).toList()),
    );
    return assignedId;
  }

  /// Retrieves all medication reminders.
  Future<List<MedicationReminder>> getAllReminders() async {
    try {
      final db = await database;
      if (db != null) {
        final results = await db.query('reminders', orderBy: 'id ASC');
        return results.map((row) => MedicationReminder.fromMap(row)).toList();
      }
    } catch (_) {}

    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('medication_reminders');
    if (raw == null || raw.isEmpty) return [];
    try {
      final List<dynamic> decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .map((item) => MedicationReminder.fromMap(item as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  /// Gets a reminder for a specific medicine name.
  Future<MedicationReminder?> getReminderForMedicine(String medicineName) async {
    final cleanName = medicineName.trim().toLowerCase();
    if (cleanName.isEmpty) return null;

    final all = await getAllReminders();
    for (final r in all) {
      if (r.medicineName.trim().toLowerCase() == cleanName) {
        return r;
      }
    }
    return null;
  }

  /// Updates an existing reminder.
  Future<int> updateReminder(MedicationReminder reminder) async {
    if (reminder.id == null) return 0;

    try {
      final db = await database;
      if (db != null) {
        return await db.update(
          'reminders',
          reminder.toMap(),
          where: 'id = ?',
          whereArgs: [reminder.id],
        );
      }
    } catch (_) {}

    final list = await getAllReminders();
    final index = list.indexWhere((r) => r.id == reminder.id);
    if (index != -1) {
      list[index] = reminder;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'medication_reminders',
        jsonEncode(list.map((r) => r.toMap()).toList()),
      );
      return 1;
    }
    return 0;
  }

  /// Sets all reminders active or inactive (e.g. Master Toggle).
  Future<void> setAllRemindersActive(bool isActive) async {
    try {
      final db = await database;
      if (db != null) {
        await db.update('reminders', {'is_active': isActive ? 1 : 0});
      }
    } catch (_) {}

    final list = await getAllReminders();
    final updated = list.map((r) => r.copyWith(isActive: isActive)).toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'medication_reminders',
      jsonEncode(updated.map((r) => r.toMap()).toList()),
    );
  }

  /// Deletes a reminder by ID.
  Future<int> deleteReminder(int id) async {
    try {
      final db = await database;
      if (db != null) {
        return await db.delete(
          'reminders',
          where: 'id = ?',
          whereArgs: [id],
        );
      }
    } catch (_) {}

    final list = await getAllReminders();
    final beforeCount = list.length;
    list.removeWhere((r) => r.id == id);
    if (list.length < beforeCount) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'medication_reminders',
        jsonEncode(list.map((r) => r.toMap()).toList()),
      );
      return 1;
    }
    return 0;
  }

  /// Clears all reminders from the database.
  Future<void> deleteAllReminders() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('medication_reminders');

    try {
      final db = await database;
      if (db != null) {
        await db.delete('reminders');
      }
    } catch (_) {}
  }

  // ================= MEDICATION HISTORY =================

  /// Saves or updates a medication history record.
  Future<int> saveMedicationHistoryRecord(MedicationHistoryRecord record) async {
    final cleanName = record.medicineName.trim();
    if (cleanName.isEmpty) return 0;
    final dateStr = record.date.trim();

    try {
      final db = await database;
      if (db != null) {
        final existing = await db.query(
          'medication_history',
          where: 'date = ? AND LOWER(medicine_name) = ?',
          whereArgs: [dateStr, cleanName.toLowerCase()],
        );
        if (existing.isNotEmpty) {
          final existingId = existing.first['id'] as int;
          await db.update(
            'medication_history',
            {'status': record.status},
            where: 'id = ?',
            whereArgs: [existingId],
          );
          return existingId;
        } else {
          return await db.insert('medication_history', {
            'date': dateStr,
            'medicine_name': cleanName,
            'status': record.status,
          });
        }
      }
    } catch (_) {}

    // Fallback / Web using SharedPreferences
    final list = await getAllMedicationHistory();
    final index = list.indexWhere(
      (r) => r.date == dateStr && r.medicineName.toLowerCase() == cleanName.toLowerCase(),
    );

    int assignedId;
    if (index != -1) {
      assignedId = list[index].id ?? 1;
      list[index] = record.copyWith(id: assignedId, medicineName: cleanName, date: dateStr);
    } else {
      assignedId = list.isEmpty
          ? 1
          : ((list.map((r) => r.id ?? 0).fold<int>(0, (a, b) => a > b ? a : b)) + 1);
      list.add(record.copyWith(id: assignedId, medicineName: cleanName, date: dateStr));
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'medication_history',
      jsonEncode(list.map((r) => r.toMap()).toList()),
    );
    return assignedId;
  }

  /// Convenience method to mark a medicine as taken for a specific date (defaults to today).
  Future<int> markMedicationTaken({required String medicineName, String? date}) async {
    final targetDate = date ?? DateFormat('yyyy-MM-dd').format(DateTime.now());
    return await saveMedicationHistoryRecord(
      MedicationHistoryRecord(
        date: targetDate,
        medicineName: medicineName,
        status: 'taken',
      ),
    );
  }

  /// Convenience method to mark a medicine as missed for a specific date (defaults to today).
  Future<int> markMedicationMissed({required String medicineName, String? date}) async {
    final targetDate = date ?? DateFormat('yyyy-MM-dd').format(DateTime.now());
    return await saveMedicationHistoryRecord(
      MedicationHistoryRecord(
        date: targetDate,
        medicineName: medicineName,
        status: 'missed',
      ),
    );
  }

  /// Retrieves all medication history records.
  Future<List<MedicationHistoryRecord>> getAllMedicationHistory() async {
    try {
      final db = await database;
      if (db != null) {
        final results = await db.query('medication_history', orderBy: 'date DESC, id DESC');
        return results.map((row) => MedicationHistoryRecord.fromMap(row)).toList();
      }
    } catch (_) {}

    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('medication_history');
    if (raw == null || raw.isEmpty) return [];
    try {
      final List<dynamic> decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .map((item) => MedicationHistoryRecord.fromMap(item as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  /// Retrieves medication history records for a specific date range [startDate, endDate] (inclusive, YYYY-MM-DD).
  Future<List<MedicationHistoryRecord>> getMedicationHistoryRange(
    String startDate,
    String endDate,
  ) async {
    try {
      final db = await database;
      if (db != null) {
        final results = await db.query(
          'medication_history',
          where: 'date >= ? AND date <= ?',
          whereArgs: [startDate, endDate],
          orderBy: 'date ASC',
        );
        return results.map((row) => MedicationHistoryRecord.fromMap(row)).toList();
      }
    } catch (_) {}

    final all = await getAllMedicationHistory();
    return all.where((r) => r.date.compareTo(startDate) >= 0 && r.date.compareTo(endDate) <= 0).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
  }

  /// Retrieves medication history records for a single date (YYYY-MM-DD).
  Future<List<MedicationHistoryRecord>> getMedicationHistoryForDate(String date) async {
    try {
      final db = await database;
      if (db != null) {
        final results = await db.query(
          'medication_history',
          where: 'date = ?',
          whereArgs: [date],
        );
        return results.map((row) => MedicationHistoryRecord.fromMap(row)).toList();
      }
    } catch (_) {}

    final all = await getAllMedicationHistory();
    return all.where((r) => r.date == date).toList();
  }

  /// Deletes all medication history records.
  Future<void> deleteAllMedicationHistory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('medication_history');

    try {
      final db = await database;
      if (db != null) {
        await db.delete('medication_history');
      }
    } catch (_) {}
  }

  // ================= FLAGGED MESSAGES =================

  /// Inserts a flagged message into the database.
  Future<int> insertFlaggedMessage(FlaggedMessage msg) async {
    try {
      final db = await database;
      if (db != null) {
        return await db.insert('flagged_messages', msg.toMap());
      }
    } catch (_) {}

    final list = await getAllFlaggedMessages();
    final newId = list.isEmpty
        ? 1
        : ((list.map((m) => m.id ?? 0).fold<int>(0, (a, b) => a > b ? a : b)) + 1);
    final newMsg = msg.copyWith(id: newId);
    list.insert(0, newMsg);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('flagged_messages', jsonEncode(list.map((m) => m.toMap()).toList()));
    return newId;
  }

  /// Retrieves all flagged messages, newest first.
  Future<List<FlaggedMessage>> getAllFlaggedMessages() async {
    try {
      final db = await database;
      if (db != null) {
        final results = await db.query('flagged_messages', orderBy: 'id DESC');
        return results.map((row) => FlaggedMessage.fromMap(row)).toList();
      }
    } catch (_) {}

    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('flagged_messages');
    if (raw == null || raw.isEmpty) return [];
    try {
      final List<dynamic> decoded = jsonDecode(raw) as List<dynamic>;
      return decoded.map((item) => FlaggedMessage.fromMap(item as Map<String, dynamic>)).toList();
    } catch (_) {
      return [];
    }
  }

  /// Deletes a single flagged message by ID.
  Future<int> deleteFlaggedMessage(int id) async {
    try {
      final db = await database;
      if (db != null) {
        return await db.delete('flagged_messages', where: 'id = ?', whereArgs: [id]);
      }
    } catch (_) {}

    final list = await getAllFlaggedMessages();
    final before = list.length;
    list.removeWhere((m) => m.id == id);
    if (list.length < before) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('flagged_messages', jsonEncode(list.map((m) => m.toMap()).toList()));
      return 1;
    }
    return 0;
  }

  /// Deletes all flagged messages.
  Future<void> deleteAllFlaggedMessages() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('flagged_messages');
    try {
      final db = await database;
      if (db != null) {
        await db.delete('flagged_messages');
      }
    } catch (_) {}
  }

  /// Deletes all flagged messages from a specific sender.
  Future<void> deleteFlaggedMessagesBySender(String sender) async {
    try {
      final db = await database;
      if (db != null) {
        await db.delete('flagged_messages', where: 'LOWER(sender) = ?', whereArgs: [sender.toLowerCase()]);
        return;
      }
    } catch (_) {}

    final list = await getAllFlaggedMessages();
    list.removeWhere((m) => m.sender.toLowerCase() == sender.toLowerCase());
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('flagged_messages', jsonEncode(list.map((m) => m.toMap()).toList()));
  }

  // ================= TRUSTED CONTACTS =================

  /// Adds a trusted contact name.
  Future<void> addTrustedContact(String name) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) return;
    try {
      final db = await database;
      if (db != null) {
        await db.insert(
          'trusted_contacts',
          {'name': cleanName},
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
        return;
      }
    } catch (_) {}

    final list = await getAllTrustedContacts();
    if (!list.any((c) => c.toLowerCase() == cleanName.toLowerCase())) {
      list.add(cleanName);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('trusted_contacts', jsonEncode(list));
    }
  }

  /// Removes a trusted contact by name.
  Future<void> removeTrustedContact(String name) async {
    final cleanName = name.trim();
    try {
      final db = await database;
      if (db != null) {
        await db.delete('trusted_contacts', where: 'LOWER(name) = ?', whereArgs: [cleanName.toLowerCase()]);
        return;
      }
    } catch (_) {}

    final list = await getAllTrustedContacts();
    list.removeWhere((c) => c.toLowerCase() == cleanName.toLowerCase());
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('trusted_contacts', jsonEncode(list));
  }

  /// Returns all trusted contact names.
  Future<List<String>> getAllTrustedContacts() async {
    try {
      final db = await database;
      if (db != null) {
        final results = await db.query('trusted_contacts', orderBy: 'name ASC');
        return results.map((row) => row['name'] as String).toList();
      }
    } catch (_) {}

    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('trusted_contacts');
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded.map((e) => e.toString()).toList();
    } catch (_) {
      return [];
    }
  }

  /// Checks if a sender name is trusted (case-insensitive).
  Future<bool> isTrustedContact(String name) async {
    final cleanName = name.trim().toLowerCase();
    if (cleanName.isEmpty) return false;
    try {
      final db = await database;
      if (db != null) {
        final result = await db.query(
          'trusted_contacts',
          where: 'LOWER(name) = ?',
          whereArgs: [cleanName],
          limit: 1,
        );
        return result.isNotEmpty;
      }
    } catch (_) {}

    final list = await getAllTrustedContacts();
    return list.any((c) => c.toLowerCase() == cleanName);
  }

  // ================= GENERAL =================

  /// Delete all data (for Danger Zone in Settings)
  Future<void> deleteAllData() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('emergency_info');
    await prefs.remove('medicine_records');
    await prefs.remove('medication_reminders');
    await prefs.remove('medication_history');
    await prefs.remove('flagged_messages');
    await prefs.remove('trusted_contacts');

    try {
      final db = await database;
      if (db != null) {
        await db.delete('emergency_info');
        await db.delete('medicine_records');
        await db.delete('reminders');
        await db.delete('medication_history');
        await db.delete('flagged_messages');
        await db.delete('trusted_contacts');
      }
    } catch (_) {}
  }
}
