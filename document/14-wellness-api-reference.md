# 14 — Wellness Hub API reference (patient app)

Backend ready on **2026-12-02**; Flutter screens not built yet. Base: `https://eclinicpro.com/api/mobile/v1/`.
Envelope as everywhere else: `{ "ok": true, ... }` or `{ "ok": false, "error": "code", ... }`.
"Bearer" = `Authorization: Bearer <patient session token>` (same token as doc 11). Without it, reading still works.

The website and the app use the **same backend functions**, so the app always shows what `/wellness` shows.

## 1. Recipes, exercises, tips, videos — `health_tips.php` (doc 13, extended)

Everything in doc 13 still works unchanged. New in Phase 3:

| Change | Detail |
|---|---|
| Videos are opt-in | `?action=list&include_video=1` (and `&type=video`) returns `type: "video"` posts. Without the flag the app never gets videos (old builds stay safe). Same flag on `action=saved`. |
| Card | `is_video`, `cover_url` falls back to the YouTube thumbnail, `author.creator_slug`, `author.badge` (`"Verified Doctor"` / `"Verified Organisation"` / `null`) |
| Detail `video` | `{ kind: "youtube"|"instagram", url, id, thumb_url, embed_url }` — open `url` in the YouTube/Instagram app, or show `embed_url` in a WebView |
| Detail `author` | `+ creator_slug, badge` → open the creator screen (§2 `creator`) |
| Detail `comments` | `{ item_type: "tip", item_id }` → §2 `comments` |
| Detail `web_url` | now `/wellness/{type}/{slug}` (old `/health-tips/...` links redirect) |

## 2. Everything else — `wellness.php`

| Action | Method | Auth | Params / body | Returns |
|---|---|---|---|---|
| `home` | GET | – | `city?` (filters camps) | `camp_cities[]`, `city`, `camps[]`, `events[]`, `sections[{type,title,items[]}]`, `creators[]`, `become_creator_url` |
| `events` | GET | – | `kind=free_camp\|event`, `city?`, `category?`, `when=today\|week\|month?`, `free=1?`, `online=1?`, `page?` | `items[]`, `total`, `page`, `per_page`, `has_more` |
| `event` | GET | optional | `kind`, `slug` | `event{…}` (below) |
| `cities` | GET | – | `kind` | `cities[{slug,name,n}]` (only cities with upcoming listings) |
| `categories` | GET | – | `kind` | `categories[{slug,name}]` |
| `creator` | GET | – | `slug` | `creator{slug,name,type,badge,qualification,specialty,org_name,city,headline,bio,avatar_url,links,web_url,posts[],events[]}` |
| `search` | GET | – | `q` | `posts[]`, `events[]` |
| `saved` | GET | Bearer | – | `posts[]`, `events[]`, `alerts[]` |
| `toggle_save_event` | POST | Bearer | `{id}` | `saved` |
| `report_event` | POST | optional | `{id, reason, details?}` reason ∈ `event.report_reasons` keys | – (429 `too_many`) |
| `report_post` | POST | optional | `{id, reason, details?}` for a recipe / exercise / tip / video; reasons = `config.php` → `post_report_reasons` | – (429 `too_many`) |
| `comments` | GET | optional | `item_type=tip\|event`, `item_id` | `enabled`, `count`, `can_hide`, `items[]`, `report_reasons`, `disclaimer`, `find_doctor_url` |
| `comment` | POST | Bearer | `{item_type, item_id, kind:"comment"\|"question", body, parent_id?}` | `id`, `held` (422 `invalid` + `message` to show) |
| `comment_report` | POST | Bearer | `{id, reason}` | – |
| `comment_delete` | POST | Bearer | `{id}` (own only) | – |
| `comment_hide` | POST | Bearer | `{id}`: only when `can_hide` is true (a comment on your own post) | – |
| `comment_block` | POST | Bearer | `{id}` of a comment: hides everything that person writes, from you only (app and website) | – (400 `cannot_block_self`) |
| `blocked` | GET | Bearer | – | `blocked[{key,name}]` |
| `unblock` | POST | Bearer | `{key}` from `blocked` | – |
| `alerts` | GET | Bearer | – | `alerts[{id,kind,city,city_name,email}]`, `enabled` |
| `alert_subscribe` | POST | Bearer | `{kind, city, email?}` | `email` (422 `email_required` when the patient has no email — ask for one and resend) |
| `alert_unsubscribe` | POST | Bearer | `{id}` | – |

### Event card (lists)
`id, kind, slug, title, category{slug,name}, start_at (ISO), date_label ("Sun, 14 Dec 2026"), time_label ("09:00 AM"), mode (in_person|online|hybrid), venue, city, city_slug, fee_amount, fee_label ("Free" / "₹299"), poster_url, organiser, organiser_badge, web_url`

### Event detail (`event`)
Card + `summary, description, status (upcoming|ended|cancelled), cancel_reason, end_at, when_text, address{venue,address,city,state,pincode,map_url}|null (online), fee_note, audience, audience_label, languages, join_mode (walk_in|call|register), contact_locked, contact{name,phone,register_url,online_url}|null, organiser{name,creator_slug,badge,headline,qualification,avatar_url,listed_by_eclinicpro}, saved, alert{kind,city,city_name,subscribed,id}|null, comments{item_type,item_id,count}, report_reasons, disclaimer`

**Rules the app must follow**
- The app stores require these on every comment and post: **Report**. On comments, also **Block this person**. Put a "Blocked people" list in Settings (`blocked` / `unblock`).
- `contact_locked: true` → show "Sign in free to see the organiser's number" and open login; never show contact otherwise. Ended / cancelled listings never return contact.
- Show `disclaimer` on every camp / event, and the Q&A `disclaimer` + "Find a doctor" link above comments.
- A `held: true` comment is visible only to its author — show "Waiting for review".
- Camp alerts are **email only**. Don't promise WhatsApp or SMS anywhere.
- `is_creator_answer` → label "Creator's answer"; `author.badge` → small verified chip.

### Comment item
`id, kind (comment|question|reply), body, author{name,badge,creator_slug}, is_creator_answer, is_mine, pending_review, created_at, date_label, replies[] (top-level only)`

## 3. Suggested screens (later)
Wellness home · Camps / Events list (city picker, chips) · Camp detail (gated contact, save, alert, report, comments) · Creator profile · Search · Saved (posts + camps + alerts) · Comments sheet. Videos: card with play icon → open `video.url` externally (simplest) or WebView with `embed_url`.
