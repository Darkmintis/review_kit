import '../models/review_config.dart';
import '../services/review_storage.dart';
import 'review_rule.dart';

/// Evaluates minimum total foreground usage time.
///
/// Skips evaluation if [ReviewConfig.minTotalUsageSeconds] is unset.
class SessionRule extends ReviewRule {
  @override
  String get name => 'Usage Time';

  @override
  bool evaluate(ReviewConfig config, ReviewStorage storage) {
    if (config.minTotalUsageSeconds == null) return true;
    return storage.getUsageDuration() >= config.minTotalUsageSeconds!;
  }

  @override
  String getFailureReason(ReviewConfig config, ReviewStorage storage) {
    if (config.minTotalUsageSeconds == null) return '';
    final usage = storage.getUsageDuration();
    if (usage < config.minTotalUsageSeconds!) {
      final minutes = (usage / 60).round();
      final minMinutes = (config.minTotalUsageSeconds! / 60).round();
      return 'Usage time: ${minutes}m / ${minMinutes}m';
    }
    return '';
  }
}
