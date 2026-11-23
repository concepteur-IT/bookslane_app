# Deployment checklist — App, API and thinkerslane

Everything to decide, set and check before Bookslane runs on a **staging** or **live** server, and before an
**APK** is handed to other people. It covers the three projects together because they only work as a set:

| Project | What it is | Folder |
|---|---|---|
| **App** | Flutter app (Android APK now, Play Store later) | `bookslane_app` |
| **API** | NestJS. `app-api` serves the Flutter app (`/v1`); `web-api` serves the admin panel | `bookslane-api` |
| **Thinkerslane** | CodeIgniter 4 site. Owns the publishers' books (`products`) and their images. The API talks to it over key-guarded `/bookslane/*` endpoints and never touches its database | `thinkerslane` |

The Play Store steps (listing, privacy policy, data-safety form…) are in
[play-store-release-checklist.md](play-store-release-checklist.md). This file is about servers and the APK.

- [1. Readiness verdict](#1-readiness-verdict)
- [2. Environments and addresses](#2-environments-and-addresses)
- [3. The API subdomain](#3-the-api-subdomain)
- [4. API checklist](#4-api-checklist-bookslane-api)
- [5. Thinkerslane checklist](#5-thinkerslane-checklist)
- [6. App checklist, and building the APK](#6-app-checklist-and-building-the-apk)
- [7. Values that must match across projects](#7-values-that-must-match-across-projects)
- [8. Staging versus live](#8-staging-versus-live)
- [9. Smoke test after every deploy](#9-smoke-test-after-every-deploy)
- [10. Backups and rollback](#10-backups-and-rollback)
- [11. Known gaps to decide on](#11-known-gaps-to-decide-on)

---

## 1. Readiness verdict

**A release APK builds today and is usable for manual distribution, once the four items marked ▶ below are done.**
I ran `flutter build apk --release --dart-define=ENV=production --dart-define=API_BASE_URL=https://api.example.com`
on 2026-11-18: it succeeded (70.1 MB, one APK holding all CPU types).

What I found in the built APK:

| Check | Result |
|---|---|
| Package name | `com.concepteurtechnologies.bookslane_app` (fine; never change it after people have installed) |
| Version | `1.1.0`, version code `1` |
| `INTERNET` permission | Present, but only because a plugin adds it. Now declared explicitly in the manifest |
| Bluetooth permissions | `BLUETOOTH`, `BLUETOOTH_ADMIN`, `BLUETOOTH_CONNECT`, `BLUETOOTH_SCAN` merged from the printer plugin. Needed for printing; Android asks the user on first use |
| Signed with | **Debug key** (`CN=Android Debug`) ▶ |
| App name on the phone | Was `bookslane_app`; now `Bookslane` |
| Server address | Baked in at build time (see [section 6](#6-app-checklist-and-building-the-apk)) ▶ |
| Plain `http://` | Blocked in release builds by Android. The API **must** be `https://` ▶ |

▶ **Must do before giving the APK to anyone**

1. Create your own signing key and sign with it ([6.1](#61-signing-key)). Do this *first*: an APK signed with another
   key can never update an installed one. Everyone would have to uninstall (losing local app data) to switch.
2. Put the API on an `https://` subdomain ([section 3](#3-the-api-subdomain)).
3. Build with `--dart-define=ENV=production` and the real API address.
4. Confirm `assets/images/payment_qr.png` is the QR you want customers to pay to. It is compiled into the app, so
   **every seller using this APK shows the same QR**. It is also a tiny file (1 KB), which looks like a placeholder.

Changes I made in the app for this: the manifest now declares `INTERNET` and is labelled `Bookslane`;
`android/app/build.gradle.kts` signs the release build with `android/key.properties` when that file exists (and falls
back to the debug key when it doesn't, so nothing breaks before you create one).

---

## 2. Environments and addresses

Use a separate server (or at least separate database, folder and `.env`) for each. Suggested names; replace
`example.com` with your domain.

| | Local (now) | Staging | Live |
|---|---|---|---|
| API (`app-api`) | `http://localhost:3002` | `https://api-staging.example.com` | `https://api.example.com` |
| Admin API (`web-api`) | `http://localhost:3001` | `https://admin-api-staging.example.com` (only if used) | `https://admin-api.example.com` (only if used) |
| Thinkerslane site | `http://localhost/thinkerslane/public` | its own staging copy | `https://thinkerslane.com` |
| Thinkerslane images | `http://localhost/thinkerslane/public/uploads/admin/books` | staging copy's `…/uploads/admin/books` | live `…/uploads/admin/books` |
| Bookslane database | `bookslane` | `bookslane_staging` | `bookslane` (live) |
| App build | `ENV=dev` | `ENV=staging` | `ENV=production` |

> **Staging must not talk to live thinkerslane.** Orders reduce stock, edits rewrite books and add-book creates
> products *in thinkerslane*. A staging API pointed at the live site would change real inventory. Staging needs its
> own thinkerslane copy (code + database copy + uploads folder), with its own `BOOKSLANE_API_KEY`.

---

## 3. The API subdomain

Only `app-api` (port 3002) needs a public address for the mobile app.

### 3.1 DNS

- [ ] Add an **A** record (or AAAA for IPv6): `api` → the server's public IP. For staging: `api-staging`.
- [ ] Lower the TTL (300 s) a day before switching, so a mistake can be undone quickly.
- [ ] Check it resolves: `dig +short api.example.com`.

### 3.2 HTTPS certificate

- [ ] Issue a certificate for the subdomain (Let's Encrypt: `certbot --nginx -d api.example.com`).
- [ ] Confirm auto-renewal works: `certbot renew --dry-run`.
- [ ] Use the full chain (not just the leaf certificate): some Android versions reject an incomplete chain.
- [ ] The app cannot be pointed at a self-signed certificate or plain `http://` in release builds.

### 3.3 Reverse proxy (nginx example)

The Node process listens on `127.0.0.1:3002`; nginx faces the internet.

```nginx
server {
    listen 80;
    server_name api.example.com;
    return 301 https://$host$request_uri;
}

server {
    listen 443 ssl http2;
    server_name api.example.com;

    ssl_certificate     /etc/letsencrypt/live/api.example.com/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/api.example.com/privkey.pem;

    # Book pictures: up to 3 images of 5 MB each in one request, plus form fields.
    client_max_body_size 20m;

    location / {
        proxy_pass         http://127.0.0.1:3002;
        proxy_set_header   Host              $host;
        proxy_set_header   X-Real-IP         $remote_addr;
        proxy_set_header   X-Forwarded-For   $proxy_add_x_forwarded_for;
        proxy_set_header   X-Forwarded-Proto $scheme;
        proxy_read_timeout 60s;
    }
}
```

- [ ] `client_max_body_size 20m` is set (the nginx default of 1 MB makes every picture upload fail with `413`).
- [ ] Port 3002 itself is **not** open to the internet (firewall: only 22, 80, 443).
- [ ] `/docs` (Swagger) is not reachable publicly (see `API_DOCS_ENABLED` below).
- [ ] The API never sees real client IPs unless it reads `X-Forwarded-For`; today it does not (logging only), so
      don't rely on IP-based rules inside the app.

### 3.4 Keep it running

- [ ] Run the built API under a process manager (pm2 or systemd) so it restarts on crash and on reboot.
      Command: `node dist/apps/app-api/apps/app-api/src/main` (build with `npm run build:app`).
- [ ] Logs go somewhere that is rotated (pm2-logrotate / logrotate).
- [ ] Watch mode (`nest start --watch`) is **never** used on a server.

### 3.5 Point the app at it

The app learns the address at build time only:

```bash
flutter build apk --release --dart-define=ENV=production --dart-define=API_BASE_URL=https://api.example.com
```

Without `API_BASE_URL`, production builds use the placeholder `https://api.bookslane.com` and staging builds use
`https://staging-api.bookslane.com` (both in `lib/core/config/app_config.dart`). **If you choose a different
subdomain, you must pass `API_BASE_URL` (or change those defaults), or the app will call a host that doesn't exist.**

---

## 4. API checklist (bookslane-api)

### 4.1 Server prerequisites

- [ ] Node.js version matches what you develop on (check `node -v` locally and match it).
- [ ] MySQL reachable from the API server; a database user with rights **only** on the bookslane database.
- [ ] Outbound HTTPS from the API server to thinkerslane (the API calls it on every shop, product and order request).
- [ ] Outbound SMTP if password-reset emails are wanted.
- [ ] Redis: the `.env` has `REDIS_*` settings, but I found no code that uses Redis, so you don't need to install it
      today. Re-check if that changes.
- [ ] Disk space and a backup plan for the `storage/` folder (see 4.5).

### 4.2 `.env` for each environment

Copy `.env-example` and set every line deliberately. Never copy local values.

| Variable | Staging | Live | Notes |
|---|---|---|---|
| `NODE_ENV` | `production` | `production` | Turns off development behaviour |
| `APP_API_PORT` | `3002` | `3002` | Must match the nginx `proxy_pass` |
| `WEB_API_PORT` | `3001` | `3001` | Only if the admin API is deployed |
| `DB_HOST`, `DB_PORT`, `DB_USERNAME`, `DB_PASSWORD`, `DB_DATABASE` | staging DB | live DB | Different database per environment. Strong password |
| `DB_SOCKET_PATH` | blank | blank | Only for a local unix socket |
| `THINKERSLANE_API_URL` | staging thinkerslane **site root** | `https://thinkerslane.com` | Site root: no `/bookslane`, no trailing path beyond where the site lives. Test with the curl in [section 9](#9-smoke-test-after-every-deploy) |
| `THINKERSLANE_API_KEY` | staging key | live key | Same 32-hex value as thinkerslane's `BOOKSLANE_API_KEY` |
| `MEDIA_BASE_URL` | staging images URL | live images URL | Public URL of thinkerslane's `uploads/admin/books`. **Must be `https://` and reachable from phones** (not `localhost`) |
| `STORAGE_DRIVER` | `local` | `local` | Only `local` exists |
| `STORAGE_LOCAL_ROOT` | absolute path | absolute path | Folder for My Store covers. Writable by the API user, **outside** the code folder so a deploy doesn't wipe it |
| `STORAGE_LOCAL_BASE_URL` | `https://api-staging.example.com/uploads` | `https://api.example.com/uploads` | Public URL of that folder. `localhost` here means My Store covers won't show on phones |
| `JWT_APP_SECRET` | random, 32+ chars | random, 32+ chars | **Different** per environment and different from the admin secret. `openssl rand -hex 32` |
| `JWT_ADMIN_SECRET` | random, 32+ chars | random, 32+ chars | Must equal the admin panel's `ADMIN_JWT_SECRET` |
| `JWT_ACCESS_EXPIRES_IN` / `JWT_REFRESH_EXPIRES_IN` | `15m` / `7d` | `15m` / `7d` | Defaults are sensible |
| `API_DOCS_ENABLED` | `true` if you want it | **`false`** | Swagger describes every route. Keep it off on a public server (or protect it) |
| `APP_CORS_ORIGIN` | `*` is acceptable | `*` is acceptable | Native apps aren't subject to CORS; this only matters for browsers |
| `WEB_CORS_ORIGIN` | admin panel origin | admin panel origin | Exact origins only, comma separated |
| `APP_PUBLISHER_ROLE_ID` / `APP_WORKER_ROLE_ID` | `5` / `6` | `5` / `6` | Roles allowed to sign in |
| `AUTH_REQUIRE_SESSION` | `true` | `true` | Keep on |
| `APP_MIN_VERSION` | blank or `1.1.0` | blank or `1.1.0` | Oldest app allowed. Set it when you need to force an upgrade |
| `APP_REQUIRE_VERSION_HEADER` | `false` | `false` | Only set `true` once every build in use sends `X-App-Version` |
| `MAIL_HOST`, `MAIL_PORT`, `MAIL_SECURE`, `MAIL_USER`, `MAIL_PASSWORD`, `MAIL_FROM` | set | set | Without `MAIL_HOST`, password-reset emails are silently not sent |
| `NOTIFY_PRODUCT_UPDATE_ENABLED`, `NOTIFY_PRODUCT_UPDATE_RECIPIENTS` | optional | optional | Email admins when a publisher edits a product |

- [ ] `.env` is readable only by the service user (`chmod 600`) and never committed.
- [ ] The server refuses to start if a required value is missing or a JWT secret is shorter than 32 characters;
      confirm that the first start succeeds.

### 4.3 Database

- [ ] Take a backup before the first migration.
- [ ] `npm run migration:run` against the environment's database (loads `.env`). Expect "No migrations are pending" on
      the second run.
- [ ] `npm run categories:sync` once (it copies thinkerslane's categories so category ids match).
- [ ] Confirm the tables exist: `users`, `owner_orders`, `owner_order_items`, `owner_books`, session tables and
      `book_quantity_history`.
- [ ] Never run with schema auto-sync on a real database (the project uses migrations).

### 4.4 Build and run

```bash
npm ci
npm run build:app          # builds app-api
npm run build:web          # only if the admin API is deployed
NODE_ENV=production node dist/apps/app-api/apps/app-api/src/main
```

- [ ] `npm run lint` and `npm test` pass on the commit being deployed (297 tests at time of writing).
- [ ] Deploy from a tagged commit so you can roll back to it.

### 4.5 Files

- [ ] `STORAGE_LOCAL_ROOT` exists, is writable, and is **backed up** (My Store covers live only here).
- [ ] `https://api.example.com/uploads/<a real file>` loads in a browser.

### 4.6 Security

- [ ] `API_DOCS_ENABLED=false` on live.
- [ ] Strong, unique secrets; none reused from local.
- [ ] Database not exposed to the internet.
- [ ] No rate limiting exists in the API (login, password-reset OTP). Add it at nginx (`limit_req`) or in code before
      going public; see [section 11](#11-known-gaps-to-decide-on).
- [ ] Password-reset OTPs are stored **unhashed** (temporary). Restore hashing before go-live.

---

## 5. Thinkerslane checklist

### 5.1 Environment

- [ ] `.env`: `CI_ENVIRONMENT=production` (it is `development` locally, which shows debug pages and the debug toolbar).
- [ ] `app.baseURL` and database settings are the environment's own.
- [ ] `BOOKSLANE_API_KEY` = 32 hex characters (`openssl rand -hex 16`), different for staging and live, and identical to
      the API's `THINKERSLANE_API_KEY`. If it is missing the endpoints answer `503` (by design); a wrong key gets `401`.
- [ ] The site is served over HTTPS; the document root is `public/`.
- [ ] `writable/` (cache, logs, session) is writable by the web server user.

### 5.2 Database changes

Locally these were applied by hand, because the local database has no CodeIgniter migrations table. On each server
either run `php spark migrate` (if the migrations table exists) or apply the SQL from these files manually:

- [ ] `app/Database/Migrations/2026-11-17-100000_BookslaneStockRequests.php` → table `bookslane_stock_requests`
      (makes order stock changes safe to repeat; restore reads the recorded lines).
- [ ] `app/Database/Migrations/2026-11-18-100000_BookslaneHistoryTables.php` → tables `bookslane_quantity_history`,
      `bookslane_order_history` (with `publisher_id`), plus column `order_history_ids` on `bookslane_stock_requests`.
- [ ] Back up the database first.
- [ ] Verify: `SHOW TABLES LIKE 'bookslane_%'` lists all three tables.

### 5.3 Images (the thing most likely to break)

- [ ] `public/uploads/admin/books/2025/01/` exists and is **writable by the web server user**. Pictures from the app are
      written there.
- [ ] The folder is served publicly, and the URL you put in the API's `MEDIA_BASE_URL` plus `2025/01/<file>` loads.
- [ ] Existing books reference older files (other folders/years). Copy the **whole** `public/uploads/admin/books`
      tree to every environment that should show covers; otherwise those books show a generated cover.
- [ ] Dropping a picture in the app deletes its file from this folder; include the folder in backups.

### 5.4 PHP settings (an add-book request is one JSON body with the pictures inside it as base64)

Three pictures of 5 MB become about 20 MB of JSON.

- [ ] `post_max_size` ≥ 32M
- [ ] `memory_limit` ≥ 256M
- [ ] `max_execution_time` ≥ 60
- [ ] Web server body limit (nginx `client_max_body_size`, Apache `LimitRequestBody`) ≥ 32M for this site
- [ ] `upload_max_filesize` is not involved (no multipart upload reaches thinkerslane)

### 5.5 Access to the `/bookslane/*` endpoints

- [ ] Every route answers `401` without the key. Test: `curl -i https://thinkerslane.com/bookslane/products?user_id=1`
      (expect 401 and no data).
- [ ] If the API server has a fixed IP, also restrict `/bookslane/` to that IP at the web server. The key is the only
      protection otherwise.
- [ ] The key never appears in URLs, logs or the app. Only the API holds it.

### 5.6 Data rules the API relies on

- [ ] A book's available count is its **`quantity`** column (what the admin and website use). `stock` is kept in step.
      Editing a book in the thinkerslane admin changes `quantity` only; the API now reads `quantity` first.
- [ ] Publishers (`tl_publishers`) are linked to a thinkerslane user; the API finds a seller's books through that link.
      A seller with no publisher gets an empty catalogue.

---

## 6. App checklist, and building the APK

### 6.1 Signing key

Do this once, before the first APK you give out.

```bash
keytool -genkey -v -keystore ~/bookslane-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

- [ ] Choose strong passwords and store them in a password manager.
- [ ] **Back the `.jks` file up in two places.** If you lose it you can no longer update installed apps (Play: you can
      reset an *upload* key; a sideloaded APK has no such recovery).
- [ ] Create `android/key.properties` (already git-ignored, as are `*.jks`):

```properties
storePassword=<store password>
keyPassword=<key password>
keyAlias=upload
storeFile=/Users/<you>/bookslane-upload.jks
```

- [ ] After building, confirm the signer is yours:
      `apksigner verify --print-certs build/app/outputs/flutter-apk/app-release.apk` must **not** say `Android Debug`.

### 6.2 Before each build

- [ ] Bump `version` in `pubspec.yaml`: `1.1.0+1` → the number after `+` must increase with every APK you hand out
      (Android refuses to install a lower one over a higher one).
- [ ] App icon: the default Flutter launcher icon is still in `android/app/src/main/res/mipmap-*`. Replace it.
- [ ] `flutter analyze` is clean and `flutter test` is green (21 older tests in other areas fail today, see below).
- [ ] The API for the target environment is live and passes [section 9](#9-smoke-test-after-every-deploy).
- [ ] `assets/images/payment_qr.png` is the right QR.
- [ ] Accept the Android SDK licences once: `flutter doctor --android-licenses`.

### 6.3 Build

Staging:

```bash
flutter build apk --release --dart-define=ENV=staging --dart-define=API_BASE_URL=https://api-staging.example.com
```

Live (one APK for all phones, about 70 MB):

```bash
flutter build apk --release --dart-define=ENV=production --dart-define=API_BASE_URL=https://api.example.com
```

Smaller files, one per CPU type (about 25 MB each; most phones from the last six years need `arm64-v8a`):

```bash
flutter build apk --release --split-per-abi --dart-define=ENV=production --dart-define=API_BASE_URL=https://api.example.com
```

Output: `build/app/outputs/flutter-apk/`.

- [ ] Rename the file clearly, for example `bookslane-1.1.0+2-live.apk`, and record the SHA-1/SHA-256 so people can
      check a download is intact.
- [ ] Keep a copy of every APK you distribute, with its build date and the commit it came from.

### 6.4 Test before distributing

On a **real phone**, with the release APK (not a debug run):

- [ ] Install; the name and icon are right.
- [ ] Sign in; forced password change; forgot password (needs email configured on the API).
- [ ] Dashboard, My Store (add/edit a book with a cover), My Publishing (add/edit a book with 1–3 pictures, delete a
      picture, edit quantity, descriptions with bold/lists), Shop, cart.
- [ ] Checkout: both **Cash** and **QR code**; customer suggestions; invoice share and Bluetooth/system print.
- [ ] Covers show for both My Store and My Publishing (this proves `STORAGE_LOCAL_BASE_URL` and `MEDIA_BASE_URL`).
- [ ] Place an order, then check in thinkerslane that stock dropped and `bookslane_order_history` has the row.
- [ ] Turn Wi-Fi off, confirm a clear error rather than a blank screen.
- [ ] Update test: install an APK with a higher version code over the old one; sign-in and data survive.

### 6.5 Distributing manually

- [ ] Host the APK on a private link (your own site, Drive, WhatsApp). Don't put it somewhere public or indexable.
- [ ] Tell testers: Android will ask to allow installs from that source (Settings → "Install unknown apps"), and a
      Play Protect "unrecognised app" warning is normal for APKs outside the Play Store.
- [ ] Keep a list of who has which version; use `APP_MIN_VERSION` on the API to retire old builds.
- [ ] Each update is a new APK with a higher version code **signed with the same key**.
- [ ] The app cannot be installed on iPhones this way; iOS needs TestFlight/App Store.

### 6.6 Known app items

- [ ] Bluetooth printing has never been tried on a real printer; test it before relying on it.
- [ ] Account deletion (in-app request and web page) is required by Play, not by a manual APK.
- [ ] 21 older tests (auth flow, books tab navigation, …) fail with or without recent changes.
- [ ] Users with more than one publisher imprint can't add a book yet ("choose which publisher").

---

## 7. Values that must match across projects

| Value | Where it is set | Must equal |
|---|---|---|
| API key | thinkerslane `.env` `BOOKSLANE_API_KEY` | API `.env` `THINKERSLANE_API_KEY` |
| Thinkerslane address | thinkerslane's real public address | API `THINKERSLANE_API_URL` (site root) |
| Images address | where thinkerslane serves `uploads/admin/books` | API `MEDIA_BASE_URL` |
| My Store covers address | the API's own `/uploads` | API `STORAGE_LOCAL_BASE_URL` |
| Admin token secret | API `JWT_ADMIN_SECRET` | admin panel `ADMIN_JWT_SECRET` |
| API address in the app | build flag `API_BASE_URL` | the API subdomain (https) |
| Environment | build flag `ENV` | which server you meant |
| Categories | thinkerslane `tl_categories` | bookslane copy (`npm run categories:sync`) |
| Roles | thinkerslane user roles | API `APP_PUBLISHER_ROLE_ID` (5), `APP_WORKER_ROLE_ID` (6) |

---

## 8. Staging versus live

| Topic | Staging | Live |
|---|---|---|
| Purpose | Rehearse every deploy and every APK | Real sellers and real stock |
| Thinkerslane | Its own copy and database | The real site |
| Data | Copy of live, with personal data masked if you can | Real |
| API docs (`/docs`) | May be on | Off |
| Secrets | Their own | Their own, never shared with staging |
| Email | Point at a test mailbox | Real SMTP |
| App build | `ENV=staging`, staging `API_BASE_URL` | `ENV=production` |
| Order of work | Deploy and test here first | Same steps, same order, after staging passes |

Deploy order, every time: **thinkerslane (tables/code) → API (migrations, build, restart) → app (new APK)**. The API
should tolerate an older app; the app should never be released before the API it needs.

---

## 9. Smoke test after every deploy

Replace the hosts and key. Each line should give the stated answer.

```bash
# 1. API is up over HTTPS (a request without a token gets 401, not a timeout or HTML error page)
curl -i https://api.example.com/v1/products

# 2. Swagger is NOT public on live (expect 404)
curl -i https://api.example.com/docs

# 3. Thinkerslane refuses a missing key (expect 401)
curl -i "https://thinkerslane.com/bookslane/products?user_id=1"

# 4. Thinkerslane accepts the right key (expect 200 and JSON)
curl -i -H "X-Bookslane-Key: <key>" "https://thinkerslane.com/bookslane/products?user_id=<a real publisher user id>&per_page=1"

# 5. A real book image loads (expect 200, content-type image/*)
curl -I "<MEDIA_BASE_URL>/2025/01/<a real file name>"

# 6. A My Store cover loads (expect 200)
curl -I "https://api.example.com/uploads/<a real file>"

# 7. Log in from the app, or: POST https://api.example.com/v1/auth/login
```

Then in the app: shop list shows stock counts and covers, one test order succeeds, and thinkerslane's stock for that
book fell by the quantity ordered.

---

## 10. Backups and rollback

- [ ] Nightly database backups for **bookslane** and **thinkerslane**, kept off the server, with a restore you have
      actually tried once.
- [ ] Backups of `STORAGE_LOCAL_ROOT` (API) and `public/uploads` (thinkerslane).
- [ ] Rollback for the API: redeploy the previous tag and restart. For a migration, `npm run migration:revert` (only if
      the migration has a `down`; check before relying on it).
- [ ] Rollback for thinkerslane: the new tables and column are additive; leaving them in place is safe.
- [ ] Rollback for the app: you can't recall an installed APK. Keep the previous APK to hand out again, and keep the
      API compatible with it (`/v1` is versioned for this reason).

---

## 11. Known gaps to decide on

These aren't blockers for a small manual rollout but you should decide on each knowingly.

| Gap | Risk | Suggested action |
|---|---|---|
| No rate limiting on login / OTP | Password guessing | nginx `limit_req` on `/v1/auth/*` |
| Password-reset OTP stored unhashed | Exposure if the database leaks | Hash it before go-live |
| No security headers (helmet) | Minor for a JSON API | Add at nginx |
| No `/health` endpoint | Harder uptime monitoring | Monitor `GET /v1/products` expecting 401, or add one |
| Server doesn't block API use while a forced password change is pending | Only the app enforces it | Enforce on the server |
| One QR code compiled into the app | Every seller shows the same QR | Confirm it's intended |
| Old images not deleted on a replace through the older (no `keep_images`) path | Disk use | Minor |
| Files in `public/uploads` older than `2025/01` | Missing covers on new servers | Copy the whole folder |
| Dev builds default to `http://` and `localhost` | Wrong server in a release | Always pass `ENV` and `API_BASE_URL` for releases |
