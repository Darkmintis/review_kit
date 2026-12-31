// A host app that still uses the SDK's Material library.
// ignore_for_file: deprecated_member_use
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:review_kit/review_kit.dart';

void main() {
  setUp(ReviewKit.instance.resetForTesting);
  tearDown(ReviewKit.instance.resetForTesting);

  for (final brightness in Brightness.values) {
    testWidgets('debug screen works in a legacy MaterialApp ($brightness)', (
      tester,
    ) async {
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await ReviewKit.init(minLaunches: 3, storage: InMemoryStorage());
      await ReviewKit.track('purchase_made');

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
      expect(find.text('purchase_made'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Reset All'),
        200,
        scrollable: find.byType(Scrollable),
      );
      await tester.ensureVisible(find.text('Reset All'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reset All'));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(Scrollable), const Offset(0, 1000));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
