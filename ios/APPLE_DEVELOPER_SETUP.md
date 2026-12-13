# Apple Developer and TestFlight Setup

This guide prepares the existing native iOS target for a signed GitHub Actions archive and TestFlight upload. It does not change the Android app, website, Firebase production configuration, or Cloudflare Workers.

## Fixed app identity

- Bundle ID: `com.notredamedusecours.parish`
- Xcode target/scheme: `NotreDameParish`
- App display name: `Notre-Dame-du-Secours`
- Minimum iOS: 16.0

## 1. Apple Developer portal

1. Sign in to [Apple Developer](https://developer.apple.com/account/).
2. Open Certificates, Identifiers & Profiles → Identifiers → App IDs.
3. Register an explicit App ID with bundle ID `com.notredamedusecours.parish`.
4. Enable **Push Notifications** for this App ID and save.
5. Under Keys, create an APNs authentication key with the Apple Push Notifications service enabled. Download the `.p8` file once and record its Key ID and your Team ID. Keep this key private.
6. Create an **Apple Distribution** certificate. Keep the private key with the certificate; export the certificate and private key together as a password-protected `.p12`.
7. Create an **App Store Connect** provisioning profile for this App ID using that Apple Distribution certificate. Download the profile.
8. In App Store Connect, create the app record using the same bundle ID and the chosen primary language/name.
9. In Users and Access → Integrations → App Store Connect API, create an API key with the minimum role needed to upload builds (App Manager is normally sufficient). Download the `.p8` key once and securely retain the Key ID, Issuer ID, and private key.

Do not paste certificates, private keys, passwords, or provisioning profiles into chat or commit them to the repository.

### Creating the distribution certificate from Windows (no Mac required)

If OpenSSL is available in Git for Windows or installed separately, create the private key and CSR in a private local folder:

```powershell
openssl genrsa -out ios_distribution_private.key 2048
openssl req -new -key ios_distribution_private.key -out ios_distribution.csr -subj "/CN=Notre-Dame-du-Secours Apple Distribution"
```

Upload `ios_distribution.csr` when Apple asks for the Certificate Signing Request. Download the issued Apple Distribution certificate (`.cer`) and convert it into a password-protected `.p12`:

```powershell
openssl x509 -inform DER -in distribution.cer -out distribution.pem
openssl pkcs12 -export -inkey ios_distribution_private.key -in distribution.pem -out distribution.p12
```

Keep `ios_distribution_private.key` and the `.p12` password private. The private key must match the CSR used to create the Apple certificate. If the downloaded certificate is already PEM encoded, omit `-inform DER`.

## 2. GitHub Actions secrets

Add these repository Actions secrets in Settings → Secrets and variables → Actions:

| Secret | Value |
|---|---|
| `IOS_GOOGLE_SERVICE_INFO_PLIST` | Full contents of the parish iOS Firebase `GoogleService-Info.plist` |
| `APPLE_TEAM_ID` | 10-character Apple Developer Team ID |
| `APPLE_DISTRIBUTION_CERTIFICATE_P12_BASE64` | Base64-encoded password-protected distribution `.p12` |
| `APPLE_DISTRIBUTION_CERTIFICATE_PASSWORD` | Password used when exporting the `.p12` |
| `APPLE_APP_STORE_PROFILE_BASE64` | Base64-encoded App Store provisioning profile |
| `APP_STORE_CONNECT_KEY_ID` | App Store Connect API Key ID |
| `APP_STORE_CONNECT_ISSUER_ID` | App Store Connect API Issuer ID |
| `APP_STORE_CONNECT_PRIVATE_KEY` | Full contents of the downloaded `.p8` private key |

Base64 can be produced locally on Windows PowerShell without exposing the file contents:
```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("C:\path\to\distribution.p12"))
[Convert]::ToBase64String([IO.File]::ReadAllBytes("C:\path\to\AppStore.mobileprovision"))
```
Copy each command's output directly into its corresponding GitHub secret. Do not put the output in a repository file.

## 3. Configure direct APNs delivery on the existing Cloudflare notification Worker

The current parish notification Worker sends Android notifications through Firebase Cloud Messaging, but sends iOS notifications directly to Apple APNs using the raw APNs device token registered by the iOS app. For this architecture, the APNs authentication key must be configured on the existing notification Worker; uploading it to Firebase Cloud Messaging is not what enables this direct APNs path.

In the Cloudflare dashboard, open the existing notification Worker (`notre-dame-du-secours-api`) and add these encrypted Worker secrets/variables without changing its code or deploying a new version:

| Worker secret / variable | Value |
|---|---|
| `APNS_TEAM_ID` | Apple Developer Team ID |
| `APNS_KEY_ID` | Key ID for the APNs `.p8` key |
| `APNS_PRIVATE_KEY` | Full private-key contents of the APNs `.p8` file, including PEM header/footer if present |
| `APNS_BUNDLE_ID` | `com.notredamedusecours.parish` |

Keep the `.p8` private key out of GitHub source, ordinary variables, chat, and public files. The Worker implementation uses Apple's production APNs endpoint, which is appropriate for TestFlight/App Store distribution builds. A development-signed debug build may use sandbox APNs tokens and is not expected to work against that production endpoint. Do not change Firestore rules or the Worker code as part of this iOS-only preparation.

## 4. App Store Connect

- Confirm the app record's bundle ID exactly matches `com.notredamedusecours.parish`.
- Complete agreements, tax/banking agreements, and any account-holder prompts in App Store Connect.
- Create the app record before attempting a TestFlight upload.
- Complete export compliance when prompted.
- Keep the app in TestFlight until the owner approves public submission.

## 5. Release gates

A signed upload must not be attempted until all eight secrets above exist, the App ID and provisioning profile are active, and the App Store Connect app record exists. The workflow is `.github/workflows/release-ios-testflight.yml`; it creates a signed archive, exports an IPA, and uploads it to TestFlight. It accepts a manual run on `ios-appstore-prep` and a release tag named `ios-testflight-*`, and it verifies that the tagged commit belongs to `ios-appstore-prep`. Because GitHub requires a manually dispatched workflow to exist on the default branch, this branch-only workflow may not appear in the Actions menu until it is on the default branch. To keep `main` untouched, the supported branch-only trigger is to create a tag such as `ios-testflight-1.0.0` pointing to the prepared commit after all secrets and Apple portal setup are complete. Do not create the tag until the owner is ready to upload a TestFlight build. A GitHub Actions upload only proves that Apple accepted the binary for processing; it does not prove App Review approval.

A physical iPhone/iPad test is still mandatory before public release. APNs must also be tested against the production environment and existing notification Worker. No Firebase or Cloudflare backend change is part of this guide.

## 6. Privacy and eligibility

Prayer requests can contain sensitive religious information. Disclose the data accurately in App Privacy and ask Apple Developer Support for written guidance if there is uncertainty about whether an individual developer account is appropriate for an app operated by a parish. A parish authorization letter supports permission but does not guarantee Apple's acceptance.
