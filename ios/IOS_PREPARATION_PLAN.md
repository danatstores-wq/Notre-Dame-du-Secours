# Native iOS App Store Preparation Plan

## Confirmed direction

- Build a real native SwiftUI iOS app, not an Expo/EAS project or a website wrapper.
- Keep iOS work isolated from Android and the production website.
- Current working branch: `ios-appstore-prep`, based on current `main`.
- Do not merge into `main`, deploy Pages, change Firebase production settings/rules, or modify Cloudflare Workers without explicit approval.
- Apple Developer enrollment is now reported complete; App Store Connect and signing setup can proceed.

## Current implementation

The native app already includes Firebase authentication, registration with policy acceptance, account deletion, four languages, offline Catholic Bible, Rosary, prayer library, Mass schedule, announcements, Parish Life, prayer requests, priest administration, notification inbox/device registration, Saints Calendar, Light a Candle, Discover Our Faith, Our Church, and native media handling.

Recent iOS-only work adds:
- PDF upload/display in Announcements and Parish Life.
- Live Important Links in Our Church, loaded from Firestore `siteContent/importantLinks`.
- R2 media uploader naming and file-based multipart upload.
- Original filename preservation and optional content date metadata.

## Build pipeline

- Workflow: `.github/workflows/build-ios-simulator.yml`.
- Runs on GitHub Actions macOS/Xcode and generates the Xcode project with XcodeGen.
- `.github/workflows/build-ios-simulator.yml` produces an unsigned iOS Simulator app and validates an unsigned generic iOS archive.
- `.github/workflows/release-ios-testflight.yml` is a separate manual/tag-triggered workflow that signs an iPhone archive and uploads the IPA to TestFlight after required Apple/GitHub credentials are configured. It is restricted to commits contained in `ios-appstore-prep`; no release has been triggered.
- Run #351 passed on commit `939f6610c31fc8f96d59625c4550c185ae94aaf0`: https://github.com/danatstores-wq/Notre-Dame-du-Secours/actions/runs/49100265755
- It generated the 1024×1024 App Store icon, compiled the app, and uploaded the 64.9 MB simulator artifact.

## Remaining tasks, in order

1. Latest simulator build #351 is verified successful.
2. AppIcon asset catalog is configured; CI generates an opaque 1024×1024 image from the existing parish `assets/Icon.png`. Do not create replacement branding without approval.
3. Set final `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` when the release version is agreed.
4. Review privacy policy/terms wording and public support/privacy URLs. Registration has a consent UI; ensure it uses the parish-approved final policy.
5. Prepare App Store listing: screenshots from real app screens, description, keywords, category, age-rating answers, privacy disclosures, support URL, privacy URL, review notes, and reviewer access instructions.
6. Follow `ios/APPLE_DEVELOPER_SETUP.md` to register the bundle ID `com.notredamedusecours.parish`, enable Push Notifications, create the APNs key and upload it to Firebase, create the distribution certificate and App Store provisioning profile, create the App Store Connect app record/API key, and configure protected GitHub secrets.
7. Trigger the signed TestFlight workflow only after all credentials and portal setup are complete.
8. Test on physical iPhone/iPad, including authentication, all languages/RTL, offline Bible, audio, local reminders, prayer requests, priest-only functions, media upload/download/share, microphone, APNs, and lifecycle behavior.
9. Address App Review feedback and submit only after the owner approves.

## Backend boundaries

- Firebase project: `notre-dame-du-secours`; existing accounts and Firestore collections are reused.
- Current media endpoint used by website/iOS: `https://notre-dame-media-api-r2-migration.notredamedusecours5.workers.dev/upload`.
- Notification registration endpoint remains the existing parish API worker.
- No Firebase production settings/rules or Cloudflare Worker code/configuration is changed by this plan.
- The old `ios-preparation` branch is diverged from `main`; do not merge it blindly.

## App Review privacy risk to assess

Prayer requests can contain personal religious information. Clearly disclose what is collected, who can access it, how it is used, retention/deletion behavior, and how users delete their accounts. This may receive scrutiny under Apple's privacy rules; do not assume approval or rejection.
