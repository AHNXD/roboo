import 'package:flutter/material.dart';
import 'package:roboo/core/utils/app_localizations.dart';
import 'package:roboo/core/utils/colors.dart';
import 'package:roboo/features/app/roboo-ai/presentation/view/widgets/chat_bubble_widget.dart';

/// Shown while the assistant writes its reply.
class AssistantThinkingBubble extends StatelessWidget {
  const AssistantThinkingBubble({super.key});

  @override
  Widget build(BuildContext context) {
    return RobotBubble(
      child: Semantics(
        liveRegion: true,
        child: Row(
          // Follows the app's language inside the left-to-right bubble.
          textDirection: Directionality.of(context),
          children: [
            const SizedBox.square(
              dimension: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.primaryTwoColors,
              ),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                'assistant_thinking'.tr(context),
                style: const TextStyle(color: Colors.black54, fontSize: 14),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Why the last question got no reply.
class AssistantErrorBubble extends StatelessWidget {
  final String errorMsg;

  /// Null hides the button.
  final VoidCallback? onRetry;

  const AssistantErrorBubble({super.key, required this.errorMsg, this.onRetry});

  @override
  Widget build(BuildContext context) {
    // The server's sentence is already in the student's account language.
    // `tr` would replace one it does not know with a general message in Arabic;
    // only our own keys, which have no spaces, go through it.
    final text = errorMsg.contains(' ') ? errorMsg : errorMsg.tr(context);
    return RobotBubble(
      color: const Color(0xFFFDECEC),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            liveRegion: true,
            child: Text(
              text,
              textDirection: chatTextDirection(text),
              style: const TextStyle(
                color: AppColors.darkRed,
                fontSize: 14,
                height: 1.6,
              ),
            ),
          ),
          if (onRetry != null)
            TextButton.icon(
              onPressed: onRetry,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.darkRed,
                padding: EdgeInsets.zero,
              ),
              icon: const Icon(Icons.refresh, size: 20),
              label: Text('retry'.tr(context)),
            ),
        ],
      ),
    );
  }
}
