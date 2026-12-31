# Changelog

All notable changes to this project will be documented in this file.

## [1.0.0]

### Added

- `ReviewKit.init()` / `ReviewKit.requestReview()` / `ReviewKit.track()`
- Lazy init: `await ReviewKit.requestReview()` works with no setup, and a later
  `init()` replaces those defaults
- `ReviewConfig` named fields and `recommended` defaults that accept overrides
- Auto-tracking inferred from the conditions you set
- Events, cooldowns, custom rules (added to the built-in ones), never-ask-again
- `openStoreListing()` returns whether the listing could be opened
- `ReviewDebugScreen` for QA, usable from `material_ui` and legacy apps
- Pluggable storage (SharedPreferences by default)
- Offline, no analytics
- Built on `material_ui`; requires Flutter 3.47 or newer

`requestReview()` returning `true` means the OS API was invoked. The store
may still hide the dialog because of quota. `onePerSession` is in-memory
only and resets each app start.
