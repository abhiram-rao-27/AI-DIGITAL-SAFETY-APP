import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:digital_guardian_app/models/flagged_message.dart';
import 'package:digital_guardian_app/services/database_service.dart';
import 'package:digital_guardian_app/services/trusted_contacts_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
  });

  group('FlaggedMessage Model Tests', () {
    test('serialization toMap and fromMap works correctly', () {
      final now = DateTime.now().millisecondsSinceEpoch;
      final msg = FlaggedMessage(
        id: 1,
        sender: 'SBI-BANK',
        content: 'Your OTP is 123456. Do not share.',
        timestamp: now,
        flaggedKeyword: 'otp',
        packageName: 'com.google.android.apps.messaging',
        createdAt: '2026-10-22T10:00:00Z',
      );

      final map = msg.toMap();
      expect(map['id'], 1);
      expect(map['sender'], 'SBI-BANK');
      expect(map['content'], 'Your OTP is 123456. Do not share.');
      expect(map['timestamp'], now);
      expect(map['flagged_keyword'], 'otp');
      expect(map['package_name'], 'com.google.android.apps.messaging');

      final reconstructed = FlaggedMessage.fromMap(map);
      expect(reconstructed.id, msg.id);
      expect(reconstructed.sender, msg.sender);
      expect(reconstructed.content, msg.content);
      expect(reconstructed.timestamp, msg.timestamp);
      expect(reconstructed.flaggedKeyword, msg.flaggedKeyword);
      expect(reconstructed.packageName, msg.packageName);
    });

    test('copyWith updates properties properly', () {
      final msg = FlaggedMessage(
        sender: 'Unknown',
        content: 'You won a lottery!',
        timestamp: 1000,
      );

      final copy = msg.copyWith(id: 42, flaggedKeyword: 'lottery');
      expect(copy.id, 42);
      expect(copy.sender, 'Unknown');
      expect(copy.flaggedKeyword, 'lottery');
      expect(copy.content, 'You won a lottery!');
    });

    test('formattedDate returns formatted string without throwing', () {
      final msg = FlaggedMessage(
        sender: 'Sender',
        content: 'Content',
        timestamp: DateTime.now().millisecondsSinceEpoch,
      );
      expect(msg.formattedDate, isNotEmpty);
      expect(msg.formattedDate.contains('Today'), isTrue);
    });
  });

  group('TrustedContactsService and Database Tests', () {
    late TrustedContactsService trustedContacts;
    late DatabaseService db;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      trustedContacts = TrustedContactsService();
      db = DatabaseService();
      await db.deleteAllData();
    });

    test('add, check, and remove trusted contacts (case-insensitive)', () async {
      expect(await trustedContacts.isTrusted('Alice'), isFalse);

      await trustedContacts.addTrustedContact('Alice');
      expect(await trustedContacts.isTrusted('Alice'), isTrue);
      expect(await trustedContacts.isTrusted('alice'), isTrue);
      expect(await trustedContacts.isTrusted('  ALICE  '), isTrue);

      final list = await trustedContacts.getAllTrustedContacts();
      expect(list.contains('Alice'), isTrue);

      await trustedContacts.removeTrustedContact('Alice');
      expect(await trustedContacts.isTrusted('Alice'), isFalse);
    });

    test('Emergency Vault contacts are automatically recognized as trusted', () async {
      await db.saveEmergencyInfo({
        'contact1_name': 'Dr. Sharma',
        'contact1_phone': '+919876543210',
      });

      expect(await trustedContacts.isTrusted('Dr. Sharma'), isTrue);
      expect(await trustedContacts.isTrusted('dr. sharma'), isTrue);
      expect(await trustedContacts.isTrusted('+919876543210'), isTrue);
      expect(await trustedContacts.isTrusted('Scammer 123'), isFalse);
    });

    test('insert, retrieve, and delete flagged messages', () async {
      final msg = FlaggedMessage(
        sender: 'PrizeHub',
        content: 'Congratulations! You are the winner of a cash prize.',
        timestamp: DateTime.now().millisecondsSinceEpoch,
        flaggedKeyword: 'winner',
      );

      final id = await db.insertFlaggedMessage(msg);
      expect(id, isPositive);

      final all = await db.getAllFlaggedMessages();
      expect(all.length, 1);
      expect(all.first.sender, 'PrizeHub');
      expect(all.first.flaggedKeyword, 'winner');

      await db.deleteFlaggedMessage(id);
      final empty = await db.getAllFlaggedMessages();
      expect(empty.isEmpty, isTrue);
    });

    test('deleteFlaggedMessagesBySender removes all messages from that sender', () async {
      await db.insertFlaggedMessage(FlaggedMessage(
        sender: 'SpamBot',
        content: 'Urgent: update KYC',
        timestamp: 1000,
        flaggedKeyword: 'kyc',
      ));
      await db.insertFlaggedMessage(FlaggedMessage(
        sender: 'SpamBot',
        content: 'Click this link for refund',
        timestamp: 2000,
        flaggedKeyword: 'refund',
      ));
      await db.insertFlaggedMessage(FlaggedMessage(
        sender: 'OtherBot',
        content: 'Bank notice',
        timestamp: 3000,
        flaggedKeyword: 'bank',
      ));

      expect((await db.getAllFlaggedMessages()).length, 3);

      await db.deleteFlaggedMessagesBySender('spambot');
      final remaining = await db.getAllFlaggedMessages();
      expect(remaining.length, 1);
      expect(remaining.first.sender, 'OtherBot');
    });

    test('deleteAllFlaggedMessages clears all records', () async {
      await db.insertFlaggedMessage(FlaggedMessage(
        sender: 'Bot1',
        content: 'Urgent',
        timestamp: 1000,
      ));
      await db.insertFlaggedMessage(FlaggedMessage(
        sender: 'Bot2',
        content: 'Lottery',
        timestamp: 2000,
      ));

      expect((await db.getAllFlaggedMessages()).length, 2);
      await db.deleteAllFlaggedMessages();
      expect((await db.getAllFlaggedMessages()).isEmpty, isTrue);
    });
  });

  group('Keyword Detection Logic Tests', () {
    const scamKeywords = [
      'lottery',
      'otp',
      'urgent',
      'winner',
      'bank',
      'kyc',
      'refund',
      'prize',
      'click this link',
    ];

    String? detectScamKeyword(String text) {
      final lower = text.toLowerCase();
      for (final kw in scamKeywords) {
        if (lower.contains(kw)) {
          return kw;
        }
      }
      return null;
    }

    test('flags all 9 required scam keywords accurately', () {
      expect(detectScamKeyword('Claim your lottery winnings now!'), 'lottery');
      expect(detectScamKeyword('Your secret OTP is 9821.'), 'otp');
      expect(detectScamKeyword('URGENT: Your account will be blocked.'), 'urgent');
      expect(detectScamKeyword('Lucky winner! You have been selected.'), 'winner');
      expect(detectScamKeyword('Your Bank of America alert: transaction failed.'), 'bank');
      expect(detectScamKeyword('Complete your KYC verification immediately.'), 'kyc');
      expect(detectScamKeyword('Your tax refund is ready to claim.'), 'refund');
      expect(detectScamKeyword('Claim your first prize today.'), 'prize');
      expect(detectScamKeyword('Please click this link to verify.'), 'click this link');
    });

    test('does not flag innocent messages', () {
      expect(detectScamKeyword('Hello mom, are you free for lunch?'), isNull);
      expect(detectScamKeyword('Your appointment is scheduled for tomorrow at 10 AM.'), isNull);
      expect(detectScamKeyword('Happy birthday! Have a wonderful day.'), isNull);
      expect(detectScamKeyword('Don\'t forget to buy milk and bread.'), isNull);
    });
  });
}
