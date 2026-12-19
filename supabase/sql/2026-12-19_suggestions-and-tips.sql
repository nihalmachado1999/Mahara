-- 2026-12-19_suggestions-and-tips.sql
--
-- What it does (roadmap item 4, "Suggest a business + local tips"):
--   1. local_businesses gets suggested_by_local, the public "Suggested by a
--      local" credit. Nihal sets it when he adds a business a resident
--      suggested. No names are shown, ever.
--   2. business_suggestions: residents suggest a business. Private: each
--      user sees only their own, and only Nihal (in the dashboard) can mark
--      one 'added' or 'declined'.
--   3. business_tips: short tips on spotlight businesses. A tip shows under
--      the planner stop only after Nihal ticks approved. Visitors can read
--      approved tips but not the user_id column. Logged-in users can see
--      user_id (a random id, not a name or email; nobody can look it up),
--      because the app needs it to list a user's own tips on Profile.
--
-- Security:
-- - RLS on both new tables. Users can add rows only as themselves, can't
--   change or delete anything, and can't set a status, a business link or
--   approved: those columns aren't in their INSERT grant at all.
-- - At most 10 suggestions and 10 tips waiting for review per user, so one
--   account can't flood the review queue. A policy can't count rows of its
--   own table (Postgres stops it as "infinite recursion"), so two small
--   triggers do the counting. Their functions live in a `private` schema,
--   which the API doesn't expose, and run as the owner so they can count.
-- - "Automatically expose new tables" is on, so each new table gets
--   revoke all, then only the grants the app needs.
-- - Rows are deleted with the account (on delete cascade). Item 8 relies on
--   that. A suggestion keeps working if its business is removed
--   (on delete set null); a tip goes with its business (cascade).
--
-- Run it once in the Supabase SQL Editor: paste all of it and click Run.
-- A second run stops at "already exists" and changes nothing.
-- Then run 2026-12-19_verify-suggestions-and-tips-security.sql.
-- How to review suggestions and tips: supabase/sql/README.md.

begin;

-- 1. The credit ------------------------------------------------------------
alter table public.local_businesses
  add column suggested_by_local boolean not null default false;

-- 2. Suggestions -----------------------------------------------------------
create table public.business_suggestions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  name text not null check (char_length(btrim(name)) between 2 and 120),
  area text not null check (char_length(btrim(area)) between 2 and 80),
  category text not null check (category in ('food', 'shopping', 'craft', 'experience')),
  why text not null check (char_length(btrim(why)) between 10 and 500),
  status text not null default 'pending' check (status in ('pending', 'added', 'declined')),
  business_id uuid references public.local_businesses (id) on delete set null,
  created_at timestamptz not null default now()
);
create index business_suggestions_user_id_idx on public.business_suggestions (user_id);

alter table public.business_suggestions enable row level security;

create policy "Users can view their own suggestions"
  on public.business_suggestions for select to authenticated
  using ((select auth.uid()) = user_id);

create policy "Users can add their own suggestions"
  on public.business_suggestions for insert to authenticated
  with check (
    (select auth.uid()) = user_id
    and status = 'pending'
    and business_id is null
  );

revoke all on table public.business_suggestions from anon, authenticated;
grant select on table public.business_suggestions to authenticated;
grant insert (user_id, name, area, category, why) on table public.business_suggestions to authenticated;

-- 3. Tips ------------------------------------------------------------------
create table public.business_tips (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.local_businesses (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  tip text not null check (char_length(btrim(tip)) between 10 and 280),
  approved boolean not null default false,
  created_at timestamptz not null default now()
);
create index business_tips_business_id_idx on public.business_tips (business_id) where approved;
create index business_tips_user_id_idx on public.business_tips (user_id);

alter table public.business_tips enable row level security;

create policy "Anyone can read approved tips on live businesses"
  on public.business_tips for select to anon, authenticated
  using (
    approved
    and exists (
      select 1 from public.local_businesses b
      where b.id = business_id and b.verified and b.active
    )
  );

create policy "Users can view their own tips"
  on public.business_tips for select to authenticated
  using ((select auth.uid()) = user_id);

create policy "Users can add tips to live businesses"
  on public.business_tips for insert to authenticated
  with check (
    (select auth.uid()) = user_id
    and approved = false
    and exists (
      select 1 from public.local_businesses b
      where b.id = business_id and b.verified and b.active
    )
  );

revoke all on table public.business_tips from anon, authenticated;
-- Visitors get every column except user_id. Logged-in users get user_id too,
-- to filter their own tips (a filter needs read access to its column).
grant select (id, business_id, tip, approved, created_at) on table public.business_tips to anon;
grant select on table public.business_tips to authenticated;
grant insert (business_id, user_id, tip) on table public.business_tips to authenticated;

-- 4. The waiting limits ------------------------------------------------------
-- `private` isn't one of the schemas the API exposes, so nobody can call
-- these functions directly. Triggers fire them without needing EXECUTE.
create schema if not exists private;
revoke all on schema private from public;

create function private.limit_waiting_suggestions()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  -- Only limit users adding for themselves. Rows Nihal adds in the SQL
  -- Editor have no logged-in user, and a row for someone else is refused
  -- by RLS anyway (this check doesn't reveal anything about them).
  if new.user_id is distinct from (select auth.uid()) then
    return new;
  end if;
  if (
    select count(*) from public.business_suggestions s
    where s.user_id = new.user_id and s.status = 'pending'
  ) >= 10 then
    raise exception 'You already have 10 suggestions waiting for review.';
  end if;
  return new;
end;
$$;

create function private.limit_waiting_tips()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.user_id is distinct from (select auth.uid()) then
    return new;
  end if;
  if (
    select count(*) from public.business_tips t
    where t.user_id = new.user_id and not t.approved
  ) >= 10 then
    raise exception 'You already have 10 tips waiting for review.';
  end if;
  return new;
end;
$$;

revoke all on function private.limit_waiting_suggestions() from public, anon, authenticated;
revoke all on function private.limit_waiting_tips() from public, anon, authenticated;

create trigger limit_waiting_suggestions
  before insert on public.business_suggestions
  for each row execute function private.limit_waiting_suggestions();

create trigger limit_waiting_tips
  before insert on public.business_tips
  for each row execute function private.limit_waiting_tips();

commit;
