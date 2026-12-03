# Native iOS app — Notre-Dame-du-Secours

This is a separate SwiftUI iOS application. It does not replace the current website or Android application.

## Current stage

The first commit establishes the native SwiftUI project structure, app identity, dark navy/gold visual foundation, language selection (Arabic, English, French, Italian), and the parish section navigation shell.

**The section screens are placeholders at this stage.** Firebase authentication, live Firestore content, media operations, voice recording, and APNs registration have not yet been connected. Do not distribute this prototype.

## Build approach

- SwiftUI and Xcode.
- XcodeGen generates the Xcode project from `project.yml`.
- No Expo, EAS, React Native, or Flutter dependency in this native iOS target.
- The bundle identifier is `com.notredamedusecours.parish`.
- Deployment target is iOS 16.0.
- The project is intended to build on a macOS GitHub Actions runner; a Windows machine cannot run Xcode.

## Backend integration plan

Reuse the existing Firebase project and existing parish data. Before enabling Firebase in this target, register an iOS app with bundle ID `com.notredamedusecours.parish` in the existing Firebase project and add its `GoogleService-Info.plist` to this project as a protected configuration file. Do not commit private service-account credentials or Cloudflare secrets.

The existing notification worker already contains an APNs delivery path. Its required APNs environment values and actual live configuration must be checked separately by the account owner. No worker source or configuration was changed as part of this scaffold.

## Next implementation stages

1. Add Firebase iOS SDK and connect sign-in to the existing Firebase Authentication users.
2. Map existing Firestore collections and document fields before implementing live content screens.
3. Implement parish content, prayer requests, priest-only administration, and language-specific content.
4. Add native APNs device-token registration against the existing parish notification API.
5. Add media upload/download/share and voice recording using the existing ImageKit integration.
6. Test on physical iPhones and prepare App Store privacy, support, metadata, and review materials.

Do not merge this folder into `main` or alter Android workflows without explicit approval.
