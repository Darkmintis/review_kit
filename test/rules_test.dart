import 'package:flutter_test/flutter_test.dart';
import 'package:review_kit/review_kit.dart';

void main() {
  late InMemoryStorage storage;

  setUp(() {
    storage = InMemoryStorage();
  });

  group('LaunchRule', () {
    final rule = LaunchRule();

    test('passes when no launch limits are configured', () {
      final config = ReviewConfig();
      expect(rule.evaluate(config, storage), isTrue);
    });

    test('fails when below min launches', () async {
      final config = ReviewConfig(minLaunches: 5);
      await storage.setLaunchCount(2);
      expect(rule.evaluate(config, storage), isFalse);
      expect(rule.getFailureReason(config, storage), contains('2/5'));
    });

    test('passes when launch count meets minimum', () async {
      final config = ReviewConfig(minLaunches: 5);
      await storage.setLaunchCount(5);
      expect(rule.evaluate(config, storage), isTrue);
    });
  });

  group('TimeRule', () {
    final rule = TimeRule();

    test('fails when install date is missing but required', () {
      final config = ReviewConfig(minDaysInstalled: 7);
      expect(rule.evaluate(config, storage), isFalse);
      expect(rule.getFailureReason(config, storage), contains('unknown'));
    });

    test('fails when days since install is too low', () async {
      final config = ReviewConfig(minDaysInstalled: 7);
      await storage.setInstallDate(
        DateTime.now().subtract(const Duration(days: 2)),
      );
      expect(rule.evaluate(config, storage), isFalse);
    });

    test('passes when days since install is met', () async {
      final config = ReviewConfig(minDaysInstalled: 7);
      await storage.setInstallDate(
        DateTime.now().subtract(const Duration(days: 10)),
      );
      expect(rule.evaluate(config, storage), isTrue);
    });

    test('passes minDaysSinceLastUpdate when never updated', () {
      final config = ReviewConfig(minDaysSinceLastUpdate: 1);
      expect(rule.evaluate(config, storage), isTrue);
    });
  });

  group('SessionRule', () {
    final rule = SessionRule();

    test('fails when below min usage time', () async {
      final config = ReviewConfig(minTotalUsageSeconds: 600);
      await storage.setUsageDuration(100);
      expect(rule.evaluate(config, storage), isFalse);
      expect(rule.getFailureReason(config, storage), contains('Usage time'));
    });

    test('passes when usage threshold is met', () async {
      final config = ReviewConfig(minTotalUsageSeconds: 60);
      await storage.setUsageDuration(60);
      expect(rule.evaluate(config, storage), isTrue);
    });
  });

  group('EventRule', () {
    final rule = EventRule();

    test('passes when no thresholds configured', () {
      final config = ReviewConfig();
      expect(rule.evaluate(config, storage), isTrue);
    });

    test('fails when event count is below threshold', () async {
      final config = ReviewConfig(events: {'purchase': 2});
      await storage.incrementEvent('purchase');
      expect(rule.evaluate(config, storage), isFalse);
      expect(rule.getFailureReason(config, storage), contains('purchase'));
    });

    test('passes when all event thresholds are met', () async {
      final config = ReviewConfig(events: {
        'purchase': 2,
        'level_up': 1,
      });
      await storage.incrementEvent('purchase');
      await storage.incrementEvent('purchase');
      await storage.incrementEvent('level_up');
      expect(rule.evaluate(config, storage), isTrue);
    });
  });

  group('CooldownRule', () {
    final rule = CooldownRule();

    test('blocks when already requested this session', () async {
      final config = ReviewConfig(onePerSession: true);
      await storage.setRequestedThisSession(true);
      expect(rule.evaluate(config, storage), isFalse);
      expect(
        rule.getFailureReason(config, storage),
        contains('Already requested'),
      );
    });

    test('blocks during post-review cooldown', () async {
      final config = ReviewConfig(cooldown: const Duration(days: 60));
      await storage.setLastReviewRequestDate(
        DateTime.now().subtract(const Duration(days: 10)),
      );
      expect(rule.evaluate(config, storage), isFalse);
    });

    test('passes after cooldown expires', () async {
      final config = ReviewConfig(cooldown: const Duration(days: 7));
      await storage.setLastReviewRequestDate(
        DateTime.now().subtract(const Duration(days: 10)),
      );
      expect(rule.evaluate(config, storage), isTrue);
    });

    test('blocks during store redirect cooldown', () async {
      final config = ReviewConfig(storeCooldown: const Duration(days: 7));
      await storage.setLastStoreRedirectDate(
        DateTime.now().subtract(const Duration(days: 1)),
      );
      expect(rule.evaluate(config, storage), isFalse);
    });
  });

  group('CustomReviewRule', () {
    test('uses onFailureReason callback', () {
      final rule = CustomReviewRule(
        name: 'Premium',
        onEvaluate: (_, __) => false,
        onFailureReason: (_, __) => 'User is not premium',
      );
      final config = ReviewConfig();
      expect(rule.evaluate(config, storage), isFalse);
      expect(rule.getFailureReason(config, storage), 'User is not premium');
    });

    test('defaults failure reason from name', () {
      final rule = CustomReviewRule(
        name: 'Opted In',
        onEvaluate: (_, __) => false,
      );
      final config = ReviewConfig();
      expect(
        rule.getFailureReason(config, storage),
        'Custom rule "Opted In" failed',
      );
    });

    test('check factory evaluates a zero-arg callback', () {
      var allowed = false;
      final rule = CustomReviewRule.check(
        'Feature flag',
        () => allowed,
        whenFailed: 'Flag off',
      );
      final config = ReviewConfig();
      expect(rule.evaluate(config, storage), isFalse);
      expect(rule.getFailureReason(config, storage), 'Flag off');
      allowed = true;
      expect(rule.evaluate(config, storage), isTrue);
    });
  });

  group('NeverAskAgainRule', () {
    final rule = NeverAskAgainRule();

    test('passes until the flag is set', () {
      final config = ReviewConfig();
      expect(rule.evaluate(config, storage), isTrue);
    });

    test('fails after never-ask-again is persisted', () async {
      final config = ReviewConfig();
      await storage.setNeverAskAgain(true);
      expect(rule.evaluate(config, storage), isFalse);
      expect(
        rule.getFailureReason(config, storage),
        contains('not to be asked'),
      );
    });
  });
}
