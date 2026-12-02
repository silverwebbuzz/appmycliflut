# 13 — Health Tips API reference

Recipes, exercises and quick tips written by invited contributors and reviewed
by eClinicPro before they go live. Same data as the website's `/health-tips`.
Backend file: `api/mobile/v1/health_tips.php`, a thin adapter over `partials/health_tips.php`.
Envelope as in doc 11: `{ok:true,…}` / `{ok:false,error}`.

Reading is **public** (no token). `saved` and `toggle_save` need the Bearer token.

| Call | Returns |
|---|---|
| `GET health_tips.php?action=list&type=&tag=&q=&page=` | `{items:[card], total, page, per_page, has_more}` |
| `GET health_tips.php?action=detail&slug=` | `{tip}`. `saved` is `false` when signed out |
| `GET health_tips.php?action=tags` | `{tags:[{slug,name,group}]}`. `group` is one of `diet`, `meal`, `goal` or `focus` (exercise) |
| `GET health_tips.php?action=saved&page=` 🔒 | same shape as `list` |
| `POST health_tips.php?action=toggle_save` `{id}` 🔒 | `{saved, count}` |

`type` is one of `recipe`, `exercise` or `tip`. `per_page` is 24.

**card**: `id, slug, type, type_label, title, summary?, cover_url?, author{name,slug},
total_minutes?, protein_g?, duration_minutes?, difficulty?, save_count, published_at`

**tip**: `id, slug, type, type_label, title, summary?, body?, images[]` (absolute public URLs; the first is the cover),
`video?{kind: instagram|youtube, url}` (open it externally, never embed it), `recipe?{servings, prep_minutes, cook_minutes,
protein_g, calories_kcal}`, `exercise?{duration_minutes, difficulty, reps_sets, equipment, body_area, precautions}`,
`ingredients[{quantity?, item}]`, `steps[]`, `tags[{slug,name}]`, `author{name, slug, headline?, avatar_url?, instagram?}`,
`save_count, saved, can_save, published_at, web_url, disclaimer`.

Errors: `not_found` (404) on an unknown or unpublished slug. `login_required` (401). `not_available` (503) on
`toggle_save` before the saves SQL patch has run (`can_save` is `false` then, so the app hides the button).

App: `lib/features/health_tips/`, with routes `/health-tips`, `/health-tips/saved` and `/health-tips/:slug`. There's a Home strip
(hidden when there are no posts) and More → Health rows. Tests: `test/health_tips_test.dart`.
