import 'review_storage.dart';

/// Tracks manual sessions and foreground usage time using wall-clock timestamps.
///
/// Persists elapsed seconds into [ReviewStorage]. Call [flush] before reading
/// eligibility so in-progress foreground time is included.
class UsageTracker {
  final ReviewStorage _storage;

  bool _sessionActive = false;
  DateTime? _sessionStartedAt;

  DateTime? _foregroundStartedAt;
  bool _isInForeground = false;

  final DateTime Function() _now;

  // Time not yet persisted because it is less than a whole second.
  Duration _carry = Duration.zero;

  /// Creates a tracker bound to [storage]. [clock] is for tests.
  UsageTracker(this._storage, {DateTime Function()? clock})
    : _now = clock ?? DateTime.now;

  /// Whether a manual session started with [startSession] is active.
  bool get isSessionActive => _sessionActive;

  /// Whether the app is currently considered foregrounded for auto tracking.
  bool get isInForeground => _isInForeground;

  /// Begin automatic foreground ticking.
  void startForegroundTracking() {
    _isInForeground = true;
    _foregroundStartedAt ??= _now();
  }

  /// Handle app resume. Resume the foreground clock.
  void onResumed() {
    _isInForeground = true;
    _foregroundStartedAt ??= _now();
  }

  /// Handle app background/inactive. Persist elapsed foreground time.
  void onBackgrounded() {
    _isInForeground = false;
    flush();
  }

  /// Persist accumulated foreground and session seconds.
  void flush() {
    final now = _now();
    var elapsed = _carry;

    void add(DateTime since) {
      final span = now.difference(since);
      if (!span.isNegative) elapsed += span;
    }

    if (_foregroundStartedAt != null) {
      add(_foregroundStartedAt!);
      _foregroundStartedAt = _isInForeground ? now : null;
    }

    if (_sessionActive && _sessionStartedAt != null) {
      add(_sessionStartedAt!);
      _sessionStartedAt = now;
    }

    final seconds = elapsed.inSeconds;
    _carry = elapsed - Duration(seconds: seconds);
    if (seconds > 0) {
      _storage.setUsageDuration(_storage.getUsageDuration() + seconds);
    }
  }

  /// Persist and clear accumulated foreground seconds.
  ///
  /// Kept for existing call sites. Prefer [flush].
  void flushForegroundTime() => flush();

  /// Start a manual usage session.
  ///
  /// When [trackSessionCount] is true, increments the persisted session
  /// counter. When [trackUsageTime] is true and the app is not already
  /// foreground-tracked, starts a session clock.
  ///
  /// Returns `true` if a new session was started.
  Future<bool> startSession({
    required bool trackSessionCount,
    required bool trackUsageTime,
  }) async {
    if (_sessionActive) return false;

    _sessionActive = true;

    if (trackSessionCount) {
      final sessions = _storage.getSessionCount();
      await _storage.setSessionCount(sessions + 1);
    }

    if (trackUsageTime && !_isInForeground) {
      _sessionStartedAt = _now();
    } else {
      _sessionStartedAt = null;
    }

    return true;
  }

  /// End the manual session and flush session usage time when enabled.
  Future<void> endSession({required bool trackUsageTime}) async {
    if (!_sessionActive) return;

    if (trackUsageTime) {
      flush();
    }

    _sessionActive = false;
    _sessionStartedAt = null;
  }

  /// Clear in-memory elapsed counters (does not clear persisted storage).
  void clearElapsed() {
    _carry = Duration.zero;
    _foregroundStartedAt = _isInForeground ? _now() : null;
    _sessionStartedAt = _sessionActive ? _now() : null;
  }

  /// Cancel clocks and reset in-memory session state.
  void dispose() {
    flush();
    _sessionActive = false;
    _sessionStartedAt = null;
    _foregroundStartedAt = null;
    _isInForeground = false;
  }
}
