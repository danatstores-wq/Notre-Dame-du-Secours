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
- Delete is deliberately disabled and always retains the object, even for the verified priest.
- The earlier reference scan covered only `siteContent/announcements` and `siteContent/parishLife`; that is not sufficient proof that media is unused across the whole app. Deletion must remain disabled until every media-bearing Firestore location is audited.
- Existing ImageKit media is not deleted by this Worker.
- The Worker uses the same existing R2 bucket, so uploaded test objects are real objects in that bucket.
- This Worker has a separate `.workers.dev` name. The current production Worker remains untouched.

## Important

Do not change the website's active media API URL to this Worker until the isolated deployment and upload, playback, authorization, and safe-delete tests pass.
