# Native iOS App Store Preparation Plan

## Confirmed direction

- Build a real native SwiftUI iOS app, not an Expo/EAS project or a website wrapper.
- Keep iOS work isolated from Android and the production website.
- Current working branch: `ios-appstore-prep`, based on current `main`.
- Do not merge into `main`, deploy Pages, change Firebase production settings/rules, or modify Cloudflare Workers without explicit approval.
- Apple Developer enrollment is being handled separately by the owner.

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
- Current workflow produces an unsigned iOS Simulator app only.
- It does not produce a signed iPhone IPA/archive or TestFlight upload.
- Run #344 passed before the latest small refinements; a new run is required to verify the latest commit.

## Remaining tasks, in order

1. Verify the latest simulator build and fix any compiler failures.
2. Inspect and connect the parish's approved 1024×1024 app artwork to an iOS AppIcon asset catalog. Existing `assets/Icon.png` is 500×500 and is not configured in the iOS target. Do not create replacement branding without approval.
3. Set final `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` when the release version is agreed.
4. Review privacy policy/terms wording and public support/privacy URLs. Registration has a consent UI; ensure it uses the parish-approved final policy.
5. Prepare App Store listing: screenshots from real app screens, description, keywords, category, age-rating answers, privacy disclosures, support URL, privacy URL, review notes, and reviewer access instructions.
6. In Apple Developer/App Store Connect, register the bundle ID `com.notredamedusecours.parish`, enable Push Notifications, create APNs key and signing assets, and configure protected GitHub secrets.
7. Build a signed iPhone archive and distribute through TestFlight.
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
