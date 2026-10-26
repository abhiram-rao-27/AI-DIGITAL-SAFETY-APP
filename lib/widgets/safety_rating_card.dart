import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class SafetyRatingCard extends StatelessWidget {
  final String ratingText;
  final Color badgeColor;
  final String title;
  final String subtitle;
  final VoidCallback? onSpeak;

  const SafetyRatingCard({
    super.key,
    required this.ratingText,
    required this.badgeColor,
    required this.title,
    required this.subtitle,
    this.onSpeak,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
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
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.charcoal,
                    ),
                  ),
                ),
                if (onSpeak != null)
                  IconButton(
                    icon: const Icon(Icons.volume_up, color: AppTheme.calmBlue),
                    onPressed: onSpeak,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: badgeColor,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                ratingText,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              style: const TextStyle(fontSize: 15, color: AppTheme.softGray),
            ),
          ],
        ),
      ),
    );
  }
}
