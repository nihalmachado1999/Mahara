# Mahara roadmap

Rebuilt on 15 Dec 2026. The October original was never committed to the
repo. The build order below is the one Nihal set in November. If the
October file turns up, compare it with this one and keep whichever is
more complete.

Status was checked against the code on branch
`claude/mahara-ui-ux-upgrade-6iblhx`, and against the live database
export, on 15 Dec 2026.

---

## The core idea

Tourists and residents share **one table of real, independent Bahraini
businesses**, seen through two lenses:

- **Tourists** get those businesses woven into their AI itinerary, with a
  visible running total of how much of their trip money goes to them.
- **Residents** help build and curate the list, and get quiet, credited
  recognition for it. No points, streaks or badges.

Every business in the table is real, and either visited by Nihal or
researched against 2025–26 sources and reviews. The Leads sheet
(https://claude.ai/artifact/PEpeHzziNoMb62WyU8mbDg) records which, with the
evidence. A researched lead must pass four checks: a 2025–26 source shows
it open; one owner family, or one site with no sign of a chain, and not
government-run; an address visitors can find; reviews or press that agree.
Research is not a visit, so the sheet says what was checked.
Nobody (human or AI) invents a business, a review, a price or a fact.

Government-run places (the BACA weaving houses, festivals such as
Muharraq Nights) and natural sites (Buhair Valley) are not businesses: they
belong on the Destinations and Events pages, not in this table.

---

## 1. Build order (features)

Build in this order. Don't start a later item to avoid an earlier one.

| # | Feature | What it means | Status |
| --- | --- | --- | --- |
| 1 | `local_businesses` table | Postgres table of real, independent Bahraini businesses. RLS: the public can read only rows that are verified and active. Explicit GRANTs. A 4-step verification script proves the security works. Needs 8–10 businesses to start. | **Table exists in the live database** (found in the 15 Dec export; its shape is in `supabase/sql/0000-00-00_live-schema-snapshot.sql`). Read policy for verified + active rows is in place. Visitors' write privileges removed 15 Dec (`supabase/sql/2026-12-15_tighten-local-businesses-grants.sql`, run). **13 businesses researched on 15 Dec, 14 rows** (Leads sheet, rows marked Researched; Emmawash's two branches are a row each; 4 businesses confirmed by Nihal's map pins, screenshots or "still open"). Seed file `supabase/sql/2026-12-15_seed-local-businesses.sql` **run 19 Dec: 14 rows live**. **Done 19 Dec:** the verification script `supabase/sql/2026-12-19_verify-local-businesses-security.sql` gave 8 of 8 PASS on the live database (visitors and logged-in users can read verified, active rows only, and can't add, change or delete). `typical_spend_bd` is NULL for all 14 and coordinates for 11 (TODO: Nihal). Item 2 doesn't need them: when a spend is filled in, Gemini gets it as a per-person hint. Read by the three edge functions (item 2, live since 19 Dec). |
| 2 | Spotlight in itineraries | `generate-itinerary`, `replan-day` and `swap-activity` include verified businesses where they fit, plus a visible "X of Y BD supports independent Bahraini businesses" total. The server decides which stops count: Gemini tags a stop with a `businessId`, and `supabase/functions/_shared/spotlight.ts` keeps it only if the id is in the table and the stop names that business. X is the planner's own cost estimates for those stops (the same estimates Y is made of), added up in the browser like the trip total, so it follows swaps, replans and undo without touching the protected handlers. | **Done 19 Dec.** Merged (PR #5), all three functions deployed, and tested by Nihal on production: labels, the X of Y line, swap, replan and undo work. 10 unit tests for the shared file, 16 browser checks with a faked backend. |
| 3 | "Explore Bahrain" checklist (residents) | Residents tick off places around Bahrain they've been to. Any logged-in user gets it (the app has no "resident" flag); the copy speaks to residents. Table `explored_places` (one row per user and place; RLS: users read, add and remove only their own rows; anon gets nothing; rows go with the account). The 12 places live in `src/data/places.js`, and their ids are what the table stores, so never rename an id. "Been there" toggle on each Destinations card, "You've been to X of 12" above the grid, and the full checklist with the count on Profile. A count only: no points, streaks or badges. | **Done 19 Dec.** Nihal ran `2026-12-19_create-explored-places.sql` and its security check, merged (PR #7), and confirmed the ticks work. SQL tested beforehand on Postgres 16 with two accounts, one account and a deliberately leaky policy; 24 browser checks with a faked backend. |
| 4 | Suggest a business + local tips (residents) | Residents suggest a business for the spotlight, credited as "Suggested by a local" once verified. Residents can add short tips to existing spotlight entries. Recognition stays understated. Suggestions (`business_suggestions`) are private to each user; tips (`business_tips`) stay hidden until approved; at most 10 of each waiting per user. The public credit (`local_businesses.suggested_by_local`) never shows a name. Tips show under the planner stop (up to 2); the form and each person's own suggestions and tips, with their status, are on Profile. Nihal approves in the Supabase dashboard (steps in `supabase/sql/README.md`). | **Done 19 Dec.** Nihal ran `2026-12-19_suggestions-and-tips.sql` and its security check, tested suggesting, declining, tipping and approving on the Vercel preview, and merged. SQL tested beforehand on Postgres 16 (18 of 18 with two accounts, 16 plus 2 skipped with one; leaky versions of the policies and triggers were caught); 23 browser checks with a faked backend. |
| 5 | Saved places (heart) | The heart on Destinations is saved to the user's account. Table `saved_places`, built exactly like `explored_places` (one row per user and place, same place ids; RLS: users read, add and remove only their own rows; anon gets nothing; rows go with the account). Both tables share one hook, `src/hooks/usePlaceList.js`. A filled heart means saved. Visitors who aren't logged in get a note with a Log in link instead of a heart that forgets. "Saved places" list on Profile; the footer's "Saved Places" link goes to it. | **Done 19 Dec.** Nihal ran `2026-12-19_create-saved-places.sql` and its security check, tested on the Vercel preview and merged (PR #9). SQL tested beforehand on Postgres 16 (7 of 7 with two accounts, 5 plus 2 skipped with one; leaky policies and a missing revoke were caught); 24 browser checks with a faked backend, including the item 3 ticks on the shared hook. |
| 6 | Accessibility-aware planning | Wheelchair, sensory, hearing and visual needs as planner options, added to the itinerary prompt the same way heat, causeway and Ramadan context are. Optional "Access needs" chips in the planner form; the ids (`src/data/accessNeeds.js`, never rename one) go with generate, replan and swap, the one protected change, approved by Nihal on 19 Dec. `supabase/functions/_shared/access.ts` keeps only known ids and turns each into fixed prompt text, plus a rule that Gemini never claims a place is accessible unless certain; the results say access details are the AI's best guess. The needs are kept inside a saved trip and come back when it's opened. | **Built 19 Dec** on branch `claude/accessible-planning`: 8 unit tests (`deno test --allow-env supabase/functions/_shared/`, 18 with spotlight's), 18 browser checks with a faked backend, no new type-check or lint errors in the three functions. **Not live yet:** deploy `generate-itinerary`, `replan-day` and `swap-activity`, test on the Vercel preview, then merge. No SQL. |
| 7 | Settings tab | Account and app settings in Profile. | Not started |
| 8 | Delete account | Last, and carefully: removes the user and everything they own. Deleting a Supabase user needs the service-role key, so it must run in an edge function, never in the browser. | Not started |

## 2. Needs real-world groundwork before any code

Don't code these until the agreement exists. Building them first would
mean a page that promises something nobody has agreed to.

- **Rotary give-back channel.** Round-up-and-donate to a named, current
  Rotary Bahrain project. Needs Rotary's agreement and a real project.
- **Business incentive loop.** Businesses offer something back to residents
  who contribute. Needs businesses that agree to it.

---

## 3. Before the pitch (not features, but the app isn't ready without them)

- [x] **Test everything against the real backend** (15 Dec, Vercel
      preview): planner, swap, replan, undo, login, saving and the Profile
      list all work. Still to test after production is live: sign-up email,
      password reset, Google sign-in.
- [ ] **Auth emails.** Supabase's built-in email only delivers to members
      of the Supabase organization, at about 2 emails an hour. Sign-up
      confirmation and password reset won't reach anyone else. Before the
      pitch: set up custom SMTP (a free email provider) in Supabase, or turn
      off "Confirm email" until then. Site URL and redirect URLs point at
      `https://visit-bahrain.vercel.app` (done 15 Dec). "Confirm email" is
      off (19 Dec), so sign-up works for anyone. Still open: password-reset
      emails only reach members of the Supabase organization until custom
      SMTP is set up.
- [x] **Merge the working branch into `main`** (PR #2, 15 Dec). Production
      builds from `main` and is live.
- [ ] **Hero video.** The code is ready (15 Dec): put your own footage at
      `public/videos/bahrain-hero.mp4` and it plays, no code change. Until
      then the hero shows the sunset gradient. Keep it a short muted loop:
      H.264 MP4, 1080p, about 15–30 seconds, under 10 MB, because it goes
      into the repo and every visitor downloads it.
- [ ] **7 placeholder photos:** Hawar Islands, the museum, Amwaj, A'ali,
      Riffa, F1 Bahrain GP, National Day. Some placeholders use
      blue/teal/purple gradients, which break the palette.
- [ ] **Google sign-in.** Set up in Google Cloud and Supabase, and add the
      Vercel URL to Supabase's redirect URLs.
- [ ] **Terms of Service and Privacy Policy.** Sign-up makes people agree to
      documents that don't exist. Write short real ones, or remove the
      checkbox.
- [x] **Brand name.** Nav and Login logos say "Mahara" (15 Dec).
- [ ] **Stock phrase.** "Discover the beauty of Bahrain" is in `index.html`
      and the PWA manifest (`vite.config.js`). Banned by DESIGN_RULES §7.
- [ ] **Dead links** (`href="#"`): "Discover More" (Destinations), "View" and
      "Open Delivery Apps" (Food), "Details" (Events). Remove each one or
      point it somewhere real. The footer's "Saved Places" and "My
      Itineraries" go to Profile now (19 Dec, with item 5).
- [ ] **No 404 page.** An unknown URL shows an empty page between nav and
      footer.
- [ ] **Rate limiting.** Run the 429 test. The export showed the setup is
      right: the edge functions call `check_rate_limit` as `service_role`,
      and visitors can't call it usefully.
- [x] **Back up the live SQL.** Snapshot taken 15 Dec 2026 in
      `supabase/sql/0000-00-00_live-schema-snapshot.sql`.
- [x] **Run `2026-12-15_tighten-local-businesses-grants.sql`** (done 15 Dec).
- [x] **Vercel environment variables** (15 Dec). `VITE_SUPABASE_URL` and
      `VITE_SUPABASE_ANON_KEY` are set as Config for all environments.
      Without them a build shows a blank cream page ("supabaseUrl is
      required." in the console).

## 4. Design polish (after the roadmap is further along)

Full detail in `DESIGN_UPSCALE_PLAN.md`:

- Phase 1: use the shared components on Profile, Login, Pearling Path,
  Stories, Nav, InstallPrompt and the card links.
- Phase 2: design-rule violations (hard-coded colours, 6px corners, gold
  text on cream, off-palette colours, character icons, narrow columns).
- Phase 4: React Router links plus scroll-to-top, keyboard focus, 44px tap
  targets, reduced motion everywhere, mobile menu, 375px width.

## 5. Parked (decided, not forgotten)

- **Saved trips stay in sync.** Replanning a saved trip uses the form's
  current preferences instead of the trip's own, and changes made after
  saving are never written back. One feature, not on the build order yet.
  Access needs (item 6) are already kept with the trip; the other
  preferences aren't.
- **ElevenLabs voice** for the Pearling Path audio guide (browser
  text-to-speech for now).
- **Automatic replanning** when the weather or schedule drifts (manual
  Replan button for now).
- **AI chatbot** (Nihal's plan: build and train it in Google Colab, with
  an ablation study). Its tables already exist in the live database:
  `chat_logs`, `knowledge_base` (pgvector, 1536-dimension embeddings) and
  the `match_documents` function. Nothing in the app uses them yet. When
  it's built: `authenticated` has no INSERT/SELECT grant on `chat_logs`
  and `anon` has no SELECT on `knowledge_base`, so browser calls will fail
  with "permission denied" until grants match the policies. Not on the
  build order: add it there before starting, and decide where it goes
  relative to items 1–8.
- **Engineering:** the only automated tests are for the shared edge-function
  code (`deno test --allow-env supabase/functions/_shared/`); the JS bundle
  is 635 kB with no code splitting.
- **Unchecked prompt fields** (found 19 Dec). The three edge functions copy
  `budget`, `interests`, `pace` and `familyType` from the request straight
  into the Gemini prompt, so anyone calling the function directly can put
  their own instructions there. Only `accessNeeds` is allowlisted. Small fix:
  allowlist the rest the same way. Not on the build order yet.

## 6. Not on the roadmap: decide before anyone builds these

Each of these looks small and isn't. If a request touches one, stop and
ask whether it is being added to this file first.

- **Nav search button and "EN" language pill.** Both are decoration today.
  Search needs an index of every page. Arabic means translating every page
  and a right-to-left layout.
- **Detail pages** behind the dead links above (a page per destination,
  restaurant and event).
- **Stories page.** It's "Coming soon", yet the nav ("Stories & Guides"),
  the footer and Home's story cards all link to it.
