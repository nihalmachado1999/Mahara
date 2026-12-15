# Mahara: instructions for Claude Code

Mahara (مَحَارَة, "oyster shell") is a Bahrain tourism PWA. I'm building it
solo while learning full stack, so explain what you do in plain words. I'm
polishing it for a pitch to the Rotary Society of Bahrain. There's no
deadline, so do things properly instead of fast.

Stack: React 19 + Vite + React Router 7, Supabase (auth, Postgres, Deno Edge
Functions), Gemini 3.6 Flash (only ever called from edge functions),
vite-plugin-pwa. Tailwind is installed, but new UI follows Home.jsx and
Destinations.jsx: BEM-style classes on the CSS variables in src/index.css,
not Tailwind utilities.

My machine: Windows + PowerShell, 8 GB RAM, no Docker. Write every shell
command for PowerShell. Never suggest `supabase start`, `supabase db pull`,
`supabase db dump` or anything else that needs Docker.

## Design rules and roadmap (these are law)

@DESIGN_RULES.md

@MAHARA_ROADMAP.md

DESIGN_RULES.md wins every design conflict. Build new UI from the shared
components in src/components/ui/ (Button, TextLink, EmptyState, PageHeader,
SectionHead, FormField/FieldGroup, Toast/useToast) instead of hand-rolling
them. Design phases still to do are in DESIGN_UPSCALE_PLAN.md (Phase 1
adoption, Phase 2, Phase 4). They wait until the roadmap is further along,
unless I say otherwise.

## How to work with me

- Before you change anything, tell me in 2–3 lines what you'll change and
  in which files.
- Push back on scope creep. If I ask for something that isn't on the
  roadmap, say so before you build it.
- Read the real file before you change it. Don't guess at Supabase, Gemini,
  React Router or browser APIs. Check the docs when something may have
  changed.
- Make one logical change per commit, and run `npm run build` before every
  commit. Never commit a broken build.
- `npm install` can rewrite package-lock.json. Unless I asked you to change
  dependencies, run `git checkout -- package-lock.json` before committing.
- Don't add npm dependencies without asking.
- Use a branch for anything bigger than a bug fix. When you run a git
  command, say what it does, because I'm learning git.
- When you finish, tell me exactly what to click in the browser to test
  it. I test against the real backend myself.

## Never

- Never call Gemini or any AI API from the browser. AI calls go through
  edge functions.
- Never commit .env or any key.
- Never invent businesses, people, reviews, prices or facts, in
  local_businesses or anywhere else. Leave a clearly marked TODO for me.
- Never deploy an edge function or run SQL on the live database. Give me
  the command or the SQL and I run it. I deploy with
  `supabase functions deploy <name> --use-api`.
- Don't change the logic of the protected planner code unless I name the
  change: handleSubmit, handleReplanDay, handleSwapActivity,
  recomputeItineraryTotal and toggleActivityDone in
  src/components/ItineraryPlanner.jsx, the save flow, every fetch call and
  payload, and all auth code. The full contract is in section 0 of
  DESIGN_UPSCALE_PLAN.md.

## Supabase gotchas (each of these has bitten me)

- Grants have bitten me both ways. With "auto-expose" off, a new table had
  no grants and failed silently with "permission denied for table". I
  switched auto-expose back on, so now a new table gets EVERY privilege for
  anon and authenticated, and RLS is the only lock. For every new table:
  RLS on, policies, then `revoke all ... from anon, authenticated` and
  grant back only what's needed (template in supabase/sql/README.md).
- What's actually live is in supabase/sql/0000-00-00_live-schema-snapshot.sql.
  Read it before writing SQL that touches an existing table.
- `check_rate_limit` fails open. If its grant breaks, nothing errors and
  rate limiting just stops working.
- The anon key is the `sb_publishable_` format, not a JWT. Every edge
  function needs its own `[functions.<name>]` block in supabase/config.toml
  with `verify_jwt = false`.
- Cost totals are recomputed on the server. Never trust the model's totals.
- Save every SQL change as a file in supabase/sql/ named
  `YYYY-MM-DD_what-it-does.sql`, and check its syntax before you hand it
  to me. I run it in the Supabase SQL Editor.

## Commands

- `npm run dev`: dev server. Needs .env with VITE_SUPABASE_URL and
  VITE_SUPABASE_ANON_KEY.
- `npm run build`: must pass before every commit.
- `npm run lint`: oxlint.

Known open bugs are listed in section 6 of DESIGN_UPSCALE_PLAN.md.
