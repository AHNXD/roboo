import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../../core/errors/failuer.dart';
import '../../../../../../core/utils/safe_emit.dart';
import '../../../data/models/message_model.dart';
import '../../../data/repos/assistant_repo.dart';

part 'assistant_state.dart';

/// The conversation with the assistant.
///
/// App-wide: questions are limited per day, so leaving the page must not lose
/// the replies or one that is still on its way. Kept in memory only.
class AssistantCubit extends Cubit<AssistantState>
    with SafeEmit<AssistantState> {
  final AssistantRepo _repo;
  final DateTime Function() _now;
  Timer? _wait;

  AssistantCubit(this._repo, {DateTime Function() now = DateTime.now})
    : _now = now,
      super(const AssistantReady());

  Future<void> ask(String text) async {
    final question = text.trim();
    if (question.isEmpty || !state.canAsk) return;
    await _send([...state.messages, ChatMessage(text: question, isUser: true)]);
  }

  /// Sends the question that got no reply once more.
  Future<void> retry() async {
    final current = state;
    if (current is! AssistantFailed || !current.canRetry || !current.canAsk) {
      return;
    }
    await _send(current.messages);
  }

  Future<void> _send(List<ChatMessage> messages) async {
    final remaining = state.remainingToday;
    emit(AssistantAnswering(messages: messages, remainingToday: remaining));
    final result = await _repo.ask(messages.last.text);
    if (isClosed) return;

    result.fold(
      (failure) => _fail(failure, messages, remaining),
      (answer) => emit(
        AssistantReady(
          messages: [
            ...messages,
            ChatMessage(text: answer.reply, isUser: false),
          ],
          remainingToday: answer.remainingToday ?? remaining,
        ),
      ),
    );
  }

  void _fail(Failure failure, List<ChatMessage> messages, int? remaining) {
    final retryAfter = failure is RateLimitedFailure
        ? failure.retryAfter ?? Duration.zero
        : Duration.zero;
    // Measured against the clock: timers stand still while the app is in the
    // background.
    final end = _now().add(retryAfter);

    void publish() {
      final left = end.difference(_now());
      final seconds = (left.inMilliseconds / 1000).ceil();
      if (seconds <= 0) _wait?.cancel();
      emit(
        AssistantFailed(
          messages: messages,
          remainingToday: remaining,
          errorMsg: failure.message,
          canRetry: failure is! ValidationFailure,
          secondsLeft: seconds > 0 ? seconds : 0,
        ),
      );
    }

    if (retryAfter > Duration.zero) {
      _wait = Timer.periodic(const Duration(seconds: 1), (_) => publish());
    }
    publish();
  }

  @override
  Future<void> close() {
    _wait?.cancel();
    return super.close();
  }
}
