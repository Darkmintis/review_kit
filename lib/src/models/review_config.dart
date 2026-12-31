/// Immutable configuration for review eligibility.
///
/// Every field is optional. Unset conditions are not enforced.
/// Setting [minLaunches] or [minTotalUsageSeconds] also turns on the matching
/// auto-tracker unless you set it to `false`.
///
/// ```dart
/// await ReviewKit.init(
///   minLaunches: 4,
///   minDaysInstalled: 3,
///   cooldown: Duration(days: 60),
/// );
/// ```
class ReviewConfig {
  /// Minimum app launches required before asking for a review.
  final int? minLaunches;

  /// Minimum days since the app was first opened.
  final int? minDaysSinceInstall;

  /// Minimum days since the last app update was detected.
  final int? minDaysSinceLastUpdate;

  /// Minimum total usage time in seconds before review is eligible.
  final int? minTotalUsageSeconds;

  /// Cooldown in days after a review request before another can be made.
  final int? cooldownDaysAfterReview;

  /// Cooldown in days after a store listing redirect.
  final int? cooldownDaysAfterStoreRedirect;

  /// Allow only one review request until the app process is killed.
  final bool? oneRequestPerSession;

  /// Enables diagnostic logs and richer [ReviewDebugScreen] output.
  final bool? debugMode;

  /// Automatically count launches on init.
  ///
  /// When null, launches are tracked if [minLaunches] is set.
  final bool? autoTrackLaunches;

  /// Automatically record foreground usage time.
  ///
  /// When null, usage is tracked if [minTotalUsageSeconds] is set.
  final bool? autoTrackUsageTime;

  /// Named event thresholds, e.g. `{'purchase_made': 2}`.
  final Map<String, int>? eventThresholds;

  /// Creates a config. Only pass the conditions you care about.
  ///
  /// [cooldown] and [storeCooldown] are counted in whole days, rounded up.
  factory ReviewConfig({
    int? minLaunches,
    int? minDaysInstalled,
    int? minDaysSinceLastUpdate,
    Duration? minUsage,
    int? minTotalUsageSeconds,
    Duration? cooldown,
    int? cooldownDaysAfterReview,
    Duration? storeCooldown,
    int? cooldownDaysAfterStoreRedirect,
    bool? onePerSession,
    bool? debug,
    bool? autoTrackLaunches,
    bool? autoTrackUsageTime,
    Map<String, int>? events,
  }) {
    return ReviewConfig._(
      minLaunches: minLaunches,
      minDaysSinceInstall: minDaysInstalled,
      minDaysSinceLastUpdate: minDaysSinceLastUpdate,
      minTotalUsageSeconds: minUsage?.inSeconds ?? minTotalUsageSeconds,
      cooldownDaysAfterReview: _days(cooldown) ?? cooldownDaysAfterReview,
      cooldownDaysAfterStoreRedirect:
          _days(storeCooldown) ?? cooldownDaysAfterStoreRedirect,
      oneRequestPerSession: onePerSession,
      debugMode: debug,
      autoTrackLaunches: autoTrackLaunches,
      autoTrackUsageTime: autoTrackUsageTime,
      eventThresholds: events,
    );
  }

  static int? _days(Duration? duration) => duration == null
      ? null
      : (duration.inMicroseconds / Duration.microsecondsPerDay).ceil();

  const ReviewConfig._({
    this.minLaunches,
    this.minDaysSinceInstall,
    this.minDaysSinceLastUpdate,
    this.minTotalUsageSeconds,
    this.cooldownDaysAfterReview,
    this.cooldownDaysAfterStoreRedirect,
    this.oneRequestPerSession,
    this.debugMode,
    this.autoTrackLaunches,
    this.autoTrackUsageTime,
    this.eventThresholds,
  });

  /// 4 launches, 3 days, one prompt per process, 60-day cooldown.
  static const recommended = ReviewConfig._(
    minLaunches: 4,
    minDaysSinceInstall: 3,
    cooldownDaysAfterReview: 60,
    oneRequestPerSession: true,
  );

  /// Whether launch counting should run for this config.
  bool get tracksLaunches => autoTrackLaunches ?? (minLaunches != null);

  /// Whether foreground usage time should be recorded for this config.
  bool get tracksUsageTime =>
      autoTrackUsageTime ?? (minTotalUsageSeconds != null);
}
