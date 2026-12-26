# RupeeRise

**Start at Rs 1. Rise to Rs 66,795.**

RupeeRise is an invite-only 2027 savings challenge Android app plus a public static landing page. Day N = Rs N (1 to 365). Users tap any unpaid day in any order, pay through their own UPI app, and manually confirm the payment to tick the day.

RupeeRise never touches money, never sees bank details, and never sends UPI IDs, amounts, or payment results to any server.

## Pinned toolchain

- Flutter `3.32.1` (pinned in `.flutter-version` and `.fvmrc`)
- Dart `3.8.1`
- Node.js `22` (CI, landing checks, Firestore rules tests)
- Java `17` (Android APK release builds) / Java `21` (Firestore emulator in CI)
- Firebase Spark (free) plan only: Authentication (Google), Cloud Firestore, Hosting

## Repository layout

- `lib/` — Flutter app (`app/`, `model/`, `repository/`, `state/`, `ui/`)
- `assets/fonts/` — Bundled static Inter font weights (400–800) + SIL OFL license
- `android/` — Android project (`com.rupeerise.app`, `upi://pay` queries, `POST_NOTIFICATIONS` only, backup disabled, core library desugaring)
- `public/` — Full static landing page (self-hosted Inter fonts, strict CSP, zero trackers/cookies, CSS/JS intro wave, live countdown, REST counter, 4-step guide, sideload help, privacy breakdown)
- `firebase.json` — Firestore rules/indexes, Hosting CSP & security headers, emulator ports
- `firestore.rules` — Strict deny-by-default rules (`members/{uid}` gate, 4-field allowlist, unique `1..365` days, `stats/public` read-only)
- `firebase_tests/` — `@firebase/rules-unit-testing` emulator test suite
- `scripts/check_landing.mjs` — Verifies landing links, local fonts, scripts, CSP, and headers
- `.github/` — PR CI, signed APK release workflow, approval-gated deploy workflow, Dependabot
- `MEMBERS.md` — Under-5-minute guide for adding/removing members and updating the public counter
- `docs/OPERATIONS.md` — Dev emulator workflow, release process, rollback, and data restore runbook

## Local checks

```bash
flutter pub get --enforce-lockfile
dart format --output=none --set-exit-if-changed lib test
flutter analyze --fatal-infos --fatal-warnings
flutter test
node --check public/config.js
node --check public/app.js
node scripts/check_landing.mjs
```

Firestore rules tests (requires Java):

```bash
npm --prefix firebase_tests ci
./firebase_tests/node_modules/.bin/firebase emulators:exec --only firestore --project demo-rupeerise "npm --prefix firebase_tests test"
```

## Build flags (`--dart-define`)

| Flag | Default | Purpose |
| --- | --- | --- |
| `USE_FIREBASE_EMULATOR` | `false` | Connects Auth/Firestore to local emulators (ignored in release builds) |
| `FIREBASE_EMULATOR_HOST` | `10.0.2.2` | Host loopback address for Android emulator |
| `FIREBASE_AUTH_EMULATOR_PORT` | `9099` | Auth emulator port |
| `FIREBASE_FIRESTORE_EMULATOR_PORT` | `8080` | Firestore emulator port |
| `GITHUB_REPO` | `""` | Optional `owner/repo` for the read-only in-app update banner |

See [MEMBERS.md](MEMBERS.md) and [docs/OPERATIONS.md](docs/OPERATIONS.md) for member administration, production release, rollback, and data restore instructions.
