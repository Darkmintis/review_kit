import 'package:flutter_test/flutter_test.dart';
import 'package:review_kit/review_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late InMemoryStorage storage;

  setUp(() async {
    storage = InMemoryStorage();
    await ReviewKit.instance.resetForTesting();
  });

  tearDown(() async {
    await ReviewKit.instance.resetForTesting();
  });

  Future<void> initWith({
    ReviewConfig? config,
    List<ReviewRule>? rules,
  }) {
    return ReviewKit.init(
      config: config ?? ReviewConfig(minLaunches: 1),
      rules: rules,
      storage: storage,
      force: true,
    );
  }

  group('ReviewKit.init', () {
    test('auto-tracks launches when minLaunches is set', () async {
      await ReviewKit.init(
        minLaunches: 1,
        storage: storage,
        force: true,
      );
      expect(ReviewKit.instance.initialized, isTrue);
      expect(storage.getLaunchCount(), 1);
      expect(storage.getInstallDate(), isNotNull);
      expect(storage.getFirstLaunchDate(), isNotNull);
    });

    test('uses default rules when rules omitted', () async {
      await initWith(
        config: ReviewConfig(minLaunches: 5),
      );
      expect(ReviewKit.instance.checkEligibility().eligible, isFalse);

      await storage.setLaunchCount(5);
      expect(ReviewKit.instance.checkEligibility().eligible, isTrue);
    });

    test('ignores second init unless force is true', () async {
      await initWith(
        config: ReviewConfig(minLaunches: 1),
      );
      await storage.setLaunchCount(0);

      await ReviewKit.init(
        config: ReviewConfig(minLaunches: 99),
        storage: InMemoryStorage(),
      );

      expect(ReviewKit.instance.config.minLaunches, 1);
    });

    test('force re-init replaces config and clears session flag', () async {
      await storage.setRequestedThisSession(true);
      await initWith(
        config: ReviewConfig(onePerSession: true),
      );
      expect(storage.getRequestedThisSession(), isFalse);
    });

    test('records app update date on version change', () async {
      await storage.setLastAppVersion('1.0.0');
      await ReviewKit.init(
        config: ReviewConfig(),
        storage: storage,
        appVersion: '1.0.1',
        force: true,
      );
      expect(storage.getLastAppUpdateDate(), isNotNull);
      expect(storage.getLastAppVersion(), '1.0.1');
    });

    test('recommended config infers launch tracking', () async {
      await ReviewKit.init(
        recommended: true,
        storage: storage,
        force: true,
      );
      expect(ReviewKit.instance.config.minLaunches, 4);
      expect(ReviewKit.instance.config.cooldownDaysAfterReview, 60);
      expect(storage.getLaunchCount(), 1);
    });

    test('records install date when only days-installed is set', () async {
      await ReviewKit.init(
        minDaysInstalled: 7,
        storage: storage,
        force: true,
      );
      expect(storage.getLaunchCount(), 0);
      expect(storage.getInstallDate(), isNotNull);
    });
  });

  group('ReviewKit.track and events', () {
    test('trackEvent and getEvents', () async {
      await initWith(config: ReviewConfig());
      await ReviewKit.track('purchase');
      await ReviewKit.track('purchase');
      expect(ReviewKit.instance.getEvents()['purchase'], 2);

      await ReviewKit.instance.resetEvent('purchase');
      expect(
        ReviewKit.instance.getEvents().containsKey('purchase'),
        isFalse,
      );
    });
  });

  group('ReviewKit.updateConfig', () {
    test('replaces config and rule engine without LateInitializationError',
        () async {
      await initWith(
        config: ReviewConfig(minLaunches: 1),
        rules: [LaunchRule()],
      );
      await storage.setLaunchCount(5);

      ReviewKit.instance.updateConfig(
        ReviewConfig(minLaunches: 10),
        rules: [LaunchRule()],
      );

      expect(ReviewKit.instance.config.minLaunches, 10);
      expect(ReviewKit.instance.checkEligibility().eligible, isFalse);
    });
  });

  group('ReviewKit resets', () {
    test('resetCooldowns clears dates instead of sentinel values', () async {
      await initWith(config: ReviewConfig());
      await storage.setLastReviewRequestDate(DateTime.now());
      await storage.setLastStoreRedirectDate(DateTime.now());
      await storage.setRequestedThisSession(true);

      await ReviewKit.instance.resetCooldowns();

      expect(storage.getLastReviewRequestDate(), isNull);
      expect(storage.getLastStoreRedirectDate(), isNull);
      expect(storage.getRequestedThisSession(), isFalse);
    });

    test('resetAll clears everything', () async {
      await initWith(
        config: ReviewConfig(minLaunches: 1),
      );
      await ReviewKit.track('x');
      await ReviewKit.instance.resetAll();
      expect(storage.getLaunchCount(), 0);
      expect(storage.getEvents(), isEmpty);
      expect(storage.getNeverAskAgain(), isFalse);
    });
  });

  group('ReviewKit.requestReview', () {
    test('returns false and emits ineligible when rules fail', () async {
      ReviewReason? seen;
      await initWith(
        config: ReviewConfig(minLaunches: 10),
        rules: [LaunchRule()],
      );
      ReviewKit.onIneligible((reason) => seen = reason);

      final result = await ReviewKit.requestReview();
      expect(result, isFalse);
      expect(seen, isNotNull);
      expect(seen!.eligible, isFalse);
    });

    test('throws from checkEligibility before init', () async {
      expect(
        () => ReviewKit.instance.checkEligibility(),
        throwsA(isA<StateError>()),
      );
    });

    test('lazy-inits when requestReview is called first', () async {
      SharedPreferences.setMockInitialValues({});
      final result = await ReviewKit.requestReview();
      expect(ReviewKit.instance.initialized, isTrue);
      expect(result, isFalse);
    });
  });

  group('never ask again', () {
    test('blocks eligibility after declineForever', () async {
      await initWith(config: ReviewConfig());
      expect(ReviewKit.instance.checkEligibility().eligible, isTrue);

      await ReviewKit.declineForever();
      expect(storage.getNeverAskAgain(), isTrue);
      expect(ReviewKit.instance.checkEligibility().eligible, isFalse);

      await ReviewKit.allowAskingAgain();
      expect(ReviewKit.instance.checkEligibility().eligible, isTrue);
    });
  });

  group('defaultReviewRules', () {
    test('includes all built-in rules', () {
      final names = defaultReviewRules().map((r) => r.name).toSet();
      expect(names, containsAll([
        'Never Ask Again',
        'Launch Count',
        'Time Conditions',
        'Usage Time',
        'Custom Events',
        'Cooldown',
      ]));
    });
  });
}
