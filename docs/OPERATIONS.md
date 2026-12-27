# RupeeRise Operations Runbook

Covers environment setup, releases, rollbacks, member management, counter updates, and data restore.

## 1. Local development (Firebase emulator)

1. Copy `.firebaserc.example` to `.firebaserc` (gitignored) and fill in your prod project ID for manual deploys.
2. Start the local emulators (requires Java and `npm --prefix firebase_tests ci`):
   ```powershell
   .\firebase_tests\node_modules\.bin\firebase.cmd emulators:start --only auth,firestore,hosting --project demo-rupeerise
   ```
   *(If port `8080` is occupied locally, override `emulators.firestore.port` in a local copy or pass `--config`.)*
3. Run the Android app against the emulators:
   ```powershell
   flutter run --dart-define=USE_FIREBASE_EMULATOR=true --dart-define=FIREBASE_EMULATOR_HOST=10.0.2.2
   ```
4. Add your test user's `members/{uid}` document in the Emulator UI (`http://localhost:4000`).

## 2. Production release (signed APK + GitHub Release)

1. Confirm `main` CI checks are green.
2. Update `version:` in `pubspec.yaml` (example: `1.0.1+2`).
3. Commit and push to `main`, then create and push a matching SemVer tag:
   ```bash
   git tag v1.0.1
   git push origin v1.0.1
   ```
4. `.github/workflows/release.yml` runs formatting, analysis, and tests, builds an obfuscated signed APK with `--split-debug-info`, computes `RupeeRise.apk.sha256`, attaches `debug-symbols-v1.0.1.tar.gz`, and publishes the GitHub Release.
5. Note: `release.yml` uploads the APK under the constant filename `RupeeRise.apk`, so `https://github.com/<owner>/<repo>/releases/latest/download/RupeeRise.apk` always points to the newest release.
6. Verify the release SHA-256 on the landing page matches `RupeeRise.apk.sha256` (automatic via GitHub API, or pin `releaseSha256` in `public/config.js` before deploying Hosting).

## 3. Deploying Firestore rules & landing page

- Automated (preferred): merge to `main` touching `firestore.rules`, `firestore.indexes.json`, `firebase.json`, or `public/**`. `.github/workflows/deploy.yml` runs rules tests and landing checks, then pauses at the GitHub `production` environment for your manual approval.
- Manual fallback:
  ```bash
  ./firebase_tests/node_modules/.bin/firebase deploy --only firestore:rules,firestore:indexes,hosting --project <prod-project-id>
  ```
- Before the first deploy, set `firebaseProjectId` and `githubRepo` inside `public/config.js` so the live REST counter and Download APK link activate.

## 4. Rollback

- **APK rollback**: In GitHub Releases, mark the previous healthy release as *Latest* (or delete the faulty release) and notify members to reinstall the prior APK. Keep the same signing keystore so Android allows updates cleanly (note: downgrading versionCode requires uninstalling first).
- **Landing page / Hosting rollback**: In **Firebase Console → Hosting → Release history**, click the previous release menu → **Rollback**.
- **Firestore rules rollback**: In **Firebase Console → Firestore Database → Rules**, select the prior timestamped release version and click **Publish**, or `git revert` the rules commit on `main` and approve the deploy workflow.

## 5. Adding / removing members & updating the counter

Follow [MEMBERS.md](../MEMBERS.md) (under 5 minutes per member).

## 6. Data export & restore

- **User self-export**: Each member can export their own JSON snapshot via **Profile → Export my data (JSON)** (contains `name`, `visible`, `days`, derived totals, and `updatedAt` — never bank or payment details).
- **Restoring a member's ticked days**:
  1. Open **Firebase Console → Firestore Database → Data → `users/{uid}`**.
  2. Verify `days` is an array of unique **integers** from `1` to `365`.
  3. Paste/update the array and keep `name` (1–30 chars), `visible` (boolean), and `updatedAt` (timestamp).
  4. Ask the member to reopen RupeeRise; the recalculated total appears immediately.
- **Full scheduled backups (Spark plan note)**: Cloud Firestore's automated managed exports require the Blaze billing plan. On Spark, keep periodic personal JSON exports from Profile (or keep backups of your 10 members' records manually).

## 7. Security & release verification checklist

- `google-services.json`, `*.jks`, `key.properties`, `.firebaserc`, and service-account keys are absent from Git history.
- Android API key is restricted to `com.rupeerise.app` and your SHA-1/SHA-256 fingerprints.
- App Check is active in **monitoring mode** (do not enforce until tested on sideloaded phones).
- `AndroidManifest.xml` has NO `SCHEDULE_EXACT_ALARM` / `USE_EXACT_ALARM` permissions and sets `android:allowBackup="false"` and `android:usesCleartextTraffic="false"`.
- Network inspection confirms zero UPI IDs, bank details, or payment info are collected or transmitted to any server.
