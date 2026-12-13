# App Store Submission Worksheet — Notre-Dame-du-Secours

Working branch: `ios-appstore-prep`  
Bundle ID: `com.notredamedusecours.parish`  
Previously build-validated source commit: `939f6610c31fc8f96d59625c4550c185ae94aaf0` (this predates later source corrections; the current branch has intentionally not been rebuilt)

This is a preparation worksheet, not a claim that the app is approved or ready to submit. Confirm all text, translations, links, privacy answers, and legal authorization before entering them in App Store Connect.

## Apple metadata limits

Checked against current Apple App Store Connect documentation on 2026-12-13:

- App name: 2–30 characters.
- Subtitle: maximum 30 characters.
- Description: maximum 4,000 characters; plain text.
- Keywords: maximum 100 bytes; comma-separated.
- Promotional text: maximum 170 characters.
- Support URL: must lead to actual support/contact information.
- Privacy Policy URL: required.

References:
- https://developer.apple.com/help/app-store-connect/reference/app-information/app-and-compliance-information
- https://developer.apple.com/help/app-store-connect/reference/app-information/platform-version-information
- https://developer.apple.com/app-store/product-page/

## Proposed English storefront draft

Proposed copy only; obtain parish approval before publication.

**App name**  
Notre-Dame-du-Secours

**Subtitle**  
Mass times, prayers & parish

**Promotional text**  
Stay connected with parish life, daily prayer, Mass schedules, and community updates.

**Description**

Stay connected with Notre-Dame-du-Secours through parish news, prayer, and community life.

With the Notre-Dame-du-Secours app, you can:

• Read the Catholic Bible in Arabic, English, French, and Italian, including offline access.
• Follow the Rosary and explore the prayer library.
• Check Mass schedules and parish announcements.
• Discover parish activities, groups, and community updates.
• Browse the Saints Calendar and explore our faith.
• Light a candle and learn about our church.
• Send a prayer request and receive a response from the parish when available.
• Save favorite prayers and receive parish notifications.

The app brings parish information and spiritual resources together in one place. Some features require an internet connection and a registered account.

**Keywords — draft only**  
Catholic,Christian,Bible,Rosary,prayer,Mass,church,saints,parish

Before use, check the keyword list against the selected app name, subtitle, category, byte limit, and final localizations.

## Localization still required

Prepare and proofread each App Store localization:

- Arabic: app name, subtitle, promotional text, description, keywords.
- French: app name, subtitle, promotional text, description, keywords.
- Italian: app name, subtitle, promotional text, description, keywords.

Have fluent speakers review religious terminology; do not publish unreviewed machine translations.

## URLs and contact details

- Privacy Policy: https://danatstores-wq.github.io/Notre-Dame-du-Secours/privacy.html
- Terms: https://danatstores-wq.github.io/Notre-Dame-du-Secours/terms.html
- Account deletion information: https://danatstores-wq.github.io/Notre-Dame-du-Secours/delete-account.html
- These project-site paths match the URLs currently embedded in the native registration UI. The files exist in the production repository's `main` branch; confirm the published Pages URLs load successfully before submission.
- Candidate Support URL: `https://danatstores-wq.github.io/Notre-Dame-du-Secours/privacy.html` — the existing page displays the parish contact email `notredamedusecours5@gmail.com` in all four languages. Confirm with the parish owner that this page is acceptable as the public support destination; a dedicated support page is preferable if the parish later provides one.
- Confirm that the public policy and terms match the final native app and actual backend practices.

## App Store Connect decisions to complete

- Primary language: confirm (English is a proposed default; owner approval required).
- Primary category: evaluate Lifestyle versus Reference based on the app's primary purpose.
- Secondary category: optional; select only if appropriate.
- Age rating: complete Apple's current questionnaire based on actual content and features.
- Content rights: confirm parish permission for Bible translations, prayers, audio, images, logos, and other third-party content.
- Pricing: confirm free availability and storefront territories.
- Screenshots: capture genuine current iPhone and iPad app screens; do not imply unavailable functionality.
- App Review notes: explain registration, verified-email flow, priest-only controls, prayer-request moderation, and a safe way to test with synthetic/demo content. Do not expose real parishioners' private prayer requests.
- Reviewer account: create only when needed and enter credentials in App Store Connect review-information fields, not this repository.

## Source-level privacy audit — current native implementation

Reviewed on 2026-12-13 from the current iOS source (not from assumptions about the web/Android app):

- Registration collects a display name and email address through Firebase Authentication. The app stores a Firebase user UID as the account identifier, plus language and notification preferences in the user's Firestore profile.
- The registration checkbox blocks account creation unless accepted. The native registration now records a Firestore server timestamp (`policiesAcceptedAt`) and the method (`in_app_registration`) on the user's profile. The checkbox covers acceptance of the Terms of Use and acknowledgment of the Privacy Policy together; it does not separately record two independent choices or a document version. The profile is removed by the in-app account deletion flow. This is an audit record of the user's action, not a substitute for any separate consent that applicable law may require.
- Prayer requests are stored in Firestore with the user's UID, email, display name, free-form message (up to 5,000 characters), server timestamp, and status. This is the clearest sensitive-data category: prayer text can disclose religious beliefs and other personal information.
- When notifications are enabled, the app sends the APNs device token, Firebase UID, platform, language, and notification preferences to the existing notification Worker. Firestore also stores notification inbox/read state and device records.
- The native media uploader currently allows the two verified priest emails `notredamedusecours5@gmail.com` and `abikhair2020@gmail.com`; ordinary parishioner accounts cannot use this uploader. The second address was added for Google Play review access and should be reviewed before public iOS release; if it is no longer needed, remove it consistently from the iOS allowlist and the corresponding backend/Worker authorization configuration. The uploader sends media and metadata to the configured Cloudflare R2 endpoint. Confirm the allowlist and server-side authorization agree across every media upload entry point.
- Account deletion reauthenticates with the current password, deletes prayer-request records matching the UID, notification inbox records, device records, the Firestore profile, and then the Firebase Authentication account. Shared parish content is intentionally retained. After remote deletion succeeds, the app clears locally stored favorites, pending personal reminders, all delivered app notifications (including remote parish alerts), reminder records, and locally cached notification-preference choices. Turning off personal reminders alone does not erase the other notification preferences. The locally cached APNs token is also cleared; notifications can be enabled again if the person later signs in with another account. If remote deletion fails or is partial, local cleanup is not run, so the user can retry. Verify the external deletion request process, provider backup/log retention, and published policy against actual operational practices.
- The XcodeGen package list includes FirebaseCore, FirebaseAuth, and FirebaseFirestore. No FirebaseAnalytics product is explicitly linked in the project configuration. Do not declare “no diagnostics collected” until SDK defaults and backend logs are checked.
- The native source does not request advertising tracking permission and the configured package list shows no advertising SDK. Confirm the final dependency graph before answering Apple's tracking questions.

The published policy says the parish is responsible for processing, describes prayer requests and notification tokens, identifies Firebase and Cloudflare processing, and states that Firebase Analytics is not currently initialized. Reconcile the policy with the actual retention/deletion process and verify every claim before submission.
## Privacy questionnaire — implementation-based review required

Do not fill App Privacy answers by copying the policy or assuming Firebase implies a particular label. Verify app source, Firebase configuration/SDK behavior, Cloudflare media handling, and notification registration.

Review at least:
- Account information: email address, display name, or other profile fields actually collected.
- Account identifiers: Firebase UID or other identifiers linked to an account.
- User content: prayer-request text and attachments; requests may reveal religious beliefs.
- Device identifiers: APNs/device tokens and notification registration data.
- User-generated media: confirm whether any non-priest user can submit media and whether admin uploads are linked to an account.
- Diagnostics and analytics: verify the SDKs actually included and whether diagnostics/analytics are collected or transmitted.
- Purposes, linkage, tracking, third-party processing, retention, and deletion for every collected data type.

Prayer requests can reveal religious beliefs, which Apple treats as sensitive information. This makes individual-developer enrollment a material review risk under Guideline 5.1.1(ix), which says apps in highly regulated fields or requiring sensitive user information should be submitted by the legal entity providing the service. Written parish authorization may help establish permission and responsibility but does not guarantee Apple will accept an individual account. Seek written guidance from Apple Developer Support before submitting.

## Signing and release gate

- Current branch source corrections after the previously validated commit are not build-verified. Enrollment is now reported complete; signed build/TestFlight work still requires signing assets, protected secrets, and an explicit build request.
- Apple Developer Program membership: owner reports enrollment completed; verify App Store Connect and Certificates, Identifiers & Profiles access is active.
- App ID / bundle ID registration: pending.
- Signing certificate and provisioning profile: pending.
- Push Notifications capability and APNs key: pending.
- Protected GitHub signing secrets: pending.
- Signed archive and TestFlight upload: pending.
- Physical-device test pass: pending.
- Final privacy disclosures and review notes: pending.
- Parish authorization and Apple's response to the individual-account question: pending.

## Scope

All preparation stays on `ios-appstore-prep`. Do not merge to `main`, change Android, deploy the website, alter Firebase production settings/rules, or modify Cloudflare Workers without explicit approval.
