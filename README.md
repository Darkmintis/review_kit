# ReviewKit (`review_kit`)

[![pub package](https://img.shields.io/pub/v/review_kit.svg)](https://pub.dev/packages/review_kit)
[![Flutter](https://img.shields.io/badge/Flutter-3.16%2B-blue)](https://flutter.dev)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

The same native Google Play and App Store dialog as
[`in_app_review`](https://pub.dev/packages/in_app_review), plus eligibility so
you prompt at the right moment instead of burning the OS quota on day one.

## Why ReviewKit

[`in_app_review`](https://pub.dev/packages/in_app_review) is the native plugin.
This package uses it. The extra job is the part every app copies anyway:

- Do not ask on the first few launches
- Do not ask again for weeks after a prompt
- Ask after a happy event (purchase, level complete), not a button
- Tell QA *why* the dialog did not appear

Alternatives worth knowing: `rate_my_app` also offers its own rating dialogs,
and `advanced_in_app_review` covers persistent conditions and diagnostics too.
ReviewKit's angle is a small API with custom rules, pluggable storage and a
built-in debug screen. It shows no UI of its own apart from that screen.

Drop-in (no rules, same as calling `in_app_review` directly):

```dart
await ReviewKit.requestReview();
```

## Installation

Requires Flutter 3.47 or newer.

```yaml
dependencies:
  review_kit: ^1.0.0
  material_ui: ^1.14.0 # used by the snippets below
```

```bash
flutter pub get
```

## Quick start

```dart
import 'package:material_ui/material_ui.dart';
import 'package:review_kit/review_kit.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await ReviewKit.init(
    minLaunches: 4,
    minDaysInstalled: 3,
    cooldown: Duration(days: 60),
  );

  runApp(const MyApp());
}

// Later, after a natural win:
Future<void> onLevelComplete() => ReviewKit.requestReview();
```

`MyApp` is your own app widget.

Setting `minLaunches` counts launches automatically. Unset conditions are
not enforced.

### Recommended defaults

```dart
await ReviewKit.init(recommended: true);
```

Waits for 4 launches and 3 days, one prompt per process, then 60 days of
cooldown. Anything you also pass overrides the default:

```dart
await ReviewKit.init(
  recommended: true,
  minLaunches: 10,
  events: {'purchase_made': 2},
);
```

## Configuration

```dart
await ReviewKit.init(
  config: ReviewConfig(
    minLaunches: 4,
    minDaysInstalled: 3,
    minUsage: Duration(minutes: 10),
    cooldown: Duration(days: 60),
    storeCooldown: Duration(days: 7),
    onePerSession: true,
    events: {'purchase_made': 2},
    debug: true,
  ),
);
```

| `ReviewConfig` field | Effect | Default |
|----------------------|--------|---------|
| `minLaunches` | Launches before asking | not enforced |
| `minDaysInstalled` | Days since first open | not enforced |
| `minUsage` | Total foreground time | not enforced |
| `events` | Named event counts | not enforced |
| `cooldown` | Wait after a prompt, in whole days (rounded up) | none |
| `storeCooldown` | Wait after opening the store listing | none |
| `onePerSession` | One prompt per process | off |
| `minDaysSinceLastUpdate` | Quiet period after an app update | not enforced |
| `debug` | Log why a prompt was skipped | off |

`minDaysSinceLastUpdate` needs your app version so an update can be noticed:

```dart
await ReviewKit.init(
  config: ReviewConfig(minDaysSinceLastUpdate: 3),
  appVersion: '2.1.0', // your current version
);
```

Pass either `config` or the individual arguments to `init`, not both.

## Happy-moment events

```dart
await ReviewKit.track('purchase_made');
await ReviewKit.requestReview();
```

## Custom rules

Your rules are checked in addition to the built-in ones.

```dart
await ReviewKit.init(
  recommended: true,
  rules: [
    CustomReviewRule.check(
      'User opted in',
      () => userHasOptedIn,
      whenFailed: 'User has not opted in',
    ),
  ],
);
```

## Callbacks

```dart
ReviewKit.onRequested(() => debugPrint('Native API invoked'));

ReviewKit.onIneligible((reason) {
  debugPrint('Skipped:\n$reason');
});
```

`requestReview()` returning `true` means the OS API was called. The store
may still hide the dialog because of quota.

## Never ask again

```dart
await ReviewKit.declineForever();
await ReviewKit.allowAskingAgain();
```

A declined user stays declined, whatever rules you pass.

A Settings "Rate us" button should call `openStoreListing` instead. That
path is not quota-limited. Do not put `requestReview` behind a button.

## Debug screen

It works when pushed from a `material_ui` app or a legacy `MaterialApp`. Keep it
out of release builds (for example behind `kDebugMode`).

```dart
Navigator.push(
  context,
  MaterialPageRoute(builder: (_) => const ReviewDebugScreen()),
);
```

## Store listing

On iOS and macOS, pass your numeric App Store ID:

```dart
final opened = await ReviewKit.openStoreListing(appStoreId: '123456789');
if (!opened) {
  // Show your own fallback.
}
```

## Storage

SharedPreferences by default. `InMemoryStorage` for tests. Implement
`ReviewStorage` for a custom backend.

```dart
await ReviewKit.init(
  recommended: true,
  storage: InMemoryStorage(),
);
```

## Platform support

| Platform | In-app review |
|----------|----------------|
| Android | Yes |
| iOS (10.3+) | Yes |
| macOS (10.14+) | Yes |
| Windows | No dialog; `openStoreListing(microsoftStoreId: ...)` only |
| Web / Linux | No |

`onePerSession` is in memory only and resets each app start.

## Limitations

- The stores decide whether the dialog appears, and do not tell the app.
- Android shows it only for apps installed from Google Play.
- Counters live on the device and reset when the app is uninstalled.
- If the device clock was moved back, waiting periods restart from the current
  time.

## Example

See the [`example/`](example/) app.

## Privacy

- Fully offline
- No analytics or telemetry
- No network requests from this package
- Local storage only (SharedPreferences by default)

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

MIT
