import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:easy_localization/easy_localization.dart';
import '../theme/app_theme.dart';
import '../services/voice_service.dart';
import '../services/database_service.dart';
import '../services/notification_service.dart';
import '../providers/emergency_provider.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  // Voice settings
  bool _voiceAlerts = true;
  bool _voiceCommands = false;
  double _speakingSpeed = 0.5;

  // Medication Reminder settings
  bool _remindersMasterEnabled = true;
  int _activeReminderCount = 0;

  final VoiceService _voiceService = VoiceService();
  final DatabaseService _databaseService = DatabaseService();
  final NotificationService _notificationService = NotificationService();

  @override
  void initState() {
    super.initState();
    _loadReminderSettings();
  }

  Future<void> _loadReminderSettings() async {
    try {
      final reminders = await _databaseService.getAllReminders();
      final hasAnyDisabled = reminders.isNotEmpty && reminders.any((r) => !r.isActive);
      if (mounted) {
        setState(() {
          _activeReminderCount = reminders.where((r) => r.isActive).length;
          _remindersMasterEnabled = !hasAnyDisabled;
        });
      }
    } catch (_) {}
  }

  Future<void> _toggleMasterReminders(bool enabled) async {
    setState(() {
      _remindersMasterEnabled = enabled;
    });

    await _databaseService.setAllRemindersActive(enabled);
    if (!enabled) {
      // Cancel all scheduled notifications when disabled
      await _notificationService.cancelAllReminders();
    } else {
      // Re-schedule all active reminders
      final reminders = await _databaseService.getAllReminders();
      for (final r in reminders) {
        await _notificationService.scheduleDailyReminder(
          r.medicineName,
          r.hour,
          r.minute,
          r.notificationId,
        );
      }
    }
    await _loadReminderSettings();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            enabled
                ? 'Medication reminders enabled'
                : 'All medication reminders paused',
          ),
          backgroundColor: enabled ? AppTheme.softMint : AppTheme.gentleCoral,
        ),
      );
    }
  }

  Future<void> _clearAllReminders() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear All Medication Reminders?'),
        content: const Text(
          'This will cancel and remove all scheduled reminders from your device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.gentleCoral,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              'Clear All',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _notificationService.cancelAllReminders();
      await _databaseService.deleteAllReminders();
      await _loadReminderSettings();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('All medication reminders cleared.'),
            backgroundColor: AppTheme.gentleCoral,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    String currentLocale = 'en';
    try {
      currentLocale = context.locale.languageCode;
    } catch (_) {
      currentLocale = 'en';
    }

    return Scaffold(
      backgroundColor: AppTheme.creamWhite,
      appBar: AppBar(
        backgroundColor: AppTheme.calmBlue,
        title: Text(
          '⚙️ ${tr('settings')}',
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Language Selection Section
            _buildSectionHeader(tr('language')),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppTheme.lightGray),
              ),
              child: SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceAround,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _buildLanguageOption(
                      label: 'English',
                      localeCode: 'en',
                      isSelected: currentLocale == 'en',
                    ),
                    _buildLanguageOption(
                      label: 'ಕನ್ನಡ',
                      localeCode: 'kn',
                      isSelected: currentLocale == 'kn',
                    ),
                    _buildLanguageOption(
                      label: 'हिन्दी',
                      localeCode: 'hi',
                      isSelected: currentLocale == 'hi',
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 20),

            // Voice Settings Section
            _buildSectionHeader(tr('voice_settings')),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppTheme.lightGray),
              ),
              child: Column(
                children: [
                  _buildToggleRow(tr('voice_alerts'), _voiceAlerts, (val) {
                    setState(() {
                      _voiceAlerts = val;
                    });
                    if (val) {
                      _voiceService.speak('Voice alerts enabled');
                    }
                  }),
                  const Divider(),
                  _buildToggleRow(tr('voice_commands'), _voiceCommands, (val) {
                    setState(() {
                      _voiceCommands = val;
                    });
                  }),
                  const Divider(),
                  _buildSliderRow(tr('speaking_speed'), _speakingSpeed, (val) {
                    setState(() {
                      _speakingSpeed = val;
                    });
                    _voiceService.setSpeechRate(val);
                  }),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Medication Reminders Section
            _buildSectionHeader('⏰ Medication Reminders'),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppTheme.lightGray),
              ),
              child: Column(
                children: [
                  _buildToggleRow(
                    'Enable All Reminders',
                    _remindersMasterEnabled,
                    _toggleMasterReminders,
                  ),
                  const Divider(),
                  _buildDataRow(
                    'Active Reminders',
                    '$_activeReminderCount scheduled',
                  ),
                  const Divider(),
                  _buildButtonRow(
                    'Clear All Reminders',
                    _clearAllReminders,
                    isDestructive: true,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Privacy & Data Section
            _buildSectionHeader(tr('privacy_data')),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppTheme.lightGray),
              ),
              child: Column(
                children: [
                  _buildDataRow(tr('data_safe'), 'Local Storage'),
                  const Divider(),
                  _buildButtonRow('Export Safety Data', () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Exporting safety data...')),
                    );
                  }),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // About Section
            _buildSectionHeader(tr('about')),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppTheme.lightGray),
              ),
              child: Column(
                children: [
                  _buildDataRow('App Version', 'v1.0.0'),
                  const Divider(),
                  _buildDataRow('Target Audience', 'Elderly Guardians (60+)'),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Danger Zone
            _buildSectionHeader(tr('danger_zone'), isDanger: true),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.gentleCoral.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppTheme.gentleCoral),
              ),
              child: Column(
                children: [
                  Text(
                    tr('delete_all_data'),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.gentleCoral,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'This action will wipe all stored emergency contacts and medical data.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppTheme.softGray, fontSize: 14),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: () => _confirmDeleteAllData(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.gentleCoral,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '⚠️ ${tr('delete_all_data')}',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  Widget _buildLanguageOption({
    required String label,
    required String localeCode,
    required bool isSelected,
  }) {
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.bold,
          color: isSelected ? Colors.white : AppTheme.charcoal,
        ),
      ),
      selected: isSelected,
      selectedColor: AppTheme.calmBlue,
      backgroundColor: AppTheme.lightGray.withValues(alpha: 0.5),
      onSelected: (selected) {
        if (selected) {
          try {
            context.setLocale(Locale(localeCode));
          } catch (_) {}
          _voiceService.setLanguage(localeCode);
          _voiceService.speak('Language changed to $label');
        }
      },
    );
  }

  Widget _buildSectionHeader(String title, {bool isDanger = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12.0),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.bold,
          color: isDanger ? AppTheme.gentleCoral : AppTheme.calmBlue,
        ),
      ),
    );
  }

  Widget _buildToggleRow(String label, bool value, Function(bool) onChanged) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: AppTheme.charcoal,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Switch(
          value: value,
          onChanged: onChanged,
          activeThumbColor: AppTheme.calmBlue,
          activeTrackColor: AppTheme.calmBlue.withValues(alpha: 0.4),
        ),
      ],
    );
  }

  Widget _buildSliderRow(
    String label,
    double value,
    Function(double) onChanged,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.charcoal,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${value.toStringAsFixed(1)}x',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: AppTheme.calmBlue,
              ),
            ),
          ],
        ),
        Slider(
          value: value,
          min: 0.1,
          max: 1.0,
          divisions: 9,
          onChanged: onChanged,
          activeColor: AppTheme.calmBlue,
          inactiveColor: AppTheme.lightGray,
        ),
      ],
    );
  }

  Widget _buildDataRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 16, color: AppTheme.charcoal),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: AppTheme.softGray,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildButtonRow(
    String label,
    VoidCallback onTap, {
    bool isDestructive = false,
  }) {
    return SizedBox(
      width: double.infinity,
      child: TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(
          alignment: Alignment.centerLeft,
          foregroundColor:
              isDestructive ? AppTheme.gentleCoral : AppTheme.calmBlue,
        ),
        child: Text(
          label,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  void _confirmDeleteAllData(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete All Emergency Data?'),
        content: const Text(
          'Are you sure you want to delete all stored emergency info and contacts?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.gentleCoral,
            ),
            onPressed: () async {
              final emergencyProvider = Provider.of<EmergencyProvider>(
                context,
                listen: false,
              );
              await emergencyProvider.deleteAllData();
              if (context.mounted) {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('All data deleted successfully.'),
                    backgroundColor: AppTheme.gentleCoral,
                  ),
                );
              }
            },
            child: const Text(
              'Delete',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}
