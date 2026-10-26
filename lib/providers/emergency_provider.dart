import 'package:flutter/material.dart';
import '../models/emergency_info.dart';
import '../services/database_service.dart';

class EmergencyProvider extends ChangeNotifier {
  EmergencyInfo? _emergencyInfo;
  bool _isLoading = false;

  EmergencyInfo? get emergencyInfo => _emergencyInfo;
  bool get isLoading => _isLoading;

  Future<void> loadEmergencyInfo() async {
    _isLoading = true;
    notifyListeners();

    final data = await DatabaseService().getEmergencyInfo();
    if (data != null) {
      _emergencyInfo = EmergencyInfo.fromMap(data);
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<void> saveEmergencyInfo(EmergencyInfo info) async {
    _isLoading = true;
    notifyListeners();

    await DatabaseService().saveEmergencyInfo(info.toMap());
    _emergencyInfo = info;

    _isLoading = false;
    notifyListeners();
  }

  Future<void> deleteAllData() async {
    await DatabaseService().deleteAllData();
    _emergencyInfo = null;
    notifyListeners();
  }
}
