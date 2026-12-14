# Plan — free team trial in the app (Release R1.1)

The design and the API steps live in the API repo — this file is the **Flutter
side** and the app-facing contract. Source of truth:

- `bookslane-api/docs/plan-single-device-and-workers.md` **§16**
- `bookslane-api/docs/execution/phase-1b-team-trial.md` (steps 1b.12, 1b.13)
- `bookslane-api/docs/plan-release-roadmap.md` (R1.1)

## The offer

A publisher adds **two team members** (email = username, plus a password they set)
and gets **three months free from the day they were onboarded**. Members' accounts live in the bookslane database. Members sell inside the publisher's shop, one
device each. After three months, unless the publisher subscribes, **only the
publisher's own account can use the app**; members are blocked, nothing is lost.

R1 (launch) is unchanged: publishers only, one device, nothing paid. R1.1 is a
later build, gated by the server flag `FEATURE_WORKERS`.

## What the app must do

| Area | Change |
| --- | --- |
| Login | Same screen. A member signs in with email + password; the response carries `role: worker` (via `/auth/me`). New error codes handled: `TEAM_TRIAL_ENDED`, `WORKER_SUSPENDED`, `OWNER_INACTIVE`, `UPGRADE_REQUIRED` — switch on codes, never text. |
| Navigation | Built from `capabilities` in `/auth/me` (already wired in R1, empty = all). Member: Shop, cart, checkout, **My orders**, Profile. No Books tab, no Team. Publisher: unchanged + **Team**. |
| Team screen (publisher) | List of members (status, last seen, device). **Add member**: name, email, password (show/hide, generate, copy; shown once). Per member: suspend / re-activate / reset password / remove / sign out device. |
| Header & banner | From `team` in `/auth/me`: *"Free team access — 2 members, ends 14 Mar 2027"*; banner to publisher **and** members at ≤ 14 days left. |
| Ended state | `team.state = ended`: members greyed *"Team access ended"*, Add disabled, one plain line to contact support. **No price, no payment link, no "subscribe" button** in R1.1. |
| Messages | `TEAM_TRIAL_ENDED` (member): *"Your shop's free team period has ended. Please ask the shop owner."* · `WORKER_SUSPENDED`: *"Your access was turned off by the shop owner."* · `SESSION_REPLACED`: as R1. None is retried by the refresh interceptor. |
| Change password | Screen + `POST /v1/auth/change-password` for any account. |
| Dates | All shown in **IST** (`docs` in the API repo: `time-and-timezone.md`). |

`GET /v1/auth/me` additions the app parses tolerantly (`json_coerce`, unknown
fields ignored):

```json
"team": { "state": "trial|subscribed|ended", "seats_total": 2, "seats_used": 1,
          "trial_ends_at": "…Z", "days_left": 41, "paid_until": null, "can_add_member": true }
```

## Tests (app)

- Widget tests: Team screen in `none` / `trial` / `ended`; add-member form
  validation; one-time password display; banner at 14 / 3 / 0 days.
- Provider/repository tests: `TEAM_TRIAL_ENDED` clears tokens, routes to login with
  the member message, and is **not** retried; capabilities drive the navigation for
  publisher and member.
- Manual, real device: publisher on phone A, member on phone B, second member on
  phone C; member on a second phone replaces the first.

## Store and release

- Listing and screenshots may say *"Free for 3 months: add 2 team members"*; no
  price, no payment link. The data-safety / privacy answers must mention team-member
  accounts. See `play-store-release-checklist.md`.
- Bump the build, then set `APP_MIN_WORKER_VERSION` on the API to this build before
  switching `FEATURE_WORKERS` on (an R1 build would show a member the publisher UI).
