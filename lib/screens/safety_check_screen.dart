import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../services/voice_service.dart';
import '../services/safety_check_service.dart';
import '../models/safety_check_result.dart';

class SafetyCheckScreen extends StatefulWidget {
  final SafetyCheckService? safetyCheckService;
  final VoiceService? voiceService;

  const SafetyCheckScreen({
    super.key,
    this.safetyCheckService,
    this.voiceService,
  });

  @override
  State<SafetyCheckScreen> createState() => _SafetyCheckScreenState();
}

class _SafetyCheckScreenState extends State<SafetyCheckScreen> {
  late final SafetyCheckService _safetyCheckService;
  late final VoiceService _voiceService;

  bool _isScanning = true;
  SafetyScanReport? _scanReport;
  bool _isSafeAppsExpanded = false;

  @override
  void initState() {
    super.initState();
    _safetyCheckService = widget.safetyCheckService ?? SafetyCheckService();
    _voiceService = widget.voiceService ?? VoiceService();
    _startScan();
  }

  @override
  void dispose() {
    _voiceService.stop();
    super.dispose();
  }

  Future<void> _startScan() async {
    setState(() {
      _isScanning = true;
      _scanReport = null;
    });

    _voiceService.speak('Scanning installed apps for dangerous permissions. Please wait.');

    final report = await _safetyCheckService.runSafetyCheck();

    if (!mounted) return;

    setState(() {
      _isScanning = false;
      _scanReport = report;
    });

    // Voice Feedback (Step 6)
    _announceScanSummary(report);
  }

  void _announceScanSummary(SafetyScanReport report) {
    if (!report.hasThreats) {
      _voiceService.speak(
        'Scan complete. No suspicious apps found. All ${report.totalScanned} apps passed safety checks.',
      );
    } else {
      final count = report.suspiciousCount;
      final appPlural = count == 1 ? 'suspicious app' : 'suspicious apps';
      final detailsList = report.suspiciousApps
          .map((app) => '${app.appName}. Reason: ${app.reason}')
          .join('. ');

      _voiceService.speak(
        'Scan complete. $count $appPlural found. $detailsList',
      );
    }
  }

  Future<void> _handleUninstall(SafetyCheckResult app) async {
    // Confirm dialog with elderly-friendly large text
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        backgroundColor: Colors.white,
        title: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: AppTheme.gentleCoral, size: 30),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'Uninstall App?',
                style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.charcoal),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Do you want to remove "${app.appName}" from your device?',
              style: const TextStyle(fontSize: 16, color: AppTheme.charcoal, height: 1.3),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.gentleCoral.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.gentleCoral.withValues(alpha: 0.4)),
              ),
              child: Text(
                app.reason,
                style: const TextStyle(fontSize: 13, color: AppTheme.gentleCoral, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel', style: TextStyle(fontSize: 16, color: AppTheme.softGray)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.gentleCoral,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('Uninstall', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    _voiceService.speak('Opening uninstall prompt for ${app.appName}.');

    final launched = await _safetyCheckService.uninstallApp(app.packageName);

    if (!mounted) return;

    if (launched) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Uninstall requested for "${app.appName}".'),
          backgroundColor: AppTheme.calmBlue,
        ),
      );
      // Wait briefly and re-scan so uninstalled apps vanish automatically
      await Future.delayed(const Duration(seconds: 2));
      if (mounted) {
        _startScan();
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not open uninstall dialog for "${app.appName}".'),
          backgroundColor: AppTheme.gentleCoral,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.creamWhite,
      appBar: AppBar(
        backgroundColor: AppTheme.calmBlue,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white, size: 28),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: const Text(
          '🛡️ Routine Safety Check',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 22,
          ),
        ),
        actions: [
          if (!_isScanning && _scanReport != null)
            IconButton(
              icon: const Icon(Icons.volume_up, color: Colors.white, size: 28),
              tooltip: 'Hear scan summary',
              onPressed: () => _announceScanSummary(_scanReport!),
            ),
        ],
      ),
      body: _isScanning
          ? _buildLoadingState()
          : _scanReport == null
              ? _buildEmptyOrErrorState()
              : _buildResultsContent(_scanReport!),
      bottomNavigationBar: _isScanning
          ? null
          : Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
              decoration: BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 10,
                    offset: const Offset(0, -3),
                  ),
                ],
              ),
              child: SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton.icon(
                  onPressed: _startScan,
                  icon: const Icon(Icons.refresh_rounded, size: 26),
                  label: const Text(
                    'Run Scan Again',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.calmBlue,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    elevation: 2,
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildLoadingState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppTheme.calmBlue.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const CircularProgressIndicator(
                color: AppTheme.calmBlue,
                strokeWidth: 4,
              ),
            ),
            const SizedBox(height: 28),
            const Text(
              'Scanning Installed Apps...',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: AppTheme.charcoal,
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Checking SMS, Contacts, Microphone & Location permissions for potential privacy risks.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                color: AppTheme.softGray,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyOrErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.shield_outlined, size: 72, color: AppTheme.softGray),
            const SizedBox(height: 16),
            const Text(
              'No scan results available',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppTheme.charcoal),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _startScan,
              child: const Text('Start Scan'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResultsContent(SafetyScanReport report) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Status Banner
          _buildSummaryCard(report),

          const SizedBox(height: 20),

          // SECTION 1: Suspicious Apps
          _buildSuspiciousSection(report.suspiciousApps),

          const SizedBox(height: 20),

          // SECTION 2: Safe Apps (Collapsible)
          _buildSafeSection(report.safeApps),

          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildSummaryCard(SafetyScanReport report) {
    final hasThreats = report.hasThreats;
    final color = hasThreats ? AppTheme.gentleCoral : AppTheme.softMint;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color, width: 2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  hasThreats ? Icons.warning_amber_rounded : Icons.verified_user_rounded,
                  color: color,
                  size: 32,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hasThreats
                          ? '⚠️ ${report.suspiciousCount} Suspicious ${report.suspiciousCount == 1 ? "App" : "Apps"} Found'
                          : '✅ All Apps Passed Safety Check',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: color,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      hasThreats
                          ? 'These apps request sensitive permissions (SMS, Contacts, Mic, GPS) without an obvious need.'
                          : 'No apps with unusual dangerous permissions detected on your device.',
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppTheme.charcoal,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Divider(height: 1, color: AppTheme.lightGray),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildStatPill('Total Scanned', '${report.totalScanned}', AppTheme.calmBlue),
              _buildStatPill('Suspicious', '${report.suspiciousCount}', AppTheme.gentleCoral),
              _buildStatPill('Safe Apps', '${report.safeCount}', AppTheme.softMint),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatPill(String label, String value, Color color) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: AppTheme.softGray,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildSuspiciousSection(List<SafetyCheckResult> suspiciousApps) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                const Icon(Icons.warning_amber_rounded, color: AppTheme.gentleCoral, size: 24),
                const SizedBox(width: 8),
                Text(
                  'Suspicious Apps (${suspiciousApps.length})',
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.charcoal,
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (suspiciousApps.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.softMint.withValues(alpha: 0.4)),
            ),
            child: const Row(
              children: [
                Icon(Icons.check_circle_outline, color: AppTheme.softMint, size: 28),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Great news! None of your installed apps are flagged as suspicious.',
                    style: TextStyle(
                      fontSize: 15,
                      color: AppTheme.charcoal,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          ...suspiciousApps.map((app) => _buildSuspiciousAppCard(app)),
      ],
    );
  }

  Widget _buildSuspiciousAppCard(SafetyCheckResult app) {
    final isHigh = app.isHighSeverity;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isHigh ? AppTheme.gentleCoral : AppTheme.goldenYellow,
          width: 2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // App Header: Name, Severity Badge, and Voice button
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: isHigh
                      ? AppTheme.gentleCoral.withValues(alpha: 0.12)
                      : AppTheme.goldenYellow.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.apps_rounded,
                  color: isHigh ? AppTheme.gentleCoral : AppTheme.charcoal,
                  size: 26,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      app.appName,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.charcoal,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      app.packageName,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.softGray,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: isHigh ? AppTheme.gentleCoral : AppTheme.goldenYellow,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  isHigh ? 'High Risk' : 'Medium Risk',
                  style: TextStyle(
                    color: isHigh ? Colors.white : AppTheme.charcoal,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.volume_up, color: AppTheme.calmBlue, size: 24),
                tooltip: 'Read risk aloud',
                onPressed: () {
                  _voiceService.speak('${app.appName}. ${app.reason}');
                },
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Reason Box
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.creamWhite,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.lightGray),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.info_outline, size: 18, color: AppTheme.gentleCoral),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    app.reason,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppTheme.charcoal,
                      height: 1.3,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // Flagged Permissions Pills
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: app.flaggedPermissions.map((perm) {
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppTheme.gentleCoral.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppTheme.gentleCoral.withValues(alpha: 0.3)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.lock_outline, size: 12, color: AppTheme.gentleCoral),
                    const SizedBox(width: 4),
                    Text(
                      SafetyCheckService.getPermissionLabel(perm),
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.gentleCoral,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),

          const SizedBox(height: 16),

          // Uninstall Button (Full Width, Large Tap Target for Elderly)
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton.icon(
              onPressed: () => _handleUninstall(app),
              icon: const Icon(Icons.delete_forever_rounded, size: 22),
              label: const Text(
                'Uninstall App',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.gentleCoral,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                elevation: 1,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSafeSection(List<SafetyCheckResult> safeApps) {
    return Material(
      color: Colors.white,
      elevation: 1,
      shadowColor: Colors.black.withValues(alpha: 0.04),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppTheme.lightGray),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: _isSafeAppsExpanded,
          onExpansionChanged: (expanded) {
            setState(() => _isSafeAppsExpanded = expanded);
          },
          leading: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppTheme.softMint.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.check_circle_rounded, color: AppTheme.softMint, size: 24),
          ),
          title: Text(
            'Safe Apps (${safeApps.length})',
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: AppTheme.charcoal,
            ),
          ),
          subtitle: const Text(
            'Apps that passed all safety checks',
            style: TextStyle(fontSize: 12, color: AppTheme.softGray),
          ),
          children: [
            const Divider(height: 1, color: AppTheme.lightGray),
            if (safeApps.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16.0),
                child: Text('No safe user-installed apps found.'),
              )
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: safeApps.length,
                separatorBuilder: (context, index) => const Divider(height: 1, color: AppTheme.lightGray),
                itemBuilder: (context, index) {
                  final app = safeApps[index];
                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    leading: const CircleAvatar(
                      backgroundColor: AppTheme.creamWhite,
                      child: Icon(Icons.android, color: AppTheme.softGray, size: 22),
                    ),
                    title: Text(
                      app.appName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                        color: AppTheme.charcoal,
                      ),
                    ),
                    subtitle: Text(
                      app.packageName,
                      style: const TextStyle(fontSize: 11, color: AppTheme.softGray),
                    ),
                    trailing: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppTheme.softMint.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.check, size: 14, color: AppTheme.softMint),
                          SizedBox(width: 4),
                          Text(
                            'Safe',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.softMint,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}
