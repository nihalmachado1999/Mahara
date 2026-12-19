# Mahara — Project Handoff

Everything about the app in one place: what it is, how it is built, what
has been done, what is pending, and how to deploy and test it. Written to
be pasted into a new Claude chat as context.

Last updated: 15 December 2026.

---

## 1. What Mahara is

A tourism Progressive Web App (PWA) for the Kingdom of Bahrain. Visitors
browse destinations, food, events and culture, take a GPS-triggered audio
walk of the Pearling Path, and build an AI-generated day-by-day itinerary
that they can tick off, adjust and save to an account.

- Repository: `nihalmachado1999/Mahara` (GitHub)
- Working branch: `claude/mahara-ui-ux-upgrade-6iblhx` (not merged into `main`)
- Bug-fix branch: `claude/planner-bugfixes`, built on top of the working branch (four planner bug fixes, CLAUDE.md, `supabase/sql/`). Merge it into the working branch first.
- Supabase project: `bqcjxzvvoopikpesevhd` (Frankfurt, free tier, Nano)
- Not deployed anywhere yet.

## 2. Tech stack

| Layer | Tech |
| --- | --- |
| Frontend | React 19, Vite 8, React Router 7, Tailwind 3 (plus plain CSS with CSS variables) |
| PWA | `vite-plugin-pwa` (installable, offline app shell, caches photos, prayer times, weather) |
| Auth + database | Supabase (email/password, Google OAuth, Postgres) |
| Backend logic | 3 Supabase Edge Functions (Deno, TypeScript) |
| AI model | Google Gemini (`gemini-3.6-flash`) called from the edge functions, with structured JSON output |
| External APIs | Open-Meteo (weather, called by edge functions), Aladhan (prayer times, called by the browser) |

Frontend environment variables (needed at build time):

- `VITE_SUPABASE_URL` — `https://bqcjxzvvoopikpesevhd.supabase.co`
- `VITE_SUPABASE_ANON_KEY` — Supabase dashboard → Project Settings → API → anon/public key

Without them the app shows a blank cream page, and the browser console says `supabaseUrl is required.` (the Supabase client throws on start).

Edge function secret (set in Supabase, never in the frontend):

- `GEMINI_API_KEY`

## 3. Pages and features

| Route | Page | What it does |
| --- | --- | --- |
| `/` | Home | Hero video, destination carousel, "Bahrain in numbers" count-up, events row, stories, "Know before you go" cards |
| `/destinations` | Destinations | 12 places; category filters, text search, save (heart) toggle, empty state |
| `/food` | Food | "Where locals actually go" spotlight, 9 restaurants with filters |
| `/events` | Events | This Week / This Month / Festivals tabs that filter by real dates, plus category filters |
| `/culture` | Culture | Etiquette guide with Jump To sidebar, live Manama prayer times (Aladhan), Arabic phrasebook |
| `/pearling-path` | Pearling Path | 5-stop audio guide of Muharraq's UNESCO Pearling Path; narration plays automatically by GPS, with manual play as a fallback |
| `/plan` | Plan | AI itinerary builder (below) and the Travel Essentials guide (visa, best time, transport, money) |
| `/stories` | Stories | "Coming soon" placeholder |
| `/login` | Login | Log in, sign up, Google sign-in, password reset, set new password. Dark split-screen design |
| `/profile` | Profile | Saved trips list: view, delete; log out |

Global: sticky dark nav with dropdowns and mobile menu, footer, custom
cursor on desktop, scroll reveals, PWA install prompt (Android button, iOS
instructions).

### The itinerary planner (`/plan`)

1. The user picks trip length (1–14 days), start date, budget tier, pace,
   traveller type and interests.
2. The browser calls the `generate-itinerary` edge function, which:
   - checks a rate limit (10 requests/minute per IP; fails open),
   - fetches the 7-day Manama forecast from Open-Meteo and adds heat advice,
   - checks the dates for Thursday–Saturday causeway crowds and Ramadan,
   - asks Gemini for a structured JSON plan,
   - removes any stop mentioning the demolished Pearl Roundabout,
   - recalculates the total cost itself (the model's arithmetic was wrong).
3. The plan shows as a timeline per day. The user can:
   - tick stops as done,
   - **swap** one stop (`swap-activity` edge function),
   - **replan the rest of a day** keeping ticked stops (`replan-day` edge function, sends the current time),
   - **undo** the last swap or replan on each day,
   - **save** the trip to their account (`saved_itineraries` table).
4. Profile → View reopens a saved trip on `/plan`.

### Database objects the code relies on

These were created by hand in the Supabase dashboard. What's live was
recorded on 15 Dec 2026 in `supabase/sql/0000-00-00_live-schema-snapshot.sql`
(tables, columns, policies, grants, functions):

- Table `saved_itineraries` (`id`, `user_id`, `itinerary` JSON, `created_at`). RLS on; users can only select, insert, update and delete their own rows.
- Table `rate_limits` and function `check_rate_limit(p_key, p_limit, p_window_seconds)`, called by the edge functions as `service_role`. If they break, rate limiting silently turns off.
- Table `local_businesses` (roadmap item 1). Empty on 15 Dec; `supabase/sql/2026-12-15_seed-local-businesses.sql` added 14 rows (13 researched businesses; Emmawash's two branches are a row each), run on 19 Dec. The three edge functions read it for roadmap item 2 (spotlight), through `supabase/functions/_shared/spotlight.ts`; its tests run with `deno test --allow-env supabase/functions/_shared/spotlight.test.ts`. Visitors' write privileges were removed on 15 Dec.
- `chat_logs`, `knowledge_base` and `match_documents` are for a planned AI chatbot (parked; see `MAHARA_ROADMAP.md` section 5). Nothing in the app uses them yet.

## 4. Design rules (summary of `DESIGN_RULES.md`)

- Colours: cream `#FAF6EF`, cream-warm `#F2E9DB`, crimson `#9B1B30`, crimson-deep `#6E1322`, crimson-soft `#F4DCDF`, ink `#1A1410`, ink-soft `#4A4038`, gold `#B8924A` (decoration only), white. No blue, purple, teal or green accents.
- Fonts: Plus Jakarta Sans (headings), Cormorant Garamond (hero/logo only), DM Sans (body), Space Grotesk (labels and buttons, uppercase), Tajawal (Arabic).
- No emoji anywhere in the UI. Icons are inline SVG, 1.5px stroke, `currentColor`.
- Corner radius: 8px, pill (buttons) or circle only.
- Motifs: pearl and oyster (primary), Sadu weave strip between sections.
- No stock AI phrases ("Discover the magic of…").

Owner's extra rules: no new npm dependencies, never invent business names,
don't touch `supabase/`, auth logic or any Supabase query without asking,
run `npm run build` before every commit.

## 5. What has been done (branch `claude/mahara-ui-ux-upgrade-6iblhx`)

| Commit | Change |
| --- | --- |
| `96d124e` | Fixed `Nav.jsx`: a missing `<a` tag meant the app did not build at all |
| `c5d35e2` | `DESIGN_UPSCALE_PLAN.md`: full four-phase plan with a code audit |
| `e6a57da` | **Planner rebuilt** (details below) |
| `1d89c3a` | Fonts load once from `index.html`; removed 5 duplicate font imports and 4 conflicting `.font-*` classes; added Tajawal; Arabic text tagged `lang="ar"` |
| `614ed2e` | Shared `Button` component |
| `1588d5f` | Shared `TextLink` component |
| `c47b959` | Shared `EmptyState` (pearl icon) — replaced copies in Destinations, Food, Events |
| `2cf644b` | Shared `PageHeader` — replaced copies in Destinations, Food, Events, planner |
| `d378d5a` | Shared `SectionHead` — Home's five section headings |
| `16d0e17` | Shared `FormField` / `FieldGroup` (labels, hints and errors wired for screen readers) |
| `5a5146f` | Plan updated with status |
| `db7a1a1` | `vercel.json` for deployment, and this handoff file |
| `746b29c` | Bug fix: a new trip no longer shows as "Saved" (bug 1 below) |
| `bfc85ba` | Bug fix: console warning no longer mentions mock data (bug 6) |
| `09dcba8` | Bug fix: a trip opened from Profile shows "Saved" instead of saving a duplicate (bug 4) |
| `7daf13a` | Bug fix: "Log in to save" keeps the trip; after login the user returns to `/plan` with it (bug 2) |
| `e978278` | `DESIGN_UPSCALE_PLAN.md` marks the fixed bugs |
| `4422523` | `CLAUDE.md` for Claude Code; removed the Antigravity rules copy; `dev-dist/` untracked; `supabase/sql/` with a read-only schema export query |

Planner rebuild (`e6a57da`):

- Form and results side by side on desktop; stacked below 900px.
- Each day is a vertical timeline; the pearl on the line is the done checkbox; times now show as text.
- Trips over 3 days get sticky day tabs (keyboard arrows work).
- Loading shows 3 steps that match real backend work (forecast, causeway/Ramadan, writing the plan). They run on timers; the backend sends no progress.
- Changed stops flash once after a swap or replan ("Updated" tag instead when the device asks for reduced motion).
- Undo per day for the last swap or replan, including the total.
- Save status moved to a small pop-up (toast).
- All fetch calls, request payloads and the save flow are unchanged.

New files: `src/components/planner/*` (form, loading, tabs, timeline,
icons, CSS), `src/components/ui/*` (Button, TextLink, EmptyState,
PageHeader, SectionHead, FormField, Toast, useToast, ui.css).

How it was tested: a headless-browser script against a build with fake
keys, with every edge-function call answered by fake data. 75 checks
passed (payloads, totals, undo, tabs, saved-trip loading, reduced motion,
44px tap targets, no sideways scroll at 375px). **The real edge
functions, login and database have never been tested with this code.**

## 6. What is pending

### Bugs

1, 2, 4 and 6 are fixed on `claude/planner-bugfixes` (owner approved, one
commit each). 3 and 5 are parked: together they are one feature ("saved trips
stay in sync") that isn't on the roadmap yet.

1. **FIXED.** **Wrong "Saved" status**: save a trip, then generate a new one from the form; the new unsaved trip shows "Saved". One-line fix: reset `saveState` to `idle` when a new itinerary arrives.
2. **FIXED.** **"Log in to save" loses the trip**: the trip lives only in page memory; after logging in the user lands on Profile with nothing.
3. **PARKED.** **Replanning a saved trip sends wrong preferences**: saved trips don't store budget/interests/pace, so the form defaults (no interests) are sent.
4. **FIXED.** **Saving a trip opened from Profile inserts a duplicate row.**
5. **PARKED.** **Edits after saving are lost**: ticks, swaps and replans are never written back.
6. **FIXED.** A console warning in the planner says "showing mock itinerary data"; none is shown.

### Owner decisions

- Brand name: nav and login say "Bahrain"; footer, app name and manifest say "Mahara". Pick one.
- `index.html` description and PWA manifest use "Discover the beauty of Bahrain", a banned stock phrase. Needs new copy.
- Dead links to `#`: "Discover More" (Destinations), "View" and "Open Delivery Apps" (Food), "Details" (Events), "Saved Places" and "My Itineraries" (footer). Build detail pages or remove.
- Nav search button and "EN" language pill do nothing.
- Placeholder colour gradients stand in for missing photos (some use blue/teal/purple). Real photos are the fix.
- Stories page is "coming soon".
- Destinations "save" hearts are not stored anywhere.

### Remaining design work (full detail in `DESIGN_UPSCALE_PLAN.md`)

**Phase 1 — use the new components on the remaining pages**: Profile,
Login, Pearling Path, Stories, Nav, InstallPrompt, card links on Home /
Destinations / Food / Events.

**Phase 2 — fix design-rule violations**: replace hard-coded colours with
variables (Login 50, Pearling Path 28, Profile 24, Nav 21…); 6px corners →
8px; gold text on cream → crimson or ink-soft (gold fails contrast);
`#D9B77C` off-palette colour; pure-black shadows; ★ → ← × characters →
SVG icons; narrow centred columns on Profile and Pearling Path → full
width; Travel Essentials headings hidden under the sticky nav.

**Phase 4 — navigation and accessibility**: internal links to React
Router `<Link>` together with scroll-to-top on page change (must ship
together); 404 page; visible keyboard focus everywhere; 44px tap targets
everywhere; respect "reduce motion" site-wide (reveals, count-ups, hero
video autoplay, cursor); fix the mobile menu being keyboard-reachable when
closed; no sideways scroll at 375px on every page.

### Engineering gaps

- Live schema snapshot is in `supabase/sql/` (15 Dec 2026), but the original `CREATE TABLE` statements are not; the snapshot records their shape.
- No automated tests in the repo.
- JS bundle is 635 kB (no code splitting).
- Supabase GitHub integration is not connected (optional).

## 7. How to deploy and test (no terminal needed)

### Supabase (dashboard)

1. **Edge Functions** (left sidebar, the `{ }` / function icon): confirm `generate-itinerary`, `replan-day` and `swap-activity` are listed. If none are, they were never deployed; deploy each from the dashboard editor ("Deploy a new function" → "Via editor", paste the matching `supabase/functions/<name>/index.ts`), with **Verify JWT turned off** (the repo's `config.toml` sets `verify_jwt = false`).
2. **Edge Functions → Secrets**: confirm `GEMINI_API_KEY` is set.
3. **Table Editor**: confirm `saved_itineraries` exists. **Authentication → Policies**: confirm RLS is on with policies limiting rows to `auth.uid() = user_id`.
4. **Database → Functions**: confirm `check_rate_limit` exists (optional, rate limiting only).
5. After the Vercel deploy: **Authentication → URL Configuration** → add the Vercel URL as Site URL and add `https://<your-vercel-url>/**` to Redirect URLs (needed for Google sign-in and password reset).

### Vercel

1. vercel.com → Add New → Project → import `nihalmachado1999/Mahara`.
2. Framework: Vite (auto-detected). Build command `npm run build`, output `dist`.
3. Environment variables: `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY` (all environments).
4. To test the redesign before merging, open the preview deployment for branch `claude/mahara-ui-ux-upgrade-6iblhx` (Vercel builds every branch), after `claude/planner-bugfixes` has been merged into it. Production builds from `main`, which does not have these changes and did not build before the Nav fix.
5. `vercel.json` in the repo makes refreshing `/plan`, `/login` etc. work.

### Test checklist (on the deployed site)

1. `/plan` on desktop: form left, "No plan yet" right. On a phone: stacked.
2. Generate a 2-day trip with one interest: three loading steps, then two days.
3. Generate a 5-day trip: day tabs that stick while scrolling.
4. Swap a stop: it flashes, the total changes; Undo restores stop and total.
5. Tick one stop, replan the day: ticked stop stays, the rest change, a change note shows; Undo restores all.
6. Logged out: generate a trip, tick one stop, press Save, then "Log in to save", then log in. You land back on `/plan` with the same trip, the tick still on, and a "Your trip is back" pop-up. Press Save: pop-up "Saved", and a row appears in `saved_itineraries`. Press Generate again: the button says "Save this itinerary", not "Saved".
7. Profile → View: the trip opens on `/plan` with a greyed-out "Saved" button, and no new row appears in `saved_itineraries`.
8. Google sign-in and password reset return to the Vercel URL.
9. Home, Destinations, Food, Events look as before; Culture's Arabic is in Tajawal.
10. Phone width: nothing scrolls sideways.
11. Install the app from the browser (Android) or Add to Home Screen (iOS).

If a trip fails to generate, Supabase → Edge Functions → the function →
Logs shows each step (`STEP 1` … `STEP 7`) and the exact error.
