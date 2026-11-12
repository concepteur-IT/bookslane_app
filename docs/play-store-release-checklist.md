# Google Play release checklist

What must be true before Bookslane goes to the Play Store, and what is still
open. Status is as of 2026-11-10, from reading the Android project files — no
release build has been run yet.

- [Readiness summary](#readiness-summary)
- [A. Project blockers](#a-project-blockers)
- [B. Release build](#b-release-build)
- [C. Play Console setup](#c-play-console-setup)
- [D. Things you must supply](#d-things-you-must-supply)
- [E. Open product work](#e-open-product-work)
- [F. Release-day steps](#f-release-day-steps)

---

## Readiness summary

**Not ready yet.** The app works, but several settings are still at their
development defaults:

| # | Item | Status |
|---|------|--------|
| A1 | Release signing | Open: release uses the **debug** key |
| A2 | App icon and launcher label | Open: default Flutter icon, label `bookslane_app` |
| A3 | Manifest permissions | Open: `INTERNET` not declared; unneeded Bluetooth permissions merged in |
| A4 | Production build flags | Open: default `ENV` is `dev` |
| A5 | Version code | Needs bumping on every upload (now `1.1.0+1`) |
| A6 | Production API live over HTTPS | Unverified (`https://api.bookslane.com`) |
| E  | Open product work | See [section E](#e-open-product-work) |

---

## A. Project blockers

### A1. Release signing

`android/app/build.gradle.kts` signs the release build with the debug key
(`signingConfig = signingConfigs.getByName("debug")`). Play rejects that.

1. Create an **upload keystore** (keep it out of git, back it up in two places):

   ```bash
   keytool -genkey -v -keystore ~/bookslane-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```

2. Create `android/key.properties` (git-ignored):

   ```properties
   storePassword=...
   keyPassword=...
   keyAlias=upload
   storeFile=/Users/<you>/bookslane-upload.jks
   ```

3. Load it in `android/app/build.gradle.kts`, add a `release` entry under
   `signingConfigs`, and point `buildTypes.release.signingConfig` at it.
4. Add `key.properties` and `*.jks` to `.gitignore`.
5. Enrol in **Play App Signing** when creating the app in the console. Google
   holds the app signing key; you keep only the upload key (resettable if lost).

### A2. App icon and name

- `android/app/src/main/res/mipmap-*/ic_launcher.png` is the default Flutter
  icon. Replace it (a 1024×1024 source and an adaptive icon are best).
- `android:label="bookslane_app"` in `AndroidManifest.xml` → `Bookslane`.
- iOS already shows "Bookslane App" (`CFBundleDisplayName`); keep the names
  consistent.

### A3. Permissions

`android/app/src/main/AndroidManifest.xml` declares none. Release builds only
get `INTERNET` by accident, via the `print_bluetooth_thermal` plugin, which also
merges in `BLUETOOTH`, `BLUETOOTH_ADMIN`, `BLUETOOTH_CONNECT` and
`BLUETOOTH_SCAN`.

- Declare `INTERNET` explicitly.
- Printing only connects to **already-paired** printers, so remove
  `BLUETOOTH_SCAN` (and the legacy two) with `tools:node="remove"`; keep
  `BLUETOOTH_CONNECT`. Fewer permissions means fewer questions in Play review.
- The camera and gallery pickers use the system pickers, so no storage or
  camera permission is declared.

### A4. Production build flags

The environment comes from `--dart-define=ENV=...` and defaults to `dev`, which
points at `http://10.0.2.2:3002`. A release must build with:

```bash
flutter build appbundle --release --dart-define=ENV=production
```

Production resolves to `https://api.bookslane.com` (override with
`--dart-define=API_BASE_URL=...`). The debug-only cleartext config in
`android/app/src/debug/` does not ship in release, so the API must be HTTPS.

### A5. Version

`pubspec.yaml` has `version: 1.1.0+1`: the part before `+` is the version name
users see, the number after it is the **version code**, which must be higher on
every upload to Play.

### A6. Production API

Confirm `https://api.bookslane.com` is live with a valid certificate, the
migrations are run, and `npm run categories:sync` has been run against
production (it keeps Bookslane's category ids in step with thinkerslane's).

---

## B. Release build

```bash
flutter clean
flutter pub get
flutter analyze
flutter test
flutter build appbundle --release --dart-define=ENV=production
```

Output: `build/app/outputs/bundle/release/app-release.aab`.

Before uploading, install a release build on a **real device** (not an
emulator) and walk through: sign-in, forced password change, forgot password,
profile logo upload, My Store, My Publishings, shop and cart, checkout, invoice
share, and Bluetooth printing with a real printer.

---

## C. Play Console setup

1. **Developer account.** One-time registration fee.
   - A *personal* account created recently must run a **closed test with at
     least 12 testers for 14 days** before it can request production access.
   - An *organisation* account needs D-U-N-S verification instead.
2. **Create the app** → default language, app or game, free or paid. This cannot
   be changed to free later if you choose paid.
3. **Store listing**
   - App name, short description (80 characters), full description (4000).
   - Icon 512×512 PNG, feature graphic 1024×500, at least 2 phone screenshots.
   - Support email; website optional.
4. **Privacy policy URL**: public, required. The app handles an email address,
   a password, a device identifier and publisher business data.
5. **App content** (all required)
   - Data safety form: what is collected and shared, encryption in transit,
     and how data is deleted.
   - Content rating questionnaire.
   - Target audience: not aimed at children.
   - Ads declaration (the app shows none).
   - App category (Business or Shopping).
6. **App access.** The app is sign-in only and accounts are issued by the admin,
   so give reviewers **working test credentials** (a publisher account).
7. **Account deletion.** Apps with accounts must offer a way to request deletion
   inside the app **and** a web page URL. The app has neither yet; see
   [section E](#e-open-product-work).
8. **Countries and pricing** for the production release.
9. **Release** → upload the `.aab` to Internal testing first, then Closed
   testing, then Production, with release notes.

---

## D. Things you must supply

| Item | Who |
|------|-----|
| Upload keystore and passwords (create, back up) | You |
| App icon artwork (1024×1024) | You / designer |
| Feature graphic, screenshots | You |
| Store descriptions and release notes | You |
| Privacy policy page (public URL) | You |
| Account-deletion web page (public URL) | You |
| Reviewer test login | You |
| Play developer account | You |

---

## E. Open product work

- **Thinkerslane add-book issue** (being resolved separately). Add Book posts to
  `POST /bookslane/addBook`; see the notes on `THINKERSLANE_API_URL` and
  `THINKERSLANE_API_KEY` below.
- **OTP stored in plain text.** Password-reset OTPs are stored unhashed in the
  `password_resets.otp` column as a temporary measure. Restore hashing before
  go-live.
- **21 older app tests fail** (they fail identically without recent changes).
  Fix or retire them so `flutter test` is green before release.
- **Never tried on real hardware:** invoice sharing and Bluetooth printing. The
  Bluetooth path is classic Bluetooth, so it is Android-only in practice.
- **Account deletion** (in-app request and a web page), required by Play.
- **Publisher picker** for users with more than one imprint: adding a book
  currently fails for them with "choose which publisher".
- **Server enforcement of forced password change:** the API does not block other
  calls while `must_change_password` is set; only the app does.

### Server configuration to set for production

| Project | Setting | Value |
|---------|---------|-------|
| thinkerslane | `BOOKSLANE_API_KEY` | 32 hex characters (`openssl rand -hex 16`) |
| bookslane-api | `THINKERSLANE_API_KEY` | the same value |
| bookslane-api | `THINKERSLANE_API_URL` | thinkerslane's production base URL |
| bookslane-api | `MAIL_HOST` etc. | needed for password-reset OTP emails |

---

## F. Release-day steps

1. Bump `version` in `pubspec.yaml` (increase the number after `+`).
2. Run the [release build](#b-release-build) commands; confirm `flutter test`
   and `flutter analyze` pass.
3. Upload the `.aab` to **Internal testing**; install from the Play link on a
   real device and repeat the walkthrough.
4. Promote to **Closed testing** (and complete the 14-day / 12-tester period if
   your account requires it).
5. Fill in any remaining console sections until the dashboard shows no
   warnings, then create the **Production** release and submit for review.
6. After approval, watch the Play Console crash and ANR reports and the API
   logs for the first days.
