import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/core/utils/image_cache_size.dart';

void main() {
  testWidgets('decodes to the box, never to the full upload', (tester) async {
    late BuildContext context;
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(size: Size(400, 800), devicePixelRatio: 2),
        child: Builder(
          builder: (c) {
            context = c;
            return const SizedBox();
          },
        ),
      ),
    );

    expect(imageCacheWidth(context, width: 65, height: 65), 260);
    expect(imageCacheWidth(context, width: 300, height: 100), 600);
    expect(imageCacheWidth(context), 800);
    expect(imageCacheWidth(context, width: double.infinity), 800);
  });
}
