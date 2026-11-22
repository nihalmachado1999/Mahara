# supabase/sql

A record of every SQL change made to the live database, in the order it
was run. It is not `supabase/migrations/` on purpose: the Supabase CLI
treats that folder as changes still waiting to be applied, and everything
here has already been applied by hand in the SQL Editor.

## Rules

- One file per change, named `YYYY-MM-DD_what-it-does.sql` (the date you
  ran it), for example `2026-11-25_create-local-businesses.sql`.
- Save the file *before* you run it, commit it *after* it has run
  successfully.
- Every new table: RLS on, policies, and explicit GRANTs. Auto-expose is
  not something to rely on.
- Never edit a file after it has run. If something needs changing, write a
  new dated file.

## Backfilling what's already live

`saved_itineraries`, `rate_limits` and `check_rate_limit` were created
before this folder existed. To record them exactly as they are, not as
anyone remembers them:

1. Open `export-live-schema.sql`, copy all of it, and run it in the
   Supabase SQL Editor. It only reads the catalog, so it changes nothing.
2. It returns one cell. Copy the whole cell.
3. Save it as `0000-00-00_live-schema-snapshot.sql` in this folder
   (the zeros sort it first and mark it as a snapshot, not a change).

## Check this in the snapshot

Find the line `-- execute on check_rate_limit granted to: ...`.

If it lists `PUBLIC (everyone)`, `anon` or `authenticated`, anyone with
the publishable key (it ships in the JS bundle) can call the rate limiter
directly and mess with the counters. Only the edge functions need it, and
they use `service_role`. To lock it down, run this, then save it here as
`YYYY-MM-DD_lock-down-check-rate-limit.sql`:

```sql
revoke execute on function public.check_rate_limit(text, integer, integer)
  from public, anon, authenticated;
grant execute on function public.check_rate_limit(text, integer, integer)
  to service_role;
```

If your function's parameters differ from `(text, integer, integer)`, use
the types from the `CREATE OR REPLACE FUNCTION` line in the snapshot.
Afterwards, rerun the 429 test: requests 11 and 12 must still get 429.
