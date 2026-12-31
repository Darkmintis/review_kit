import 'cooldown_rule.dart';
import 'event_rule.dart';
import 'launch_rule.dart';
import 'never_ask_again_rule.dart';
import 'review_rule.dart';
import 'session_rule.dart';
import 'time_rule.dart';

/// The built-in rules. [ReviewKit] always applies them; rules you pass to
/// [ReviewKit.init] are added on top.
///
/// Rules whose config fields are unset are no-ops, so this set is safe for
/// every configuration. [NeverAskAgainRule] makes sure a declined prompt stays
/// declined.
List<ReviewRule> defaultReviewRules() => [
  NeverAskAgainRule(),
  LaunchRule(),
  TimeRule(),
  SessionRule(),
  EventRule(),
  CooldownRule(),
];
