# Android APK vs Native iOS Feature Comparison

Audit date: 2026-12-04  
Android reference: `main` (root `index.html` bundled into the React Native APK)  
iOS reference: `ios-preparation` (separate SwiftUI app)

This is a source-level comparison. “Implemented” means the relevant code and UI are present in the repository; it does not mean the feature has passed testing on a physical device. Android and iOS are intentionally separate implementations.

## Architecture

| Area | Android APK | iOS app |
|---|---|---|
| App implementation | React Native shell with a WebView loading the parish site from a bundled APK copy | Native SwiftUI application |
| Main content | Shared multilingual parish web app, bundled in APK; remote CMS updates require internet | Native SwiftUI screens; selected content and media are bundled, live parish CMS updates require internet |
| Build | GitHub Actions APK build; no EAS account/build required | GitHub Actions macOS/Xcode simulator build; no EAS |
| Offline Bible | Bible datasets shipped with the repository/APK and locally cached for reading | Bible datasets included as Xcode target resources for offline reading |
| Navigation | Five-item bottom navigation: Home, Notifications, Favorites, Our Church, Profile | Native dashboard cards with header actions and native navigation |

## Feature-by-feature comparison

| Feature | Android APK | Native iOS | Comparison |
|---|---|---|---|
| Arabic, English, French, Italian | Implemented | Implemented | Parity; Arabic RTL |
| Dashboard and parish sections | Implemented | Implemented | Same core destinations; different native layouts |
| Catholic Bible, 73 books | Four bundled language datasets | Four bundled language datasets | Parity; offline reading intended on both |
| Bible download button | Removed; content is bundled | No download button | Parity |
| Guided Rosary | Mysteries, bead/step progression, audio controls and auto-play | Mysteries, localized steps, bead progression, bundled audio and native playback controls | Parity in source; physical audio testing pending on iPhone |
| Mass schedule | Calendar, weekday and date-specific entries | Native calendar and schedule view | Implemented on both |
| Parish activities | Activity calendar and details | Native activities view | Implemented on both |
| Personal reminders | Local reminder scheduling through the Android native notification bridge; one day before, one hour before, or at event time | Local iOS notifications with the same timing choices and cancellation/rescheduling | Parity in source; iOS notification permission/device testing pending |
| Priest announcements | Multilingual announcements, dates/expiry and voice messages | Native announcement list, multilingual content and voice playback | Implemented on both |
| Prayer Library | Categories, search, favorites, copy/share, text sizing and read-aloud | Categories, search, favorites, copy/share, text sizing and native speech synthesis | Core parity; source data currently has no prerecorded prayer audio URLs |
| Prayer requests | Verified-email submission, private user requests/replies, priest reply/block/unblock/delete | Verified-email submission, private user requests/replies, priest reply/block/unblock/delete | Parity in source; Firebase/device testing still required |
| Parish Life | Groups, activities, photo galleries, videos and voice notes | Native groups, activities, galleries, videos and voice-note playback | Implemented on both |
| Priest media tools | Photo/video/audio upload through the existing ImageKit Worker | Photo/video/audio upload through the same existing ImageKit Worker | Implemented in source; iOS upload needs physical-device testing |
| Photo/video download and sharing | Native download progress, save to gallery and share | Native download progress, save to Photos and share | Implemented in source; iOS permission and file-format testing pending |
| Voice-note recording | Web MediaRecorder in the Android WebView plus native permission bridge | Native AVAudioRecorder in the SwiftUI priest screens | Implemented in source; test recording/upload/playback on iPhone |
| Saints Calendar | Catholic and Maronite calendar with bundled data and online/current-year loading paths | Catholic and Maronite calendar with bundled 2026 and 2027 data and repository online fallback for other years | **Difference:** iOS needs approved future-year data or a verified update path beyond 2027 |
| Light a Candle | Virtual candle, intentions and prayer audio | Native virtual candle, ten intentions and bundled prayer audio | Implemented on both |
| Discover Our Faith | Multilingual content, priest-editable | Native content view and priest editing | Implemented on both |
| Our Church | Church information/history and map/contact navigation | Native church history, contact and map sections | Implemented on both |
| Favorites | Prayer favorites | Prayer favorites | Parity; neither platform currently favorites every content type |
| Notification inbox | Inbox, read state, delete/read actions, category preferences, notification tap routing and badge updates | Native inbox, read state, category preferences, tap routing and badge clearing | Implemented in source on both; iOS APNs delivery is not configured/verified yet |
| Push delivery | Existing Android FCM path | iOS APNs registration/delivery path in source | **Difference/blocker:** iOS requires Apple Developer enrollment, APNs key, provisioning and live Worker APNs secrets |
| Profile/authentication | Sign in, create account, email verification, password reset, profile/account actions and remember-me option | Existing-account sign-in, email verification, password reset and sign-out | **Difference:** iOS new-account registration is intentionally disabled pending parish-approved privacy policy and terms; no explicit remember-me toggle |
| App settings | Language, text-size options and privacy notice placeholder | Language selector, persisted text-size accessibility setting, app version and privacy-status information | Text sizing and app information have now been added to iOS |
| Priest control board | Announcements, Mass schedule, Parish Life, Prayer Library, Discover Our Faith and prayer moderation | Native priest screens for the same main content areas | Core admin coverage in source; test with the verified priest account on each platform |

## iOS-only work completed in this comparison pass

- Added a native App Settings screen, accessible from the gear menu.
- Added persistent Small / Normal / Large text-size choices using the iOS Dynamic Type environment.
- Added the app version/build display.
- Added a clearly worded privacy status explaining that parish-approved privacy policy and terms are still pending and that new account creation remains disabled.
- Used an iOS 16-compatible navigation toolbar placement.
- Changes are isolated to `ios-preparation`; Android, `main`, Firebase production configuration, and both Cloudflare Workers were not changed.

## Remaining differences and release blockers

1. **Apple account and distribution:** the owner does not yet have Apple Developer Program membership. A signed iPhone archive, TestFlight, App Store upload, and production APNs validation cannot be completed until enrollment.
2. **APNs:** the Swift app contains device registration and notification routing. The existing notification Worker has an APNs path, but its live APNs credentials have not been verified or configured. Do not alter the Worker as part of this comparison.
3. **Account registration:** Android currently exposes account creation. iOS intentionally blocks new registration until the parish supplies approved privacy policy and terms. This is a policy decision, not a code defect to bypass.
4. **Saints Calendar:** iOS bundles 2026 and 2027 and attempts a repository online fallback for other years. Future years still require approved, verified calendar data to be published.
5. **App Store assets and metadata:** iOS app icon configuration/assets, launch presentation, screenshots, description, keywords, age rating, privacy disclosures, support URL, privacy URL and review notes still need preparation. Do not invent parish contact details or legal text.
6. **Physical-device testing:** iPhone tests are still required for authentication, four languages/RTL, offline Bible, Rosary audio, local reminders, APNs, prayer requests, priest access, media upload/download/share, microphone recording, and background/foreground behavior.

## Test status

- Android reference is the current `main` source and the latest Android APK workflow. This document does not claim a new Android APK was built during this audit.
- iOS simulator build #200 succeeded on commit `5838108274af65eb19c99bfad405ca38dff33087`, including the new native settings screen.
- Build #200 compiled the settings changes and uploaded the simulator artifact successfully. This remains simulator-only verification, not a physical iPhone test or signed release.
- Simulator compilation is not physical-device validation, signing, TestFlight, or App Store approval.

## Branch and production safety

- `ios-preparation` is currently 215 commits ahead and 23 commits behind `main`; the branches have diverged. Do not merge blindly.
- Keep iOS work on `ios-preparation` until the 23 commits from `main` are reviewed and safely reconciled.
- Do not change Android, `main`, GitHub Pages deployment, Firebase production settings/rules, or either Cloudflare Worker without explicit approval.
- Keep the ImageKit upload Worker and notification Worker separate.
- Oracle VPS media migration remains a separate task; keep ImageKit operational until the replacement is tested end-to-end on both platforms.
