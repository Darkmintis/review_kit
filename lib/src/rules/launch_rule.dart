import '../models/review_config.dart';
import '../services/review_storage.dart';
import 'review_rule.dart';

/// Evaluates launch-count eligibility.
///
/// Skips evaluation if [ReviewConfig.minLaunches] is unset.
class LaunchRule extends ReviewRule {
  @override
  String get name => 'Launch Count';

  @override
  bool evaluate(ReviewConfig config, ReviewStorage storage) {
    if (config.minLaunches == null) return true;
    return storage.getLaunchCount() >= config.minLaunches!;
  }

  @override
  String getFailureReason(ReviewConfig config, ReviewStorage storage) {
    if (config.minLaunches == null) return '';
    final launches = storage.getLaunchCount();
    if (launches < config.minLaunches!) {
      return 'App launches: $launches/${config.minLaunches}';
    }
    return '';
  }
}
