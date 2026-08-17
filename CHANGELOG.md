## 1.0.0

First release of `review_kit`.

Native Google Play and App Store review prompts, with eligibility so you
ask at the right moment.

- `ReviewKit.init()` / `ReviewKit.requestReview()` / `ReviewKit.track()`
- Lazy init: `await ReviewKit.requestReview()` works with no setup
- `ReviewConfig` named fields and `ReviewConfig.recommended`
- Auto-tracking inferred from the conditions you set
- Events, cooldowns, custom rules, never-ask-again
- `ReviewDebugScreen` for QA
- Pluggable storage (SharedPreferences by default)
- Offline, no analytics

`requestReview()` returning `true` means the OS API was invoked. The store
may still hide the dialog because of quota. `onePerSession` is in-memory
only and resets each app start.
