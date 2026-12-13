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

- Simulator build #344 passed for the source before the latest filename/date/progress refinements: https://github.com/danatstores-wq/Notre-Dame-du-Secours/actions/runs/49093481990
- A new simulator build is required to verify the latest commit.
- Simulator build does not create a signed iPhone archive or verify physical-device behavior, APNs, TestFlight, or App Store approval.

## App Store readiness still required

- Add and configure the AppIcon asset catalog using approved parish artwork. Existing `assets/Icon.png` is 500×500 and is not currently connected to the iOS target.
- Set release marketing/build version values.
- Confirm approved privacy policy and terms, plus support/privacy URLs.
- Prepare App Store metadata, screenshots, privacy disclosures, age rating, review notes, and reviewer access.
- Configure Apple Developer signing, provisioning, App ID Push Notifications capability, APNs key, and protected GitHub secrets.
- Build signed archive and upload to TestFlight.
- Test on physical iPhone/iPad, including Firebase, offline Bible, RTL, audio, reminders, prayer requests, priest access, media, microphone, APNs, and lifecycle behavior.

## Scope safety

Current work is on `ios-appstore-prep`. Do not merge to `main`, deploy Pages, change Android, modify Firebase production settings/rules, or edit either Cloudflare Worker without explicit approval. The old `ios-preparation` branch is diverged and must not be merged blindly.
