# Notre-Dame R2 migration media Worker

This is the version-controlled source for the **isolated migration Worker**. It does not replace the currently deployed production media Worker.

## Resources

- Worker name: `notre-dame-media-api-r2-migration`
- R2 bucket: `notre-dame-media`
- R2 binding: `MEDIA_BUCKET`
- Firebase project: `notre-dame-du-secours`
- Upload: `POST /upload`
- Safe delete: `POST /delete`
- Public read: `GET /media/{object-key}`

## Deployment

The GitHub Actions workflow `.github/workflows/deploy-r2-migration-worker.yml` is manual and checks out only `migration/cloudflare-r2-media`.

It expects these GitHub Actions repository secrets (configure once):

- `CLOUDFLARE_API_TOKEN`: Cloudflare API token permitted to deploy Workers and bind the existing R2 bucket.
- `CLOUDFLARE_ACCOUNT_ID`: Cloudflare account ID.
- `FIREBASE_WEB_API_KEY`: the Firebase web API key for project `notre-dame-du-secours`.

The workflow deploys the Worker and maps the existing `VITE_FIREBASE_API_KEY` GitHub Actions secret to the Cloudflare Worker secret `FIREBASE_WEB_API_KEY`. Secret values are never written to the repository or printed in workflow logs.

## Safety behavior

- Upload and delete require a valid Firebase ID token for the verified, enabled parish priest account.
- Delete requires the verified, enabled parish priest and validates that any supplied URL matches the exact R2 object key.
- Before deleting, the Worker paginates and scans every document in the app's audited top-level collections: `siteContent`, `prayerRequests`, and `users`. This includes all CMS documents (announcements, parish life, mass schedule, prayer library, faith content, and future `siteContent` entries), not just two named documents.
- It also scans every document in each user's `devices` subcollection. The `notificationInbox` is intentionally excluded because Firestore rules allow owners, not the priest, to read other users' inboxes. The current notification Worker writes only routing fields and, for legacy announcements, ImageKit voice-note URLs there; it does not write R2 object keys.
- If any reference is found, the Worker returns HTTP 409 and retains the object. If any Firestore request, page, or permission check fails, it fails closed and retains the object.
- The reference scan runs twice immediately before deletion to reduce the chance of a concurrent CMS save racing the delete.
- Prayer/prayer-library media sections are protected from deletion even when no current reference is found.
- Existing ImageKit media is never deleted by this Worker.
- This is an explicit orphan-cleanup endpoint, not an automatic retention scheduler. Category-based expiry (announcements 30 days after expiry, events 30 days after event, temporary notices 7 days) is not enabled by this endpoint.
- Existing ImageKit media is not deleted by this Worker.
- New uploads may include a validated `contentDate` snapshot in R2 custom metadata. Announcement voice notes label this snapshot `expiresOn`; other dated parish media labels it `contentDate`. The snapshot is advisory only: it can become stale if an editor changes the Firestore date later, so it must never authorize deletion by itself. Firestore remains the source of truth, and no automatic retention/deletion is enabled.
- The Worker uses the same existing R2 bucket, so uploaded test objects are real objects in that bucket.
- This Worker has a separate `.workers.dev` name. The current production Worker remains untouched.

## Important

Do not change the website's active media API URL to this Worker until the isolated deployment and upload, playback, authorization, and safe-delete tests pass.
