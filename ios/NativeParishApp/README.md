# Native iOS app — Notre-Dame-du-Secours

This is a separate SwiftUI iOS application. It does not replace the current website or Android application.

## Implemented foundation

- SwiftUI home/dashboard and native navigation.
- Dark navy and gold visual foundation.
- Arabic, English, French, and Italian language selection, with RTL layout for Arabic.
- Initial parish section navigation.
- Firebase iOS SDK dependencies (Firebase Core, Authentication, Firestore).
- Read-only Firestore access to existing `siteContent/{key}.payload` documents for Mass Schedule, Announcements, Prayer Library, Parish Life, and Discover Our Faith.
- Existing Firebase email/password sign-in and sign-out.
- Current user's own prayer requests, subject to the same verified-email requirement and Firestore security rules.
- Bundled `src/data/prayers.json` fallback and a merge routine that overlays saved prayer edits by ID while retaining default prayers and appending priest-created entries.

## Important limitations

The Firebase connection remains disabled until the iOS app is registered in the existing Firebase project and its `GoogleService-Info.plist` is added locally to the Xcode target. That file is ignored by Git and has not been supplied or committed. Until then, live Firestore/Auth operations show a setup message.

The current section view is an integration/test view that displays fetched JSON. It is not the final user-friendly content presentation. Bible, Rosary, Saints Calendar, candle feature, parish request submission, priest administration, media upload/download/share, voice recording, notification inbox, and APNs device registration are not implemented in native Swift yet.

Do not distribute this foundation as a finished parish app.

## Build approach

- SwiftUI and Xcode.
- XcodeGen generates the Xcode project from `project.yml`.
- Firebase iOS SDK via Swift Package Manager.
- No Expo, EAS, React Native, or Flutter dependency in this native iOS target.
- Bundle identifier: `com.notredamedusecours.parish`.
- Deployment target: iOS 16.0.
- The isolated GitHub Actions workflow builds the iOS Simulator target on a macOS runner. It does not sign, upload, publish, or deploy the app.

## Firebase setup required later

1. In Firebase Console, add an iOS app to the existing project `notre-dame-du-secours` using bundle ID `com.notredamedusecours.parish`.
2. Download that app's `GoogleService-Info.plist`.
3. Add it to the Xcode target locally (or later through an approved protected build-secret workflow). Do not add service-account JSON or Cloudflare secrets to the iOS bundle.
4. Test sign-in with an existing verified parish account and confirm reads against the live `siteContent` documents.

No Firebase production settings or Firestore rules were changed during this preparation.

## Backend preservation

The app reuses the existing Firebase project and Firestore schema documented in `../FIREBASE_DATA_MAP.md`. The notification worker and ImageKit media worker remain separate and unchanged. APNs client registration still needs implementation and live configuration verification.

## Next implementation stages

1. Finish readable, language-aware screens for live parish content.
2. Implement registration, email verification handling, and password recovery using existing Firebase Authentication.
3. Implement prayer request submission and owner-specific replies; priest-only admin functions must remain protected by Firestore rules.
4. Import and render the Catholic Bible and Rosary data.
5. Add native APNs token registration against the existing parish notification API.
6. Add media operations through the existing ImageKit worker and native voice recording.
7. Test on physical iPhones and prepare App Store privacy, support, metadata, and review materials.

Do not merge this folder into `main` or alter Android workflows without explicit approval.
