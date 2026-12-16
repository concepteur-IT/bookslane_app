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
| Navigation | Built from `capabilities` in `/auth/me` (already wired in R1, empty = all). Member: Shop, cart, checkout, **My orders**, **Books (My Store + My Publishings, add/edit/stock; a member's Delete on a My Store book is a request to the owner)**, Profile. No Team. Publisher: unchanged + **Team**. |
| Team screen (publisher) | List of members (status, last seen, device). **Add member**: name, email, password (show/hide, generate, copy; shown once). Per member: suspend / re-activate / reset password / remove, plus a visible **Log out** button whenever the member is signed in (row reads "Signed in on Pixel 7 since 09:02"; confirm dialog). |
| Dashboards | Member: own numbers only (e.g. 3 books sold → 3). Publisher: collective totals, per-member breakdown and a **member filter** (All / Me / each member) that also filters the orders list. |
| Book history | Each book shows "Last edited by …". Publisher gets an **Activity** screen (who added/edited what, when, from which device, field-by-field). Orders show the seller (publisher also sees the device). |
| Header & banner | From `team` in `/auth/me`: *"Free team access — 2 members, ends 14 Mar 2027"*; banner to publisher **and** members at ≤ 14 days left. |
| Ended state | `team.state = ended`: members greyed *"Team access ended"*, Add disabled, one plain line to contact support. **No price, no payment link, no "subscribe" button** in R1.1. |
| Messages | `TEAM_TRIAL_ENDED` (member): *"Your shop's free team period has ended. Please ask the shop owner."* · `WORKER_SUSPENDED`: *"Your access was turned off by the shop owner."* · `SESSION_ACTIVE_ELSEWHERE` (second device, shown on the login screen): *"You are already signed in on another device. Please log out from that device first. Or ask the shop owner to log you out."* · `SESSION_ENDED` (owner logged you out): *"You were logged out by the shop owner."*. None is retried by the refresh interceptor. |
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
  phone C; a member signing in on a second phone is refused until the first logs out or the publisher logs them out.

## Store and release

- Listing and screenshots may say *"Free for 3 months: add 2 team members"*; no
  price, no payment link. The data-safety / privacy answers must mention team-member
  accounts. See `play-store-release-checklist.md`.
- Bump the build, then set `APP_MIN_WORKER_VERSION` on the API to this build before
  switching `FEATURE_WORKERS` on (an R1 build would show a member the publisher UI).

## Status — step 1b.12 (Team screen) built

`lib/features/team/` holds the publisher's Team screen (entry card on Profile, add form, one-time password dialog,
**Log out** button per signed-in member, suspend / re-activate / reset password / remove). Hidden while the server
has the team feature off and for members. Details and the tests: `bookslane-api/docs/execution/phase-1b-team-trial.md`,
step 1b.12 "As built".

## Status — step 1b.13 (member mode) built

Member role and session messages, one seller filter shared by Home and Orders, the sales-by-seller card, "Sold by"
on orders, "Last edited by" on books (a member's delete is a request the owner decides), the publisher's Activity screen and the free-period
banner. Details: step 1b.13 "As built". Not yet checked on a real device (step 1b.14).

## Removing a member is a soft delete

The Team screen lists removed members under "Removed (N)" (name, email, date) with a RESTORE button that asks first
and calls `POST /v1/workers/:id/restore` (off while the period has ended or both seats are taken). Adding the same email
again also restores that member; another publisher cannot use the address. API side: `workers.service.ts` `remove`/`create`.

## Delete requests (My Store) — step 1b.16

- **Member:** the bin on My Store cards is back. Tapping it asks "Ask the owner to delete?"; on confirm the book
  leaves the list and a message says it was sent to the shop owner. A member never deletes outright.
- **Publisher:** the Books hub has **Delete requests — N waiting**, and every dashboard tab shows "N delete requests
  are waiting for you" until they are decided. The requests screen lists who asked, for which book, from which
  phone, with **CONFIRM DELETE** (book and cover deleted for good) and **CANCEL — KEEP THE BOOK** (book comes back);
  both ask first. Decided requests stay below as "Deleted by …" / "Cancelled by …".
- **Activity** words the new history rows: "asked to delete", "deleted", "cancelled the delete of".
- Code: `lib/features/books/` (`delete_request.dart`, `delete_requests_repository_impl.dart`,
  `delete_requests_provider.dart` with the shared badge, `delete_requests_page.dart`, `delete_requests_banner.dart`).

## My Publishings delete (step 1b.17)

The owner (not a team member) has a bin on each My Publishings book. It asks, then files a delete request with
thinkerslane (`POST /v1/products/:id/delete-request`); thinkerslane's admin approves or rejects it, so the book stays
listed until then. See `bookslane-api/docs/execution/phase-1b-team-trial.md`, step 1b.17.
