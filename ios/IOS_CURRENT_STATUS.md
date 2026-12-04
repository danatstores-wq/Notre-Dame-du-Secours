# Native iOS Current Status

Last verified: 2026-12-04
Working branch: `ios-preparation`
Latest source commit before remember-me parity update: `cceddcc7e8f46c220e4e595806e92344e59d8afc`

## Build verification

- **GitHub Actions iOS Simulator build #207 succeeded** on 2026-12-04 for commit `19d2ecbf39e7074aae3c9ba14e1e1fff5a53df19`. It verified the settings, notification-token, calendar-404 and synchronized-rules changes. A new build is required for the remember-me parity update committed afterward.
- Run: https://github.com/danatstores-wq/Notre-Dame-du-Secours/actions/runs/47300798530
- The workflow completed Firebase configuration, Xcode selection, XcodeGen project generation, simulator compilation, artifact upload, and removal of the temporary Firebase configuration.
- Artifact: `notre-dame-du-secours-ios-simulator` (56.7 MB; available until 2026-12-18).
- Artifact SHA-256: `b4bf11e973205db0a317cbdfe0ec56d002d2c470d2a11beefd406477cb6653b9`.
- This verifies compilation for the iOS Simulator only. It is not a signed iPhone build, does not verify APNs delivery, and does not constitute TestFlight or App Store readiness.

## Implemented native app functionality

The current SwiftUI source includes:

- Native SwiftUI app, iOS 16 deployment target, bundle ID `com.notredamedusecours.parish`, XcodeGen project, and isolated macOS simulator workflow.
- Firebase Core/Auth/Firestore integration using the existing parish Firebase project and a private, locally generated `GoogleService-Info.plist`.
- Existing email/password account sign-in, verified-email checks, sign-out, and priest identity checks. The localized Remember me option now matches Android: enabled by default; when disabled, the iOS session is cleared on the next app launch. New account registration remains disabled until parish-approved privacy policy and terms are provided.
- Four bundled Catholic Bible datasets (Arabic, English, French, Italian), book/chapter navigation, and offline chapter reading.
- Guided Rosary with mystery selection, localized sequence, bead progression, bundled audio, play/pause/resume/stop, seek/progress, and guided auto-play.
- Prayer Library with bundled fallback, Firestore content merge, search/display, and prayer favorites.
- Mass Schedule and Activities calendar with local reminders (one day before, one hour before, or at event time), reminder cancellation, and a personal reminder list.
- Priest Announcements and voice-message playback.
- Parish Life groups, activities, galleries/photos, and video display.
- Discover Our Faith, Our Church, Saints Calendar (bundled 2026/2027 data with an online repository-data fallback for other years), and Light a Candle.
- Native App Settings screen with persisted Small / Normal / Large Dynamic Type choices, app version/build display, and translated privacy-status information in Arabic, English, French, and Italian.
- Prayer request submission and personal request/reply list; priest-only request moderation.
- Priest control screens for announcements, parish life, prayer library/faith content, Mass schedule, and prayer requests.
- Notification inbox, read-state handling, category preferences, device registration flow, notification routing, and badge clearing.
- ImageKit media upload integration, media display/playback, download/share/save flows, and native voice-note support in the source.
- Arabic RTL and English/French/Italian LTR language support.

## Final source audit completed on 2026-12-04

- Fixed the notification badge-sync authorization header in `ParishBackend.swift`: the request now interpolates and sends the current Firebase ID token correctly.
- Updated the native Saints Calendar so an HTTP 404 for a year without a published JSON file is shown as calendar data not yet available, rather than a misleading internet-connection failure.
- Copied the latest `firestore.rules` from `main` into this preparation branch only. This includes the missing-`prayerBlocked` field fix for prayer-request submission. No production rules were deployed or changed by this branch synchronization.
- Audited the 23 commits that were on `main` but not on this branch. They do not change native iOS source. All 308 Bible files have identical Git blob SHAs across branches; each of the four language indexes contains 73 books.
- The repository currently publishes Saints Calendar data only for 2026 and 2027. There is no verified 2028 file, so future-year observances must wait for approved data rather than being generated or guessed.
- The website/Android reminder changes were not copied into Swift: the iOS app already has native local reminders with one-day, one-hour, and event-time choices, replacement/cancellation, and local preference handling.

The source-level Remember me parity update is committed on `ios-preparation` and requires a fresh simulator workflow to finish before it can be marked build-verified.

## Remaining source/product work before a release candidate

1. **Favorites scope:** the current saved-favorites store covers prayers. Favorites for Rosary guides, announcements, Masses, and activities are not yet implemented.
2. **Accessibility refinement:** the settings screen now exposes the system Dynamic Type sizes. Some custom fixed-layout components may need individual accessibility-size adjustments after physical-device review.
3. **Policy/support:** obtain parish-approved privacy policy, terms, and support URL. Do not invent legal/policy wording or enable new-account registration before approval.
4. **Calendar maintenance:** the native calendar currently bundles 2026 and 2027. Future-year content needs approved source data; do not fabricate saints or observances.
5. **App Store assets:** final app icon, launch screen, screenshots, description, keywords, age-rating answers, privacy nutrition labels, support/privacy URLs, review notes, and reviewer access instructions remain to be prepared.
6. **Device archive pipeline:** the current GitHub workflow builds an unsigned simulator app only. A signed iPhone archive/TestFlight workflow still needs Apple signing credentials and provisioning.

## External requirements and physical-device validation

These cannot be proven by the simulator workflow and require the owner's Apple account/device:

- Active Apple Developer Program membership and access to App Store Connect.
- Register App ID `com.notredamedusecours.parish` and enable Push Notifications.
- Create an APNs authentication key and configure the existing notification Worker with the required APNs values (`APNS_TEAM_ID`, `APNS_KEY_ID`, `APNS_PRIVATE_KEY`, `APNS_BUNDLE_ID`). The Worker has not been changed.
- Create the distribution certificate and provisioning profile, then configure protected GitHub signing secrets.
- Install and test on a physical iPhone: sign-in/verification, all four languages and RTL, Bible offline, Rosary audio, prayer library, live content, prayer request submission/replies, priest controls, media upload/playback/download/share, microphone recording, notification permission/taps, and local reminders.
- Verify push delivery end-to-end on a physical device, including notification tap routing and badge clearing.
- Archive, validate, upload to TestFlight, and complete the review test cycle before App Store submission.

## Branch and production safety

- The iOS branch remains isolated. The 23 main-only commits were reviewed; none changes native iOS source. The shared Firestore rules file has been synchronized, and Bible files already match exactly. No wholesale merge is needed.
- Do not merge the branch into `main` without explicit approval. The 23 main-only commits have been reviewed and the shared rules fix is synchronized; the latest simulator build must pass for the Remember me parity update.
- Do not merge into `main`, deploy Pages, alter Android, change Firestore production rules/settings, or modify either Cloudflare Worker without explicit approval.
- The ImageKit Worker and notification Worker remain separate and untouched.
- Oracle VPS media migration is a separate planned task. Keep ImageKit in place until the replacement API, access control, TLS, backups, retention, and cross-platform compatibility are tested.

## Current release assessment

The native iOS project compiled successfully in build #207 before the Remember me parity update. A fresh simulator build is required to verify that latest change. It is **not yet a signed, device-tested release candidate**. The remaining work is a combination of the source/product items above and Apple-account/device-dependent validation.
