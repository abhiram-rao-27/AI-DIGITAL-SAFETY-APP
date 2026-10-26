class MedicationReminder {
  final int? id;
  final String medicineName;
  final int hour;
  final int minute;
  final int notificationId;
  final bool isActive;

  MedicationReminder({
    this.id,
    required this.medicineName,
    required this.hour,
    required this.minute,
    required this.notificationId,
    this.isActive = true,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'medicine_name': medicineName,
      'hour': hour,
      'minute': minute,
      'notification_id': notificationId,
      'is_active': isActive ? 1 : 0,
    };
  }

  factory MedicationReminder.fromMap(Map<String, dynamic> map) {
    return MedicationReminder(
      id: map['id'] as int?,
      medicineName: (map['medicine_name'] ?? '') as String,
      hour: (map['hour'] ?? 0) as int,
      minute: (map['minute'] ?? 0) as int,
      notificationId: (map['notification_id'] ?? 0) as int,
      isActive: (map['is_active'] == 1 || map['is_active'] == true),
    );
  }

  MedicationReminder copyWith({
    int? id,
    String? medicineName,
    int? hour,
    int? minute,
    int? notificationId,
    bool? isActive,
  }) {
    return MedicationReminder(
      id: id ?? this.id,
      medicineName: medicineName ?? this.medicineName,
      hour: hour ?? this.hour,
      minute: minute ?? this.minute,
      notificationId: notificationId ?? this.notificationId,
      isActive: isActive ?? this.isActive,
    );
  }

  String get formattedTime {
    final period = hour >= 12 ? 'PM' : 'AM';
    final displayHour = hour == 0
        ? 12
        : hour > 12
            ? hour - 12
            : hour;
    final displayMinute = minute.toString().padLeft(2, '0');
    return '$displayHour:$displayMinute $period';
  }
}
