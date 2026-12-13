# iOS App Store privacy and release audit

Audit date: 13 December 2026  
Branch: `ios-appstore-prep`  
Bundle ID: `com.notredamedusecours.parish`

This is an implementation audit, not legal advice, a completed App Store privacy label, or a statement of Apple approval. Recheck the final release build and all server-side behavior before submission.

## Confirmed in the iOS source

- Firebase Authentication uses email/password registration and email verification. The app stores the Firebase UID as the account identifier; the chosen display name is written to the Firebase Auth profile.
- Registration is blocked unless the user checks the combined Terms of Use / Privacy Policy acknowledgment. The profile document records `policiesAcceptedAt` (server timestamp) and `policyAcceptanceMethod = in_app_registration`. It does not record a policy version or a separate consent choice.
- Prayer requests are submitted with the account UID, email, display name, free-form message (maximum 5,000 characters), server timestamp, and status. Prayer text may reveal religious beliefs or other sensitive personal information.
- Notification registration requests permission for alerts, sounds, and badges. The app sends the Firebase UID, APNs device token, platform, language, and notification preferences to the existing parish notification Worker. The app also reads a Firestore notification inbox.
- Priest media uploads use the existing Cloudflare R2 Worker and a Firebase ID token. The native uploader checks the verified parish-priest email before upload. This client check is not a substitute for server-side authorization.
- The app records optional priest voice notes using AVAudioRecorder/AVAudioSession in the priest announcement and parish-life editors. It saves downloaded parish media to Photos using add-only Photos authorization. No camera capture API or camera permission request was found in the audited Swift sources.
- Firebase packages explicitly linked by the XcodeGen project are FirebaseCore, FirebaseAuth, and FirebaseFirestore. Firebase Analytics and Crashlytics are not explicitly linked in this project configuration. The Firebase iOS SDK 11.0.0 Swift Package manifest explicitly processes privacy manifests for FirebaseCore, FirebaseAuth, and FirebaseFirestore as package resources. The project currently allows compatible Firebase 11.x releases (`from: 11.0.0`), so the exact resolved package version and transitive package manifests must still be checked when the dependency graph is locked for release. Do not copy vendor manifests into the app's own manifest. The app's own `PrivacyInfo.xcprivacy` declares `NSPrivacyAccessedAPICategoryUserDefaults` with reason `CA92.1` for app-private settings. Its XcodeGen resource declaration has been moved into the target `sources` list with `buildPhase: resources`, because XcodeGen ignores a top-level target `resources` key. The previous CI run built both products successfully but exposed that packaging mistake: the manifest was absent from both app bundles. The packaging declaration is corrected in source, but is intentionally not being rebuilt now.
- Personal reminders, favorites, and notification preferences are stored locally on the device. After remote account deletion succeeds, the iOS flow clears favorites, pending personal reminders, all delivered notifications belonging to the app, reminder records, and cached notification preferences. Disabling only personal reminders uses a separate cancellation method and does not erase the other notification choices. If remote deletion fails or is partial, local account cleanup is not run, allowing the user to retry.
- The iOS project currently declares iOS 16.0, iPhone and iPad support, and the Lifestyle category.

## Authentication lifecycle and account switching

The current source now exposes the active Firebase UID to the SwiftUI layer. Account-scoped section loading is keyed to that UID, clears its previous content before reloading, and ignores any in-flight result that returns after the signed-in UID changes. This prevents an already-open prayer-request screen from displaying a previous account's response after account switching. The notification inbox listener also checks that its callback still belongs to the active UID before publishing results, preventing a queued callback from the previous account overwriting the new inbox.

Registration now signs out the newly created account if profile setup, Firestore profile creation, or verification-email delivery fails. This prevents an incompletely configured or unverified account from remaining active in the app. A Firebase Auth account may still have been created before a later registration step fails; verify the account in Firebase Authentication and provide a recovery path for the user rather than assuming the Auth account was rolled back.

The profile sign-in screen now offers a “Resend verification email” action. It asks the user to re-enter their email and password, signs in only long enough to reload the Firebase user and send a fresh verification message, and then signs out again. If the address is already verified, the app reports that instead. This also provides a recovery path when Firebase Auth account creation succeeded but a later profile or verification-email step failed. It does not delete an incomplete Auth account; account cleanup for abandoned registrations remains an administrator/support operation.

These changes are source-reviewed only. They have not been built or tested on a simulator or physical device.

## App Privacy declaration worksheet (verify before entering App Store Connect)

| Data area | Source-level evidence | Review before declaration |
|---|---|---|
| Contact info | Email address used by Firebase Auth; included in prayer-request records | Confirm whether linked to the user and declare purposes accurately |
| Identifiers | Firebase UID; APNs device token | Determine provider-side use and whether token is linked to account |
| User content | Prayer-request free text and priest replies | Treat prayer content as potentially sensitive; explain pastoral access |
| Other user content | Display name and account profile; administrator media is parish content | Confirm what data is collected from ordinary users versus parish administrators |
| Usage / diagnostics | Firebase SDK and server/worker operations | Inspect Firebase console settings, Cloudflare logs, and any diagnostics enabled by providers |
| Tracking / advertising | No ad SDK or tracking implementation found in the iOS project files audited | Confirm final resolved dependencies and no third-party tracking before answering |

Do not mark a data type as “not collected” merely because the app source does not directly call an analytics API. Include third-party SDK and server-provider behavior where applicable.

## Account deletion — remaining server verification

The in-app deletion flow reauthenticates the account, deletes prayer-request documents queried by `userId`, deletes the user's Firestore notification inbox and `devices` subcollection, deletes the user profile, and then deletes the Firebase Authentication user. It does not delete public parish content.

The production `firestore.rules` file on `main` was also inspected read-only: it explicitly permits an authenticated owner to delete their own prayer-request documents, notification-inbox documents, device documents, and user profile. This matches the client-side deletion sequence; no Firestore rules change was made. The notification Worker source was checked: `/register-device` stores the APNs/FCM token in `users/{uid}/devices/{deviceId}`. The iOS deletion flow deletes that exact `devices` subcollection, along with `notificationInbox`, the user's profile, and prayer-request documents matching the UID. Replies are fields on the prayer-request document, so they are removed with it. No separate notification token collection was found in the inspected Worker. Provider logs/backups and partial-failure recovery still require operational verification; do not promise immediate erasure from provider backups or logs.

After the remote deletion method returns successfully, the UI clears local favorites and invokes a dedicated account-cleanup routine. That routine removes pending personal reminders, all delivered notifications for this app (including remote parish alerts already visible in Notification Center), stored reminder records, locally cached notification preferences, and the locally cached APNs device token. Disabling reminders alone does not invoke this full cleanup. The cached APNs device token is also removed from local storage after account deletion. If the person later enables notifications under a new account, iOS can issue/register the device token again. If remote deletion fails, the UI preserves local data and presents localized retry guidance.

Do not claim that all records are immediately erased from provider backups or logs unless the relevant provider retention behavior has been confirmed. Keep the stated 30-day target on the public deletion page only if the parish can operationally meet it.

## Permission strings

- Microphone: used only when an authorized priest records a voice note.
- Photos: add-only access is used to save a downloaded image/video chosen by the user. No general photo-library read permission is needed by the audited save flow.
- Notifications: requested at runtime and optional.
- Camera: no camera usage was found in the audited Swift source set; do not add a camera permission string unless a camera feature is introduced.

## App Review / enrollment gates

- The parish privacy, terms, and account-deletion pages exist in four languages and include the parish contact email. Confirm the public Pages URLs load in a normal browser after the relevant website deployment.
- Use the privacy-policy URL in the App Store privacy field. A support URL must be a working page that gives users a real support contact; the privacy page has a contact email, but a dedicated support/contact page is preferable.
- Provide a reviewer account and realistic demo content that contains no real parishioner prayer requests.
- The parish authorization letter may document permission to publish and operate the app, but it does not guarantee acceptance of an individual developer enrollment for an app handling sensitive religious information. Obtain written guidance from Apple Developer Support before submission.
- Apple Developer enrollment is now reported complete. App ID registration, App Store Connect app record, distribution signing assets, APNs key upload to Firebase, and GitHub secrets remain to be configured. See `ios/APPLE_DEVELOPER_SETUP.md`.

## Build validation

The existing workflow builds the Simulator app. A separate unsigned generic iOS archive validation job has been added. It validates the Release configuration and archive process only; it is not installable, signed, TestFlight-ready, or an App Store upload.


## iOS push-token account lifecycle (source-reviewed)

- The notification Worker derives each device document ID from `platform + ":" + token` and stores it under the authenticated user's `users/{uid}/devices` collection.
- The existing Worker has a `/register-device` route but no device-unregistration route. The iOS app therefore removes its own deterministic device document directly through Firestore before a normal sign-out. The current Firestore rules on `main` explicitly permit an authenticated user to delete only their own device registration.
- The cached APNs token remains on the phone as device-level registration material. After another verified account signs in, the app re-registers that token under the new UID. This avoids retaining the previous account's device registration after a successful sign-out.
- If Firestore cannot remove the device record, an explicit sign-out is stopped and the user sees the error, so the app does not knowingly end the session while leaving that account's push registration behind. The automatic next-launch cleanup for a non-remembered session is best-effort because the app must still honor the session-only preference.
- No Cloudflare Worker, Firebase production rule, Android, or website code was changed for this iOS-only correction.
- Source-reviewed only; not built or tested on an Apple device.


### Additional iOS notification lifecycle hardening

- Cached APNs registration is retried when either the authenticated UID changes or email-verification state becomes true. This covers the case where Firebase publishes the UID before the refreshed verification state.
- The app clears the displayed push-registration status when the signed-in UID becomes nil, preventing the previous account's registration status from remaining visible on the signed-out screen.
- Source-reviewed the privacy permission strings against native usage: the app requests microphone access for priest voice-note recording and add-only Photos access only when a user explicitly saves a downloaded image/video to Photos. The configured usage-description keys match those operations. No camera capture API or camera permission request was found in the reviewed native source.
- Source-reviewed only; no current-branch Xcode build or physical-device permission test has been run.
