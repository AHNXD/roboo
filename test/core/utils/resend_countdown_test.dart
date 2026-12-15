import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/core/utils/resend_countdown.dart';

import '../../helpers/localized_app.dart';

class _Host extends StatefulWidget {
  const _Host({this.showLabel = false});

  final bool showLabel;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> with ResendCountdown<_Host> {
  @override
  void initState() {
    super.initState();
    startResendCountdown();
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text('left=$secondsLeft ready=$resendReady'),
      if (widget.showLabel) Text(resendCountdownLabel(context)),
      TextButton(onPressed: startResendCountdown, child: const Text('again')),
    ],
  );
}

void main() {
  testWidgets('counts down from 30 to ready, and can restart', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: _Host()));
    expect(find.text('left=30 ready=false'), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    expect(find.text('left=29 ready=false'), findsOneWidget);

    await tester.pump(const Duration(seconds: 29));
    expect(find.text('left=0 ready=true'), findsOneWidget);

    await tester.tap(find.text('again'));
    await tester.pump();
    expect(find.text('left=30 ready=false'), findsOneWidget);

    // Disposing mid-countdown must cancel the timer (a pending timer fails
    // the test).
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('label shows the translated text and mm:ss', (tester) async {
    await pumpLocalized(tester, const _Host(showLabel: true));
    expect(find.text('Resend 00:30'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
