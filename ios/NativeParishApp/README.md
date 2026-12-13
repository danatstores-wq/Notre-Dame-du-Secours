# Native iOS app — Notre-Dame-du-Secours

A separate native SwiftUI application. It does not replace the parish website or Android app.

## Project

- iOS deployment target: 16.0
- Bundle ID: `com.notredamedusecours.parish`
- UI: SwiftUI
- Project generation: XcodeGen
- Firebase: existing parish project, using private `Config/GoogleService-Info.plist`
- Build: GitHub Actions macOS/Xcode simulator workflow
- No Expo/EAS

## Implemented source features

- Arabic, English, French, and Italian UI with Arabic RTL.
- Firebase email/password authentication, verified-email checks, password reset, registration consent UI, and sign-out.
- Account deletion flow; personal account data is deleted while shared parish content remains.
- Four bundled Catholic Bible datasets (73 books each) and offline reading.
- Guided Rosary and bundled audio.
- Prayer Library and prayer favorites.
- Mass schedule, activities/calendar, and local reminders.
- Announcements with voice playback and PDF attachments.
- Parish Life groups, activities, galleries, videos, voice notes, and PDF attachments.
- Prayer requests, personal replies, and priest moderation.
- Priest content administration.
- Notification inbox, preferences, device registration, routing, and badge handling.
- Saints Calendar with bundled 2026/2027 data.
- Light a Candle, Discover Our Faith, and Our Church.
- Live Important Links tab in Our Church, loaded from Firestore `siteContent/importantLinks`.
- Native media upload/playback/download/share/save and voice recording.

## Media uploader

- Source: `Sources/ParishMediaUploader.swift`.
- Uses current website media endpoint: `https://notre-dame-media-api-r2-migration.notredamedusecours5.workers.dev/upload`.
- Authenticates with Firebase ID token.
- Multipart upload body is written to a temporary file and uploaded with URLSession file-based upload.
- Limits: image 8 MB, audio 100 MB, video 100 MB, PDF 25 MB.
- PDFs are stored as metadata in Announcements or Parish Life and rendered as HTTPS links.
- Worker code/configuration is not part of this iOS change and must not be altered without approval.

## Build verification

- Simulator build #351 passed for commit `939f6610c31fc8f96d59625c4550c185ae94aaf0`: https://github.com/danatstores-wq/Notre-Dame-du-Secours/actions/runs/49100265755
- The workflow generated the 1024×1024 App Store icon, compiled the app, and uploaded the 64.9 MB simulator artifact.
- Simulator build does not create a signed iPhone archive or verify physical-device behavior, APNs, TestFlight, or App Store approval.

## Signed TestFlight pipeline

A separate manual/tag-triggered release workflow is available at `.github/workflows/release-ios-testflight.yml`. It requires the Apple Developer signing assets, App Store Connect API key, and Firebase plist stored as GitHub Actions secrets. See `ios/APPLE_DEVELOPER_SETUP.md`. It has not been run and does not upload anything automatically.

## App Store readiness still required

- The AppIcon asset catalog is configured; CI generates an opaque 1024×1024 PNG from the existing parish `assets/Icon.png`.
- Set release marketing/build version values.
- Confirm approved privacy policy and terms, plus support/privacy URLs.
- Prepare App Store metadata, screenshots, privacy disclosures, age rating, review notes, and reviewer access.
- Configure Apple Developer signing, provisioning, App ID Push Notifications capability, APNs key, and protected GitHub secrets.
- Build signed archive and upload to TestFlight.
- Test on physical iPhone/iPad, including Firebase, offline Bible, RTL, audio, reminders, prayer requests, priest access, media, microphone, APNs, and lifecycle behavior.

## Scope safety

Current work is on `ios-appstore-prep`. Do not merge to `main`, deploy Pages, change Android, modify Firebase production settings/rules, or edit either Cloudflare Worker without explicit approval. The old `ios-preparation` branch is diverged and must not be merged blindly.
