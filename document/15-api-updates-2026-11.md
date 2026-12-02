# 15 — API updates (2026-11-30): start here for the new app

Base: `https://eclinicpro.com/api/mobile/v1`. Success is `{ "ok": true, … }` and failure is
`{ "ok": false, "error": "code", "message"?: "text to show" }`.

**Status: coded, not yet run on the server.** Don't release against it until §8 passes.

## 1. Changes that affect the current app

| Change | What the app must do |
|---|---|
| Only `Authorization: Bearer` signs a person in. Cookies are ignored. | Nothing (the app has no cookie jar). |
| `send_otp` → `name_hint` is always `null`. | Don't prefill a name. When `exists` is `false`, ask for it. |
| `book` returns `409 use_slot_booking` (+ `message`, `web_url`) for joined clinics. Before, those requests never reached the clinic. | Use §2. Current builds disable the button (`can_request_appointment: false`). |
| `book` follows the website's date rules. | Use the days and times from `booking_options`. |
| `verify_otp` can return `403 account_disabled`. It also returns `deletion_cancelled`. | 403: show "This account is closed. Please contact support." If `deletion_cancelled` is `true`: "Welcome back. Your account won't be deleted." |
| Limits: sign-in codes, code checks, uploads, bookings, reports, slot checks. | On `429`, show `message`, or use `retry_after` (seconds) if present. Don't retry automatically. |
| Using the app renews the 30-day session (1 year at most). | Nothing. `401` still means: clear the token and go to Login. |

## 2. Booking: `appointments.php`

`doctors.php?action=detail` now has `booking_mode`: `"slots"` or `"request"`. Call this first:

**`GET ?action=booking_options&doctor_id=123`** (public). `doctor_id` is the directory id from search/detail.

```json
{ "ok": true, "mode": "slots",
  "clinic": { "name": "Shah Family Clinic", "phone": "+91…", "address": "…" },
  "doctors": [ { "id": 41, "name": "Dr. …", "specialization": "…", "qualification": "…" } ],
  "window_days": 30,
  "days": [ { "date": "2026-12-03", "weekday": "THU", "day": 3, "month": "Dec", "is_today": false } ],
  "family_booking": true }
```
```json
{ "ok": true, "mode": "request", "days": [ … ],
  "times": [ { "value": "09:00", "label": "09:00 AM" } ],
  "note": "The clinic will confirm the exact time when they call you." }
```
If `doctors` is empty, show "Please call the clinic" with the phone number.

**Mode `slots`**
1. `GET ?action=slots&doctor_id=123&clinic_doctor_id=41&date=2026-12-03` (public)
   → `{ date, in_window, slots: [ { datetime, label, available } ] }`. Times are the clinic's local time. If `slots` is empty, the clinic has no hours that day.
2. `POST ?action=book_slot` (Bearer) `{ doctor_id, clinic_doctor_id, scheduled_at, reason?, family_member_id? }`
   - `scheduled_at` = the slot's `datetime`, unchanged. `family_member_id` = an id from `family.php?action=list`; leave it out to book for yourself. Booking for a family member shares their name, date of birth, gender, blood group and ABHA number with that clinic, so tell the user before they confirm.
   - `201` → `{ appointment: { id, status, when_iso, when_label, patient_name, doctor_name, clinic_name, clinic_phone }, message }`
   - `409 cannot_book` + `message` (for example, the slot was just taken) → show it and reload the slots. Also `invalid_slot` 400, `clinic_doctor_not_found` / `not_found` 404, `slots_not_available` 409, `booking_unavailable` 503.
   - Never repeat `book_slot` automatically after a timeout. Check `action=list` first.

**Mode `request`**: `POST ?action=book` (doc 11). Show `message` as it is.

Cancelling, rescheduling, video visits and paying for a visit don't exist on the website or in this API. Don't design screens for them yet.

## 3. Account: `account.php` + `profile.php` (Bearer)

**Change mobile number** (`profile.php`; the code goes to the **new** number by WhatsApp)
- `POST ?action=phone_send_otp { phone }` → `{ dev_code: null }`. Errors: `invalid_phone` / `not_whatsapp` 400, `phone_in_use` 409, `resend_too_soon` / `otp_locked` / `too_many_requests` 429.
- `POST ?action=phone_verify { phone, code }` → `{ profile }`. This device stays signed in; all others are signed out.

**Devices** (`account.php`)
- `GET ?action=sessions` → `sessions[{device, last_seen_at, last_seen_label, is_current}]`
- `POST ?action=logout_others` → `{ signed_out: 2 }`

**Delete account** (required by both app stores: Profile → Delete account)
1. `GET ?action=delete_info` → `{ wait_days, deleted[], kept[], warnings[], phone }`. Show all of it.
2. `POST ?action=delete_send_otp` → code sent to the account's own number.
3. `POST ?action=delete_confirm { code, reason? }` → `{ erase_after, erase_after_label, message }`. Errors: `invalid_code` 400, `expired` / `no_code_issued` 410, `too_many_attempts` 429.
4. The account is now closed and the token no longer works. Show `message`, **wipe secure storage and all cached data**, and go to Login. Signing in before `erase_after` keeps the account.

`503 not_available` = the server patch hasn't been run.

## 4. App settings: `config.php` (public)

`GET` → `features{store, comments, camp_alerts, saved_posts, account_deletion, push}`, `specialty_groups[{label, items[{id, label, icon}]}]`, `post_report_reasons{key: label}`, `links{website, about, contact, terms, privacy, refund_policy, delete_account, creator_studio, lab_booking}`, `support{email, phone}`, `limits{otp_length, otp_resend_seconds, otp_valid_minutes, family_members, saved_doctors}`

Call it at launch and cache it. Hide whatever is off in `features`.
- `creator_studio`: open in the phone's browser. The person signs in there with their own code. **Never put the app's token in a link or WebView.**
- `lab_booking`: Thyrocare's own page, with no account link to us. The website shows it 1480px wide, so check it on a real phone; opening the browser is safest. Its bookings don't appear in our API.

## 5. Other additions
- `doctors.php?action=locations&q=ban` (public) → `items[{type: AREA|CITY|STATE, label, sub, value{area?, city?, state, country}, flag}]`. Send `value` as search filters. With an empty `q` it returns popular cities.
- `doctors.php?action=detail` adds `booking_mode, bio, languages[], services[], services_listed_by_clinic, opening_hours[{day, morning, evening}], photos[], web_url`. If `services_listed_by_clinic` is `false`, title the list "Common treatments for this specialty". Never say the doctor offers them.
- `home.php` adds `work_health{show_tab, pending}`.
- `auth.php?action=verify_otp` accepts `signup_source` (lower-case letters and `_`, for example `save_tip`), used only for new accounts. The default is `app`.
- **Push notifications: doc 16** (setup, API, app rules and tests).
- `appointments.php?action=list`: a confirmed request now stays in `pending_leads` with `status: "confirmed"`. Before, it disappeared.
- Wellness: report a post, hide a comment, and block / unblock people (doc 14).
- `is_claimed` / `verified` on a doctor means **the clinic has joined eClinicPro**. It does not mean we checked the doctor's registration, so label it "On eClinicPro", not "Verified". Only Wellness `badge` values mean verified.

## 6. Full endpoint list

| File | Actions | Sign-in |
|---|---|---|
| `config.php` | (GET) | no |
| `app_version.php` | (GET) | no |
| `auth.php` | send_otp, verify_otp, me, logout | no / Bearer |
| `account.php` | sessions, logout_others, delete_info, delete_send_otp, delete_confirm | Bearer |
| `push.php` | settings, register, unregister | Bearer (doc 16) |
| `home.php` | (GET) | Bearer |
| `doctors.php` | search, detail, locations · saved, save, unsave | no · Bearer |
| `appointments.php` | booking_options, slots, track · list, book_slot, book | no · Bearer |
| `queue.php` | status | Bearer |
| `prescriptions.php`, `lab_reports.php` | list, detail, file, add, remove | Bearer |
| `family.php` | list, detail, save, remove | Bearer |
| `profile.php` | get, save, photo, photo_remove, phone_send_otp, phone_verify | Bearer |
| `work_health.php` | list, respond, certificate, upload_report, questionnaire, submit_questionnaire | Bearer |
| `health_tips.php` | list, detail, tags · saved, toggle_save | no · Bearer (doc 13/14) |
| `wellness.php` | home, events, event, cities, categories, creator, search, comments, report_event, report_post · saved, toggle_save_event, comment, comment_report, comment_delete, comment_hide, comment_block, blocked, unblock, alerts, alert_subscribe, alert_unsubscribe | no · Bearer (doc 14) |
| `store.php` | home, categories, listing, product, reviews | no (doc 12) |
| `store_cart.php` | get, add, set, coupon | guest cart or Bearer |
| `store_checkout.php` | pincode · summary, addresses, address_add, address_update, address_set_default, address_remove, place, pay_start, pay_verify | no · Bearer |
| `store_orders.php` | list, detail, cancel, cancel_items, review, return, invoice | Bearer |
| `store_wishlist.php`, `store_points.php` | list, toggle · summary | Bearer |

**Not in this API**
- **Creator Studio, clinic and company panels:** web only.
- **Old lab storefront:** switched off on the website. Lab booking is on Thyrocare's page.
- **Blogs:** from WordPress (doc 10).

## 7. App rules (security and app stores)
1. Use HTTPS only. Keep the token in `flutter_secure_storage`, and never in logs, crash reports, links or WebViews.
2. Keep keys out of the app. `pay_start` returns the only Razorpay value the app needs, and the server confirms every payment.
3. Never trust prices or totals worked out on the phone. Show the server's numbers.
4. Only send the Bearer header to `eclinicpro.com`. Don't send it to image, WordPress, Thyrocare or store partner links.
5. Don't save prescriptions, lab reports, certificates or photos in shared storage. Clear cached files on logout and account deletion.
6. Exclude app data from Android cloud backup.
7. Before someone's first comment, show the Terms and that abusive posts aren't allowed. Offer **Report** and **Block**, and link to support.
8. Show the Wellness and Q&A disclaimers exactly as the API returns them. Don't promise WhatsApp or SMS reminders.
9. In Google Play's account deletion field, use `https://eclinicpro.com/delete-account`. The stores' privacy forms must mention health information, uploaded files, phone, location (if used) and purchases.

## 8. Server test list (run before building screens)

Use a **test account**: this changes real data. `book_slot` sends a real alert, so book at your own clinic.

```bash
B=https://eclinicpro.com/api/mobile/v1
curl -s $B/config.php                                                  # ok:true, account_deletion:true
curl -s "$B/doctors.php?action=locations&q=ahm"                        # Ahmedabad
curl -s "$B/home.php"                                                  # 401 login_required
curl -s -H "Cookie: ecp_pid=<token>" "$B/home.php"                     # 401: cookies are ignored
curl -s -H "Authorization: Bearer <token>" "$B/home.php"               # ok:true
curl -s "$B/appointments.php?action=booking_options&doctor_id=<JOINED>"      # mode slots, no email/password fields
curl -s "$B/appointments.php?action=booking_options&doctor_id=<NOT_JOINED>"  # mode request
curl -s -H "Authorization: Bearer <token>" "$B/account.php?action=sessions"  # no tokens in the answer
```

Then check these by hand:
1. **Sign-in:** website, Creator Studio and app. `send_otp` must return `dev_code: null`. An older code must stop working after a newer one is used, and the 6th guess on one code must fail.
2. **Visitor IP:** after signing in, the newest `patient_sessions.ip` must be your own IP. If it's empty, IP limits are off; if it's a Cloudflare or server IP, everyone shares one limit. Either way, fix it before launch.
3. **Clinic records:** a patient whose number the clinic saved without +91 still sees their appointments after signing in.
4. **Booking:** book a slot and check it in the clinic panel. Book the same slot from another account: `409 cannot_book`. Book for a family member. `book` for that clinic must return `409 use_slot_booking`.
5. **Change number:** on the website and through the API, the other device is signed out.
6. **Privacy:** using account A's token, ask for account B's prescription, lab report, family member, order and certificate. Every one must return `404`.
7. **Wellness:** report a post (it shows in admin → Wellness Hub → Reports), block and unblock a person, and hide a comment on your own post.
8. **Delete account:** confirm, check the old token returns `401`, then sign in again and check `deletion_cancelled: true`. Delete again, then run `php workers/account_erase.php --dry-run`. On the **test account only**, set `erase_after` to a past time and run it without `--dry-run`. Check that the personal data and files are gone, and that clinic records and orders are still there.
9. **Store:** one full test-mode payment, cancel and refund.
10. **Push:** doc 16 §5.
