import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import '../theme/app_theme.dart';
import '../services/voice_service.dart';

class SafetyReportScreen extends StatelessWidget {
  const SafetyReportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final VoiceService voiceService = VoiceService();

    return Scaffold(
      backgroundColor: AppTheme.creamWhite,
      appBar: AppBar(
        backgroundColor: AppTheme.calmBlue,
        title: Text(
          tr('safety_report'),
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Status Banner Card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppTheme.softMint, width: 2),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 6,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: const BoxDecoration(
                      color: AppTheme.softMint,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.check_circle, color: Colors.white, size: 36),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr('safe'),
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.charcoal,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Weekly Safety Assessment: 100%',
                          style: TextStyle(
                            fontSize: 14,
                            color: AppTheme.softGray,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.volume_up, color: AppTheme.calmBlue),
                    onPressed: () {
                      voiceService.speak(
                        'Weekly Safety Summary: All systems safe. No health alerts detected.',
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Highlights
            const Text(
              '📊 Weekly Highlights',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: AppTheme.charcoal,
              ),
            ),
            const SizedBox(height: 12),

            _buildMetricTile(
              icon: Icons.fastfood,
              title: 'Food Scanned',
              value: '12 Items Safe',
              color: AppTheme.calmBlue,
            ),
            const SizedBox(height: 12),

            _buildMetricTile(
              icon: Icons.medication,
              title: 'Medications Checked',
              value: '5 Verified (0 Expired)',
              color: AppTheme.softMint,
            ),
            const SizedBox(height: 12),

            _buildMetricTile(
              icon: Icons.shield,
              title: 'Vault Status',
              value: 'Emergency Contacts Updated',
              color: AppTheme.warmPeach,
            ),
            const SizedBox(height: 24),

            // Tip of the Week
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.goldenYellow.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppTheme.goldenYellow),
              ),
              child: Row(
                children: [
                  const Icon(Icons.lightbulb, color: AppTheme.charcoal, size: 28),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'Tip: Stay hydrated and double-check medication expiry dates before taking new doses.',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.charcoal,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetricTile({
    required IconData icon,
    required String title,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 32),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.charcoal,
                  ),
                ),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 14,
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
