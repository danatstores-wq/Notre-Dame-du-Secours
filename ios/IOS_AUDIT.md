# iOS Compatibility Audit — Notre-Dame-du-Secours

Audit branch: `ios-preparation`  
Audit type: read-only inspection of the existing app and supporting code.  
No production source, Android configuration, Firebase configuration, Cloudflare Worker, or deployment workflow was changed for this audit.

## 1. Existing app architecture

- The root `index.html` is the multilingual parish web app.
- `mobile-app/` is a separate React Native application built with Expo modules and `react-native-webview`.
- The mobile app currently loads the hosted parish website on iOS:
  `https://danatstores-wq.github.io/Notre-Dame-du-Secours/`.
- Android uses a locally bundled copy of the website inside the APK. The current iOS path does not bundle the website; it loads it from GitHub Pages and therefore needs an internet connection.
- The Android workflow uses Expo prebuild followed by Gradle. It is not an EAS build. There is no iOS/Xcode workflow in the repository.
- The app config already declares iOS bundle ID `com.notredamedusecours.parish`, tablet support, and a microphone usage description.

## 2. iOS features already present in the native shell

- Safe-area handling through `react-native-safe-area-context`.
- Native notification permission and device-token registration through `expo-notifications`.
- Native notification tap routing back into the parish WebView.
- Native photo/video download, gallery save, share sheet, and download progress through Expo media/file modules.
- A native microphone permission bridge and WebView media-capture configuration.
- Trusted-host navigation checks for the parish website and ImageKit media links.

These are meaningful native integrations beyond a plain website display, but they still need real iPhone testing and App Review assessment. They do not guarantee acceptance under Apple's minimum-functionality guideline.

## 3. Notifications — important positive finding

- The mobile shell requests a native device push token and registers it with the existing parish API.
- The notification worker source already contains separate delivery paths: FCM for Android and direct APNs for iOS.
- The APNs path requires Cloudflare environment values `APNS_TEAM_ID`, `APNS_KEY_ID`, `APNS_PRIVATE_KEY`, and `APNS_BUNDLE_ID`.
- No worker was changed. The presence or correctness of those live Cloudflare values cannot be verified from repository source.
- Apple Developer enrollment and an APNs authentication key will be needed before real iOS push delivery can be configured and tested.

## 4. iOS microphone and media risks

- The iOS app config includes `NSMicrophoneUsageDescription`.
- The WebView uses `mediaCapturePermissionGrantType="grantIfSameHostElsePrompt"`; this setting is documented for iOS 15 and later by react-native-webview.
- The native bridge currently reports the microphone bridge permission as granted on iOS and relies on WKWebView's own media-capture permission prompt for the actual browser capture request. This must be tested on a physical iPhone.
- The website records with `MediaRecorder`, preferring WebM/Opus and then MP4 when supported. It uploads a file whose extension is inferred from the recorder MIME type.
- iOS Safari/WKWebView MediaRecorder MIME support and the resulting uploaded audio format must be verified on real devices. In particular, test start, stop, non-empty audio output, upload, playback, and priest-side publishing.
- The media-library plugin already contains photo and save permission descriptions. Actual save/share prompts and file formats still need physical-device testing.

## 5. Layout and navigation

- The website viewport includes `viewport-fit=cover` and uses safe-area CSS variables.
- The native shell also wraps the WebView in a safe-area view. Check for double insets, clipped content, keyboard overlap, scrolling, bottom navigation, and full-screen media on iPhone and iPad.
- The native shell blocks untrusted top-level URLs and opens mail/tel links externally. Test every in-app link and file picker flow on iOS.

## 6. App Store readiness gaps found in the tracked repository

- No iOS native project or iOS GitHub Actions workflow exists yet.
- No privacy-policy page or privacy-policy URL was found in the tracked repository during this audit. An external policy may exist separately; that has not been verified.
- No support URL or App Store support page was found in the tracked repository during this audit.
- No web app manifest or service-worker registration was found in the tracked repository. These are not prerequisites for a native App Store app, but the README's PWA description should not be taken as proof that offline PWA behavior exists.
- The iOS app currently loads the website remotely, so the reviewer-facing app depends on the hosted site and network availability.
- App Store metadata, privacy disclosures, age-rating answers, screenshots, review notes, and a suitable review account still need preparation.

## 7. Recommended next steps — no production changes

1. Decide whether to continue from the existing Expo/React Native shell using Expo prebuild plus Xcode (without EAS), or create a separate native Swift iOS shell. The repository already uses Expo in the current mobile shell; no new framework should be introduced without approval.
2. Confirm the exact iOS app experience and whether the hosted WebView plus existing native functions provides sufficient app-specific value under App Review Guideline 4.2. Do not submit a bare website wrapper.
3. Prepare a privacy policy and support page with parish-approved details.
4. After Apple Developer enrollment, create an APNs authentication key and configure the four APNs values in the existing notification worker environment. Do not change worker code unless a separate, explicitly approved issue is identified.
5. Add a separate, manually triggered macOS/Xcode iOS build workflow on this branch only. It must not trigger the Android APK workflow or Pages/Worker deployment.
6. Test on physical iPhones: login, all four languages, Bible and prayer library, announcements, prayer requests, notification permissions and taps, voice recording/upload/playback, photo/video save/share, keyboard, safe areas, and offline/network-loss behavior.
7. Re-check branch comparison before any future merge. No merge or deployment is authorized by this audit.

## 8. Scope verification

At the time of this audit, `ios-preparation` was two documentation commits ahead of `main`, zero commits behind. The only changed path compared with `main` was `ios/IOS_PREPARATION_PLAN.md`. This audit is being added as a second documentation-only file on `ios-preparation`; application code and production configuration remain untouched.


## 9. Decision and native Swift foundation

The user approved a separate native Swift iOS application, keeping the current Android application independent. A first SwiftUI foundation now exists under `ios/NativeParishApp/`:

- XcodeGen project definition targeting iOS 16 and bundle ID `com.notredamedusecours.parish`.
- SwiftUI app entry point and initial home/dashboard navigation.
- Arabic, English, French, and Italian language selection with right-to-left layout for Arabic.
- Initial section cards for Bible, Rosary, Mass Schedule, Priest Announcements, Prayer Library, Prayer Requests, Parish Life, Saints Calendar, Light a Candle, and Discover Our Faith.
- Manual-only GitHub Actions workflow `.github/workflows/build-ios-simulator.yml`, pinned to checkout `ios-preparation` and building an iOS Simulator target without signing or deploying.

The section destinations are explicitly placeholders. Firebase Auth/Firestore, live parish content, APNs registration, ImageKit operations, voice recording, and the Bible import have not yet been implemented in the Swift app.

A separate `ios/FIREBASE_DATA_MAP.md` records the existing Firestore document and collection shapes observed in the web app and notification worker. This is the reference for the next implementation stage.

## 10. Build verification status

The GitHub Actions workflow has been added but has not yet been run. This environment cannot execute Xcode or compile an iOS Simulator app locally. Do not describe the Swift project as build-verified until the manual macOS workflow completes successfully. No iPhone device build, signing, TestFlight upload, or App Store submission has occurred.


## 11. Firebase client integration progress

The Swift target now declares Firebase Core, Authentication, and Firestore Swift Package Manager dependencies. The native backend:

- Detects a locally supplied `GoogleService-Info.plist` and configures Firebase only when present.
- Uses existing email/password Firebase Authentication accounts.
- Reads existing `siteContent/{key}.payload` documents for the five current CMS content keys.
- Reads only the signed-in user's own prayer requests and checks the email-verified state before requesting them.
- Bundles the existing multilingual `src/data/prayers.json` and mirrors the website's prayer merge behavior (default categories and prayers retained, saved entries overlaid by ID, priest-created entries/categories appended).
- Allows the bundled default prayer library to display even before the Firebase plist is supplied.

The section view currently displays fetched content as a JSON integration preview. This is deliberate scaffolding for validating the data connection, not the final parish UI. Registration/password recovery, request submission, replies presentation, priest administration, Bible/Rosary rendering, saints calendar, media, voice, APNs registration, and notification inbox remain future work.

## 12. Build state after Firebase integration

An initial macOS simulator workflow run completed successfully for the first SwiftUI shell. Subsequent commits added Firebase dependencies and the read-only backend; a new simulator build was queued for the latest branch state. Do not claim the Firebase-integrated revision has compiled until that latest run completes successfully.## 7. App Store readiness gaps found in the tracked repository

- No privacy-policy page or privacy-policy URL was found in the tracked repository during the audit. An external policy may exist separately; that has not been verified.
- No support URL or App Store support page was found in the tracked repository during the audit.
- No web app manifest or service-worker registration was found in the tracked repository. These are not prerequisites for a native App Store app, but the README's PWA description should not be taken as proof that offline PWA behavior exists.
- App Store metadata, privacy disclosures, age-rating answers, screenshots, review notes, and a suitable review account still need preparation.
- A minimal website wrapper may be rejected under App Review Guideline 4.2; the native app needs a complete, useful experience and real device testing.

## 8. Approved direction and current native implementation

The user approved a separate native Swift iOS app. The work is isolated on `ios-preparation`; Android remains separate.

Implemented in `ios/NativeParishApp/`:

- SwiftUI app foundation, XcodeGen project, iOS 16 deployment target, and bundle ID `com.notredamedusecours.parish`.
- Dark navy/gold dashboard with Arabic, English, French, and Italian language selection and Arabic right-to-left layout.
- Native section navigation for the ten parish features.
- Firebase Core, Authentication, and Firestore package dependencies.
- Firebase configuration lookup from local `Config/GoogleService-Info.plist`; the actual file is not committed.
- Existing email/password sign-in and account creation, with email verification.
- Read-only reads from the existing `siteContent/{key}.payload` documents and signed-in user's own prayer requests.
- Bundled multilingual prayer library, retaining defaults and merging saved edits and custom prayers/categories by ID.
- A native expandable prayer library UI showing categories and prayers in the selected language.
- A manual iOS Simulator workflow on pushes to `ios-preparation`, with concurrency control to keep the latest build.

The remaining CMS content sections still display a technical JSON preview. Native prayer-request submission and the user's own request/reply list are implemented with verified-email and blocked-account checks. The following are not yet implemented: priest administration, Bible/Rosary rendering, saints calendar, candle feature, APNs registration and notification inbox, ImageKit media, native voice recording, App Store assets, signing, TestFlight, and submission.

## 9. Existing backend map and security

The current Firestore rules were inspected. They permit public reads of `siteContent`, restrict prayer request reads to the owner or verified priest, require verified users for submissions, restrict privileged updates/deletes to the verified priest, and permit users to register their own `ios` device records. The exact observed schema is recorded in `ios/FIREBASE_DATA_MAP.md`.

The current app reads from the existing Firebase project. No Firebase project, Firestore rules, or production settings were changed. The existing notification worker's APNs path remains in source; live APNs environment values are not verified. The ImageKit worker and notification worker remain separate and untouched.

## 10. Build verification

The initial SwiftUI shell completed a successful macOS iOS Simulator build. After Firebase dependencies, account screens, prayer library resources, and Firestore integration were added, a new build was queued on the latest branch revision. The latest Firebase-integrated revision must not be called build-verified until that run completes successfully.

No iPhone device build, signing, TestFlight upload, App Store submission, Pages deployment, or Cloudflare deployment has occurred.

## 11. Scope verification

The branch comparison is checked against `main` before any future merge. All current differences are confined to the iOS workflow and the `ios/` directory. The branch remains ahead of `main`; no merge is authorized. Android source/configuration, Firebase production configuration, Cloudflare Workers, and deployment workflows remain unchanged.


## 11. Latest verification note

- The native SwiftUI target now includes Firebase Core/Auth/Firestore package declarations, shared Firebase configuration lookup, existing-account sign-in, read-only Firestore content loading, and a bundled prayer-library fallback that merges priest-saved changes by ID.
- New account creation is intentionally paused in the iOS UI until parish-approved privacy policy and terms are available. This avoids bypassing the consent requirement in the existing parish app.
- The iOS Simulator workflow was triggered on the preparation branch, but GitHub marked the macOS job cancelled before any build steps were reported. A successful Xcode compile has therefore **not** been verified. The workflow is build-only; no deployment occurred.
- The current branch comparison shows `ios-preparation` ahead of `main` with no commits behind. The changed-file list contains only the isolated iOS preparation documents, Swift sources/configuration, and the separate iOS build workflow.
