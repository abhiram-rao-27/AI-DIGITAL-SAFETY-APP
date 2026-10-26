import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/flagged_message.dart';
import '../services/message_flagging_service.dart';
import '../theme/app_theme.dart';

/// Screen that displays all flagged suspicious messages and allows
/// the user to trust senders or clear all flags.
class MessageReviewScreen extends StatefulWidget {
  const MessageReviewScreen({super.key});

  @override
  State<MessageReviewScreen> createState() => _MessageReviewScreenState();
}

class _MessageReviewScreenState extends State<MessageReviewScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<MessageFlaggingService>(context, listen: false).fetchFlaggedMessages();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.creamWhite,
      appBar: AppBar(
        backgroundColor: AppTheme.calmBlue,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          '⚠️ Suspicious Messages',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        actions: [
          Consumer<MessageFlaggingService>(
            builder: (context, service, _) {
              if (service.flaggedMessages.isEmpty) return const SizedBox.shrink();
              return TextButton.icon(
                onPressed: () => _confirmClearAll(context, service),
                icon: const Icon(Icons.delete_sweep_rounded, color: Colors.white, size: 22),
                label: const Text(
                  'Clear All Flags',
                  style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
                ),
              );
            },
          ),
        ],
      ),
      body: Consumer<MessageFlaggingService>(
        builder: (context, service, _) {
          final messages = service.flaggedMessages;

          if (messages.isEmpty) {
            return _buildEmptyState();
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: messages.length,
            itemBuilder: (context, index) {
              return _FlaggedMessageCard(
                message: messages[index],
                onTrust: () => _trustSender(context, service, messages[index].sender),
                onDismiss: () => _dismissMessage(context, service, messages[index]),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: const BoxDecoration(
                color: Color(0xFFE8F5E9),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.verified_user_rounded,
                size: 64,
                color: Color(0xFF2E7D32),
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              '✅ All Clear!',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: AppTheme.charcoal,
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'No suspicious messages found.\nYou are safe!',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 17,
                color: AppTheme.softGray,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _trustSender(
    BuildContext context,
    MessageFlaggingService service,
    String sender,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Trust this Sender?',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        content: Text(
          'Messages from "$sender" will no longer be flagged as suspicious.',
          style: const TextStyle(fontSize: 16),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel', style: TextStyle(fontSize: 16)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2E7D32),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Trust Sender', style: TextStyle(fontSize: 16)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await service.trustSender(sender);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('"$sender" added to trusted contacts.'),
            backgroundColor: const Color(0xFF2E7D32),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _dismissMessage(
    BuildContext context,
    MessageFlaggingService service,
    FlaggedMessage msg,
  ) async {
    if (msg.id == null) return;
    await service.removeFlaggedMessage(msg.id!);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Message dismissed.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _confirmClearAll(
    BuildContext context,
    MessageFlaggingService service,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Clear All Flags?',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        content: const Text(
          'This will remove all flagged messages. This action cannot be undone.',
          style: TextStyle(fontSize: 16),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel', style: TextStyle(fontSize: 16)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.gentleCoral,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Clear All', style: TextStyle(fontSize: 16)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await service.clearAllFlags();
    }
  }
}

class _FlaggedMessageCard extends StatelessWidget {
  final FlaggedMessage message;
  final VoidCallback onTrust;
  final VoidCallback onDismiss;

  const _FlaggedMessageCard({
    required this.message,
    required this.onTrust,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFFFCDD2), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 6,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header row
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFEBEE),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.warning_rounded,
                    color: Color(0xFFC62828),
                    size: 26,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        message.sender,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.charcoal,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        message.formattedDate,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppTheme.softGray,
                        ),
                      ),
                    ],
                  ),
                ),
                // Suspicious badge
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFEBEE),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFFC62828)),
                  ),
                  child: const Text(
                    '⚠️ Suspicious',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFFC62828),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Message content
            Text(
              message.content,
              style: const TextStyle(
                fontSize: 15,
                color: AppTheme.charcoal,
                height: 1.4,
              ),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),

            // Flagged keyword chip
            if (message.flaggedKeyword != null) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  const Icon(Icons.flag_rounded, size: 15, color: Color(0xFFC62828)),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      'Flagged keyword: "${message.flaggedKeyword}"',
                      style: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFFC62828),
                        fontStyle: FontStyle.italic,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ],

            const SizedBox(height: 14),
            // Action buttons
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onDismiss,
                    icon: const Icon(Icons.close_rounded, size: 18),
                    label: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('Dismiss', style: TextStyle(fontSize: 15)),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.softGray,
                      side: const BorderSide(color: AppTheme.lightGray),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: onTrust,
                    icon: const Icon(Icons.verified_user_rounded, size: 18),
                    label: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('Trust this sender', style: TextStyle(fontSize: 14)),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2E7D32),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
