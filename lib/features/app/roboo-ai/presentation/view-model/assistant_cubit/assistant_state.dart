part of 'assistant_cubit.dart';

sealed class AssistantState extends Equatable {
  /// Oldest first.
  final List<ChatMessage> messages;

  /// Null until the server has said.
  final int? remainingToday;

  const AssistantState({this.messages = const [], this.remainingToday});

  /// Whether a question can be sent now.
  bool get canAsk;

  @override
  List<Object?> get props => [messages, remainingToday];
}

/// Waiting for a question.
class AssistantReady extends AssistantState {
  const AssistantReady({super.messages, super.remainingToday});

  @override
  bool get canAsk => true;
}

/// The last message is a question on its way.
class AssistantAnswering extends AssistantState {
  const AssistantAnswering({required super.messages, super.remainingToday});

  @override
  bool get canAsk => false;
}

/// The last message is a question that got no reply.
class AssistantFailed extends AssistantState {
  /// The server's own sentence, or a translation key.
  final String errorMsg;

  /// False when the same question would be refused again.
  final bool canRetry;

  /// Seconds the server asked to wait before the next question.
  final int secondsLeft;

  const AssistantFailed({
    required super.messages,
    super.remainingToday,
    required this.errorMsg,
    required this.canRetry,
    this.secondsLeft = 0,
  });

  @override
  bool get canAsk => secondsLeft == 0;

  @override
  List<Object?> get props => [...super.props, errorMsg, canRetry, secondsLeft];
}
