-- 2026-12-19_create-explored-places.sql
--
-- What it does: creates explored_places, the "Explore Bahrain" checklist
-- (roadmap item 3). One row per place a logged-in user has ticked off.
-- place_id is an id from src/data/places.js, such as 'fort' or 'souq'.
--
-- Security:
-- - RLS on. A logged-in user can read, add and remove only their own rows.
--   Nobody can change a row (there is nothing to change), and visitors who
--   aren't logged in (anon) get nothing at all.
-- - "Automatically expose new tables" is on in this project, so a new table
--   gets every privilege for anon and authenticated. The revoke below takes
--   them all away, and the grant gives back only what the app uses.
-- - A user's rows are deleted with their account (on delete cascade), the
--   same as saved_itineraries. Roadmap item 8 relies on that.
--
-- Run it once in the Supabase SQL Editor: paste all of it and click Run.
-- If it has already run, a second run stops at "already exists" and changes
-- nothing, because everything is inside one transaction.
-- Then run 2026-12-19_verify-explored-places-security.sql.

begin;

create table public.explored_places (
  user_id uuid not null references auth.users (id) on delete cascade,
  place_id text not null check (place_id ~ '^[a-z0-9-]{1,40}$'),
  created_at timestamptz not null default now(),
  primary key (user_id, place_id)
);

alter table public.explored_places enable row level security;

create policy "Users can view their own explored places"
  on public.explored_places for select to authenticated
  using ((select auth.uid()) = user_id);

create policy "Users can add their own explored places"
  on public.explored_places for insert to authenticated
  with check ((select auth.uid()) = user_id);

create policy "Users can remove their own explored places"
  on public.explored_places for delete to authenticated
  using ((select auth.uid()) = user_id);

revoke all on table public.explored_places from anon, authenticated;
grant select, insert, delete on table public.explored_places to authenticated;

commit;
