# iOS Preparation — Notre-Dame-du-Secours

## Isolation rules

- This work belongs only to the `ios-preparation` branch.
- Never commit iOS preparation changes to `main`.
- Do not edit Android-specific files, Android build workflows, or Android application behavior.
- Do not change Firebase project settings or either Cloudflare Worker as part of this preparation.
- Do not merge this branch or deploy it to GitHub Pages without the owner's explicit approval.

## Initial repository findings (main branch, read-only inspection)

- The current product is documented as a multilingual mobile web app / PWA (Arabic, French, Italian, English), not a React Native project.
- The application entry point is the root `index.html`.
- The inspected root does not contain `package.json`, `app.json`, or `capacitor.config.ts`.
- The HTML already detects iOS devices and adds an `ios-device` CSS class.
- The current HTML Content Security Policy already lists the existing Firebase, ImageKit, and church API endpoints. Those endpoints and the two Cloudflare Workers must remain unchanged during iOS preparation.

## Proposed iOS path

1. Audit the existing PWA for iPhone Safari behavior, safe-area handling, viewport sizing, media capture/playback, downloads/sharing, authentication, and notification behavior.
2. Decide whether the first iOS release should remain an installable Safari PWA or be packaged as a native iOS app. Do not introduce a framework or wrapper until the audit establishes the need.
3. If a native App Store app is required, prepare an isolated iOS wrapper/build configuration in this branch only. Do not use Expo/EAS unless the owner explicitly changes that requirement.
4. Keep Firebase/APNs work separate from the existing Android configuration. Do not change the live Firebase project or APNs settings until an Apple Developer account and a reviewed iOS design are available.
5. Add a macOS/Xcode build path only after the source and signing approach are agreed. A native iOS build requires Xcode on macOS.
6. Test the iOS experience independently, then request approval before any merge or deployment.

## Current status

- Branch created from `main`: `ios-preparation`.
- This document is the only intended initial change.
- No application source, Android configuration, Firebase configuration, Cloudflare Worker, or deployment workflow has been changed.
- No Apple Developer account or signing credentials are available yet.
