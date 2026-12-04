# Notification publication deduplication

## Decision

Do not add a recipient registry for the current notification problem. The existing Firestore user/device scan is an accepted cost. The priority is to prevent the same saved content version from creating duplicate inbox entries and duplicate pushes.

## Confirmed current behavior

For one call to `POST /notify-content`, the Worker:
1. Reads the saved `siteContent/{key}` document.
2. Loads eligible users and registered devices.
3. Creates one inbox entry per eligible user (not one per Mass entry).
4. Sends one push per eligible registered device.

The Mass Schedule entries are read from one saved content document. The Worker does not loop over Mass entries to create separate notifications.

Before this change, every repeated `/notify-content` request created fresh inbox IDs and sent another push, even when the saved Firestore document had not changed.

## Implemented on this development branch

- Uses the Firestore document `updateTime` as the identity of a saved publication.
- Claims the identity atomically through the already-configured `NotificationBadgeCounter` Durable Object.
- Stores the most recent 50 publication versions per notification category.
- If the same category/version is requested again, returns a duplicate response before creating inbox entries or sending push notifications.
- A later save updates Firestore `updateTime`, so a genuinely new publication can notify users once.
- No new Durable Object class, binding, migration, recipient registry, or Firestore schema is introduced.

## Scope and safeguards

- Applies to announcements, parish life and Mass Schedule.
- Does not change the existing recipient selection, language, preferences, inbox format, badge counter or FCM/APNs delivery.
- Does not change the ImageKit Worker.
- This is a development-branch change only. Do not deploy it or merge it into `main` until tested and explicitly approved.

## Remaining validation

1. Confirm one Mass Schedule save with many entries results in one inbox entry per eligible user and one push per registered device.
2. Repeat the same notification request without changing the Firestore document; expect `duplicate: true`, zero inbox writes and zero pushes.
3. Save a changed Mass Schedule; expect one new notification per eligible user.
4. Test Android badge clearing and iOS delivery separately.
5. Check the behavior when an inbox write or push delivery partially fails; the current deduplication claim is retained to avoid duplicate retries.
