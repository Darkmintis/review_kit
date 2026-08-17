# ReviewKit example

A small app that shows which `review_kit` rules are passing and how to
satisfy them.

```bash
cd example
flutter pub get
flutter run
```

1. **Complete task** twice (this is `ReviewKit.track`)
2. **Request review** when the banner says Eligible
3. **Reset demo** to try again

The debug icon opens `ReviewDebugScreen` (counters, dates, resets).
