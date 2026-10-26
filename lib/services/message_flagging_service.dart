import 'dart:async';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:notification_listener_service/notification_listener_service.dart';
import 'package:notification_listener_service/notification_event.dart';
import '../models/flagged_message.dart';
import 'database_service.dart';
import 'groq_service.dart';
import 'trusted_contacts_service.dart';
import 'voice_service.dart';
import 'notification_service.dart';

/// Service that listens to Android notification stream, analyzes messages using Groq AI,
/// and persists suspicious/scam messages to the local database.
class MessageFlaggingService extends ChangeNotifier {
  static final MessageFlaggingService _instance = MessageFlaggingService._internal();
  factory MessageFlaggingService({
    GroqService? groqService,
    NotificationService? notificationService,
  }) {
    if (groqService != null) {
      _instance._groqService = groqService;
    }
    if (notificationService != null) {
      _instance._notificationService = notificationService;
    }
    return _instance;
  }
  MessageFlaggingService._internal();

  final DatabaseService _db = DatabaseService();
  final TrustedContactsService _trustedContacts = TrustedContactsService();
  final VoiceService _voiceService = VoiceService();
  NotificationService _notificationService = NotificationService();
  GroqService _groqService = GroqService();

  StreamSubscription<ServiceNotificationEvent>? _subscription;
  List<FlaggedMessage> _flaggedMessages = [];
  bool _isPermissionGranted = false;
  bool _isInitialized = false;

  List<FlaggedMessage> get flaggedMessages => List.unmodifiable(_flaggedMessages);
  int get flaggedCount => _flaggedMessages.length;
  bool get isPermissionGranted => _isPermissionGranted;

  /// Sets the GroqService (useful for dependency injection or testing).
  void setGroqService(GroqService groqService) {
    _groqService = groqService;
  }

  /// Sets the NotificationService (useful for dependency injection or testing).
  void setNotificationService(NotificationService notificationService) {
    _notificationService = notificationService;
  }

  /// Initializes the service: loads persisted flags, checks permission, starts listening.
  Future<void> initialize() async {
    if (_isInitialized) return;
    _isInitialized = true;

    await _loadFlaggedMessages();
    await checkPermission();
    if (_isPermissionGranted) {
      startListening();
    }
  }

  /// Loads persisted flagged messages from database.
  Future<void> _loadFlaggedMessages() async {
    await fetchFlaggedMessages();
  }

  /// Fetches all flagged messages from the local database for the review screen.
  Future<List<FlaggedMessage>> fetchFlaggedMessages() async {
    try {
      _flaggedMessages = await _db.getAllFlaggedMessages();
      notifyListeners();
    } catch (e) {
      debugPrint('[MessageFlaggingService] Error fetching flagged messages: $e');
    }
    return _flaggedMessages;
  }

  /// Checks if the notification listener permission is granted.
  Future<bool> checkPermission() async {
    if (!Platform.isAndroid) {
      _isPermissionGranted = false;
      return false;
    }
    try {
      _isPermissionGranted = await NotificationListenerService.isPermissionGranted();
      if (_isPermissionGranted && _subscription == null) {
        startListening();
      }
    } catch (e) {
      debugPrint('[MessageFlaggingService] Permission check error: $e');
      _isPermissionGranted = false;
    }
    notifyListeners();
    return _isPermissionGranted;
  }

  /// Requests notification listener permission (opens system settings).
  Future<bool> requestPermission() async {
    if (!Platform.isAndroid) return false;
    try {
      final granted = await NotificationListenerService.requestPermission();
      _isPermissionGranted = granted;
      if (granted && _subscription == null) {
        startListening();
      }
      notifyListeners();
      return granted;
    } catch (e) {
      debugPrint('[MessageFlaggingService] Permission request error: $e');
      return false;
    }
  }

  /// Starts listening to the notification stream.
  void startListening() {
    if (!Platform.isAndroid) return;
    if (_subscription != null) return; // Already listening

    try {
      _subscription = NotificationListenerService.notificationsStream.listen(
        _onNotification,
        onError: (e) {
          debugPrint('[MessageFlaggingService] Stream error: $e');
        },
      );
      debugPrint('[MessageFlaggingService] Started listening to notifications.');
    } catch (e) {
      debugPrint('[MessageFlaggingService] Failed to start listening: $e');
    }
  }

  /// Stops listening to the notification stream.
  void stopListening() {
    _subscription?.cancel();
    _subscription = null;
  }

  /// Analyzes a message text with Groq AI directly.
  Future<Map<String, dynamic>> analyzeMessage(String messageText) async {
    try {
      return await _groqService.analyzeMessage(messageText);
    } catch (e) {
      debugPrint('[MessageFlaggingService] AI analysis error: $e');
      return {
        'verdict': 'UNKNOWN',
        'risk_score': 0,
        'reason': 'Error analyzing message: $e',
      };
    }
  }

  /// Handles an incoming notification event and triggers AI scam analysis.
  Future<void> _onNotification(ServiceNotificationEvent event) async {
    // Ignore the app's OWN notifications to prevent infinite alert loops
    final pkg = event.packageName.trim().toLowerCase();
    if (pkg == 'com.example.digital_guardian_app' ||
        pkg.contains('digital_guardian_app')) {
      debugPrint('[MessageFlaggingService] Ignoring self-notification from: $pkg');
      return;
    }

    // Skip removed/dismissed notifications and ongoing ones (like music players)
    if (event.hasRemoved || event.onGoing) return;

    final sender = event.title.trim();
    final content = event.content.trim();

    if (sender.isEmpty || content.isEmpty) return;

    // Skip if this sender is trusted
    final trusted = await _trustedContacts.isTrusted(sender);
    if (trusted) return;

    // Analyze message with Groq AI instead of hardcoded keywords
    Map<String, dynamic> analysis;
    try {
      analysis = await _groqService.analyzeMessage(content);
    } catch (e) {
      debugPrint('[MessageFlaggingService] Groq AI analysis error: $e');
      analysis = {
        'verdict': 'UNKNOWN',
        'risk_score': 0,
        'reason': 'Offline or analysis failed',
      };
    }

    final riskScore = analysis['risk_score'] is num
        ? (analysis['risk_score'] as num).toInt()
        : (int.tryParse(analysis['risk_score']?.toString() ?? '0') ?? 0);
    final verdict = (analysis['verdict'] as String? ??
            GroqService.getVerdictFromScore(riskScore))
        .toUpperCase();

    // Trigger immediate local push notification if score is above 75 (High Risk/Scam)
    if (riskScore > 75) {
      _notificationService.showScamAlert(
        senderName: sender,
        payload: '/message_review',
      );
    }

    // If AI returns SAFE or UNKNOWN, do nothing
    if (verdict != 'SCAM' && verdict != 'SUSPICIOUS') {
      return;
    }

    final reason = analysis['reason']?.toString() ?? 'Potential scam detected';

    // Build and persist the flagged message
    final flagged = FlaggedMessage(
      sender: sender,
      content: content,
      timestamp: DateTime.now().millisecondsSinceEpoch,
      flaggedKeyword: '$verdict ($riskScore% risk)',
      packageName: event.packageName,
      createdAt: DateTime.now().toIso8601String(),
    );

    try {
      final id = await _db.insertFlaggedMessage(flagged);
      _flaggedMessages.insert(0, flagged.copyWith(id: id));
      notifyListeners();

      // Voice feedback
      _voiceService.speak(
        'Warning! Suspicious message from $sender. $reason',
      );
    } catch (e) {
      debugPrint('[MessageFlaggingService] Error saving flagged message: $e');
    }
  }

  /// Public test helper to process notification events directly in unit tests.
  @visibleForTesting
  Future<void> handleNotificationEvent(ServiceNotificationEvent event) =>
      _onNotification(event);

  /// Marks a sender as trusted and removes all their flagged messages.
  Future<void> trustSender(String sender) async {
    try {
      await _trustedContacts.addTrustedContact(sender);
      await _db.deleteFlaggedMessagesBySender(sender);
      _flaggedMessages.removeWhere((m) => m.sender.toLowerCase() == sender.toLowerCase());
      notifyListeners();
    } catch (e) {
      debugPrint('[MessageFlaggingService] Error trusting sender: $e');
    }
  }

  /// Clears all flagged messages from memory and database.
  Future<void> clearAllFlags() async {
    try {
      await _db.deleteAllFlaggedMessages();
      _flaggedMessages.clear();
      notifyListeners();
    } catch (e) {
      debugPrint('[MessageFlaggingService] Error clearing flags: $e');
    }
  }

  /// Removes a single flagged message by ID.
  Future<void> removeFlaggedMessage(int id) async {
    try {
      await _db.deleteFlaggedMessage(id);
      _flaggedMessages.removeWhere((m) => m.id == id);
      notifyListeners();
    } catch (e) {
      debugPrint('[MessageFlaggingService] Error removing flagged message: $e');
    }
  }

  /// Speaks a post-scan summary (call after a manual check).
  void speakSummary() {
    final count = _flaggedMessages.length;
    if (count == 0) {
      _voiceService.speak('No suspicious messages found.');
    } else {
      _voiceService.speak('Alert! $count suspicious message${count == 1 ? '' : 's'} found.');
    }
  }

  @override
  void dispose() {
    stopListening();
    super.dispose();
  }
}
