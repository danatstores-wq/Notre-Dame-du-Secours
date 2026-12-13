# Native iOS Current Status

Last verified: 2026-12-13  
Working branch: `ios-appstore-prep`  
Base branch: `main` (production; unchanged)

## Build status

- GitHub Actions simulator build #351 succeeded on 2026-12-13 for commit `939f6610c31fc8f96d59625c4550c185ae94aaf0`.
- Run #351: https://github.com/danatstores-wq/Notre-Dame-du-Secours/actions/runs/49100265755
- The workflow generated the opaque 1024×1024 App Store icon, compiled the native SwiftUI app, and uploaded the simulator artifact (`notre-dame-du-secours-ios-simulator`, 64.9 MB; expires 2026-12-27).
- Simulator compilation is not a signed iPhone archive, physical-device test, APNs test, TestFlight build, or App Store approval.
- A later CI run (#49109530871) also passed both the iOS Simulator build and unsigned iOS archive validation for commit `fb711d2b18f7af5bfb3264c7bd62131c671c36cd`. Its logs confirmed the app privacy manifest and bundled Firebase SDK privacy manifests were copied into the build products and validated in the app/archive.
- Subsequent source commits add Xcode-generated launch-screen configuration and remove several Swift concurrency / unused-variable warnings. Those newest commits still need a fresh CI run; the earlier green run does not validate them.
- The successful run still reported an XcodeGen unknown-key warning and Swift concurrency warnings in the audio delegate methods. The delegate methods have since been changed to hop back to the main actor; verify the warning is gone in the next CI run. The XcodeGen warning remains to be investigated.
- Later source changes on `ios-appstore-prep` have not been compiled; the successful run above applies only to its recorded commit.

## Implemented native functionality

- Native SwiftUI application; iOS 16 deployment target; bundle ID `com.notredamedusecours.parish`; XcodeGen project; GitHub Actions macOS simulator workflow and a new manual, branch-restricted signed TestFlight release workflow. No Expo/EAS.
- Arabic, English, French, and Italian UI; Arabic RTL.
- Firebase email/password sign-in, email verification, password reset, sign-out, priest-only controls, and registration UI with privacy/terms acceptance.
- Account deletion UI and backend flow, with an explicit localized confirmation step before the irreversible action. User-owned prayer requests, notification history, registered devices, and profile are deleted; local favorites, pending personal reminders, all delivered app notifications, reminder records, cached notification preferences, and the locally cached APNs device token are cleared after successful remote deletion. Shared parish content is retained.
- Four bundled Catholic Bible datasets (73 books per language) for offline reading.
- Guided Rosary, bundled audio, prayer library, favorites for prayers, Rosary mysteries, announcements, Masses, activities, and Parish Life, with saved text snapshots and a displayed-language fallback, Mass schedule, calendar, local reminders, announcements, Parish Life, Saints Calendar (2026–2028 bundled), Light a Candle, Discover Our Faith, and Our Church.
- Native notification inbox, preferences, direct APNs device-token registration, routing, and badge handling. The existing notification Worker sends iOS notifications directly through APNs; live APNs delivery is not yet configured/verified.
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

1. The iOS target now uses an `AppIcon` asset catalog. CI generates its opaque 1024×1024 PNG from the existing parish `assets/Icon.png` using Core Graphics; no replacement artwork was invented.
2. `project.yml` version values must still be confirmed for the first release before archiving.
3. Apple Developer enrollment is now reported complete. App ID registration, App Store Connect app record, distribution certificate, provisioning profile, APNs key, APNs credentials on the existing Cloudflare notification Worker, and protected GitHub signing secrets still need to be configured. Setup instructions and the manual TestFlight workflow are in `ios/APPLE_DEVELOPER_SETUP.md` and `.github/workflows/release-ios-testflight.yml`.
4. Push Notifications capability and APNs key/team/key IDs must be configured and verified for the native bundle ID. The notification Worker has not been changed.
5. Physical iPhone/iPad testing is still required for authentication, all languages/RTL, offline Bible, audio, reminders, prayer requests, priest controls, media upload/download/share, microphone, notifications, and background/foreground behavior.
6. App Store screenshots, metadata, age-rating answers, privacy disclosures, support/privacy URLs, review notes, and reviewer access instructions remain to be prepared.
7. Obtain parish-approved privacy policy and terms. Registration currently includes consent acceptance; confirm final approved policy text and public URLs before submission.

## Important review consideration

Prayer requests may contain information revealing religious beliefs. Apple may scrutinize the app's collection, storage, disclosure, retention, and deletion practices under its privacy rules. This is a review risk to address transparently in the privacy disclosures and review notes, not a prediction of rejection.

## Scope and safety

- Latest source audit (13 December 2026): GitHub comparison confirmed `ios-appstore-prep` is ahead of `main` with no commits behind. Functional source checks were performed after the latest favorites changes; no build was run.
- All current work is isolated to `ios-appstore-prep`.
- Apple Developer / TestFlight setup instructions: `ios/APPLE_DEVELOPER_SETUP.md`.
- Do not merge into `main`, deploy Pages, alter Android, change Firebase production configuration/rules, or modify either Cloudflare Worker without explicit approval.
- The old `ios-preparation` branch is diverged from `main`; do not merge it blindly.
