# Native iOS Current Status

Last verified: 2026-12-13  
Working branch: `ios-appstore-prep`  
Base branch: `main` (production; unchanged)

## Build status

- GitHub Actions simulator build #344 succeeded on 2026-12-13 for the native SwiftUI app, including the R2 uploader rename, PDF attachment screens, and live Important Links screen.
- Run #344: https://github.com/danatstores-wq/Notre-Dame-du-Secours/actions/runs/49093481990
- Follow-up fixes were committed afterward: preserve original uploaded filenames, pass Parish Life PDF dates as `contentDate`, and show the correct PDF upload progress label.
- A fresh simulator build is triggered for those follow-up fixes. Do not mark those latest changes build-verified until that run succeeds.
- Simulator compilation is not a signed iPhone archive, physical-device test, APNs test, TestFlight build, or App Store approval.

## Implemented native functionality

- Native SwiftUI application; iOS 16 deployment target; bundle ID `com.notredamedusecours.parish`; XcodeGen project; GitHub Actions macOS simulator workflow. No Expo/EAS.
- Arabic, English, French, and Italian UI; Arabic RTL.
- Firebase email/password sign-in, email verification, password reset, sign-out, priest-only controls, and registration UI with privacy/terms acceptance.
- Account deletion UI and backend flow. User-owned prayer requests, notification history, registered devices, and profile are deleted; shared parish content is retained.
- Four bundled Catholic Bible datasets (73 books per language) for offline reading.
- Guided Rosary, bundled audio, prayer library, prayer favorites, Mass schedule, calendar, local reminders, announcements, Parish Life, Saints Calendar (2026/2027 bundled), Light a Candle, Discover Our Faith, and Our Church.
- Native notification inbox, preferences, device-registration flow, routing, and badge handling. Live APNs delivery is not yet configured/verified.
- Priest controls for Mass schedule, announcements, Parish Life, prayer library/faith content, and prayer requests.
- Native media upload, playback, download/share/save, and voice recording support.
- PDF attachments can be uploaded for Announcements and Parish Life and are displayed as HTTPS links.
- Our Church includes live Important Links loaded from Firestore `siteContent/importantLinks`; enabled links are localized (AR/FR/IT/EN), ordered, and use English fallback.

## Media upload contract

- Native uploader file: `ios/NativeParishApp/Sources/ParishMediaUploader.swift`.
- Endpoint currently used by the website and iOS uploader: `https://notre-dame-media-api-r2-migration.notredamedusecours5.workers.dev/upload`.
- Upload uses Firebase ID token authorization and multipart fields `file`, `kind`, `section`, and optional `contentDate`.
- Client limits: image 8 MB, audio 100 MB, video 100 MB, PDF 25 MB.
- Upload body is written to a temporary multipart file and sent with file-based URLSession upload to avoid holding the entire media file in memory.
- This is an existing media endpoint contract. No Cloudflare Worker code, configuration, or production deployment was changed.
- Do not change the media or notification Worker as part of iOS-only work without explicit approval.

## App Store blockers

1. The native project does not yet configure an AppIcon asset catalog. The existing `assets/Icon.png` is 500×500; it is not yet connected to the iOS target. Do not invent replacement parish artwork.
2. `project.yml` does not yet declare final marketing/build version values.
3. Active Apple Developer Program membership, App Store Connect access, App ID setup, signing certificate, provisioning profile, and protected GitHub signing secrets are needed for a signed archive and TestFlight.
4. Push Notifications capability and APNs key/team/key IDs must be configured and verified for the native bundle ID. The notification Worker has not been changed.
5. Physical iPhone/iPad testing is still required for authentication, all languages/RTL, offline Bible, audio, reminders, prayer requests, priest controls, media upload/download/share, microphone, notifications, and background/foreground behavior.
6. App Store screenshots, metadata, age-rating answers, privacy disclosures, support/privacy URLs, review notes, and reviewer access instructions remain to be prepared.
7. Obtain parish-approved privacy policy and terms. Registration currently includes consent acceptance; confirm final approved policy text and public URLs before submission.

## Important review consideration

Prayer requests may contain information revealing religious beliefs. Apple may scrutinize the app's collection, storage, disclosure, retention, and deletion practices under its privacy rules. This is a review risk to address transparently in the privacy disclosures and review notes, not a prediction of rejection.

## Scope and safety

- All current work is isolated to `ios-appstore-prep`.
- Do not merge into `main`, deploy Pages, alter Android, change Firebase production configuration/rules, or modify either Cloudflare Worker without explicit approval.
- The old `ios-preparation` branch is diverged from `main`; do not merge it blindly.
