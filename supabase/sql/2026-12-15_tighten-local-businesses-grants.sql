-- local_businesses: visitors may only READ, and RLS limits that to rows
-- that are verified and active.
--
-- The 15 Dec 2026 export showed anon and authenticated also hold INSERT,
-- UPDATE, DELETE and TRUNCATE on this table (most likely the "auto-expose"
-- default granting everything when the table was created). RLS blocks
-- writes today only because no write policy exists, so the table is one
-- wrong policy away from being editable by anyone. Take the extra
-- privileges away and leave only SELECT.
--
-- service_role keeps its privileges: edge functions and admin work use it.
-- Safe to run more than once.

revoke all on table public.local_businesses from anon, authenticated;
grant select on table public.local_businesses to anon, authenticated;
