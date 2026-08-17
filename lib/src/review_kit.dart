import 'package:flutter/widgets.dart';

import 'models/review_config.dart';
import 'models/review_eligibility.dart';
import 'models/review_kit_callback.dart';
import 'models/review_reason.dart';
import 'models/review_statistics.dart';
import 'rules/default_rules.dart';
import 'rules/review_rule.dart';
import 'rules/rule_engine.dart';
import 'services/callback_dispatcher.dart';
import 'services/native_review_service.dart';
import 'services/platform_service.dart';
import 'services/review_storage.dart';
import 'services/shared_preferences_storage.dart';
import 'services/usage_tracker.dart';

/// Smart in-app reviews: same native Google Play / App Store dialog as
/// `in_app_review`, plus eligibility so you do not burn the OS quota.
///
/// Drop-in (no rules):
/// ```dart
/// await ReviewKit.requestReview();
/// ```
///
/// Typical setup in `main()`:
/// ```dart
/// await ReviewKit.init(
///   minLaunches: 4,
///   minDaysInstalled: 3,
///   cooldown: Duration(days: 60),
/// );
///
/// // Later, after a happy moment:
/// await ReviewKit.requestReview();
/// ```
class ReviewKit extends ChangeNotifier with WidgetsBindingObserver {
  static final ReviewKit _instance = ReviewKit._internal();

  /// The shared instance. Use the static methods unless you need
  /// [ChangeNotifier] listeners.
  static ReviewKit get instance => _instance;

  late ReviewStorage _storage;
  final PlatformService _platformService = PlatformService();
  final NativeReviewService _nativeService = NativeReviewService();
  final CallbackDispatcher _callbacks = CallbackDispatcher();

  late RuleEngine _ruleEngine;
  UsageTracker? _usageTracker;

  ReviewConfig _config = ReviewConfig();
  bool _initialized = false;
  ReviewEligibility? _lastEligibility;
  ReviewReason? _lastReason;
  bool _isRequesting = false;

  /// The current [ReviewConfig].
  ReviewConfig get config => _config;

  /// Whether [init] / [initialize] has completed.
  bool get initialized => _initialized;

  /// Whether a review request is currently in progress.
  bool get isRequesting => _isRequesting;

  /// The result of the last eligibility check, if any.
  ReviewEligibility? get lastEligibility => _lastEligibility;

  /// The detailed reason from the last eligibility check, if any.
  ReviewReason? get lastReason => _lastReason;

  /// Whether the current platform supports in-app reviews.
  bool get isSupported => _platformService.isSupported;

  ReviewKit._internal();

  /// Configure storage, rules, and auto-tracking.
  ///
  /// Call from `main()` after [WidgetsFlutterBinding.ensureInitialized].
  /// If you skip this, [requestReview] lazily initializes with no rules
  /// (same behavior as `in_app_review`).
  ///
  /// Pass [recommended] for a sensible default (4 launches, 3 days, 60-day
  /// cooldown). Or pass the few fields you care about. Or pass a full
  /// [config] for advanced rules.
  static Future<void> init({
    ReviewConfig? config,
    bool recommended = false,
    int? minLaunches,
    int? minDaysInstalled,
    Duration? cooldown,
    Map<String, int>? events,
    List<ReviewRule>? rules,
    ReviewStorage? storage,
    String? appVersion,
    bool force = false,
  }) {
    final resolved = config ??
        (recommended
            ? ReviewConfig.recommended
            : ReviewConfig(
                minLaunches: minLaunches,
                minDaysInstalled: minDaysInstalled,
                cooldown: cooldown,
                events: events,
              ));
    return instance.initialize(
      config: resolved,
      rules: rules,
      storage: storage,
      appVersion: appVersion,
      force: force,
    );
  }

  /// Ask for a review if every configured rule passes.
  ///
  /// Returns `true` if the native API was invoked. The store may still hide
  /// the dialog because of quota. Lazy-inits with no rules when [init] was
  /// never called.
  static Future<bool> requestReview() async {
    await _ensureReady();
    return instance.maybeRequestReview();
  }

  /// Record a named event used by [ReviewConfig] `events:` thresholds.
  static Future<void> track(String eventName) async {
    await _ensureReady();
    await instance.trackEvent(eventName);
  }

  /// Open the store listing. Use this for a Settings "Rate us" button.
  static Future<void> openStoreListing({
    String appStoreId = '',
    String microsoftStoreId = '',
  }) async {
    await _ensureReady();
    await instance.openStore(
      appStoreId: appStoreId,
      microsoftStoreId: microsoftStoreId,
    );
  }

  /// Whether the native review API is available on this device.
  static Future<bool> isAvailable() async {
    await _ensureReady();
    return instance.isNativeReviewAvailable();
  }

  /// Persist that this user should not be prompted again.
  static Future<void> declineForever() async {
    await _ensureReady();
    await instance.setNeverAskAgain(true);
  }

  /// Clear the never-ask-again flag so rules can pass again.
  static Future<void> allowAskingAgain() async {
    await _ensureReady();
    await instance.setNeverAskAgain(false);
  }

  /// Called when the native review API was invoked.
  static void onRequested(void Function() handler) {
    instance.on(
      callback: ReviewKitCallback.reviewRequested,
      handler: (_) => handler(),
    );
  }

  /// Called when rules blocked the prompt. [reason] explains why.
  static void onIneligible(void Function(ReviewReason reason) handler) {
    instance.on(
      callback: ReviewKitCallback.ineligible,
      handler: (data) {
        if (data is ReviewReason) handler(data);
      },
    );
  }

  static Future<void> _ensureReady() async {
    if (!instance._initialized) {
      await init();
    }
  }

  /// Initialize the engine. Prefer the static [ReviewKit.init] for new code.
  Future<void> initialize({
    required ReviewConfig config,
    List<ReviewRule>? rules,
    ReviewStorage? storage,
    String? appVersion,
    bool force = false,
  }) async {
    if (_initialized && !force) return;

    if (_initialized && force) {
      await _tearDown();
    }

    if (storage != null) {
      _storage = storage;
    } else {
      final prefsStorage = SharedPreferencesStorage();
      await prefsStorage.init();
      _storage = prefsStorage;
    }

    await _storage.setRequestedThisSession(false);

    _config = config;
    final effectiveRules =
        (rules == null || rules.isEmpty) ? defaultReviewRules() : rules;
    _ruleEngine = RuleEngine(_storage, effectiveRules);
    _usageTracker = UsageTracker(_storage);

    WidgetsBinding.instance.addObserver(this);
    _initialized = true;

    if (appVersion != null) {
      await _checkAppUpdate(appVersion);
    }

    if (_config.tracksLaunches) {
      await _trackLaunch();
    } else if (_config.minDaysSinceInstall != null) {
      await _ensureFirstOpenDates();
    }

    if (_config.tracksUsageTime) {
      _usageTracker!.startForegroundTracking();
    }
  }

  /// Register a callback handler for a [ReviewKitCallback] event.
  void on({
    required ReviewKitCallback callback,
    required void Function(dynamic) handler,
  }) {
    _callbacks.on(callback, handler);
  }

  /// Remove a previously registered callback handler.
  ///
  /// If [handler] is null, all handlers for this callback are removed.
  void off({
    required ReviewKitCallback callback,
    void Function(dynamic)? handler,
  }) {
    _callbacks.off(callback, handler);
  }

  void _debugLog(String message) {
    if (_config.debugMode == true) {
      debugPrint('[ReviewKit] $message');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_config.tracksUsageTime) return;
    final tracker = _usageTracker;
    if (tracker == null) return;

    if (state == AppLifecycleState.resumed) {
      tracker.onResumed();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      tracker.onBackgrounded();
    }
  }

  Future<void> _checkAppUpdate(String currentVersion) async {
    final lastVersion = _storage.getLastAppVersion();
    if (lastVersion != null && lastVersion != currentVersion) {
      await _storage.setLastAppUpdateDate(DateTime.now());
    }
    await _storage.setLastAppVersion(currentVersion);
  }

  Future<void> _ensureFirstOpenDates() async {
    if (_storage.getFirstLaunchDate() == null) {
      await _storage.setFirstLaunchDate(DateTime.now());
    }
    if (_storage.getInstallDate() == null) {
      await _storage.setInstallDate(DateTime.now());
    }
  }

  Future<void> _trackLaunch() async {
    final launches = _storage.getLaunchCount();
    await _storage.setLaunchCount(launches + 1);
    await _ensureFirstOpenDates();
    notifyListeners();
  }

  /// Record a custom event (for [EventRule] thresholds).
  Future<void> trackEvent(String eventName) async {
    if (!_initialized) return;
    await _storage.incrementEvent(eventName);
    notifyListeners();
  }

  /// Get all tracked custom events and their counts.
  Map<String, int> getEvents() {
    if (!_initialized) return const {};
    return _storage.getEvents();
  }

  /// Reset a specific event counter to zero.
  Future<void> resetEvent(String eventName) async {
    if (!_initialized) return;
    final events = _storage.getEvents();
    events.remove(eventName);
    await _storage.setEvents(events);
    notifyListeners();
  }

  /// Manually increment the launch counter.
  Future<void> incrementLaunchCount() async {
    if (!_initialized) return;
    final launches = _storage.getLaunchCount();
    await _storage.setLaunchCount(launches + 1);
    notifyListeners();
  }

  /// Persist whether this install should ever be prompted again.
  Future<void> setNeverAskAgain(bool value) async {
    _ensureInitialized();
    await _storage.setNeverAskAgain(value);
    notifyListeners();
  }

  /// Run all eligibility rules against the current config and data.
  ReviewEligibility checkEligibility() {
    _ensureInitialized();
    _usageTracker?.flush();
    _lastEligibility = _ruleEngine.checkEligibility(_config);
    return _lastEligibility!;
  }

  /// Get a detailed [ReviewReason] explaining the current eligibility state.
  ReviewReason getEligibilityReason() {
    _ensureInitialized();
    _usageTracker?.flush();
    _lastReason = _ruleEngine.getEligibilityReason(_config);
    return _lastReason!;
  }

  /// Attempt to request an in-app review, subject to all eligibility rules.
  ///
  /// Returns `true` if the native review API was invoked successfully.
  /// A `true` result means the OS API was called. Stores may still suppress
  /// the dialog due to quotas.
  Future<bool> maybeRequestReview() async {
    if (!_initialized || _isRequesting) return false;

    final eligibility = checkEligibility();

    if (!eligibility.eligible) {
      _lastReason = _ruleEngine.getEligibilityReason(_config);
      _debugLog('Ineligible:\n$_lastReason');
      _callbacks.emit(ReviewKitCallback.ineligible, _lastReason);
      _callbacks.emit(ReviewKitCallback.reviewSkipped, _lastReason);
      return false;
    }

    _callbacks.emit(ReviewKitCallback.eligible, eligibility);

    final available = await _nativeService.isAvailable();
    if (!available) {
      _debugLog('Native review API unavailable');
      _callbacks.emit(ReviewKitCallback.reviewUnavailable);
      _callbacks.emit(ReviewKitCallback.reviewSkipped);
      return false;
    }

    _isRequesting = true;
    notifyListeners();

    try {
      final success = await _nativeService.requestReview();
      if (success) {
        await _storage.setLastReviewRequestDate(DateTime.now());
        await _storage.setRequestedThisSession(true);
        _debugLog('Review API invoked');
        _callbacks.emit(ReviewKitCallback.reviewRequested);
        return true;
      }

      _debugLog('Review API request failed');
      _callbacks.emit(ReviewKitCallback.reviewUnavailable);
      _callbacks.emit(ReviewKitCallback.reviewSkipped);
      return false;
    } finally {
      _isRequesting = false;
      notifyListeners();
    }
  }

  /// Open the platform's store listing page.
  ///
  /// [appStoreId] is required on iOS and macOS. [microsoftStoreId] on Windows.
  Future<void> openStore({
    String appStoreId = '',
    String microsoftStoreId = '',
  }) async {
    if (!_initialized) return;
    await _nativeService.openStoreListing(
      appStoreId: appStoreId,
      microsoftStoreId: microsoftStoreId,
    );
    await _storage.setLastStoreRedirectDate(DateTime.now());
    _callbacks.emit(ReviewKitCallback.storeOpened);
  }

  /// Get a complete snapshot of all tracked statistics.
  ReviewStatistics getStatistics() {
    _ensureInitialized();
    final eligibility = checkEligibility();

    return ReviewStatistics(
      launchCount: _storage.getLaunchCount(),
      usageDurationSeconds: _storage.getUsageDuration(),
      eventTotals: Map.from(_storage.getEvents()),
      installDate: _storage.getInstallDate(),
      firstLaunchDate: _storage.getFirstLaunchDate(),
      lastReviewRequestDate: _storage.getLastReviewRequestDate(),
      lastStoreRedirectDate: _storage.getLastStoreRedirectDate(),
      lastAppUpdateDate: _storage.getLastAppUpdateDate(),
      cooldownActive: _isCooldownActive(),
      cooldownRemainingDays: _getCooldownRemaining(),
      isEligible: eligibility.eligible,
    );
  }

  bool _isCooldownActive() {
    final now = DateTime.now();

    if (_config.cooldownDaysAfterReview != null) {
      final lastReview = _storage.getLastReviewRequestDate();
      if (lastReview != null &&
          now.difference(lastReview).inDays <
              _config.cooldownDaysAfterReview!) {
        return true;
      }
    }

    if (_config.cooldownDaysAfterStoreRedirect != null) {
      final lastRedirect = _storage.getLastStoreRedirectDate();
      if (lastRedirect != null &&
          now.difference(lastRedirect).inDays <
              _config.cooldownDaysAfterStoreRedirect!) {
        return true;
      }
    }

    if (_config.oneRequestPerSession == true &&
        _storage.getRequestedThisSession()) {
      return true;
    }

    return false;
  }

  int? _getCooldownRemaining() {
    if (_config.cooldownDaysAfterReview == null) return null;
    final lastReview = _storage.getLastReviewRequestDate();
    if (lastReview == null) return null;

    final remaining = _config.cooldownDaysAfterReview! -
        DateTime.now().difference(lastReview).inDays;
    return remaining > 0 ? remaining : null;
  }

  /// Reset all counters, events, dates, cooldowns, and never-ask-again.
  Future<void> resetAll() async {
    if (!_initialized) return;
    _usageTracker?.flush();
    await _storage.resetAll();
    _lastEligibility = null;
    _lastReason = null;
    notifyListeners();
  }

  /// Reset the launch counter to zero.
  Future<void> resetLaunches() async {
    if (!_initialized) return;
    await _storage.setLaunchCount(0);
    notifyListeners();
  }

  /// Reset the usage time counter to zero.
  Future<void> resetUsageTime() async {
    if (!_initialized) return;
    _usageTracker?.clearElapsed();
    await _storage.setUsageDuration(0);
    notifyListeners();
  }

  /// Reset all custom event counters.
  Future<void> resetEvents() async {
    if (!_initialized) return;
    await _storage.resetEvents();
    notifyListeners();
  }

  /// Reset cooldowns so a review can be requested immediately.
  Future<void> resetCooldowns() async {
    if (!_initialized) return;
    await _storage.clearLastReviewRequestDate();
    await _storage.clearLastStoreRedirectDate();
    await _storage.setRequestedThisSession(false);
    notifyListeners();
  }

  /// Check if the native review API is available on this device.
  Future<bool> isNativeReviewAvailable() => _nativeService.isAvailable();

  /// Update the configuration and optionally the rule set at runtime.
  void updateConfig(ReviewConfig config, {List<ReviewRule>? rules}) {
    _ensureInitialized();
    final wasTracking = _config.tracksUsageTime;
    _config = config;

    if (rules != null) {
      final effectiveRules =
          rules.isEmpty ? defaultReviewRules() : rules;
      _ruleEngine = RuleEngine(_storage, effectiveRules);
    }

    if (wasTracking && !config.tracksUsageTime) {
      _usageTracker?.flush();
    } else if (!wasTracking && config.tracksUsageTime) {
      _usageTracker?.startForegroundTracking();
    }
    notifyListeners();
  }

  void _ensureInitialized() {
    if (!_initialized) {
      throw StateError(
        'ReviewKit has not been initialized. '
        'Call await ReviewKit.init(...) first, or ReviewKit.requestReview().',
      );
    }
  }

  Future<void> _tearDown() async {
    WidgetsBinding.instance.removeObserver(this);
    _usageTracker?.dispose();
    _usageTracker = null;
    _isRequesting = false;
    _lastEligibility = null;
    _lastReason = null;
    _callbacks.clear();
    _initialized = false;
  }

  /// Releases lifecycle observers and timers without disposing the singleton.
  Future<void> shutdown() async {
    await _tearDown();
  }

  /// Fully resets the singleton for unit tests.
  @visibleForTesting
  Future<void> resetForTesting() async {
    if (_initialized) {
      try {
        await _storage.resetAll();
      } catch (_) {}
    }
    await _tearDown();
  }
}
