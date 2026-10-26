import 'package:flutter_test/flutter_test.dart';
import 'package:digital_guardian_app/models/medicine_record.dart';

void main() {
  group('MedicineRecord Model', () {
    test('parses from Map correctly', () {
      final map = {
        'id': 1,
        'medicine_name': 'Paracetamol 500mg',
        'expiry_date': '2028-06-30',
        'dosage': '500mg',
        'batch_number': 'B-12345',
        'scan_date': '2026-09-17 08:00',
        'is_taken': 0,
        'image_path': '/path/to/img.jpg',
      };

      final record = MedicineRecord.fromMap(map);
      expect(record.id, 1);
      expect(record.medicineName, 'Paracetamol 500mg');
      expect(record.expiryDate, '2028-06-30');
      expect(record.dosage, '500mg');
      expect(record.batchNumber, 'B-12345');
      expect(record.isTaken, false);
      expect(record.imagePath, '/path/to/img.jpg');
    });

    test('correctly identifies expired medicines', () {
      const expiredRecord = MedicineRecord(
        medicineName: 'Old Amoxicillin',
        expiryDate: '2023-01-15',
        scanDate: '2026-09-17 08:00',
      );

      expect(expiredRecord.isExpired, isTrue);

      const validRecord = MedicineRecord(
        medicineName: 'Fresh Aspirin',
        expiryDate: '2030-12-31',
        scanDate: '2026-09-17 08:00',
      );

      expect(validRecord.isExpired, isFalse);
    });

    test('parses diverse date formats (MM/YY, DD/MM/YYYY, ISO)', () {
      final dt1 = MedicineRecord.parseExpiryDateTime('06/27');
      expect(dt1?.year, 2027);
      expect(dt1?.month, 6);

      final dt2 = MedicineRecord.parseExpiryDateTime('2028-11-20');
      expect(dt2?.year, 2028);
      expect(dt2?.month, 11);
      expect(dt2?.day, 20);

      final dt3 = MedicineRecord.parseExpiryDateTime('15-08-2029');
      expect(dt3?.year, 2029);
      expect(dt3?.month, 8);
      expect(dt3?.day, 15);
    });

    test('serializes to Map correctly', () {
      const record = MedicineRecord(
        id: 42,
        medicineName: 'Vitamin D3',
        expiryDate: '2027-10-31',
        dosage: '60K IU',
        batchNumber: 'VIT-99',
        scanDate: '2026-09-17 08:00',
        isTaken: true,
      );

      final map = record.toMap();
      expect(map['id'], 42);
      expect(map['medicine_name'], 'Vitamin D3');
      expect(map['is_taken'], 1);
      expect(map['dosage'], '60K IU');
    });
  });
}
