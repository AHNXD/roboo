import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:roboo/core/utils/app_localizations.dart';
import 'package:roboo/core/utils/colors.dart';
import 'package:roboo/core/utils/services_locater.dart';
import 'package:roboo/core/widgets/custom_appbar.dart';
import 'package:roboo/core/widgets/custom_send_button.dart';
import 'package:roboo/core/widgets/custome_text_field.dart';
import 'package:roboo/core/widgets/dot_background.dart';
import 'package:roboo/features/app/roboo-ai/data/repos/assistant_repo.dart';
import 'package:roboo/features/app/roboo-ai/presentation/view-model/assistant_cubit/assistant_cubit.dart';
import 'package:roboo/features/app/roboo-ai/presentation/view/widgets/assistant_status_bubbles.dart';
import 'package:roboo/features/app/roboo-ai/presentation/view/widgets/chat_bubble_widget.dart';
import 'package:roboo/features/app/roboo-ai/presentation/view/widgets/empty_state_widget.dart';
import 'package:roboo/features/app/roboo-ai/presentation/view/widgets/suggestion_chips_list_widget.dart';

class RobooAiScreen extends StatelessWidget {
  static const String routeName = "/roboo-ai";
  const RobooAiScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: getit<AssistantCubit>(),
      child: const AssistantChatView(),
    );
  }
}

class AssistantChatView extends StatefulWidget {
  const AssistantChatView({super.key});

  @override
  State<AssistantChatView> createState() => _AssistantChatViewState();
}

class _AssistantChatViewState extends State<AssistantChatView> {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  // Suggestion Keys (Stored as keys to be translated in the widget)
  static const List<String> _suggestionKeys = [
    "faq_q1",
    "faq_q2",
    "faq_q3",
    "faq_q4",
  ];

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _sendTyped() {
    final text = _controller.text;
    if (text.trim().isEmpty) return;
    context.read<AssistantCubit>().ask(text);
    _controller.clear();
  }

  /// The list is reversed: its start is the newest message.
  void _showNewest() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    // The input lives in the body, not in `bottomNavigationBar`. Scaffold only
    // shrinks the body to make room for the keyboard; the bottom-bar slot is
    // pinned to the physical bottom and gets covered — it is meant for a nav
    // bar that should disappear behind the keyboard, not for a text field.
    return Scaffold(
      resizeToAvoidBottomInset: true,
      appBar: CustomAppbar(title: "ai_assistant_title".tr(context)),
      body: SafeArea(
        child: Stack(
          children: [
            const Positioned.fill(child: DotBackground()),

            BlocConsumer<AssistantCubit, AssistantState>(
              // Not on every second of a countdown.
              listenWhen: (before, after) =>
                  before.runtimeType != after.runtimeType,
              listener: (_, _) => _showNewest(),
              builder: (context, state) => Column(
                children: [
                  Expanded(
                    child: state.messages.isEmpty
                        ? const AiChatEmptyState()
                        : _buildMessages(state),
                  ),
                  _buildFooter(state),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessages(AssistantState state) {
    final status = switch (state) {
      AssistantReady() => null,
      AssistantAnswering() => const AssistantThinkingBubble(),
      AssistantFailed(:final errorMsg, :final canRetry) => AssistantErrorBubble(
        errorMsg: errorMsg,
        onRetry: canRetry && state.canAsk
            ? context.read<AssistantCubit>().retry
            : null,
      ),
    };
    final newestFirst = [
      ?status,
      for (final message in state.messages.reversed)
        ChatBubble(message: message),
    ];

    return Align(
      alignment: Alignment.topCenter,
      child: ListView.builder(
        controller: _scrollController,
        reverse: true,
        shrinkWrap: true,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        itemCount: newestFirst.length,
        itemBuilder: (_, index) => newestFirst[index],
      ),
    );
  }

  Widget _buildFooter(AssistantState state) {
    return Container(
      padding: const EdgeInsets.only(top: 16, bottom: 16),
      decoration: const BoxDecoration(
        boxShadow: [
          BoxShadow(
            color: Colors.black54,
            offset: Offset(0, -1),
            blurRadius: 10,
          ),
        ],
        color: Colors.white,
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Suggestions
            SuggestionChipsList(
              suggestions: _suggestionKeys,
              onSelect: state.canAsk
                  ? context.read<AssistantCubit>().ask
                  : null,
            ),

            const SizedBox(height: 12),

            // Input Row
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: Row(
                children: [
                  Expanded(
                    child: CustomTextField(
                      hintText: "ask_hint".tr(context),
                      controller: _controller,
                      inputFormatters: [
                        LengthLimitingTextInputFormatter(
                          AssistantRepo.maxQuestionLength,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  CustomSendButton(
                    width: 45,
                    height: 45,
                    isWhite: false,
                    onTap: state.canAsk ? _sendTyped : null,
                  ),
                ],
              ),
            ),

            ValueListenableBuilder(
              valueListenable: _controller,
              builder: (context, input, _) {
                final note = _noteFor(state, input.text);
                if (note == null) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Text(
                    note,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.lightTextColor,
                      fontSize: 12,
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  /// The line under the input: the most pressing thing to know.
  String? _noteFor(AssistantState state, String typed) {
    if (state is AssistantFailed && state.secondsLeft > 0) {
      return '${'assistant_wait'.tr(context)} ${_clock(state.secondsLeft)}';
    }
    if (typed.characters.length >= AssistantRepo.maxQuestionLength) {
      return 'assistant_question_too_long'.tr(context);
    }
    final remaining = state.remainingToday;
    return remaining == null
        ? null
        : '${'assistant_remaining_today'.tr(context)} $remaining';
  }

  /// `00:45`, or `9:05:00` when the wait lasts until tomorrow.
  static String _clock(int seconds) {
    String two(int value) => value.toString().padLeft(2, '0');
    final hours = seconds ~/ 3600;
    final rest = '${two(seconds % 3600 ~/ 60)}:${two(seconds % 60)}';
    return hours == 0 ? rest : '$hours:$rest';
  }
}
