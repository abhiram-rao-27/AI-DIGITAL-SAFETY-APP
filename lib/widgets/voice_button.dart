import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../services/voice_service.dart';

class VoiceButton extends StatelessWidget {
  final String textToSpeak;

  const VoiceButton({
    super.key,
    required this.textToSpeak,
  });

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton(
      onPressed: () {
        VoiceService().speak(textToSpeak);
      },
      backgroundColor: AppTheme.calmBlue,
      elevation: 6,
      child: const Icon(
        Icons.mic,
        color: Colors.white,
        size: 32,
      ),
    );
  }
}
