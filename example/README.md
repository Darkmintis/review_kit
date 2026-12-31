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

The debug icon opens `ReviewDebugScreen` (counters, dates, resets). **Never ask
again** blocks the prompt until **Reset demo**.

On a real Android phone, Google Play only shows the review dialog to apps
installed from Play (for example through an internal test track). With a
`flutter run` build the API call succeeds but no dialog appears, and the store
listing for this example id does not exist.
