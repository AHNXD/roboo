import 'package:flutter/material.dart';
import 'package:roboo/core/utils/assets_data.dart';
import 'package:roboo/core/utils/colors.dart';
import 'package:roboo/features/app/roboo-ai/data/models/message_model.dart';

/// How far a bubble's tail sticks out.
const double _tailWidth = 12.0;

class ChatBubble extends StatelessWidget {
  final ChatMessage message;

  const ChatBubble({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    final text = Text(
      message.text,
      textDirection:
          chatTextDirection(message.text) ?? Directionality.of(context),
      style: TextStyle(
        color: message.isUser ? Colors.white : Colors.black87,
        fontSize: 14,
        height: message.isUser ? null : 1.6,
      ),
    );

    if (!message.isUser) return RobotBubble(child: text);

    // Absolute alignment (not directional), so the sides never swap.
    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.only(bottom: 16, left: 50),
        child: ClipPath(
          clipper: ChatBubbleClipper(isSender: true),
          child: Container(
            padding: const EdgeInsets.only(
              left: 20,
              right: 20 + _tailWidth,
              top: 14,
              bottom: 14,
            ),
            color: AppColors.primaryColors,
            child: text,
          ),
        ),
      ),
    );
  }
}

/// The assistant's side of the chat: the robot, always on the left, and a
/// bubble around [child].
class RobotBubble extends StatelessWidget {
  final Widget child;
  final Color color;

  const RobotBubble({
    super.key,
    required this.child,
    this.color = const Color(0xFFE8ECEC),
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        textDirection: TextDirection.ltr,
        children: [
          Image.asset(
            AssetsData.flyingRoboo,
            width: 40,
            excludeFromSemantics: true,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: ClipPath(
              clipper: ChatBubbleClipper(isSender: false),
              child: Container(
                padding: const EdgeInsets.only(
                  left: 16 + _tailWidth,
                  right: 16,
                  top: 14,
                  bottom: 14,
                ),
                color: color,
                child: child,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

final _arabicLetters = RegExp(r'[\u0620-\u064A\u066E-\u06D3]');
final _latinLetters = RegExp(r'[A-Za-z]');

/// The direction [text] is mostly written in, which need not be the app's: the
/// assistant answers in the language it was asked in. Null without letters.
TextDirection? chatTextDirection(String text) {
  final arabic = _arabicLetters.allMatches(text).length;
  final latin = _latinLetters.allMatches(text).length;
  if (arabic == 0 && latin == 0) return null;
  // Arabic replies are full of English terms, so a third is enough.
  return arabic * 2 >= latin ? TextDirection.rtl : TextDirection.ltr;
}

// ---------------------------------------------------------
// CUSTOM CLIPPER: Fixed Shapes (Never mirrors)
// ---------------------------------------------------------
class ChatBubbleClipper extends CustomClipper<Path> {
  final bool isSender;

  ChatBubbleClipper({required this.isSender});

  @override
  Path getClip(Size size) {
    Path path = Path();
    const double r = 20.0; // Corner radius
    const double tailWidth = 12.0; // How far the tail sticks out
    const double tailHeight =
        20.0; // Where the tail connects back to the bubble

    if (isSender) {
      // User Bubble (Tail strictly on Top Right)
      path.moveTo(r, 0);
      path.lineTo(size.width, 0);
      path.lineTo(size.width - tailWidth, tailHeight);
      path.lineTo(size.width - tailWidth, size.height - r);
      path.quadraticBezierTo(
        size.width - tailWidth,
        size.height,
        size.width - tailWidth - r,
        size.height,
      );
      path.lineTo(r, size.height);
      path.quadraticBezierTo(0, size.height, 0, size.height - r);
      path.lineTo(0, r);
      path.quadraticBezierTo(0, 0, r, 0);
    } else {
      // AI Bubble (Tail strictly on Top Left)
      path.moveTo(0, 0);
      path.lineTo(size.width - r, 0);
      path.quadraticBezierTo(size.width, 0, size.width, r);
      path.lineTo(size.width, size.height - r);
      path.quadraticBezierTo(
        size.width,
        size.height,
        size.width - r,
        size.height,
      );
      path.lineTo(tailWidth + r, size.height);
      path.quadraticBezierTo(
        tailWidth,
        size.height,
        tailWidth,
        size.height - r,
      );
      path.lineTo(tailWidth, tailHeight);
      path.close();
    }

    return path;
  }

  @override
  bool shouldReclip(covariant ChatBubbleClipper oldClipper) {
    return oldClipper.isSender != isSender;
  }
}
