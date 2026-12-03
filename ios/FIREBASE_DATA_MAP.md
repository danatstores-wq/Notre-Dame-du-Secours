# Existing Parish Backend Map for Native iOS

This map is based on the current `index.html`, tracked `src/data/` files, and notification-worker source. It is documentation for the separate iOS implementation; no production backend was changed.

## Firebase project

- Project: `notre-dame-du-secours`
- Authentication: Firebase email/password; the current website requires verified email for prayer requests and priest administration.
- Priest administrator: `notredamedusecours5@gmail.com` (the current web app checks both email and verified status).
- Firestore content reads use the existing `siteContent` documents.

## Firestore documents and collections observed

### `siteContent/{key}`

The web CMS reads/writes a document with a `payload` field, plus `updatedAt` and `updatedBy`. CMS keys observed:

- `massSchedule`
- `announcements`
- `parishLife`
- `prayers`
- `faithContent`

For prayers, the web app merges saved prayer entries with the bundled default prayer library. A native implementation must preserve that merge behavior rather than replacing the full prayer library with only edited entries.

### `prayerRequests/{requestId}`

Fields observed in the current app include:

- `userId`
- `email`
- `name`
- `message`
- `createdAt`
- `status`
- `reply`
- `repliedAt` (used to sort replies)
  
The current user can submit a request only when signed in and email-verified. The app checks `users/{uid}.prayerBlocked` before accepting a request. The priest dashboard lists requests, writes replies, blocks/unblocks users, and can delete requests. The iOS app must enforce priest-only operations through trusted security rules/backend checks, not only hide controls in the UI.

### `users/{uid}`

Fields observed:

- `notificationPreferences` map: `announcements`, `massSchedule`, `parishLife`, `prayerReplies`
- `language`
- `prayerBlocked`
- profile name is maintained through Firebase Authentication display name

Subcollections observed:

- `users/{uid}/devices/{deviceId}`: device token, platform, language, preferences, updatedAt. The existing notification worker accepts platform `ios` and has an APNs delivery path.
- `users/{uid}/notificationInbox/{notificationId}`: notification history, read state, and createdAt. Deleting an inbox entry only dismisses it for that user.

## Bundled content currently tracked

- `src/data/prayers.json` and `src/data/prayers-data.js`: multilingual prayer categories and entries.
- `src/data/rosary.json` and `src/data/rosary-data.js`: rosary content.
- `src/data/mass-schedule.json`: initial mass schedule structure.
- `src/data/announcements.json`: initial announcement structure.
- `src/data/parish-life.json`: initial parish-life structure.
- `src/data/saints-calendar/2026.json` and `2027.json`: calendar data.
- The Catholic Bible is bundled in the web app's existing local data/assets; its precise native import format still needs a separate inventory before implementation.

The JSON files above are initial source/bundled content. The live CMS payloads in Firestore may be more current and remain authoritative for content that the priest edits.

## Existing service endpoints observed

- Parish API / notification worker: `https://notre-dame-du-secours-api.notredamedusecours5.workers.dev`
- ImageKit upload authorization and deletion currently use the separate media worker at `https://falling-mountain-620d.notredamedusecours5.workers.dev`.
- Image CDN: `https://ik.imagekit.io/qc3ueqz03`

The two workers have distinct responsibilities. The iOS app must preserve that separation. No worker code or configuration was changed.

## Native implementation rules

1. Register a new iOS app in the existing Firebase project using bundle ID `com.notredamedusecours.parish`; download its `GoogleService-Info.plist` and keep that app configuration out of public commits.
2. Use the existing Firebase Auth accounts. Do not create a second user database.
3. Read the same `siteContent` documents and preserve their payload shapes.
4. Keep prayer request ownership, email verification, blocking, and priest authorization behavior.
5. Register iOS APNs device tokens using the existing notification API. Do not modify the notification worker as part of client implementation.
6. Use the existing ImageKit media flow and media worker; do not route media uploads through the notification worker.
7. Before writing native admin screens, inspect the current Firestore security rules and verify that privileged actions are protected server-side.
8. Test with a non-admin account and the verified priest account before considering the app ready.
