import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/features/app/home/presentation/view/widgets/category_3d_card.dart';

void main() {
  // The test font is square: a word is `letters * size` wide.
  testWidgets('titles share the largest size that fits the widest one', (
    tester,
  ) async {
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (c) {
              context = c;
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    double size(List<String> titles) =>
        Category3DCard.titleSizeFor(context, titles: titles, cardWidth: 120);

    expect(size(['AI', 'Robot']), Category3DCard.maxTitleSize);
    expect(size(['AI', 'Programming']), closeTo(100 / 11, 0.2));
    // Only the widest line counts for a title on two lines.
    expect(size(['Robot\nRobot']), Category3DCard.maxTitleSize);
  });
}
