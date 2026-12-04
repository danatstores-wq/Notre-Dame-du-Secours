# Native iOS Current Status

Last verified: 2026-12-04
Working branch: `ios-preparation`
Verified branch commit: `838c7cd21bb6bb8311c9b3fe1074d9ef6690a362`

## Build verification

- **GitHub Actions iOS Simulator build #193 succeeded** on 2026-12-04.
- Run: https://github.com/danatstores-wq/Notre-Dame-du-Secours/actions/runs/47292534094
- The workflow completed Firebase plist validation, Xcode selection, XcodeGen project generation, Swift compilation, simulator app validation, and artifact upload.
- Artifact: `notre-dame-du-secours-ios-simulator` (56.7 MB; available until 2026-12-18).
- Artifact SHA-256: `a0872842812a846feea3833d84bc9c1077e324b4c93a5d8d681191e9de92f7be`.
- This verifies compilation for the iOS Simulator only. It is not a signed iPhone build, does not verify APNs delivery, and does not constitute TestFlight or App Store readiness.

## Implemented native app functionality

The current SwiftUI source includes:

- Native SwiftUI app, iOS 16 deployment target, bundle ID `com.notredamedusecours.parish`, XcodeGen project, and isolated macOS simulator workflow.
- Firebase Core/Auth/Firestore integration using the existing parish Firebase project and a private, locally generated `GoogleService-Info.plist`.
- Existing email/password account sign-in, verified-email checks, sign-out, and priest identity checks. New account registration remains disabled until parish-approved privacy policy and terms are provided.
- Four bundled Catholic Bible datasets (Arabic, English, French, Italian), book/chapter navigation, and offline chapter reading.
- Guided Rosary with mystery selection, localized sequence, bead progression, bundled audio, play/pause/resume/stop, seek/progress, and guided auto-play.
- Prayer Library with bundled fallback, Firestore content merge, search/display, and prayer favorites.
- Mass Schedule and Activities calendar with local reminders (one day before, one hour before, or at event time), reminder cancellation, and a personal reminder list.
- Priest Announcements and voice-message playback.
- Parish Life groups, activities, galleries/photos, and video display.
- Discover Our Faith, Our Church, Saints Calendar (bundled 2026/2027 data), and Light a Candle.
- Prayer request submission and personal request/reply list; priest-only request moderation.
- Priest control screens for announcements, parish life, prayer library/faith content, Mass schedule, and prayer requests.
- Notification inbox, read-state handling, category preferences, device registration flow, notification routing, and badge clearing.
- ImageKit media upload integration, media display/playback, download/share/save flows, and native voice-note support in the source.
- Arabic RTL and English/French/Italian LTR language support.

## Remaining source/product work before a release candidate

1. **Favorites scope:** the current saved-favorites store covers prayers. Favorites for Rosary guides, announcements, Masses, and activities are not yet implemented.
2. **Settings/accessibility:** the home gear currently selects language. A complete settings area with adjustable in-app text sizing and a user-facing privacy/app-version page is still outstanding.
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

- The iOS branch remains isolated. The latest comparison reports `ios-preparation` is 208 commits ahead and 23 commits behind `main`; the branches have diverged from their merge base.
- Do not merge the branch blindly. Review and reconcile the 23 newer `main` commits, then re-run the simulator build and device tests.
- Do not merge into `main`, deploy Pages, alter Android, change Firestore production rules/settings, or modify either Cloudflare Worker without explicit approval.
- The ImageKit Worker and notification Worker remain separate and untouched.
- Oracle VPS media migration is a separate planned task. Keep ImageKit in place until the replacement API, access control, TLS, backups, retention, and cross-platform compatibility are tested.

## Current release assessment

The native iOS project now compiles successfully for the simulator and contains the major parish feature screens. It is **not yet a signed, device-tested release candidate**. The remaining work is a combination of the source/product items above and Apple-account/device-dependent validation.
