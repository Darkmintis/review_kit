# ReviewKit (`review_kit`)

[![pub package](https://img.shields.io/pub/v/review_kit.svg)](https://pub.dev/packages/review_kit)
[![Flutter](https://img.shields.io/badge/Flutter-3.16%2B-blue)](https://flutter.dev)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

The same native Google Play and App Store dialog as
[`in_app_review`](https://pub.dev/packages/in_app_review), plus eligibility so
you prompt at the right moment instead of burning the OS quota on day one.

## Why not just `in_app_review`?

[`in_app_review`](https://pub.dev/packages/in_app_review) is the native plugin.
This package uses it. The extra job is the part every app copies anyway:

- Do not ask on the first few launches
- Do not ask again for weeks after a prompt
- Ask after a happy event (purchase, level complete), not a button
- Tell QA *why* the dialog did not appear

Drop-in (no rules, same as calling `in_app_review` directly):

```dart
await ReviewKit.requestReview();
```

## Installation

```yaml
dependencies:
  review_kit: ^1.0.0
```

```bash
flutter pub get
```

## Quick start

```dart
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
await ReviewKit.requestReview();
```

Setting `minLaunches` counts launches automatically. Unset conditions are
not enforced.

### Recommended defaults

```dart
await ReviewKit.init(recommended: true);
```

Waits for 4 launches and 3 days, one prompt per process, then 60 days of
cooldown.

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

## Happy-moment events

```dart
await ReviewKit.track('purchase_made');
await ReviewKit.requestReview();
```

## Custom rules

```dart
await ReviewKit.init(
  recommended: true,
  rules: [
    ...defaultReviewRules(),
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

A Settings "Rate us" button should call `openStoreListing` instead. That
path is not quota-limited.

## Debug screen

```dart
Navigator.push(
  context,
  MaterialPageRoute(builder: (_) => const ReviewDebugScreen()),
);
```

## Store listing

On iOS and macOS, pass your numeric App Store ID:

```dart
await ReviewKit.openStoreListing(appStoreId: '123456789');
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
| Android (API 21+) | Yes |
| iOS (10.3+) | Yes |
| macOS (10.14+) | Yes |
| Web / Windows / Linux | Dialog unsupported (`openStoreListing` still works where the store exists) |

`onePerSession` is in memory only and resets each app start.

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
