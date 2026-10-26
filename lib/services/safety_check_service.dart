import 'package:flutter/foundation.dart';
import 'package:flutter_device_apps/flutter_device_apps.dart';
import '../models/safety_check_result.dart';
import 'groq_service.dart';

class SafetyCheckService {
  final Future<List<AppInfo>> Function()? customAppListLoader;
  final Future<List<String>?> Function(String packageName)? customPermissionsLoader;
  final Future<bool> Function(String packageName)? customUninstallHandler;
  final GroqService _groqService;
  final Future<Map<String, dynamic>> Function(
    String appName,
    String packageName,
    List<String> permissions,
  )? customAppAnalyzer;

  SafetyCheckService({
    this.customAppListLoader,
    this.customPermissionsLoader,
    this.customUninstallHandler,
    GroqService? groqService,
    this.customAppAnalyzer,
  }) : _groqService = groqService ?? GroqService();

  /// Hardcoded whitelist of known safe apps (package names) to prevent false positives.
  static const Set<String> safeAppWhitelist = {
    // Amazon
    'com.amazon.mshop.android.shopping',
    'in.amazon.mshop.android.shopping',
    'com.amazon.windowshop',
    'com.amazon.avod.thirdpartyclient',
    'com.amazon.mp3',
    'com.amazon.kindle',
    // BookMyShow
    'com.bookmyshow.app',
    'com.bt.bms',
    // Flipkart
    'com.flipkart.android',
    'com.flipkart.seller',
    // Jio & Hotstar
    'in.startv.hotstar',
    'com.jio.hotstar',
    'com.jio.media.ondemand',
    'com.jio.myjio',
    'com.jio.jioplay.tv',
    // LinkedIn
    'com.linkedin.android',
    'com.linkedin.android.lite',
    // Meesho
    'com.meesho.supply',
    // Myntra
    'com.myntra.android',
    // Messaging & Social
    'com.whatsapp',
    'com.whatsapp.w4b',
    'com.google.android.gm',
    'com.android.chrome',
    'com.instagram.android',
    'com.facebook.katana',
    'com.facebook.orca',
    'com.facebook.lite',
    'com.twitter.android',
    'org.telegram.messenger',
    'org.thoughtcrime.securesms', // Signal
    // Payments & Banking
    'com.phonepe.app',
    'com.google.android.apps.nbu.paisa.user', // GPay
    'net.one97.paytm',
    'com.dreamplug.androidapp', // Cred
    // Delivery & Travel
    'in.swiggy.android',
    'com.application.zomato',
    'com.ubercab',
    'com.olacabs.customer',
    'com.grofers.customerapp', // Blinkit
    'com.zeptoconsumerapp',
    'com.bigbasket.mobileapp',
    'com.bbdaily.app',
    // Entertainment
    'com.netflix.mediaclient',
    'com.spotify.music',
    // Google & Android Core
    'com.google.android.apps.maps',
    'com.google.android.youtube',
    'com.google.android.dialer',
    'com.google.android.apps.messaging',
    'com.google.android.contacts',
    'com.android.vending', // Google Play Store
    // Utilities & Shopping
    'com.truecaller',
    'com.tatadigital.tcp',
    'com.ril.ajio',
    'com.fsn.nykaa',
    'com.snapdeal.main',
  };

  /// Known reputable brand/app keywords to match against package name and app title.
  static const List<String> knownSafeBrands = [
    'amazon',
    'bookmyshow',
    'book my show',
    'bms',
    'flipkart',
    'hotstar',
    'jio',
    'linkedin',
    'meesho',
    'myntra',
    'whatsapp',
    'instagram',
    'facebook',
    'messenger',
    'twitter',
    'phonepe',
    'paytm',
    'gpay',
    'google pay',
    'swiggy',
    'zomato',
    'uber',
    'ola',
    'netflix',
    'spotify',
    'truecaller',
    'blinkit',
    'zepto',
    'bigbasket',
    'bbdaily',
    'ajio',
    'nykaa',
    'snapdeal',
    'cred',
    'tataneu',
    'tata neu',
    'digital_guardian',
    'digital guardian',
  ];

  /// The list of high-risk / dangerous permissions to audit.
  static const List<String> dangerousPermissions = [
    'android.permission.SEND_SMS',
    'android.permission.READ_SMS',
    'android.permission.READ_CONTACTS',
    'android.permission.RECORD_AUDIO',
    'android.permission.ACCESS_FINE_LOCATION',
  ];

  /// Checks if an app is in the safe whitelist by package name or recognized brand name.
  static bool isWhitelisted(String packageName, String appName) {
    final pkg = packageName.toLowerCase().trim();
    final name = appName.toLowerCase().trim();

    // 1. Direct package match
    if (safeAppWhitelist.contains(pkg)) {
      return true;
    }

    // 2. Self and system packages
    if (pkg.contains('digital_guardian') || name.contains('digital guardian')) {
      return true;
    }

    // 3. Known reputable brand match in package or app name
    for (final brand in knownSafeBrands) {
      if (pkg.contains(brand) || name.contains(brand)) {
        return true;
      }
    }

    return false;
  }

  /// Human-friendly permission labels for clear elderly-friendly display.
  static String getPermissionLabel(String permission) {
    switch (permission) {
      case 'android.permission.SEND_SMS':
        return 'Send SMS';
      case 'android.permission.READ_SMS':
        return 'Read SMS';
      case 'android.permission.READ_CONTACTS':
        return 'Access Contacts';
      case 'android.permission.RECORD_AUDIO':
        return 'Record Audio (Microphone)';
      case 'android.permission.ACCESS_FINE_LOCATION':
        return 'Precise GPS Location';
      default:
        final lastPart = permission.split('.').last;
        return lastPart.replaceAll('_', ' ');
    }
  }

  /// Scans user-installed launchable apps, checks the whitelist, and runs AI/security analysis.
  Future<SafetyScanReport> runSafetyCheck() async {
    try {
      final List<AppInfo> apps = customAppListLoader != null
          ? await customAppListLoader!()
          : await FlutterDeviceApps.listApps(
              onlyLaunchable: true,
              includeSystem: false,
              includeIcons: false,
            );

      final List<SafetyCheckResult> suspiciousApps = [];
      final List<SafetyCheckResult> safeApps = [];

      for (final app in apps) {
        final pkgName = app.packageName ?? '';
        final appName = app.appName?.trim().isNotEmpty == true
            ? app.appName!.trim()
            : pkgName;

        if (pkgName.isEmpty) continue;

        // Fetch requested permissions for this package
        final List<String> requestedPermissions;
        try {
          if (customPermissionsLoader != null) {
            requestedPermissions = (await customPermissionsLoader!(pkgName)) ?? [];
          } else {
            requestedPermissions = (await FlutterDeviceApps.getRequestedPermissions(pkgName)) ?? [];
          }
        } catch (e) {
          debugPrint('[SafetyCheckService] Could not get permissions for $pkgName: $e');
          continue;
        }

        // Identify which dangerous permissions this app requests
        final List<String> flagged = requestedPermissions
            .where((perm) => dangerousPermissions.contains(perm))
            .toList();

        // 1. If app requests NO dangerous permissions, it is 100% safe -> skip AI check to conserve tokens
        if (flagged.isEmpty) {
          safeApps.add(
            SafetyCheckResult(
              appName: appName,
              packageName: pkgName,
              flaggedPermissions: const [],
              allPermissions: requestedPermissions,
              severity: 'safe',
              isSuspicious: false,
              reason: 'No dangerous permissions requested.',
            ),
          );
          continue;
        }

        // 2. If package or brand is whitelisted OR recognized as legitimate, mark SAFE and skip AI check
        if (isWhitelisted(pkgName, appName) || _isKnownLegitimateApp(pkgName, appName, flagged)) {
          safeApps.add(
            SafetyCheckResult(
              appName: appName,
              packageName: pkgName,
              flaggedPermissions: flagged,
              allPermissions: requestedPermissions,
              severity: 'safe',
              isSuspicious: false,
              reason: 'Verified safe application (${flagged.map(getPermissionLabel).join(', ')}).',
            ),
          );
          continue;
        }

        // 3. Not whitelisted and has dangerous permissions -> Call Groq AI service
        // Send concise human-readable dangerous permissions to avoid exceeding free-tier TPM limits
        final permissionsToAnalyze = flagged.map(getPermissionLabel).toList();

        Map<String, dynamic> aiAnalysis;
        try {
          if (customAppAnalyzer != null) {
            aiAnalysis = await customAppAnalyzer!(appName, pkgName, requestedPermissions);
          } else {
            aiAnalysis = await _groqService.analyzeApp(appName, pkgName, permissionsToAnalyze);
          }
        } catch (e) {
          debugPrint('[SafetyCheckService] Groq AI analysis error for $pkgName: $e');
          aiAnalysis = {
            'verdict': 'UNKNOWN',
            'risk_score': 0,
            'reason': 'Analysis error: $e',
          };
        }

        final verdict = (aiAnalysis['verdict'] as String? ?? 'UNKNOWN').toUpperCase();

        if (verdict == 'HIGH RISK') {
          // Flagged as High Risk by AI
          final aiReason = aiAnalysis['reason']?.toString().isNotEmpty == true
              ? aiAnalysis['reason'].toString()
              : 'AI flagged this app as High Risk due to sensitive permission requests.';

          suspiciousApps.add(
            SafetyCheckResult(
              appName: appName,
              packageName: pkgName,
              flaggedPermissions: flagged,
              allPermissions: requestedPermissions,
              severity: 'high',
              isSuspicious: true,
              reason: aiReason,
            ),
          );
        } else if (verdict == 'SAFE' || verdict == 'SUSPICIOUS') {
          // If AI returns SAFE or mild SUSPICIOUS, do not flag in UI
          final aiReason = aiAnalysis['reason']?.toString().isNotEmpty == true
              ? aiAnalysis['reason'].toString()
              : 'App verified safe by security analysis.';

          safeApps.add(
            SafetyCheckResult(
              appName: appName,
              packageName: pkgName,
              flaggedPermissions: flagged,
              allPermissions: requestedPermissions,
              severity: 'safe',
              isSuspicious: false,
              reason: aiReason,
            ),
          );
        } else {
          // Fallback if offline, rate limit exceeded, or UNKNOWN
          if (flagged.isEmpty) {
            safeApps.add(
              SafetyCheckResult(
                appName: appName,
                packageName: pkgName,
                flaggedPermissions: const [],
                allPermissions: requestedPermissions,
                severity: 'safe',
                isSuspicious: false,
                reason: 'No dangerous permissions requested.',
              ),
            );
          } else if (_isKnownLegitimateApp(pkgName, appName, flagged)) {
            safeApps.add(
              SafetyCheckResult(
                appName: appName,
                packageName: pkgName,
                flaggedPermissions: flagged,
                allPermissions: requestedPermissions,
                severity: 'safe',
                isSuspicious: false,
                reason: 'Legitimate app for its category (${flagged.map(getPermissionLabel).join(', ')}).',
              ),
            );
          } else {
            final severity = _calculateSeverity(flagged);
            final reason = _generateRiskReason(appName, flagged);

            suspiciousApps.add(
              SafetyCheckResult(
                appName: appName,
                packageName: pkgName,
                flaggedPermissions: flagged,
                allPermissions: requestedPermissions,
                severity: severity,
                isSuspicious: true,
                reason: reason,
              ),
            );
          }
        }
      }

      // Sort suspicious apps: High severity first, then alphabetically
      suspiciousApps.sort((a, b) {
        if (a.isHighSeverity && !b.isHighSeverity) return -1;
        if (!a.isHighSeverity && b.isHighSeverity) return 1;
        return a.appName.toLowerCase().compareTo(b.appName.toLowerCase());
      });

      safeApps.sort((a, b) => a.appName.toLowerCase().compareTo(b.appName.toLowerCase()));

      return SafetyScanReport(
        suspiciousApps: suspiciousApps,
        safeApps: safeApps,
        totalScanned: apps.length,
        scanTime: DateTime.now(),
      );
    } catch (e, stack) {
      debugPrint('[SafetyCheckService] Scan error: $e\n$stack');
      return SafetyScanReport(
        suspiciousApps: const [],
        safeApps: const [],
        totalScanned: 0,
        scanTime: DateTime.now(),
      );
    }
  }

  /// Initiates uninstallation of an app package via system dialog.
  Future<bool> uninstallApp(String packageName) async {
    try {
      if (customUninstallHandler != null) {
        return await customUninstallHandler!(packageName);
      }
      return await FlutterDeviceApps.uninstallApp(packageName);
    } catch (e) {
      debugPrint('[SafetyCheckService] Uninstall error for $packageName: $e');
      return false;
    }
  }

  /// Rule-based detection of known legitimate messaging, shopping, entertainment, contacts, and navigation apps.
  bool _isKnownLegitimateApp(String packageName, String appName, List<String> flagged) {
    final pkg = packageName.toLowerCase();
    final name = appName.toLowerCase();

    // Digital Guardian self app
    if (pkg.contains('digital_guardian') || name.contains('digital guardian')) {
      return true;
    }

    // Known reputable brands
    for (final brand in knownSafeBrands) {
      if (pkg.contains(brand) || name.contains(brand)) {
        return true;
      }
    }

    final hasLocation = flagged.contains('android.permission.ACCESS_FINE_LOCATION');
    final hasAudio = flagged.contains('android.permission.RECORD_AUDIO');
    final hasSms = flagged.contains('android.permission.SEND_SMS') ||
        flagged.contains('android.permission.READ_SMS');
    final hasContacts = flagged.contains('android.permission.READ_CONTACTS');

    final isNavigation = pkg.contains('maps') ||
        pkg.contains('waze') ||
        pkg.contains('uber') ||
        pkg.contains('lyft') ||
        pkg.contains('ola') ||
        pkg.contains('here.app') ||
        name.contains('maps') ||
        name.contains('navigation');

    final isMessaging = pkg.contains('whatsapp') ||
        pkg.contains('telegram') ||
        pkg.contains('signal') ||
        pkg.contains('messenger') ||
        pkg.contains('messaging') ||
        pkg.contains('mms') ||
        pkg.contains('sms') ||
        pkg.contains('viber') ||
        pkg.contains('wechat') ||
        name.contains('messages') ||
        name.contains('whatsapp');

    final isPhoneOrContacts = pkg.contains('contacts') ||
        pkg.contains('dialer') ||
        pkg.contains('phone') ||
        pkg.contains('truecaller') ||
        name.contains('contacts') ||
        name.contains('phone') ||
        name.contains('dialer');

    final isAudioTool = pkg.contains('soundrecorder') ||
        pkg.contains('voicerecorder') ||
        pkg.contains('audiorecorder') ||
        name.contains('voice recorder');

    // 1. Navigation app that only requests location
    if (hasLocation && !hasSms && !hasContacts && !hasAudio && isNavigation) {
      return true;
    }

    // 2. Messaging app that requests SMS and/or contacts
    if ((hasSms || hasContacts) && !hasLocation && !hasAudio && (isMessaging || isPhoneOrContacts)) {
      return true;
    }

    // 3. Known major messengers that might use Audio + Contacts
    if (isMessaging && (pkg.contains('whatsapp') || pkg.contains('telegram') || pkg.contains('signal'))) {
      return true;
    }

    // 4. Voice recorder app that only requests audio
    if (hasAudio && !hasSms && !hasContacts && !hasLocation && isAudioTool) {
      return true;
    }

    return false;
  }

  /// Calculates severity level:
  /// - High: App requests SMS access (can read OTPs/send SMS) OR requests 2+ dangerous permissions.
  /// - Medium: App requests 1 dangerous permission.
  String _calculateSeverity(List<String> flagged) {
    final hasSms = flagged.contains('android.permission.SEND_SMS') ||
        flagged.contains('android.permission.READ_SMS');

    if (hasSms || flagged.length >= 2) {
      return 'high';
    }
    return 'medium';
  }

  /// Generates clear, plain-language risk explanation for elderly users.
  String _generateRiskReason(String appName, List<String> flagged) {
    final List<String> risks = [];

    if (flagged.contains('android.permission.SEND_SMS') ||
        flagged.contains('android.permission.READ_SMS')) {
      risks.add('Access to SMS (can read OTPs, bank messages, or send paid SMS)');
    }
    if (flagged.contains('android.permission.READ_CONTACTS')) {
      risks.add('Access to your private contacts');
    }
    if (flagged.contains('android.permission.RECORD_AUDIO')) {
      risks.add('Access to microphone (can record audio)');
    }
    if (flagged.contains('android.permission.ACCESS_FINE_LOCATION')) {
      risks.add('Precise GPS tracking of your location');
    }

    if (risks.isEmpty) {
      return 'Requests unexpected system permissions.';
    }

    return 'This app is not a standard messaging or navigation tool, but requests: ${risks.join("; ")}.';
  }
}
