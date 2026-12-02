# 011 — Digital loyalty card (stamps + wallet)

Status: PLANNING. Nothing coded. No SQL written or applied.
Decision (2026-12-01): Google Wallet only for now; Apple Wallet deferred (needs $99/yr developer account).

## Goal

Customers scan a counter QR, enter name + phone, get a stamp card (web + Apple/Google Wallet).
Cashier adds stamps or redeems the reward. Admin configures the program and can reverse mistakes.
Wallet passes update by themselves when anything changes.

## Where it lives (proposed)

| Part | Home | Why |
| --- | --- | --- |
| Data + rules | Main Supabase project, per café (`cafe_id`) | Reuses auth, staff roles, RLS |
| Customer sign-up + card page | `guest-web` → `tawla.ly/l/<slug>` and `tawla.ly/l/c/<cardToken>` | Already Next.js on Cloudflare, AR/EN + RTL |
| Wallet pass endpoints | `guest-web` → `tawla.ly/api/loyalty/*` | Apple PassKit web service + Google save link need a server |
| Admin "Loyalty" section | Flutter staff app (admin dashboard) | Admin already lives there |
| Cashier "Loyalty" screen | Flutter staff app (cashier shell, web + Windows + tablet) | Same login, camera scan via `mobile_scanner` |
| Cashier accounts | Existing staff/cashier accounts | Spec asks for this; already exists |

## Data model (one migration)

- `loyalty_programs` — cafe_id (unique), stamps_required (1–50), reward_name, reward_description,
  colors, logo_url, stamp_icon, active, version (bumped on every change → wallet refresh).
- `loyalty_cards` — id, cafe_id, customer_name, phone_e164, card_token (random, used in QR),
  stamps (0..stamps_required), reward_available (bool), last_self_stamp_on (date), created_at.
  UNIQUE (cafe_id, phone_e164) → no duplicate cards.
- `loyalty_transactions` — append-only: id, card_id, kind (register | stamp | self_stamp | redeem | reverse),
  qty, balance_before, balance_after, reward_before, reward_after, staff_id, reverses_id, idempotency_key
  (UNIQUE), created_at. No UPDATE/DELETE grants. Reversal = new row pointing at the original.
- `loyalty_pass_devices` — Apple device registrations (device_id, push_token, card_id).

All writes go through SECURITY DEFINER RPCs that lock the card row (`FOR UPDATE`) and enforce:
- add stamps: blocked while reward_available; new balance ≤ stamps_required; reaching it sets reward_available.
- redeem: only when reward_available; resets stamps to 0.
- reverse: admin only; restores balance_before; can't reverse twice or reverse a reversal.
- self-stamp: once per card per café-local day.
- Every RPC takes an idempotency key → double taps/retries can't double-stamp.
- Lowering stamps_required: cards above the new number are capped and get the reward (logged as a system transaction).

## Customer flow

1. Counter QR → `tawla.ly/l/<slug>` → name + phone (rate-limited, Turnstile).
2. Existing phone → show "you already have a card" and re-open it (no new card).
3. Card page shows design like the reference image + buttons "Add to Apple Wallet" / "Add to Google Wallet".

## Daily self-stamp QR (security note)

A fixed printed QR that adds a stamp can be photographed and scanned from home.
Plan: the cashier/counter screen shows a **rotating QR (changes every 30–60 s)**; the customer scans it
from their card page → +1 stamp, max once per day. Printed static QR stays for sign-up only.

## Wallet

- **Apple**: `.pkpass` (storeCard) signed with Pass Type ID cert; implements Apple's web service
  (register/unregister device, list updated serials, get latest pass) + APNs push on change.
  Signing runs in a Cloudflare Worker route (node-forge / WebCrypto PKCS#7).
- **Google**: Loyalty class per café + object per card via Google Wallet REST API with a service account;
  "Save to Google Wallet" JWT link; PATCH the object on every change.
- Change trigger: RPC writes a row to an `loyalty_pass_outbox`; a Worker (cron or DB webhook) pushes updates.

## Prerequisites from the owner (blocking for wallet only)

- Apple Developer Program account ($99/yr) → Pass Type ID + certificate + APNs key.
- Google Pay & Wallet Console issuer account + Google Cloud service account.
- Secrets stored as Cloudflare Worker secrets, never in git.

## Phases (each shippable)

1. DB migration + RPCs + pgTAP tests (Docker, `tool/test_db.sh`).
2. Customer sign-up + web card page in guest-web (AR/EN, RTL).
3. Cashier Loyalty screen in Flutter (scan / phone search, add stamps, redeem dialog, rotating self-stamp QR).
4. Admin Loyalty section (settings, design, customers, search, history, reverse).
5. Google Wallet (simpler, no device push).
6. Apple Wallet (pass signing + web service + APNs).

## Out of scope

POS/orders/payments links, separate customer app, multiple simultaneous rewards.
