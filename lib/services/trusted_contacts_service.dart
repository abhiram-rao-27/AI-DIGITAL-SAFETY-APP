import 'database_service.dart';

/// A service wrapper around [DatabaseService] for trusted contacts.
/// Trusted senders are exempt from scam-message flagging.
class TrustedContactsService {
  static final TrustedContactsService _instance = TrustedContactsService._internal();
  factory TrustedContactsService() => _instance;
  TrustedContactsService._internal();

  final DatabaseService _db = DatabaseService();

  /// Adds a sender name or phone number to the trusted list.
  Future<void> addTrustedContact(String name) => _db.addTrustedContact(name);

  /// Removes a sender name or phone number from the trusted list.
  Future<void> removeTrustedContact(String name) => _db.removeTrustedContact(name);

  /// Returns all trusted contact names.
  Future<List<String>> getAllTrustedContacts() => _db.getAllTrustedContacts();

  /// Returns true if [senderName] is in the trusted contacts list (case-insensitive)
  /// or matches an Emergency Vault contact.
  Future<bool> isTrusted(String senderName) async {
    final cleanSender = senderName.trim().toLowerCase();
    if (cleanSender.isEmpty) return false;

    // Check trusted_contacts database table
    final trusted = await _db.isTrustedContact(cleanSender);
    if (trusted) return true;

    // Also check Emergency Vault contacts so family emergency contacts are never flagged
    try {
      final emergency = await _db.getEmergencyInfo();
      if (emergency != null) {
        for (int i = 1; i <= 3; i++) {
          final cName = (emergency['contact${i}_name'] as String? ?? '').trim().toLowerCase();
          final cPhone = (emergency['contact${i}_phone'] as String? ?? '').trim().replaceAll(RegExp(r'\s+'), '');
          final sName = cleanSender;
          final sPhone = cleanSender.replaceAll(RegExp(r'\s+'), '');

          if (cName.isNotEmpty && (sName == cName || sName.contains(cName))) {
            return true;
          }
          if (cPhone.isNotEmpty && (sPhone == cPhone || sPhone.contains(cPhone))) {
            return true;
          }
        }
      }
    } catch (_) {}

    return false;
  }
}
