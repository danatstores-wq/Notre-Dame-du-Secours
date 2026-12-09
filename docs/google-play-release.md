# Google Play release preparation

This repository keeps the existing APK test workflow separate from the Google Play App Bundle workflow.

## Required GitHub Actions secrets

Before running **Build Notre-Dame-du-Secours Google Play AAB**, add these four secrets in the repository's Settings → Secrets and variables → Actions:

- `ANDROID_UPLOAD_KEYSTORE_BASE64`
- `ANDROID_UPLOAD_KEYSTORE_PASSWORD`
- `ANDROID_UPLOAD_KEY_ALIAS`
- `ANDROID_UPLOAD_KEY_PASSWORD`

Do not commit the keystore or its passwords to the repository.

## Create a new upload key (only if you do not already have the correct upload key)

Because the app has not yet been published, you can create a dedicated upload key. Run this on a trusted computer with Java's `keytool`:

```powershell
keytool -genkeypair -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias notredamedusecours-upload
```

Keep the `upload-keystore.jks` file and its passwords in a secure backup. Losing the upload key can delay future updates. Do not upload the keystore file to GitHub as a normal repository file.

On Windows PowerShell, encode the keystore for the first secret:

```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("upload-keystore.jks")) | Set-Clipboard
```

Paste the clipboard contents into the `ANDROID_UPLOAD_KEYSTORE_BASE64` secret. Put the keystore password, alias (`notredamedusecours-upload` if you used the command above), and key password into their corresponding secrets.

If you already have an upload key intended for this exact Android package, use that key instead of creating a new one. Never replace a key after uploading the first Play release without following Google's upload-key reset process.

## Build

After all four secrets exist, open GitHub Actions → **Build Notre-Dame-du-Secours Google Play AAB** → Run workflow. The signed bundle is published as the artifact `notre-dame-du-secours-google-play-aab`.

The workflow runs the project tests, builds with target API 37, verifies that broad Android 13+ photo/video/audio read permissions are absent, bundles the offline Bible assets, and signs the AAB with the upload key.

## Play Console tasks that cannot be completed from this repository

Complete the Play Console declarations using the app's actual behavior:

- App access: provide reviewer instructions and a working reviewer account if any app content is gated behind sign-in.
- Data safety: declare account identifiers/email, prayer-request content (which can reveal religious beliefs), push tokens/device information, and any other data actually processed by Firebase and the parish media/notification services. Confirm data sharing and retention with the service providers.
- Account deletion: provide the public account-deletion URL shown in the app and complete the Data deletion questions.
- Content rating, target audience, ads declaration, store listing, screenshots, contact details, and testing track.
- If the Play Console account is a personal account subject to the closed-testing rule, complete the required test before applying for production access.

This preparation branch does not change `main` or publish the app.
