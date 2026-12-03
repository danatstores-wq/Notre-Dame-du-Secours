# Native iOS app — Notre-Dame-du-Secours

This is a separate native SwiftUI iOS application. It does not replace the existing parish website or Android application.

## Current implementation stage

Implemented in this preparation branch:

- Native SwiftUI project definition for iOS 16+ using XcodeGen.
- Bundle identifier: `com.notredamedusecours.parish`.
- Dark navy and gold dashboard foundation.
- Arabic, English, French, and Italian language selection, including right-to-left layout for Arabic.
- Navigation cards for the ten parish sections.
- A native multilingual prayer-library screen using the existing seven-category prayer dataset, with saved edits merged over bundled defaults.
- Firebase iOS SDK dependencies for Core, Authentication, and Firestore.
- Local-only Firebase configuration lookup from `Config/GoogleService-Info.plist`.
- Email/password sign-in UI using the existing Firebase Authentication accounts.
- New account registration is deliberately paused until parish-approved privacy policy and terms are added; this preserves the existing registration-consent requirement.
- Read-only Firestore access to existing `siteContent` records and the signed-in user's prayer requests.
- Bundled multilingual prayer library fallback and merge of saved edits with bundled default prayers.
- Manual iOS Simulator build workflow on pushes to `ios-preparation`; it does not deploy or change Android.

## Not implemented yet

- Candle feature, priest administration, and a native notification inbox remain to be implemented.
- Priest-only prayer-request moderation controls.
- APNs device-token registration and notification tap routing in the native Swift app.
- ImageKit upload authorization, media gallery, downloads, and share actions.
- Native voice recording and upload.
- Offline Bible downloads and persistent chapter caching.
- App icon, launch screen, privacy/support pages, App Store metadata, signing, TestFlight, and App Store submission.

Do not distribute this development scaffold.


## Latest implementation update

- Added `ParishStructuredContentView.swift` for native presentation of the existing Mass schedule, priest announcements, Parish Life, and Discover Our Faith payloads.
- Mass schedule includes a month calendar, date selection, Masses/activities tabs, and the existing date-based payload fields.
- Announcements display localized title/body fields, publication date, and a link to an existing voice-note URL when present.
- Parish Life displays Groups, Activities, Photos, and Videos using the existing CMS arrays and ImageKit URLs; video links open externally for now.
- Discover Our Faith displays the selected language's title, introduction, and topic cards.
- The section router now uses these native views instead of showing raw JSON.
- Added a multilingual native Bible reader for Arabic, English, French, and Italian, using the existing 73-book Catholic indexes and chapter files. Arabic deuterocanonical books use the repository's Catholic text files; the other Arabic books use the existing SVD source endpoint.
- Added a native Rosary guide using the existing parish `src/data/rosary.json`: mystery sets, weekday recommendation, opening/closing prayer labels, decade sequence, and the approved optional Fatima prayer text.
- Bible book data is cached in memory while the reader is open to avoid downloading the same book again for each chapter. Persistent offline downloads are not implemented.
- The Rosary guide intentionally does not invent missing prayer texts or audio; the existing parish data notes that full texts and recordings require parish review and approval.
- The XcodeGen target now bundles the Rosary JSON as a local resource.
- These changes are limited to the `ios/` directory on `ios-preparation`. No Android, Firebase production, Firestore rules, Cloudflare Worker, or deployment configuration was changed.
- A successful Xcode build of this newest revision is still pending; do not treat the new screens as compile-verified until the macOS workflow succeeds.

## Firebase configuration required

Register an iOS app in the existing Firebase project `notre-dame-du-secours` using bundle ID `com.notredamedusecours.parish`. Download its `GoogleService-Info.plist` and place it in `Config/` for local builds. The real plist is ignored by Git and must not be committed publicly.

The app reuses the existing Firebase Auth users and Firestore data. No new Firebase project or collections are intended.

## Build approach

- SwiftUI and Xcode.
- XcodeGen generates the Xcode project from `project.yml`.
- No Expo, EAS, React Native, or Flutter dependency in this native iOS target.
- GitHub Actions uses a macOS runner to build an unsigned iOS Simulator app.
- The workflow checks out only `ios-preparation` and does not run any deployment job.
- A Windows machine cannot run Xcode locally.

## Existing backend boundaries

- Firebase remains the existing parish project.
- The notification worker remains responsible for push delivery and already contains an APNs path.
- The ImageKit worker remains responsible for media upload authorization and deletion.
- Do not combine the two workers or modify their code as part of native iOS client work.

## Next implementation stages

1. Finish structured, multilingual native content screens rather than displaying raw JSON.
2. Implement prayer request submission and priest-only admin actions, matching the existing Firestore rules.
3. Add APNs registration using the existing notification API and test the current worker's APNs configuration separately.
4. Add ImageKit media upload/download/share and native voice recording.
5. Import and validate the existing Catholic Bible and saints calendar content.
6. Test on physical iPhones and prepare App Store privacy, support, metadata, and review materials.

Do not merge this folder into `main` or alter Android workflows without explicit approval.


## Saints Calendar update

- Added a native month-grid Saints Calendar for 2026 and 2027 using the repository's existing JSON datasets.
- Displays Catholic and Maronite observances for the selected date.
- Uses the available Catholic English/French/Italian names and Maronite Arabic/English names; missing translations are identified rather than fabricated.
- Calendar JSON is bundled in the iOS app, so browsing the calendar does not create Firebase reads or require a network connection.
