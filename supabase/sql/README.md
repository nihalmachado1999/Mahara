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

## Reviewing suggestions and tips (roadmap item 4)

Residents' suggestions and tips stay hidden until you review them. Do this
in the SQL Editor; Table Editor works too for ticking `approved`.

**Waiting suggestions**

```sql
select id, name, area, category, why, created_at
from public.business_suggestions
where status = 'pending'
order by created_at;
```

A suggestion goes into the spotlight only if it passes the same four checks
as every other business (MAHARA_ROADMAP, "The core idea"). Record your
research in the Leads sheet first, then write the story yourself. To add it
and credit the resident in one go (fill in every `TODO`):

```sql
with added as (
  insert into public.local_businesses
    (name, category, area, address, story, why_visit, hours_note,
     verified, verified_at, suggested_by_local)
  values
    ('TODO name', 'food', 'TODO area', null, 'TODO story in your words',
     null, null, true, now(), true)
  returning id
)
update public.business_suggestions
set status = 'added', business_id = (select id from added)
where id = 'TODO suggestion id';
```

Not adding it: `update public.business_suggestions set status = 'declined' where id = 'TODO suggestion id';`

The resident sees the new status on their Profile. Nobody else ever sees
who suggested what: the public only sees "Suggested by a local".

**Waiting tips**

```sql
select t.id, b.name as business, t.tip, t.created_at
from public.business_tips t
join public.local_businesses b on b.id = t.business_id
where not t.approved
order by t.created_at;
```

Approve: `update public.business_tips set approved = true where id = 'TODO tip id';`
Reject: `delete from public.business_tips where id = 'TODO tip id';`

An approved tip shows under that business's stop in the planner straight
away. Each user can have at most 10 suggestions and 10 tips waiting at once.
