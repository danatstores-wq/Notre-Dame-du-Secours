# Notification recipient registry migration

## Goal

Remove the full Firestore `users` scan and collection-group `devices` scan from every parish-wide content publication while preserving:

- per-user notification inbox entries, including for users without push-enabled devices;
- account-level preferences overriding device-level preferences;
- device-specific language and platform;
- Android FCM and iOS APNs delivery;
- badge counts and existing notification routing.

## Current behavior (main)

`POST /notify-content` currently:
1. Reads `siteContent/{key}` to verify the published payload.
2. Queries up to 1,000 documents from the `devices` collection group.
3. Lists every root `users` document (pages of 1,000, up to 100 pages).
4. Applies account/device preference precedence in memory.
5. Writes one `notificationInbox` document per eligible user and sends push to eligible devices.

The full user/device enumeration is repeated for each content publication. The device query also has a hard 1,000-document limit and is not paginated.

## Proposed design

Use a durable recipient registry in Cloudflare Durable Object storage as a materialized index. Firestore remains the source of truth for account preferences and registered device documents.

Each registry record is keyed by Firebase UID and contains only:
- UID;
- preferred language;
- normalized account notification preferences;
- registered device token, platform, language and normalized device preferences.

The Worker reads the registry when sending a parish-wide notification. It does not enumerate Firestore users/devices for each publication.

### Required synchronization

1. **Backfill:** a priest-only, idempotent migration endpoint reads the existing users and device records once and populates the registry. It reports counts and refuses to mark the registry ready if any page/query fails.
2. **Web/Android:** after verified sign-in, sync the signed-in user's account record; after saving notification preferences, sync the saved preferences; device registration updates the same registry record.
3. **iOS:** after verified sign-in and after saving preferences, sync the account record; APNs device registration updates the registry record.
4. **Future updates:** all preference/device writes must update Firestore first and then the registry. If registry sync fails, report/retry the sync and keep the legacy notification path available until the registry is healthy.
5. **Removal:** device unregister/removal must remove that device from the registry. Account deletion/moderation workflows must also update it.

### Safe rollout

- Phase A: implement registry class, authenticated sync/backfill endpoints and tests on a non-production branch.
- Phase B: update web/Android and iOS clients on their respective development branches.
- Phase C: run the one-time backfill and compare registry counts against Firestore counts.
- Phase D: enable registry-based notification delivery behind a readiness flag; keep the existing Firestore scan as rollback fallback.
- Phase E: test all four languages, each preference combination, users with no devices, multiple devices per user, Android delivery, iOS pending/real APNs delivery, inbox creation and badge updates.
- Only after validation should the Worker deployment workflow be run. The workflow deploys automatically on changes to `cloudflare-worker.js` on `main`, so no Worker change may be pushed to `main` during development.

## Non-goals

- Do not change the ImageKit Worker.
- Do not change the Firestore source-of-truth schema or notification inbox format.
- Do not remove per-user inbox entries.
- Do not deploy or alter production while developing/testing.
