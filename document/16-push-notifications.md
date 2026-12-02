# 16 — Push notifications

**Status (2 Dec 2026):** the server side is set up and `--check` passes (project `eclinicpro-swb`, Android only; iPhone waits for the Apple Developer Program). The current app has a first Android version (`lib/core/push/push_service.dart`): it asks for permission after sign-in, registers the phone, unregisters on logout, and opens Appointments or the order when a notification is tapped. It doesn't have the Settings switches yet. Complete §5 before release.

Build changes this needed: `google-services.json` in `android/app/`, the Google Services Gradle plugin 4.4.4, compileSdk 37, Android Gradle plugin 9.1.0, Gradle 9.3.1 and core library desugaring. The app uses `getToken()` on purpose, even though it's marked deprecated: the newer `register()` gives an installation ID, which the server's `message.token` send doesn't accept.

How it works: a booking or order update is added to a database queue. `app/workers/push_worker.php` runs every minute and sends it through Firebase (FCM). The worker also queues reminders.

## 1. Setup (once)
1. **Firebase console:** create a project. Add an **Android** app and an **iOS** app using the app's real package name and bundle ID. The server key and both apps must use the **same project**.
2. **iPhone:** in the Apple Developer account, turn on Push Notifications for the bundle ID and create an **APNs key (.p8)**. Upload it in Firebase → Project settings → Cloud Messaging, with the Key ID and Team ID. In Xcode, turn on the *Push Notifications* capability and *Background Modes → Remote notifications*. Test on a real iPhone.
3. **Server key:** in Firebase → Project settings → Service accounts, choose **Generate new private key**. Upload the file **outside `public_html`**, for example `/home/USER/private/firebase.json`, and set its permissions to 600. Never put it in the app, git, email or chat.
4. **`app/.env`:** `FCM_CREDENTIALS_FILE=/home/USER/private/firebase.json`
5. **SQL:** run `2026_12_03_app_push.sql`.
6. From the `app` folder, run `php workers/push_worker.php --check`. It should say `OK: signed in to Firebase project …`. It checks the key and Google sign-in, but not sending permission, the APNs key or delivery. Use `--test` for those (§5).
7. **Cron, every minute:** `* * * * * cd /home/USER/…/app && /usr/local/bin/php workers/push_worker.php`

`google-services.json` and `GoogleService-Info.plist` belong in the app. The server key from step 3 does not.

## 2. API: `push.php` (Bearer)
Only ask for notification permission when `config.php` → `features.push` is `true`. Otherwise every action returns `503 not_available`.

| Action | Method | Body | Returns |
|---|---|---|---|
| `register` | POST | `{ token, platform: "android"\|"ios", app_version? }` | `registered, appointments, orders` (400 `invalid_token` / `invalid_platform`) |
| `unregister` | POST | – | `registered: false` |
| `settings` | GET | – | `registered, appointments, orders` |
| `settings` | POST | `{ appointments?: bool, orders?: bool }` | same (400 `invalid_setting`) |

`register` and `POST settings` share a limit of 60 calls an hour per account (`429`). `settings` belongs to the account, so it's the same on all its phones. `registered` is for this phone only.

## 3. What gets sent

| `data.type` | When | Also in `data` | Open |
|---|---|---|---|
| `appointment_booked` | Booked by the patient online or by the clinic (not walk-ins) | `appointment_id` | Appointments |
| `appointment_moved` | The clinic changed the date or time | `appointment_id` | Appointments |
| `appointment_cancelled` | The clinic cancelled it | `appointment_id` | Appointments |
| `appointment_reminder` | About 24 hours and 2 hours before | `appointment_id` | Appointments |
| `request_confirmed` | A doctor who hasn't joined confirmed a request | `request_id` | Appointments |
| `request_reminder` | About 24 hours and 2 hours before a confirmed request | `request_id` | Appointments |
| `order_paid`, `order_expired` | Payment received, or the unpaid order expired | `order_no` | Order detail |
| `order_shipped`, `order_out_for_delivery`, `order_delivered` | Courier update, once per package | `order_no` | Order detail |
| `order_refund` | Items cancelled with a refund | `order_no` | Order detail |
| `order_return_approved`, `order_return_rejected`, `order_return_refunded` | Return updates | `order_no` | Order detail |
| `test` | `--test` (§5) | – | Home |

- All `data` values are **strings**. If you don't know a `type`, open Home.
- `appointment_id` / `request_id` match `id` in `appointments.php?action=list`. Use `kind` (`appointment` / `lead`) to tell them apart. If the item isn't in the list, just show the list.
- An online booking says **"Booking sent to the clinic"**, not "confirmed".
- Reminders are skipped for bookings made too recently: 2 hours for the 24-hour reminder, and 1 hour for the 2-hour one. The 2-hour reminder is also skipped if the clinic has already set the appointment to "confirmed", which reception also uses when someone arrives.
- `pending_leads` can now include `status: "confirmed"`, shown until the requested date has passed. `home.php` doesn't count these in `pending_requests`.
- **Privacy:** titles and bodies never name the doctor, clinic, specialty, reason, patient or product. Don't add those details on the phone either. Load them after the app opens.
- Delivery isn't guaranteed, and a message can occasionally arrive twice. Always load the current status from the API, and never use a push as proof of payment or delivery.

## 4. App rules
1. Packages: `firebase_core`, `firebase_messaging` and `flutter_local_notifications` (for the Android channels and for showing messages while the app is open).
2. **Android:** create two channels when the app starts, with exactly these ids: `appointments` and `orders` (high importance). Add a white, transparent notification icon. Android 13+ needs `POST_NOTIFICATIONS` permission.
3. **Ask at the right time:** after the first booking or order, following a short explanation. Don't ask at first launch. If the person says no, the app must still work fully; Settings can link to the phone's settings.
4. **Register** after sign-in if permission is already given, when permission is given, on each launch and on `onTokenRefresh`. Registering again is safe. Every new sign-in needs a new `register`.
5. **Log out, in this order:** `push.php?action=unregister` → `FirebaseMessaging.deleteToken()` → `auth.php?action=logout` → clear local data and remove notifications still on screen. Finish logging out even if a step fails. After a `401` or account deletion, call `deleteToken()` and clear notifications too.
6. **Taps:** handle `getInitialMessage()` (app was closed) and `onMessageOpenedApp` (in the background). Use the `data` values only to choose a screen. Never open a URL from them. If signed out, ask for sign-in first.
7. **App open:** iOS needs `setForegroundNotificationPresentationOptions(alert: true, badge: false, sound: true)`. On Android, show the message with `flutter_local_notifications`, using the same channel (`order_*` → `orders`, everything else → `appointments`) and private lock-screen visibility.
8. Never log the FCM token. Turn off Firebase Analytics unless it's needed. If it's on, include it in the privacy forms.
9. **Settings screen:** switches for "Appointments" and "Orders". Don't use these notifications for offers; offers need their own opt-in.
10. **Store privacy forms:** include the device/push token, used for app functionality and linked to the account.

## 5. Server tests (test account only)
Sending tests need an app build with §4. The API checks below only need a sign-in token.
1. Without a token, `push.php?action=settings` returns `401`. With one, it returns both switches as `true`.
2. A bad token or platform returns `400`. `config.php` shows `push: true`.
3. Run `php workers/push_worker.php --test=+91XXXXXXXXXX` on a real Android phone and a real iPhone. Check with the app open, in the background and closed, then tap each one.
4. At your own clinic: book, move and cancel an appointment. You should get one message each time, with no doctor or clinic name.
5. Book, then close the app and change the status to cancelled from the queue screen. You should get one message.
6. Reminders: book about 2½ hours ahead. One reminder should arrive about 2 hours before. Move it to a new time at least 2½ hours away: the old reminder must not come, and the new time gets its own.
7. Confirm a booking request from its doctor link (`/L/…`). The push arrives, and the request shows as **Confirmed** in the app and on the website.
8. Store (test mode): pay, ship, deliver, cancel and return. Each update arrives once.
9. Turn off Orders: order messages stop, but appointment messages still arrive.
10. Log out, then move an appointment: nothing arrives. Sign in to a **different** account on the same phone: no messages for the first account.
11. Use "sign out other devices" and delete account: signed-out phones get nothing. After the erase job runs, that account has no rows in any `app_push_*` table.
12. Booking and payment must still work if the key is wrong: use a wrong file path for a minute. `--check` must fail, unsent messages must stay `queued`, and they must be sent after you fix the path (unless they've expired).

## 6. Fixing problems
- Queue: `SELECT id, category, status, attempts, error, created_at FROM app_push_outbox ORDER BY id DESC LIMIT 20;`
- No rows: the phone isn't registered, the sign-in ended, or that switch is off.
- `SENDER_ID_MISMATCH`: the app and the server key are from different Firebase projects.
- `THIRD_PARTY_AUTH_ERROR`: fix the APNs key in Firebase. Those messages aren't retried.
- `UNREGISTERED`: the app was removed or its token changed. The device is deleted, and the app registers again at next launch. This is the only send error that deletes a device.
- `401` / `403` (except `SENDER_ID_MISMATCH`): check the key, its permissions and that "Firebase Cloud Messaging API (V1)" is on. Messages stay queued until they expire (24 hours, or the appointment time if sooner).
- `429`, `5xx` or no connection: up to 6 attempts in total, waiting longer each time.
