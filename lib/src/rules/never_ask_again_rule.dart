import '../models/review_config.dart';
import '../services/review_storage.dart';
import 'review_rule.dart';

/// Blocks review prompts after [ReviewKit.declineForever] (or a stored flag).
class NeverAskAgainRule extends ReviewRule {
  @override
  String get name => 'Never Ask Again';

  @override
  bool evaluate(ReviewConfig config, ReviewStorage storage) =>
      !storage.getNeverAskAgain();

  @override
  String getFailureReason(ReviewConfig config, ReviewStorage storage) =>
      storage.getNeverAskAgain()
          ? 'User chose not to be asked again'
          : '';
}
