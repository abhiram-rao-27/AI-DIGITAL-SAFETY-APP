import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';
import '../models/medication_history.dart';
import '../providers/medication_provider.dart';
import '../theme/app_theme.dart';
import '../services/voice_service.dart';
import 'emergency_vault_screen.dart';
import 'edit_emergency_screen.dart';

class MedicationCalendarScreen extends StatefulWidget {
  const MedicationCalendarScreen({super.key});

  @override
  State<MedicationCalendarScreen> createState() => _MedicationCalendarScreenState();
}

class _MedicationCalendarScreenState extends State<MedicationCalendarScreen> {
  late DateTime _focusedDay;
  late DateTime _selectedDay;
  final VoiceService _voiceService = VoiceService();

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _focusedDay = DateTime(now.year, now.month, now.day);
    _selectedDay = _focusedDay;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = Provider.of<MedicationProvider>(context, listen: false);
      provider.loadTodayMedications();
      provider.fetchHistoryForMonth(_focusedDay);
    });
  }

  @override
  void dispose() {
    _voiceService.stop();
    super.dispose();
  }

  String _formatDateKey(DateTime date) {
    return DateFormat('yyyy-MM-dd').format(date);
  }

  void _speakDaySummary(
    DateTime day,
    List<String> scheduledMeds,
    Map<String, List<MedicationHistoryRecord>> history,
  ) {
    final dateKey = _formatDateKey(day);
    final records = history[dateKey] ?? [];
    final formattedDate = DateFormat('EEEE, MMMM d').format(day);

    if (scheduledMeds.isEmpty) {
      _voiceService.speak('$formattedDate. No medications scheduled in Emergency Vault.');
      return;
    }

    int takenCount = 0;
    final List<String> details = [];

    for (final med in scheduledMeds) {
      final isTaken = records.any((r) =>
          r.medicineName.trim().toLowerCase() == med.trim().toLowerCase() &&
          r.isTaken);
      if (isTaken) {
        takenCount++;
        details.add('$med: Taken');
      } else {
        details.add('$med: Missed');
      }
    }

    final summary =
        '$formattedDate. $takenCount of ${scheduledMeds.length} scheduled medicines taken. ${details.join(". ")}';
    _voiceService.speak(summary);
  }

  @override
  Widget build(BuildContext context) {
    final medProvider = Provider.of<MedicationProvider>(context);
    final scheduledMeds = medProvider.vaultMedications;
    final selectedDateKey = _formatDateKey(_selectedDay);
    final dayRecords = medProvider.historyByDate[selectedDateKey] ?? [];

    return Scaffold(
      backgroundColor: AppTheme.creamWhite,
      appBar: AppBar(
        backgroundColor: AppTheme.calmBlue,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white, size: 28),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: const Text(
          '📅 Medication Calendar',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 22,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.volume_up, color: Colors.white, size: 28),
            tooltip: 'Read day summary aloud',
            onPressed: () => _speakDaySummary(_selectedDay, scheduledMeds, medProvider.historyByDate),
          ),
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white, size: 26),
            tooltip: 'Refresh',
            onPressed: () async {
              await medProvider.loadTodayMedications();
              await medProvider.fetchHistoryForMonth(_focusedDay);
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Calendar Container Card
            Container(
              margin: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                children: [
                  TableCalendar(
                    firstDay: DateTime.utc(2022, 1, 1),
                    lastDay: DateTime.utc(2035, 12, 31),
                    focusedDay: _focusedDay,
                    calendarFormat: CalendarFormat.month,
                    availableCalendarFormats: const {CalendarFormat.month: 'Month'},
                    startingDayOfWeek: StartingDayOfWeek.sunday,
                    selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
                    onDaySelected: (selectedDay, focusedDay) {
                      setState(() {
                        _selectedDay = selectedDay;
                        _focusedDay = focusedDay;
                      });
                      _speakDaySummary(selectedDay, scheduledMeds, medProvider.historyByDate);
                    },
                    onPageChanged: (focusedDay) {
                      setState(() {
                        _focusedDay = focusedDay;
                      });
                      medProvider.fetchHistoryForMonth(focusedDay);
                    },
                    headerStyle: HeaderStyle(
                      titleCentered: true,
                      formatButtonVisible: false,
                      titleTextStyle: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.charcoal,
                      ),
                      leftChevronIcon: const Icon(Icons.chevron_left, color: AppTheme.calmBlue, size: 30),
                      rightChevronIcon: const Icon(Icons.chevron_right, color: AppTheme.calmBlue, size: 30),
                      headerPadding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    daysOfWeekStyle: const DaysOfWeekStyle(
                      weekdayStyle: TextStyle(
                        color: AppTheme.charcoal,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                      weekendStyle: TextStyle(
                        color: AppTheme.gentleCoral,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                    calendarStyle: CalendarStyle(
                      outsideDaysVisible: false,
                      defaultTextStyle: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.charcoal,
                      ),
                      weekendTextStyle: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.charcoal,
                      ),
                      todayDecoration: BoxDecoration(
                        color: AppTheme.calmBlue.withValues(alpha: 0.2),
                        shape: BoxShape.circle,
                        border: Border.all(color: AppTheme.calmBlue, width: 2),
                      ),
                      todayTextStyle: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.calmBlue,
                      ),
                      selectedDecoration: const BoxDecoration(
                        color: AppTheme.calmBlue,
                        shape: BoxShape.circle,
                      ),
                      selectedTextStyle: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    calendarBuilders: CalendarBuilders(
                      markerBuilder: (context, date, events) {
                        final status = medProvider.getDayStatus(date);
                        Color dotColor;
                        switch (status) {
                          case DayMedicationStatus.allTaken:
                            dotColor = const Color(0xFF2E7D32); // Green: All scheduled medicines taken
                            break;
                          case DayMedicationStatus.partiallyTaken:
                            dotColor = const Color(0xFFF9A825); // Yellow: Some medicines taken
                            break;
                          case DayMedicationStatus.noneTaken:
                            dotColor = const Color(0xFFD32F2F); // Red: No medicines taken
                            break;
                          case DayMedicationStatus.noScheduled:
                          case DayMedicationStatus.future:
                            dotColor = const Color(0xFFBDBDBD); // Gray: No medicines scheduled / future
                            break;
                        }

                        return Positioned(
                          bottom: 4,
                          child: Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: dotColor,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: dotColor.withValues(alpha: 0.4),
                                  blurRadius: 3,
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),

                  const Divider(height: 1, color: AppTheme.lightGray),

                  // Calendar Color Legend
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    child: Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      children: [
                        _buildLegendItem(const Color(0xFF2E7D32), 'All Taken'),
                        _buildLegendItem(const Color(0xFFF9A825), 'Partially Taken'),
                        _buildLegendItem(const Color(0xFFD32F2F), 'None Taken'),
                        _buildLegendItem(const Color(0xFFBDBDBD), 'No Meds / Future'),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Daily Checklist Header & Section
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: _buildDayChecklistCard(
                context: context,
                selectedDay: _selectedDay,
                scheduledMeds: scheduledMeds,
                dayRecords: dayRecords,
                medProvider: medProvider,
              ),
            ),

            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  Widget _buildLegendItem(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppTheme.softGray,
          ),
        ),
      ],
    );
  }

  Widget _buildDayChecklistCard({
    required BuildContext context,
    required DateTime selectedDay,
    required List<String> scheduledMeds,
    required List<MedicationHistoryRecord> dayRecords,
    required MedicationProvider medProvider,
  }) {
    final now = DateTime.now();
    final isToday = isSameDay(selectedDay, now);
    final dateStr = _formatDateKey(selectedDay);
    final formattedDateText = isToday
        ? 'Today, ${DateFormat('MMMM d, yyyy').format(selectedDay)}'
        : DateFormat('EEEE, MMMM d, yyyy').format(selectedDay);

    // Calculate taken count for this day
    int takenCount = 0;
    for (final med in scheduledMeds) {
      final isTaken = dayRecords.any((r) =>
          r.medicineName.trim().toLowerCase() == med.trim().toLowerCase() &&
          r.isTaken);
      if (isTaken) takenCount++;
    }

    final totalCount = scheduledMeds.length;

    Color badgeColor;
    String badgeText;
    if (totalCount == 0) {
      badgeColor = AppTheme.softGray;
      badgeText = 'No Meds Scheduled';
    } else if (takenCount == totalCount) {
      badgeColor = const Color(0xFF2E7D32);
      badgeText = '$takenCount/$totalCount All Taken';
    } else if (takenCount > 0) {
      badgeColor = const Color(0xFFF9A825);
      badgeText = '$takenCount/$totalCount Partial';
    } else {
      badgeColor = const Color(0xFFD32F2F);
      badgeText = '0/$totalCount Taken';
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.calmBlue.withValues(alpha: 0.25)),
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
          // Header Row
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      formattedDateText,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.charcoal,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Medication Checklist',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppTheme.softGray,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: badgeColor, width: 1.5),
                ),
                child: Text(
                  badgeText,
                  style: TextStyle(
                    color: badgeColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),
          const Divider(height: 1, color: AppTheme.lightGray),
          const SizedBox(height: 14),

          // Scheduled Medications List
          if (scheduledMeds.isEmpty) ...[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.creamWhite,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppTheme.lightGray),
              ),
              child: Column(
                children: [
                  const Icon(
                    Icons.medication_outlined,
                    size: 48,
                    color: AppTheme.softGray,
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'No medications scheduled in Emergency Vault',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.charcoal,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Add your daily medicines in the Emergency Vault to track them here.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: AppTheme.softGray,
                    ),
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const EditEmergencyScreen(),
                        ),
                      );
                    },
                    icon: const Icon(Icons.add, size: 20),
                    label: const Text('Add Daily Medicines'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.calmBlue,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ] else ...[
            ...scheduledMeds.map((med) {
              final isTaken = dayRecords.any((r) =>
                  r.medicineName.trim().toLowerCase() == med.trim().toLowerCase() &&
                  r.isTaken);

              return _buildMedicineChecklistItem(
                medicineName: med,
                isTaken: isTaken,
                onToggle: () async {
                  await medProvider.toggleStatus(med, date: dateStr);
                },
              );
            }),
          ],

          // Extra scanned records on that day that were not in scheduled list
          if (_hasExtraScannedMedicines(scheduledMeds, dayRecords)) ...[
            const SizedBox(height: 16),
            const Text(
              'Other Scanned Medicines on this date:',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: AppTheme.softGray,
              ),
            ),
            const SizedBox(height: 8),
            ...dayRecords
                .where((r) => !scheduledMeds.any((s) =>
                    s.trim().toLowerCase() == r.medicineName.trim().toLowerCase()))
                .map((extraRec) => _buildMedicineChecklistItem(
                      medicineName: extraRec.medicineName,
                      isTaken: extraRec.isTaken,
                      onToggle: () async {
                        await medProvider.toggleStatus(extraRec.medicineName, date: dateStr);
                      },
                    )),
          ],

          const SizedBox(height: 12),
          // Link to Emergency Vault
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const EmergencyVaultScreen(),
                    ),
                  );
                },
                icon: const Icon(Icons.shield_outlined, size: 18, color: AppTheme.calmBlue),
                label: const Text(
                  'Manage in Emergency Vault',
                  style: TextStyle(
                    color: AppTheme.calmBlue,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  bool _hasExtraScannedMedicines(
    List<String> scheduledMeds,
    List<MedicationHistoryRecord> dayRecords,
  ) {
    return dayRecords.any((r) => !scheduledMeds.any(
        (s) => s.trim().toLowerCase() == r.medicineName.trim().toLowerCase()));
  }

  Widget _buildMedicineChecklistItem({
    required String medicineName,
    required bool isTaken,
    required VoidCallback onToggle,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: isTaken ? const Color(0xFFF1F8F4) : const Color(0xFFFDF6F6),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isTaken
              ? const Color(0xFF2E7D32).withValues(alpha: 0.4)
              : const Color(0xFFD32F2F).withValues(alpha: 0.3),
          width: 1.5,
        ),
      ),
      child: Row(
        children: [
          // Icon
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: isTaken
                  ? const Color(0xFF2E7D32).withValues(alpha: 0.15)
                  : const Color(0xFFD32F2F).withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.medication_rounded,
              color: isTaken ? const Color(0xFF2E7D32) : const Color(0xFFD32F2F),
              size: 22,
            ),
          ),
          const SizedBox(width: 12),

          // Medicine Name
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  medicineName,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.charcoal,
                  ),
                ),
                Text(
                  isTaken ? 'Status: Taken' : 'Status: Missed / Pending',
                  style: TextStyle(
                    fontSize: 12,
                    color: isTaken ? const Color(0xFF2E7D32) : const Color(0xFFD32F2F),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),

          // Toggle Status Button (Checklist action)
          InkWell(
            onTap: onToggle,
            borderRadius: BorderRadius.circular(10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: isTaken ? const Color(0xFF2E7D32) : AppTheme.calmBlue,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isTaken ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
                    color: Colors.white,
                    size: 18,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    isTaken ? 'Taken' : 'Mark Taken',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
