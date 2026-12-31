import '../models/review_config.dart';
import '../services/review_storage.dart';
import 'review_rule.dart';

/// Evaluates time-based eligibility: days since first open, and days since
/// the last recorded app update.
///
/// Each condition runs only if the matching [ReviewConfig] field is set.
/// A missing install date fails a required days-since-install check. A missing
/// update date means no update has been seen, so that check passes.
class TimeRule extends ReviewRule {
  @override
  String get name => 'Time Conditions';

  @override
  bool evaluate(ReviewConfig config, ReviewStorage storage) {
    final now = DateTime.now();

    if (config.minDaysSinceInstall != null) {
      final installDate = storage.getInstallDate();
      if (installDate == null) return false;
      if (now.difference(installDate).inDays < config.minDaysSinceInstall!) {
        return false;
      }
    }

    if (config.minDaysSinceLastUpdate != null) {
      final lastUpdate = storage.getLastAppUpdateDate();
      if (lastUpdate != null &&
          now.difference(lastUpdate).inDays < config.minDaysSinceLastUpdate!) {
        return false;
      }
    }

    return true;
  }

  @override
  String getFailureReason(ReviewConfig config, ReviewStorage storage) {
    final now = DateTime.now();
    final reasons = <String>[];

    if (config.minDaysSinceInstall != null) {
      final installDate = storage.getInstallDate();
      if (installDate == null) {
        reasons.add(
          'Days since install: unknown (install date not set)/${config.minDaysSinceInstall}',
        );
      } else {
        final daysSince = now.difference(installDate).inDays;
        if (daysSince < config.minDaysSinceInstall!) {
          reasons.add(
            'Days since install: $daysSince/${config.minDaysSinceInstall}',
          );
        }
      }
    }

    if (config.minDaysSinceLastUpdate != null) {
      final lastUpdate = storage.getLastAppUpdateDate();
      if (lastUpdate != null) {
        final daysSince = now.difference(lastUpdate).inDays;
        if (daysSince < config.minDaysSinceLastUpdate!) {
          reasons.add(
            'Days since last update: $daysSince/${config.minDaysSinceLastUpdate}',
          );
        }
      }
    }

    return reasons.isNotEmpty ? reasons.join('\n') : '';
  }
}
