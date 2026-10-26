import 'package:flutter_test/flutter_test.dart';
import 'package:digital_guardian_app/services/medicine_scanner_service.dart';

void main() {
  group('MedicineScannerService OCR Parser', () {
    late MedicineScannerService service;

    setUp(() {
      service = MedicineScannerService();
    });

    tearDown(() {
      service.dispose();
    });

    test('extracts medicine name, dosage, expiry, and batch number from OCR text', () {
      const sampleOcr = '''
        PARACETAMOL TABLETS IP 500mg
        B.No. BATCH-54321
        MFG. DT. 01/2024
        EXP. DT. 08/2027
        Dosage: 500mg as directed by physician
        Store in a cool dry place
      ''';

      final parsed = service.parseRecognizedText(sampleOcr);

      expect(parsed.medicineName, contains('Paracetamol'));
      expect(parsed.dosage, '500mg');
      expect(parsed.expiryDate, startsWith('2027-08'));
      expect(parsed.batchNumber, 'BATCH-54321');
      expect(parsed.isExpired, isFalse);
    });

    test('correctly flags expired medicine text', () {
      const expiredOcr = '''
        AMOXICILLIN CAPSULES 250mg
        Batch: AMX-101
        EXP: 05/2023
      ''';

      final parsed = service.parseRecognizedText(expiredOcr);

      expect(parsed.medicineName, contains('Amoxicillin'));
      expect(parsed.dosage, '250mg');
      expect(parsed.isExpired, isTrue);
    });

    test('handles empty or noisy text gracefully', () {
      final parsed = service.parseRecognizedText('');
      expect(parsed.medicineName, 'Unknown Medicine');
      expect(parsed.expiryDate, isNull);
    });
  });
}
