import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import '../theme/app_theme.dart';

class CustomBottomNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const CustomBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: BottomNavigationBar(
        currentIndex: currentIndex,
        onTap: onTap,
        selectedItemColor: AppTheme.calmBlue,
        unselectedItemColor: AppTheme.softGray,
        backgroundColor: AppTheme.creamWhite,
        type: BottomNavigationBarType.fixed,
        selectedFontSize: 14,
        unselectedFontSize: 12,
        iconSize: 28,
        items: [
          BottomNavigationBarItem(
            icon: const Icon(Icons.home_rounded),
            label: tr('home'),
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.camera_alt_rounded),
            label: tr('scan'),
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.shield_rounded),
            label: tr('vault'),
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.settings_rounded),
            label: tr('settings'),
          ),
        ],
      ),
    );
  }
}
