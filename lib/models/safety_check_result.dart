class SafetyCheckResult {
  final String appName;
  final String packageName;
  final List<String> flaggedPermissions;
  final List<String> allPermissions;
  final String severity; // 'high' or 'medium'
  final bool isSuspicious;
  final String reason;

  const SafetyCheckResult({
    required this.appName,
    required this.packageName,
    required this.flaggedPermissions,
    this.allPermissions = const [],
    required this.severity,
    required this.isSuspicious,
    required this.reason,
  });

  bool get isHighSeverity => severity.toLowerCase() == 'high';
  bool get isMediumSeverity => severity.toLowerCase() == 'medium';

  SafetyCheckResult copyWith({
    String? appName,
    String? packageName,
    List<String>? flaggedPermissions,
    List<String>? allPermissions,
    String? severity,
    bool? isSuspicious,
    String? reason,
  }) {
    return SafetyCheckResult(
      appName: appName ?? this.appName,
      packageName: packageName ?? this.packageName,
      flaggedPermissions: flaggedPermissions ?? this.flaggedPermissions,
      allPermissions: allPermissions ?? this.allPermissions,
      severity: severity ?? this.severity,
      isSuspicious: isSuspicious ?? this.isSuspicious,
      reason: reason ?? this.reason,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'app_name': appName,
      'package_name': packageName,
      'flagged_permissions': flaggedPermissions,
      'all_permissions': allPermissions,
      'severity': severity,
      'is_suspicious': isSuspicious,
      'reason': reason,
    };
  }

  factory SafetyCheckResult.fromMap(Map<String, dynamic> map) {
    return SafetyCheckResult(
      appName: map['app_name'] as String? ?? 'Unknown App',
      packageName: map['package_name'] as String? ?? '',
      flaggedPermissions: List<String>.from(map['flagged_permissions'] as List? ?? []),
      allPermissions: List<String>.from(map['all_permissions'] as List? ?? []),
      severity: map['severity'] as String? ?? 'medium',
      isSuspicious: map['is_suspicious'] as bool? ?? false,
      reason: map['reason'] as String? ?? '',
    );
  }

  @override
  String toString() {
    return 'SafetyCheckResult($appName, $packageName, severity: $severity, suspicious: $isSuspicious)';
  }
}

class SafetyScanReport {
  final List<SafetyCheckResult> suspiciousApps;
  final List<SafetyCheckResult> safeApps;
  final int totalScanned;
  final DateTime scanTime;

  const SafetyScanReport({
    required this.suspiciousApps,
    required this.safeApps,
    required this.totalScanned,
    required this.scanTime,
  });

  int get suspiciousCount => suspiciousApps.length;
  int get safeCount => safeApps.length;
  bool get hasThreats => suspiciousApps.isNotEmpty;
}
