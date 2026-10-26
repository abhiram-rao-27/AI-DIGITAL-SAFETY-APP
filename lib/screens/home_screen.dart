import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:easy_localization/easy_localization.dart';
import '../theme/app_theme.dart';
import '../services/voice_service.dart';
import '../widgets/action_tile.dart';
import '../widgets/bottom_nav_bar.dart';
import '../widgets/voice_button.dart';
import '../providers/medication_provider.dart';
import 'food_scanner_screen.dart';
import 'medicine_scanner_screen.dart';
import 'emergency_vault_screen.dart';
import 'medication_calendar_screen.dart';
import 'safety_check_screen.dart';
import '../services/message_flagging_service.dart';
import 'message_review_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  static const List<String> _healthFacts = [
    'Just 30 minutes of brisk walking, 5 days a week, can reduce your risk of heart disease by up to 19%.',
    'People who sleep less than 6 hours a night have a 15% higher risk of stroke.',
    'Washing hands with soap can reduce respiratory infections by 16 to 21%.',
    'Laughter can increase blood flow by up to 22%, helping your heart.',
    'Standing up every hour can help lower your blood sugar levels.',
    'Drinking enough water can improve brain function by up to 14%.',
    'A single 30-minute walk can boost your mood for up to 12 hours.',
    'Eating 5 servings of fruits and vegetables daily can lower stroke risk by 20%.',
    'Regular handwashing prevents 1 in 3 cases of diarrhea.',
    'Spending 15 minutes in nature can lower cortisol (stress hormone) levels.',
  ];

  final VoiceService _voiceService = VoiceService();
  int _selectedIndex = 0;
  late String _currentFact;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _currentFact = _getRandomFact();
    _voiceService.speak(tr('welcome_msg'));

    WidgetsBinding.instance.addPostFrameCallback((_) {
      try {
        Provider.of<MedicationProvider>(context, listen: false).loadTodayMedications();
      } catch (_) {}
      try {
        Provider.of<MessageFlaggingService>(context, listen: false).checkPermission();
      } catch (_) {}
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (mounted) {
        try {
          Provider.of<MessageFlaggingService>(context, listen: false).checkPermission();
        } catch (_) {}
      }
    }
  }

  String _getRandomFact([String? previousFact]) {
    final random = Random();
    if (_healthFacts.length <= 1) return _healthFacts.first;
    String newFact;
    do {
      newFact = _healthFacts[random.nextInt(_healthFacts.length)];
    } while (newFact == previousFact);
    return newFact;
  }

  void _refreshFact() {
    setState(() {
      _currentFact = _getRandomFact(_currentFact);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _voiceService.stop();
    super.dispose();
  }

  void _onBottomNavTapped(int index) {
    if (index == _selectedIndex && index == 0) return;
    setState(() {
      _selectedIndex = index;
    });

    switch (index) {
      case 0:
        // Already on home tab
        break;
      case 1:
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const FoodScannerScreen()),
        ).then((_) => setState(() => _selectedIndex = 0));
        break;
      case 2:
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const EmergencyVaultScreen()),
        ).then((_) => setState(() => _selectedIndex = 0));
        break;
      case 3:
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const SettingsScreen()),
        ).then((_) => setState(() => _selectedIndex = 0));
        break;
    }
  }

  void _navigateToScreen(Widget screen) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => screen),
    );
  }

  String _getGreeting() {
    final int hour = DateTime.now().hour;
    if (hour >= 0 && hour <= 11) {
      return 'Good Morning';
    } else if (hour >= 12 && hour <= 16) {
      return 'Good Afternoon';
    } else {
      return 'Good Evening';
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<Map<String, dynamic>> tiles = [
      {
        'icon': Icons.fastfood_rounded,
        'titleKey': 'scan_food',
        'subtitleKey': 'check_safety',
        'speakText': '${tr("scan_food")} - ${tr("check_safety")}',
        'color': AppTheme.calmBlue,
        'screen': const FoodScannerScreen(),
      },
      {
        'icon': Icons.medication_rounded,
        'titleKey': 'scan_medicine',
        'subtitleKey': 'verify_expiry',
        'speakText': '${tr("scan_medicine")} - ${tr("verify_expiry")}',
        'color': AppTheme.calmBlue,
        'screen': const MedicineScannerScreen(),
      },
      {
        'icon': Icons.shield_rounded,
        'titleKey': 'emergency_vault',
        'subtitleKey': 'blood_allergies',
        'speakText': '${tr("emergency_vault")} - ${tr("blood_allergies")}',
        'color': AppTheme.softMint,
        'screen': const EmergencyVaultScreen(),
      },
      {
        'icon': Icons.assignment_rounded,
        'titleKey': 'safety_report',
        'subtitleKey': 'weekly_check',
        'speakText': '${tr("safety_report")} - ${tr("weekly_check")}',
        'color': AppTheme.calmBlue,
        'badge': '3',
        'screen': const SafetyCheckScreen(),
      },
    ];

    return Scaffold(
      backgroundColor: AppTheme.creamWhite,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(100),
        child: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [AppTheme.calmBlue, Color(0xFF4A8BC2)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Row(
                        children: [
                          Text(
                            '👋 ${_getGreeting()}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 26,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Text('☀️', style: TextStyle(fontSize: 24)),
                        ],
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.settings_rounded,
                      color: Colors.white,
                      size: 30,
                    ),
                    onPressed: () => _navigateToScreen(const SettingsScreen()),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              
              // Today's Medication Checklist Widget
              _buildTodayMedicationChecklistCard(),

              const SizedBox(height: 16),

              // Scam Message Alert Card
              _buildScamAlertCard(),

              const SizedBox(height: 16),

              // Grid of 4 Action Tiles
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 16,
                  mainAxisSpacing: 16,
                  childAspectRatio: 0.88,
                ),
                itemCount: tiles.length,
                itemBuilder: (context, index) {
                  final tile = tiles[index];
                  return ActionTile(
                    icon: tile['icon'],
                    title: tr(tile['titleKey']),
                    subtitle: tr(tile['subtitleKey']),
                    borderTileColor: tile['color'],
                    badge: tile['badge'],
                    onTap: () => _navigateToScreen(tile['screen']),
                    onSpeakTap: () => _voiceService.speak(tile['speakText']),
                  );
                },
              ),
              const SizedBox(height: 16),

            // Did You Know? Health Facts Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.lightGray,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Expanded(
                        child: Text(
                          '💡 Did You Know?',
                          style: TextStyle(
                            color: AppTheme.calmBlue,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Text('🔄', style: TextStyle(fontSize: 18)),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        tooltip: 'Refresh fact',
                        onPressed: _refreshFact,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _currentFact,
                    style: const TextStyle(
                      color: AppTheme.charcoal,
                      fontSize: 16,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Local Data Safety Notice
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.lock_rounded, size: 16, color: AppTheme.softGray),
                  const SizedBox(width: 6),
                  Text(
                    tr('data_safe'),
                    style: const TextStyle(color: AppTheme.softGray, fontSize: 13),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),

    // Floating Mic Button
      floatingActionButton: VoiceButton(textToSpeak: tr('welcome_msg')),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,

      // Bottom Navigation Bar
      bottomNavigationBar: CustomBottomNavBar(
        currentIndex: _selectedIndex,
        onTap: _onBottomNavTapped,
      ),
    );
  }

  Widget _buildTodayMedicationChecklistCard() {    return Consumer<MedicationProvider>(
      builder: (context, medProvider, child) {
        final total = medProvider.totalMedicationsCount;
        final taken = medProvider.takenTodayCount;
        final isAllDone = total > 0 && taken == total;
        final progress = medProvider.todayProgress;

        return InkWell(
          onTap: () => _navigateToScreen(const MedicationCalendarScreen()),
          borderRadius: BorderRadius.circular(20),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isAllDone
                    ? const Color(0xFF2E7D32).withValues(alpha: 0.6)
                    : AppTheme.calmBlue.withValues(alpha: 0.35),
                width: 1.8,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 6,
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
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: isAllDone
                            ? const Color(0xFFE8F5E9)
                            : AppTheme.calmBlue.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        isAllDone
                            ? Icons.check_circle_rounded
                            : Icons.calendar_today_rounded,
                        color: isAllDone
                            ? const Color(0xFF2E7D32)
                            : AppTheme.calmBlue,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            total == 0
                                ? "Today's Medicines"
                                : "Today's Medicines: $taken/$total taken",
                            style: const TextStyle(
                              color: AppTheme.charcoal,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            total == 0
                                ? 'No scheduled daily medicines'
                                : (isAllDone
                                    ? 'All doses taken today! 🎉'
                                    : '${total - taken} medicine(s) remaining'),
                            style: TextStyle(
                              color: isAllDone
                                  ? const Color(0xFF2E7D32)
                                  : AppTheme.softGray,
                              fontSize: 13,
                              fontWeight: isAllDone
                                  ? FontWeight.bold
                                  : FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.creamWhite,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppTheme.lightGray),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Calendar',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.calmBlue,
                            ),
                          ),
                          SizedBox(width: 4),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 16,
                            color: AppTheme.calmBlue,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (total > 0) ...[
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 6,
                      backgroundColor: AppTheme.lightGray,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        isAllDone
                            ? const Color(0xFF2E7D32)
                            : AppTheme.calmBlue,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildScamAlertCard() {
    MessageFlaggingService flaggingService;
    try {
      flaggingService = Provider.of<MessageFlaggingService>(context);
    } catch (_) {
      flaggingService = MessageFlaggingService();
    }

    return ListenableBuilder(
      listenable: flaggingService,
      builder: (context, child) {
        final count = flaggingService.flaggedCount;
        final hasFlags = count > 0;

        return InkWell(
          onTap: () async {
            final isGranted = await flaggingService.checkPermission();
            if (!isGranted && context.mounted) {
              await showDialog(
                context: context,
                builder: (ctx) => AlertDialog(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  title: const Text(
                    'Permission Required',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  content: const Text(
                    'To flag scam messages, please allow Digital Guardian to read notifications.',
                    style: TextStyle(fontSize: 16),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Cancel', style: TextStyle(fontSize: 16)),
                    ),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.calmBlue,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () {
                        Navigator.pop(ctx);
                        flaggingService.requestPermission();
                      },
                      child: const Text('Grant Permission', style: TextStyle(fontSize: 16)),
                    ),
                  ],
                ),
              );
              return;
            }
            if (context.mounted) {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const MessageReviewScreen()),
              );
            }
          },
          borderRadius: BorderRadius.circular(20),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: hasFlags
                    ? const Color(0xFFC62828).withValues(alpha: 0.5)
                    : AppTheme.softMint.withValues(alpha: 0.6),
                width: 1.8,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 6,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: hasFlags
                        ? const Color(0xFFFFEBEE)
                        : const Color(0xFFE8F5E9),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    hasFlags ? Icons.warning_rounded : Icons.mark_email_read_rounded,
                    color: hasFlags ? const Color(0xFFC62828) : const Color(0xFF2E7D32),
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        hasFlags ? '⚠️ $count Suspicious Message${count == 1 ? '' : 's'}' : '✅ No Suspicious Messages',
                        style: TextStyle(
                          color: hasFlags ? const Color(0xFFC62828) : AppTheme.charcoal,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        hasFlags ? 'Tap to review flagged messages' : 'Inbox looks clean',
                        style: TextStyle(
                          color: hasFlags ? const Color(0xFFC62828).withValues(alpha: 0.7) : AppTheme.softGray,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: AppTheme.softGray, size: 22),
              ],
            ),
          ),
        );
      },
    );
  }
}
