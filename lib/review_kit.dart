/// ReviewKit (`review_kit`) - smart in-app review prompts for Flutter.
///
/// ```dart
/// import 'package:review_kit/review_kit.dart';
///
/// await ReviewKit.init(recommended: true);
/// await ReviewKit.requestReview();
/// ```
library;

export 'src/models/review_config.dart';
export 'src/models/review_eligibility.dart';
export 'src/models/review_kit_callback.dart';
export 'src/models/review_reason.dart';
export 'src/models/review_statistics.dart';

export 'src/services/review_storage.dart';
export 'src/services/in_memory_storage.dart';
export 'src/services/shared_preferences_storage.dart';

export 'src/rules/review_rule.dart';
export 'src/rules/default_rules.dart';
export 'src/rules/never_ask_again_rule.dart';
export 'src/rules/launch_rule.dart';
export 'src/rules/time_rule.dart';
export 'src/rules/session_rule.dart';
export 'src/rules/event_rule.dart';
export 'src/rules/cooldown_rule.dart';

export 'src/review_kit.dart';
export 'src/views/debug_screen.dart';
