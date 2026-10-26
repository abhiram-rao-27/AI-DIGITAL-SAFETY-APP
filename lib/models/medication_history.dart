class MedicationHistoryRecord {
  final int? id;
  final String date; // Format: YYYY-MM-DD
  final String medicineName;
  final String status; // 'taken' or 'missed'

  const MedicationHistoryRecord({
    this.id,
    required this.date,
    required this.medicineName,
    required this.status,
  });

  bool get isTaken => status.toLowerCase() == 'taken';
  bool get isMissed => status.toLowerCase() == 'missed';

  MedicationHistoryRecord copyWith({
    int? id,
    String? date,
    String? medicineName,
    String? status,
  }) {
    return MedicationHistoryRecord(
      id: id ?? this.id,
      date: date ?? this.date,
      medicineName: medicineName ?? this.medicineName,
      status: status ?? this.status,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'date': date,
      'medicine_name': medicineName,
      'status': status,
    };
  }

  factory MedicationHistoryRecord.fromMap(Map<String, dynamic> map) {
    return MedicationHistoryRecord(
      id: map['id'] as int?,
      date: map['date'] as String? ?? '',
      medicineName: map['medicine_name'] as String? ?? '',
      status: map['status'] as String? ?? 'taken',
    );
  }

  @override
  String toString() {
    return 'MedicationHistoryRecord(id: $id, date: $date, medicineName: $medicineName, status: $status)';
  }
}
