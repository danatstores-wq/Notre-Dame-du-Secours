# Firebase and Media Data Map for Native iOS

This document describes the existing parish backend used by the native app. It is not authorization to change production Firebase or Worker configuration.

## Firebase project and identity

- Firebase project: `notre-dame-du-secours`.
- Authentication: Firebase email/password with email verification.
- Priest identity used by the current media uploader: verified account `notredamedusecours5@gmail.com`.
- Native bundle ID: `com.notredamedusecours.parish`.
- Native app uses the existing Firebase project; it does not create a second user database.

## Firestore content

### `siteContent/{key}`

The app reads the `payload` field from existing content documents. Native screens use the existing content payloads, including:

- `massSchedule`
- `announcements`
- `parishLife`
- `prayers`
- `faithContent`
- `importantLinks` (native Our Church tab reads this live; localized title/URL values are supported, disabled links are filtered, order is respected, and English fallback is used)

The native Important Links screen is read-only. The website/priest CMS remains the content editor.

### `prayerRequests/{requestId}`

The app uses request ownership, verified-email checks, user message, timestamps, status, and priest reply fields. Users see their own requests and replies; priest moderation includes reply, block/unblock, and deletion. Security rules and trusted backend authorization remain the security boundary.

### `users/{uid}`

The app uses user profile/language and notification preferences, including categories:
- `announcements`
- `massSchedule`
- `parishLife`
- `prayerReplies`

The app also uses device-registration and notification-inbox subcollections for push registration and notification history/read state.

## Bundled data

- Four local Catholic Bible datasets, 73 books each.
- Bundled prayer and Rosary data.
- Initial Mass schedule and announcement content.
- Saints Calendar data for 2026 and 2027.
- Parish audio assets.

Bundled content provides offline/fallback content; live Firestore content remains authoritative for priest-edited CMS sections.

## Media upload API

The current website source and native iOS uploader use:
`https://notre-dame-media-api-r2-migration.notredamedusecours5.workers.dev/upload`

Native uploads:
- Send the Firebase ID token as `Authorization: Bearer <token>`.
- Use multipart fields `file`, `kind`, `section`, and optional `contentDate`.
- Use `section=announcements` for announcement media and PDFs; Parish Life PDFs use `section=parish-life`.
- Client limits: image 8 MB, audio 100 MB, video 100 MB, PDF 25 MB.
- Expect a successful response to include a media URL and file ID; returned metadata is stored with the content payload.
- Use a temporary multipart file and file-based URLSession upload for large media.

The endpoint above is the current website/iOS source contract. A separate Cloudflare Worker deployment/configuration is outside this branch and has not been modified. Do not infer that every historical Worker hostname is interchangeable.

## Notifications

- Native device registration uses the existing parish notification API worker.
- The native app includes notification preferences, inbox, routing, and badge handling.
- APNs credentials, App ID capability, signing, and live delivery must be configured and verified separately.
- Do not change the notification Worker as part of iOS client preparation.

## Security and privacy

- Do not treat hidden UI controls as authorization; Firestore rules and trusted server-side checks must enforce access.
- User account deletion must remove the user's personal account data while retaining shared parish content.
- Prayer requests may contain sensitive religious information. Privacy disclosures must explain collection, access, use, retention, and deletion accurately.
- Do not edit Firestore production rules, user data, or Worker configuration as part of this documentation update.
