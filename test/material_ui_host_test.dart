import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:review_kit/review_kit.dart';

void main() {
  setUp(ReviewKit.instance.resetForTesting);
  tearDown(ReviewKit.instance.resetForTesting);

  testWidgets('debug screen works in a material_ui app', (tester) async {
    await ReviewKit.init(minLaunches: 3, storage: InMemoryStorage());
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(navigatorKey: navigator, home: const Scaffold()),
    );
    unawaited(
      navigator.currentState!.push(
        MaterialPageRoute<void>(builder: (_) => const ReviewDebugScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Not Eligible'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Never ask again'),
      200,
      scrollable: find.byType(Scrollable),
    );
    await tester.ensureVisible(find.text('Never ask again'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Never ask again'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(Scrollable), const Offset(0, 1000));
    await tester.pumpAndSettle();
    expect(find.textContaining('not to be asked again'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
