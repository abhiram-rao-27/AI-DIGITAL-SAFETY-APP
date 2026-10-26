import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:easy_localization/easy_localization.dart';
import '../providers/emergency_provider.dart';
import '../theme/app_theme.dart';
import '../services/voice_service.dart';
import '../services/database_service.dart';
import '../services/notification_service.dart';
import '../models/medication_reminder.dart';
import 'edit_emergency_screen.dart';
import 'medication_calendar_screen.dart';

class EmergencyVaultScreen extends StatefulWidget {
  const EmergencyVaultScreen({super.key});

  @override
  State<EmergencyVaultScreen> createState() => _EmergencyVaultScreenState();
}

class _EmergencyVaultScreenState extends State<EmergencyVaultScreen> {
  final VoiceService _voiceService = VoiceService();
  final DatabaseService _databaseService = DatabaseService();
  final NotificationService _notificationService = NotificationService();

  Map<String, MedicationReminder> _remindersMap = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadEmergencyData();
      _loadReminders();
    });
  }

  void _loadEmergencyData() {
    final emergencyProvider = Provider.of<EmergencyProvider>(
      context,
      listen: false,
    );
    emergencyProvider.loadEmergencyInfo();
  }

  Future<void> _loadReminders() async {
    try {
      final list = await _databaseService.getAllReminders();
      final map = <String, MedicationReminder>{};
      for (final r in list) {
        map[r.medicineName.trim().toLowerCase()] = r;
      }
      if (mounted) {
        setState(() {
          _remindersMap = map;
        });
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final emergencyProvider = Provider.of<EmergencyProvider>(context);
    final info = emergencyProvider.emergencyInfo;

    return Scaffold(
      backgroundColor: AppTheme.creamWhite,
      appBar: AppBar(
        backgroundColor: AppTheme.calmBlue,
        title: Text(
          tr('emergency_vault'),
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.calendar_month_rounded, color: Colors.white, size: 28),
            tooltip: 'View Medication Calendar',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const MedicationCalendarScreen(),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.edit, color: Colors.white, size: 28),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const EditEmergencyScreen(),
                ),
              );
            },
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            if (emergencyProvider.isLoading)
              const Expanded(
                child: Center(
                  child: CircularProgressIndicator(color: AppTheme.calmBlue),
                ),
              )
            else if (info == null || info.isEmpty)
              Expanded(
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.warning_amber_rounded,
                        size: 64,
                        color: AppTheme.softGray,
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'No emergency info saved yet.\nTap edit button to add details.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.charcoal,
                        ),
                      ),
                      const SizedBox(height: 24),
                      ElevatedButton.icon(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => const EditEmergencyScreen(),
                            ),
                          );
                        },
                        icon: const Icon(Icons.add, size: 24),
                        label: const Text(
                          'Add Emergency Details',
                          style: TextStyle(fontSize: 18),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Medical Details Section
                      _buildInfoCard(
                        title: '🏥 Medical Information',
                        onSpeak: () {
                          _voiceService.speak(
                            'Blood group is ${info.bloodGroup ?? "Not specified"}. '
                            'Allergies: ${info.allergies ?? "None"}. '
                            'Medications: ${info.medications ?? "None"}.',
                          );
                        },
                        children: [
                          _buildDetailRow(
                            'Blood Group',
                            info.bloodGroup,
                            isHighlighted: true,
                          ),
                          _buildDetailRow('Allergies', info.allergies),
                          _buildMedicationsSection(info.medications),
                          _buildDetailRow(
                            'Medical Conditions',
                            info.medicalConditions,
                          ),
                          _buildDetailRow(
                            'Organ Donor',
                            info.organDonor == true ? 'Yes' : 'No',
                          ),
                          _buildDetailRow('Special Notes', info.specialNotes),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Emergency Contacts Section
                      _buildInfoCard(
                        title: '📞 Emergency Contacts',
                        onSpeak: () {
                          _voiceService.speak(
                            'Emergency contact 1: ${info.contact1Name ?? "None"}, Phone: ${info.contact1Phone ?? "None"}.',
                          );
                        },
                        children: [
                          if (info.contact1Name != null &&
                              info.contact1Name!.isNotEmpty)
                            _buildContactRow(
                              'Contact 1',
                              info.contact1Name,
                              info.contact1Phone,
                            ),
                          if (info.contact2Name != null &&
                              info.contact2Name!.isNotEmpty)
                            _buildContactRow(
                              'Contact 2',
                              info.contact2Name,
                              info.contact2Phone,
                            ),
                          if (info.contact3Name != null &&
                              info.contact3Name!.isNotEmpty)
                            _buildContactRow(
                              'Contact 3',
                              info.contact3Name,
                              info.contact3Phone,
                            ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      // Edit Button
                      SizedBox(
                        width: double.infinity,
                        height: 56,
                        child: ElevatedButton.icon(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const EditEmergencyScreen(),
                              ),
                            );
                          },
                          icon: const Icon(Icons.edit, size: 24),
                          label: const Text(
                            'Edit Emergency Info',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoCard({
    required String title,
    required VoidCallback onSpeak,
    required List<Widget> children,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.calmBlue.withValues(alpha: 0.3)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 6,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.charcoal,
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.volume_up, color: AppTheme.calmBlue),
                onPressed: onSpeak,
              ),
            ],
          ),
          const Divider(thickness: 1, color: AppTheme.lightGray),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    );
  }

  Widget _buildMedicationsSection(String? medications) {
    if (medications == null || medications.trim().isEmpty) {
      return const SizedBox.shrink();
    }

    final medList = medications
        .split(',')
        .map((m) => m.trim())
        .where((m) => m.isNotEmpty)
        .toList();

    if (medList.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Medications & Reminders',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppTheme.softGray,
            ),
          ),
          const SizedBox(height: 8),

          // View Medication Calendar Button
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 12),
            child: ElevatedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const MedicationCalendarScreen(),
                  ),
                );
              },
              icon: const Icon(Icons.calendar_month_rounded, size: 20),
              label: const Text(
                '📅 View Medication Calendar',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.calmBlue,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                elevation: 1,
              ),
            ),
          ),
          ...medList.map((medicineName) {
            final reminder = _remindersMap[medicineName.toLowerCase()];
            final hasActiveReminder = reminder != null && reminder.isActive;

            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.creamWhite,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: hasActiveReminder
                      ? AppTheme.calmBlue.withValues(alpha: 0.5)
                      : AppTheme.lightGray,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.medication_rounded,
                        color: AppTheme.calmBlue,
                        size: 24,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          medicineName,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.charcoal,
                          ),
                        ),
                      ),
                      if (reminder != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: reminder.isActive
                                ? AppTheme.softMint.withValues(alpha: 0.15)
                                : AppTheme.lightGray,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'Reminder: ${reminder.formattedTime}',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: reminder.isActive
                                  ? AppTheme.softMint
                                  : AppTheme.softGray,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ElevatedButton.icon(
                        onPressed: () => _pickAndSetReminder(medicineName),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.calmBlue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        icon: const Icon(Icons.alarm_add, size: 18),
                        label: Text(
                          reminder != null ? 'Change Reminder' : 'Set Reminder',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      if (reminder != null)
                        OutlinedButton.icon(
                          onPressed: () => _cancelMedicationReminder(reminder),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppTheme.gentleCoral,
                            side: const BorderSide(color: AppTheme.gentleCoral),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          icon: const Icon(Icons.alarm_off, size: 18),
                          label: const Text(
                            'Cancel',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Future<void> _pickAndSetReminder(String medicineName) async {
    final now = TimeOfDay.now();
    final initialTime = _remindersMap[medicineName.toLowerCase()] != null
        ? TimeOfDay(
            hour: _remindersMap[medicineName.toLowerCase()]!.hour,
            minute: _remindersMap[medicineName.toLowerCase()]!.minute,
          )
        : TimeOfDay(hour: (now.hour) % 24, minute: (now.minute + 2) % 60);

    final pickedTime = await showTimePicker(
      context: context,
      initialTime: initialTime,
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: false),
          child: Theme(
            data: Theme.of(context).copyWith(
              colorScheme: const ColorScheme.light(
                primary: AppTheme.calmBlue,
                onPrimary: Colors.white,
                onSurface: AppTheme.charcoal,
              ),
            ),
            child: child ?? const SizedBox.shrink(),
          ),
        );
      },
    );

    if (pickedTime != null) {
      // Deterministic notification ID based on medicine name hash or existing reminder ID
      final existingReminder = _remindersMap[medicineName.toLowerCase()];
      final int notificationId = existingReminder?.notificationId ??
          (medicineName.toLowerCase().hashCode.abs() % 100000);

      // Schedule notification
      final success = await _notificationService.scheduleDailyReminder(
        medicineName,
        pickedTime.hour,
        pickedTime.minute,
        notificationId,
      );

      final newReminder = MedicationReminder(
        id: existingReminder?.id,
        medicineName: medicineName,
        hour: pickedTime.hour,
        minute: pickedTime.minute,
        notificationId: notificationId,
        isActive: true,
      );

      await _databaseService.insertReminder(newReminder);
      await _loadReminders();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              success
                  ? 'Daily reminder set for $medicineName at ${newReminder.formattedTime}'
                  : 'Saved reminder in vault (Notifications disabled on this platform)',
            ),
            backgroundColor: AppTheme.softMint,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }

  Future<void> _cancelMedicationReminder(MedicationReminder reminder) async {
    await _notificationService.cancelReminder(reminder.notificationId);
    await _databaseService.deleteReminder(reminder.id ?? 0);
    await _loadReminders();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Cancelled reminder for ${reminder.medicineName}'),
          backgroundColor: AppTheme.gentleCoral,
        ),
      );
    }
  }

  Widget _buildDetailRow(String label, String? value, {bool isHighlighted = false}) {
    if (value == null || value.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppTheme.softGray,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 17,
                fontWeight: isHighlighted ? FontWeight.bold : FontWeight.w500,
                color: isHighlighted ? AppTheme.gentleCoral : AppTheme.charcoal,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContactRow(String label, String? name, String? phone) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.lightGray.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(Icons.person, color: AppTheme.calmBlue, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name ?? '',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.charcoal,
                  ),
                ),
                Text(
                  phone ?? 'No phone',
                  style: const TextStyle(
                    fontSize: 15,
                    color: AppTheme.softGray,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
