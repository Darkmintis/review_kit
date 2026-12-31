import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_review_platform_interface/in_app_review_platform_interface.dart';
import 'package:review_kit/review_kit.dart';
import 'package:review_kit/src/services/usage_tracker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_review_platform.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final kit = ReviewKit.instance;
  late FakeReviewPlatform native;
  late InMemoryStorage storage;

  setUp(() async {
    await kit.resetForTesting();
    SharedPreferences.setMockInitialValues({});
    native = FakeReviewPlatform();
    InAppReviewPlatform.instance = native;
    storage = InMemoryStorage();
  });

  tearDown(kit.resetForTesting);

  group('initialization order', () {
    test('requestReview waits for an init that was not awaited', () async {
      final init = ReviewKit.init(minLaunches: 4, minDaysInstalled: 3);
      final requested = ReviewKit.requestReview();
      await init;

      expect(await requested, isFalse);
      expect(native.requests, 0);
      expect(kit.config.minLaunches, 4);
    });

    test('a later init replaces the defaults of an earlier call', () async {
      var ineligible = 0;
      ReviewKit.onIneligible((_) => ineligible++);
      await ReviewKit.track('opened');
      await ReviewKit.init(minLaunches: 9);

      expect(kit.config.minLaunches, 9);
      expect(await ReviewKit.requestReview(), isFalse);
      // Handlers registered before init survive.
      expect(ineligible, 1);
    });

    test('an init made while a lazy init runs still applies', () async {
      final track = ReviewKit.track('opened');
      final init = ReviewKit.init(minLaunches: 9, storage: storage);
      await Future.wait([track, init]);

      expect(kit.config.minLaunches, 9);
      expect(storage.getLaunchCount(), 1);
    });

    test('a second explicit init is ignored and counts one launch', () async {
      await Future.wait([
        ReviewKit.init(minLaunches: 2, storage: storage),
        ReviewKit.init(minLaunches: 50, storage: storage),
      ]);

      expect(kit.config.minLaunches, 2);
      expect(storage.getLaunchCount(), 1);
    });

    test('a failed init can be retried', () async {
      await expectLater(
        ReviewKit.init(storage: _BrokenStorage()),
        throwsStateError,
      );
      await ReviewKit.init(storage: storage);

      expect(kit.initialized, isTrue);
    });
  });

  test('overlapping requests prompt only once', () async {
    await ReviewKit.init(
      config: ReviewConfig(onePerSession: true),
      storage: storage,
    );
    final results = await Future.wait([
      ReviewKit.requestReview(),
      ReviewKit.requestReview(),
      ReviewKit.requestReview(),
    ]);

    expect(results.where((r) => r), hasLength(1));
    expect(native.requests, 1);
    expect(kit.isRequesting, isFalse);
  });

  group('custom rules', () {
    test('cannot switch off never-ask-again', () async {
      await ReviewKit.init(
        storage: storage,
        rules: [CustomReviewRule.check('opted in', () => true)],
      );
      await ReviewKit.declineForever();

      expect(await ReviewKit.requestReview(), isFalse);
      expect(native.requests, 0);
    });

    test('are added to the configured conditions', () async {
      await ReviewKit.init(
        recommended: true,
        storage: storage,
        rules: [CustomReviewRule.check('opted in', () => true)],
      );

      final eligibility = kit.checkEligibility();
      expect(eligibility.failedRules, contains('Launch Count'));
      expect(eligibility.passedRules, contains('opted in'));
    });

    test('are not duplicated when defaults are passed too', () async {
      await ReviewKit.init(storage: storage, rules: defaultReviewRules());

      expect(
        kit.checkEligibility().passedRules,
        hasLength(defaultReviewRules().length),
      );
    });

    test('keep never-ask-again after updateConfig', () async {
      await ReviewKit.init(storage: storage);
      kit.updateConfig(ReviewConfig(), rules: [LaunchRule()]);
      await ReviewKit.declineForever();

      expect(kit.checkEligibility().eligible, isFalse);
    });
  });

  group('store listing', () {
    test('a failure is reported and starts no cooldown', () async {
      native.storeError = ArgumentError.notNull('appStoreId');
      await ReviewKit.init(
        config: ReviewConfig(storeCooldown: const Duration(days: 30)),
        storage: storage,
      );
      var opened = 0;
      kit.on(callback: ReviewKitCallback.storeOpened, handler: (_) => opened++);

      expect(await ReviewKit.openStoreListing(), isFalse);
      expect(opened, 0);
      expect(storage.getLastStoreRedirectDate(), isNull);
      expect(kit.checkEligibility().eligible, isTrue);
    });

    test('success records the redirect and its cooldown', () async {
      await ReviewKit.init(
        config: ReviewConfig(storeCooldown: const Duration(days: 30)),
        storage: storage,
      );

      expect(await ReviewKit.openStoreListing(), isTrue);
      expect(native.storeOpens, 1);
      final stats = kit.getStatistics();
      expect(stats.cooldownActive, isTrue);
      expect(stats.cooldownRemainingDays, 30);
    });
  });

  group('usage time', () {
    test('adds up when checked more than once a second', () {
      var now = DateTime(2026);
      final tracker = UsageTracker(storage, clock: () => now)
        ..startForegroundTracking();
      for (var i = 0; i < 10; i++) {
        now = now.add(const Duration(milliseconds: 400));
        tracker.flush();
      }

      expect(storage.getUsageDuration(), 4);
    });

    test('keeps fractions across backgrounding and ignores clock jumps', () {
      var now = DateTime(2026);
      final tracker = UsageTracker(storage, clock: () => now);
      for (var i = 0; i < 4; i++) {
        tracker.onResumed();
        now = now.add(const Duration(milliseconds: 500));
        tracker.onBackgrounded();
        now = now.add(const Duration(hours: 1));
      }
      tracker.onResumed();
      now = now.subtract(const Duration(days: 1));
      tracker.flush();

      expect(storage.getUsageDuration(), 2);
    });
  });

  group('recommended', () {
    test('accepts overrides', () async {
      await ReviewKit.init(
        recommended: true,
        minLaunches: 20,
        events: {'purchase': 3},
        storage: storage,
      );

      expect(kit.config.minLaunches, 20);
      expect(kit.config.minDaysSinceInstall, 3);
      expect(kit.config.cooldownDaysAfterReview, 60);
      expect(kit.config.oneRequestPerSession, isTrue);
      expect(kit.config.eventThresholds, {'purchase': 3});
    });

    test('config plus condition arguments is rejected', () async {
      await expectLater(
        ReviewKit.init(config: ReviewConfig(), minLaunches: 2),
        throwsArgumentError,
      );
    });
  });

  test('days since install still works after resetAll', () async {
    await ReviewKit.init(
      config: ReviewConfig(minDaysInstalled: 0),
      storage: storage,
    );
    await kit.resetAll();

    expect(storage.getInstallDate(), isNotNull);
    expect(kit.checkEligibility().eligible, isTrue);
  });

  test('install date is recorded even without rules', () async {
    await ReviewKit.init(storage: storage);

    expect(storage.getInstallDate(), isNotNull);
  });

  group('device clock moved back', () {
    test('a cooldown never exceeds its configured length', () async {
      await ReviewKit.init(
        config: ReviewConfig(cooldown: const Duration(days: 60)),
        storage: storage,
      );
      await storage.setLastReviewRequestDate(
        DateTime.now().add(const Duration(days: 365)),
      );

      expect(kit.getStatistics().cooldownRemainingDays, 60);
      expect(
        storage.getLastReviewRequestDate()!.isAfter(DateTime.now()),
        isFalse,
      );
    });

    test('the days-since-install wait restarts from now', () async {
      await ReviewKit.init(minDaysInstalled: 3, storage: storage);
      await storage.setInstallDate(
        DateTime.now().add(const Duration(days: 365)),
      );

      expect(kit.getEligibilityReason().details.single, contains('0/3'));
    });
  });

  test('a cooldown under a day is not silently dropped', () {
    expect(
      ReviewConfig(cooldown: const Duration(hours: 12)).cooldownDaysAfterReview,
      1,
    );
    expect(
      ReviewConfig(storeCooldown: const Duration(hours: 36))
          .cooldownDaysAfterStoreRedirect,
      2,
    );
  });
}

class _BrokenStorage extends InMemoryStorage {
  @override
  Future<void> setRequestedThisSession(bool value) =>
      Future.error(StateError('disk'));
}
