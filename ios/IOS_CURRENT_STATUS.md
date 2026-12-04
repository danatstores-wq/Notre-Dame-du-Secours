# Native iOS Current Status

Last checked: 2026-12-04
Branch: `ios-preparation`
Latest verified commit: `68517c8bf1b19229253b6e7349cfea90ec22ff11`

## Build verification

- GitHub Actions build #165 passed: Parish Life photo/voice-note UI and rendering changes compiled.
  - Run: https://github.com/danatstores-wq/Notre-Dame-du-Secours/actions/runs/47280887535
  - Commit: `9b9769cd35e753181c94d8a70d12f1c9bf47575e`
- GitHub Actions build #168 passed (run ID `47281859792`): notification registration state changes compiled.
  - Run: https://github.com/danatstores-wq/Notre-Dame-du-Secours/actions/runs/47281859792
  - Commit: `68517c8bf1b19229253b6e7349cfea90ec22ff11`
- These are simulator compile checks, not physical iPhone tests.

## Implemented native areas

- SwiftUI app foundation, iOS 16 target, bundle ID `com.notredamedusecours.parish`.
- Firebase Core, Authentication and Firestore integration using a locally supplied, uncommitted `GoogleService-Info.plist`.
- Existing-account sign-in, email verification checks and password reset. New account creation remains paused until parish-approved privacy policy and terms are supplied.
- Four bundled Bible language datasets (Arabic, English, French and Italian) and offline Bible reading.
- Guided Rosary with localized prayer text, visual bead progression and available bundled audio.
- Prayer Library with bundled fallback/merge, search and prayer favorites.
- Mass Schedule and Activities calendar, Announcements, Parish Life, Discover Our Faith.
- Prayer request submission/list and priest prayer-request administration.
- Saints Calendar, Light a Candle, Our Church.
- Priest administration screens for announcements, parish life and faith/prayer content.
- Notification inbox, preferences, device registration flow, notification tap routing and badge clearing.
- Parish Life photos and voice notes for Groups, Activities and Galleries; video remains its own section.
- Media display, video playback, download progress, sharing and Photos save flows.

## Confirmed gaps from source audit

1. Favorites are currently prayer-only. The app plan also calls for favorites for Rosary guides, announcements, Masses and activities.
2. Notification settings currently provide category toggles only. Personal reminder timing and quiet-hour controls are not present in the settings UI.
3. The settings/accessibility scope still needs a complete audit, including adjustable text size and a user-facing privacy notice/app-version area.
4. Rosary audio controls need a parity check against the planned play/pause/resume/stop/restart behavior and progress display.
5. The 2026/2027 Saints Calendar data range needs a plan for future-year updates; do not invent calendar entries.
6. The feature plan's support/privacy links and App Store metadata still need parish-approved content and review.

## Device and release validation still required

- Physical iPhone testing of authentication, all four languages/RTL, Bible offline reading, Rosary audio, prayer library, content refresh, prayer requests, priest controls, media upload/playback/download/share, microphone capture and push notifications.
- Confirm APNs delivery after Apple Developer enrollment and APNs credentials are configured. The notification Worker has not been changed.
- Apple signing, provisioning, archive build and TestFlight.
- App Store privacy disclosures, support URL, screenshots, age rating, review notes and reviewer account.
- Parish-approved privacy policy and terms before enabling new account registration.

## Media storage migration

Oracle VPS migration is pending the owner's VPS details. Keep ImageKit operational until the replacement API, access controls, TLS, backups, retention and Android/iOS compatibility are tested. Do not modify either Cloudflare Worker as part of this migration without explicit approval.

## Isolation and safety

All native iOS work remains on `ios-preparation`. Do not merge to `main`, deploy Pages, modify Android production code, change Firebase production settings, or modify either Cloudflare Worker without explicit approval.
