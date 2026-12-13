# Android vs Native iOS Feature Comparison

Audit date: 2026-12-13  
Android reference: `main`  
iOS reference: `ios-appstore-prep`

This is a source-level comparison. “Implemented” means the code and UI exist; it does not prove successful physical-device testing.

| Area | Android app | Native iOS app |
|---|---|---|
| Architecture | React Native shell with bundled parish web app | Native SwiftUI |
| Build | GitHub Actions Android APK/AAB; no EAS | GitHub Actions macOS/Xcode simulator build; no EAS |
| Languages | Arabic, English, French, Italian | Arabic, English, French, Italian; Arabic RTL |
| Bible | Catholic Bible, 73 books per language, bundled offline | Four bundled 73-book language datasets, offline |
| Rosary | Guided mysteries and bundled audio | Guided mysteries and bundled audio |
| Mass schedule | Live schedule and date overrides | Native schedule and calendar screens |
| Reminders | Native Android local reminder bridge | Native iOS local notifications |
| Announcements | Multilingual content and voice media | Native list, multilingual content, voice playback, PDF attachments |
| Prayer library | Categories, search, favorites, copy/share | Categories, search, favorites for prayers, Rosary mysteries, Masses, activities, announcements, and Parish Life, copy/share |
| Prayer requests | Verified-email submission and priest moderation | Verified-email submission, personal replies, priest moderation |
| Parish Life | Groups, activities, galleries, videos, voice notes | Native groups, activities, galleries, videos, voice notes, PDF attachments |
| Media | Existing R2 media service used by website/app | Existing R2 migration endpoint; file-based multipart upload |
| Important Links | Managed in website/Firebase | Native Our Church tab reads live `siteContent/importantLinks` from Firestore |
| Saints Calendar | Current repository data and online paths | 2026–2028 bundled; future years use the repository calendar when published, with online Catholic/Maronite fallbacks |
| Account registration | Available in Android | Native registration UI with privacy/terms acceptance |
| Account deletion | Android account deletion flow | Native account deletion flow; shared parish content is retained |
| Notifications | Android FCM path | iOS device registration and notification routing in source; APNs delivery still requires Apple setup |
| App Store / Play release | Android Play workflow | No signed archive/TestFlight yet |

## Confirmed iOS-specific additions in the current preparation branch

- Renamed the misleading ImageKit-named uploader to `ParishMediaUploader`; it targets the existing R2 migration upload endpoint.
- Added PDF attachment upload/display for Announcements and Parish Life.
- Added a native Important Links tab reading live localized links from `siteContent/importantLinks`.
- Uses temporary multipart files and URLSession file upload for large media.
- Preserves original display filenames and passes Parish Life item dates as optional media `contentDate`.
- Added/retained registration consent and account deletion flows in the native source.

## Verification and remaining differences

- Simulator build #351 passed for commit `939f6610c31fc8f96d59625c4550c185ae94aaf0`: https://github.com/danatstores-wq/Notre-Dame-du-Secours/actions/runs/49100265755
- The workflow generated the 1024×1024 App Store icon, compiled the app, and uploaded the 64.9 MB simulator artifact.
- Simulator success does not verify iPhone behavior, push delivery, or App Store readiness.
- iOS APNs signing/credentials, App Store metadata, and physical-device tests remain outstanding.
- Favorites store snapshots of prayers, Rosary mystery groups, announcements, Masses, scheduled activities, and Parish Life items. Saved text remains readable if the original published item is later edited or removed; attached media itself is not copied into Favorites. If a record lacks a full localization map, the currently displayed language is preserved as a fallback.
- Future Saints Calendar data must be approved and verified; do not fabricate calendar entries.

## Scope

This branch is iOS-only. Do not merge into `main`, change Android, deploy Pages, change Firebase production rules/settings, or edit Cloudflare Workers without explicit approval.
