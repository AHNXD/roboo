import 'package:flutter_bloc/flutter_bloc.dart';

/// `emit` throws once a cubit is closed, and screen-scoped cubits are closed the
/// moment the screen pops — which routinely happens while a request is still in
/// flight. Mixing this in makes every `emit` on a closed cubit a no-op, so a
/// user backing out mid-request cannot raise an unhandled async error.
mixin SafeEmit<State> on BlocBase<State> {
  @override
  void emit(State state) {
    if (isClosed) return;

    super.emit(state);
  }

  /// Same as [emit]; kept so existing call sites read as intentional.
  void safeEmit(State state) => emit(state);
}
