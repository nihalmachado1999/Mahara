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

## What's live (snapshot)

`0000-00-00_live-schema-snapshot.sql` is what the live database looked
like on 15 Dec 2026: every table, column, policy, grant and function in
the public schema. The zeros sort it first and mark it as a snapshot, not
a change. To refresh it, run `export-live-schema.sql` again: open the
file, copy **its contents** (not its name) into the SQL Editor, press Run,
and paste the single cell it returns over the old snapshot.

## Rules for new tables in this project

"Automatically expose new tables" is **on** in this project. A new table
therefore gets every privilege for `anon` and `authenticated`, and RLS is
the only lock (that's how `local_businesses` ended up writable at the
grant level). For every new table:

```sql
alter table public.<table> enable row level security;
-- policies for exactly what each role may do, then:
revoke all on table public.<table> from anon, authenticated;
grant select on table public.<table> to anon, authenticated;  -- only what's needed
```

## About check_rate_limit

It can be executed by everyone, but that's harmless as things stand. It
runs with the caller's permissions (it is not `SECURITY DEFINER`), and
`anon` / `authenticated` can't read or write `rate_limits`, so a direct
call through the API fails with "permission denied". The edge functions
call it as `service_role`, which has the grants it needs.

If it is ever changed to `SECURITY DEFINER`, lock it down in the same
change:

```sql
revoke execute on function public.check_rate_limit(text, integer, integer)
  from public, anon, authenticated;
grant execute on function public.check_rate_limit(text, integer, integer)
  to service_role;
```
