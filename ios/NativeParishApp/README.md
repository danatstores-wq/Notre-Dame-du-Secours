# Native iOS app — Notre-Dame-du-Secours

This is a separate native SwiftUI iOS application. It does not replace the parish website or Android application.

## Project

- iOS deployment target: 16.0
- Bundle identifier: `com.notredamedusecours.parish`
- UI: SwiftUI
- Project generation: XcodeGen
- Firebase: existing parish Firebase project, using a private `Config/GoogleService-Info.plist`
- Build workflow: GitHub Actions on macOS; simulator build only, no EAS and no production deployment

## Implemented functionality

- Arabic, English, French, and Italian UI with Arabic right-to-left layout.
- Existing Firebase email/password sign-in, verified-email checks, and priest authorization.
- Four locally bundled Catholic Bible datasets and offline reading.
- Guided Rosary with mysteries, bead progression, bundled audio controls, and guided playback.
- Prayer Library with bundled fallback and Firestore content synchronization.
- Mass Schedule and Activities calendar with personal local reminders and cancellation.
- Priest Announcements and voice-message playback.
- Parish Life groups, activities, photo galleries, and video display.
- Discover Our Faith, Our Church, Saints Calendar (2026/2027 bundled data), and Light a Candle.
- Prayer request submission, personal request/reply list, and priest-only moderation.
- Priest content administration for announcements, parish life, prayer/faith content, and Mass schedule.
- Notification inbox, preferences, device registration flow, tap routing, and badge clearing.
- ImageKit media upload integration, media display/playback, download/share/save flows, and voice-note support.
- Prayer favorites.

## Build verification

The iOS Simulator workflow succeeded on 2026-12-04:

- Workflow run #193: https://github.com/danatstores-wq/Notre-Dame-du-Secours/actions/runs/47292534094
- Branch commit: `838c7cd21bb6bb8311c9b3fe1074d9ef6690a362`
- Artifact: `notre-dame-du-secours-ios-simulator`

This is an unsigned simulator build. It does not install on a physical iPhone and does not verify APNs, TestFlight, or App Store readiness.

## Remaining before release

- Expand favorites to Rosary guides, announcements, Masses, and activities.
- Add a complete settings/accessibility screen with adjustable in-app text sizing and privacy/app-version information.
- Obtain parish-approved privacy policy, terms, and support URL. New account registration remains disabled until approved policy/consent text is available.
- Obtain approved Saints Calendar data beyond 2027 when needed; do not invent entries.
- Prepare app icon, launch screen, App Store metadata, screenshots, privacy disclosures, age rating, review notes, and reviewer access.
- Configure Apple Developer signing/provisioning and a signed iPhone archive/TestFlight workflow.
- Test all critical workflows on a physical iPhone, especially Firebase, notifications/APNs, media, microphone, offline Bible, RTL layout, and reminders.

## Required owner access

An active Apple Developer Program membership and App Store Connect access are required for distribution. The App ID `com.notredamedusecours.parish` must have Push Notifications enabled. An APNs authentication key, distribution certificate, provisioning profile, and protected GitHub signing secrets are required for device distribution and push testing.

The existing notification Worker already contains an APNs delivery path. Its live APNs secrets have not been verified and the Worker has not been modified. Keep the ImageKit upload Worker and notification Worker separate.

## Safety boundaries

All work remains on `ios-preparation`. Do not merge into `main`, deploy Pages, change Android, change Firebase production configuration/rules, or modify either Cloudflare Worker without explicit owner approval. Keep ImageKit operational until the Oracle VPS replacement has been tested for security, backups, retention, and Android/iOS compatibility.
