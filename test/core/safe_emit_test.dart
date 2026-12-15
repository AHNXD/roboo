import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/core/utils/safe_emit.dart';

class _SlowCubit extends Cubit<int> with SafeEmit<int> {
  _SlowCubit() : super(0);

  final gate = Completer<void>();

  Future<void> load() async {
    emit(1);
    await gate.future;
    emit(2); // plain emit, after the screen may already be gone
  }
}

void main() {
  test('emitting after close is a no-op instead of a StateError', () async {
    final cubit = _SlowCubit();
    final pending = cubit.load();

    await cubit.close();
    cubit.gate.complete();

    await expectLater(pending, completes);
    expect(cubit.state, 1);
  });
}
