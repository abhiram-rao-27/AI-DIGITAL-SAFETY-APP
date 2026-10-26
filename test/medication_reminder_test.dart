import 'package:flutter_test/flutter_test.dart';
import 'package:digital_guardian_app/models/medication_reminder.dart';

void main() {
  group('MedicationReminder Model', () {
    test('creates and serializes to Map correctly', () {
      final reminder = MedicationReminder(
        id: 1,
        medicineName: 'Metformin 500mg',
        hour: 9,
        minute: 30,
        notificationId: 12345,
        isActive: true,
      );

      final map = reminder.toMap();
      expect(map['id'], 1);
      expect(map['medicine_name'], 'Metformin 500mg');
      expect(map['hour'], 9);
      expect(map['minute'], 30);
      expect(map['notification_id'], 12345);
      expect(map['is_active'], 1);
    });

    test('deserializes from Map correctly', () {
      final map = {
        'id': 2,
        'medicine_name': 'Amlodipine 5mg',
        'hour': 20,
        'minute': 15,
        'notification_id': 67890,
        'is_active': 0,
      };

      final reminder = MedicationReminder.fromMap(map);
      expect(reminder.id, 2);
      expect(reminder.medicineName, 'Amlodipine 5mg');
      expect(reminder.hour, 20);
      expect(reminder.minute, 15);
      expect(reminder.notificationId, 67890);
      expect(reminder.isActive, false);
    });

    test('formats time string correctly for AM and PM', () {
      final morning = MedicationReminder(
        medicineName: 'Vitamin D',
        hour: 8,
        minute: 5,
        notificationId: 1,
      );
      expect(morning.formattedTime, '8:05 AM');

      final noon = MedicationReminder(
        medicineName: 'Calcium',
        hour: 12,
        minute: 0,
        notificationId: 2,
      );
      expect(noon.formattedTime, '12:00 PM');

      final evening = MedicationReminder(
        medicineName: 'Atorvastatin',
        hour: 21,
        minute: 45,
        notificationId: 3,
      );
      expect(evening.formattedTime, '9:45 PM');
    });
  });
}
