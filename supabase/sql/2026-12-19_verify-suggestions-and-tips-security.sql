-- 2026-12-19_verify-suggestions-and-tips-security.sql
--
-- What it does: proves, on the live database, that suggestions and tips
-- (roadmap item 4) are locked down. It acts as a real logged-in user
-- (user A, the oldest account) and as a visitor who isn't logged in, and
-- runs 18 checks. Checks 3 and 14 need a second account (user B); with
-- only one account they say SKIPPED.
--
-- It changes nothing. It adds two test businesses (one live, one not),
-- test suggestions and test tips, all marked zz-security-test or
-- __security_test, and removes them at the end. The DO block is one
-- statement, so if anything in it fails, all of it is undone.
--
-- Run it in the Supabase SQL Editor after 2026-12-19_suggestions-and-tips.sql.
-- Every row should say PASS (or SKIPPED for 3 and 14 with one account).

drop table if exists pg_temp.security_checks;
create temp table security_checks (step int, check_name text, result text, detail text);

-- Runs one statement as a role and says what happened:
-- 'ok:<rows>' or 'error:<message>'. For a SELECT, rows = rows visible.
create or replace function pg_temp.attempt(as_role text, claims text, stmt text)
returns text language plpgsql as $$
declare n bigint;
begin
  perform set_config('request.jwt.claims', claims, true);
  execute format('set local role %I', as_role);
  begin
    execute stmt;
    get diagnostics n = row_count;
    reset role;
    return 'ok:' || n;
  exception when others then
    reset role;
    return 'error:' || sqlerrm;
  end;
end $$;

-- True only for the refusals we expect: missing privileges, row security,
-- or the waiting limit. Any other error (a broken policy, a typo) is a FAIL.
create or replace function pg_temp.denied(r text)
returns boolean language sql as $$
  select r like 'error:%' and (
    r ilike '%permission denied%'
    or r ilike '%row-level security%'
    or r ilike '%waiting for review%'
  )
$$;

do $$
declare
  a uuid;
  b uuid;
  live_biz uuid;
  hidden_biz uuid;
  ca text;
  anon_claims text := json_build_object('role', 'anon')::text;
  r text;
  r2 text;
  n int;
  i int;
begin
  select id into a from auth.users order by created_at limit 1;
  select id into b from auth.users where id <> a order by created_at limit 1;
  if a is null then
    raise exception 'There are no accounts yet. Sign up once, then run this again.';
  end if;
  ca := json_build_object('sub', a, 'role', 'authenticated')::text;

  -- Test data, added as the database owner.
  insert into public.local_businesses (name, category, area, story, verified, active)
  values ('__security_test_live__', 'food', 'Test', 'Temporary row for the security check.', true, true)
  returning id into live_biz;
  insert into public.local_businesses (name, category, area, story, verified, active)
  values ('__security_test_hidden__', 'food', 'Test', 'Temporary row for the security check.', false, true)
  returning id into hidden_biz;
  insert into public.business_tips (business_id, user_id, tip, approved) values
    (live_biz, a, 'zz-security-test approved tip', true),
    (live_biz, a, 'zz-security-test waiting tip by A', false);
  if b is not null then
    insert into public.business_tips (business_id, user_id, tip, approved)
    values (live_biz, b, 'zz-security-test waiting tip by B', false);
    insert into public.business_suggestions (user_id, name, area, category, why)
    values (b, 'zz-security-test by B', 'Test', 'food', 'zz-security-test reason');
  end if;

  -- SUGGESTIONS ---------------------------------------------------------
  r := pg_temp.attempt('authenticated', ca, format(
    'insert into public.business_suggestions (user_id, name, area, category, why) values (%L, %L, %L, %L, %L)',
    a, 'zz-security-test by A', 'Test', 'food', 'zz-security-test reason'));
  insert into security_checks values (1, 'Can suggest a business',
    case when r = 'ok:1' then 'PASS' else 'FAIL' end, r);

  r := pg_temp.attempt('authenticated', ca, format(
    'insert into public.business_suggestions (user_id, name, area, category, why, status) values (%L, %L, %L, %L, %L, %L)',
    a, 'zz-security-test added', 'Test', 'food', 'zz-security-test reason', 'added'));
  insert into security_checks values (2, 'Cannot mark own suggestion as added',
    case when pg_temp.denied(r) then 'PASS' else 'FAIL' end, r);

  r := pg_temp.attempt('authenticated', ca, format(
    'select 1 from public.business_suggestions where user_id <> %L', a));
  insert into security_checks values (3, 'Cannot see other people''s suggestions',
    case when b is null then 'SKIPPED' when r = 'ok:0' then 'PASS' else 'FAIL' end,
    case when b is null then 'needs a second account' else r end);

  r := pg_temp.attempt('authenticated', ca, format(
    'update public.business_suggestions set status = %L where user_id = %L', 'added', a));
  insert into security_checks values (4, 'Cannot change a suggestion',
    case when pg_temp.denied(r) or r = 'ok:0' then 'PASS' else 'FAIL' end, r);

  r := pg_temp.attempt('authenticated', ca, format(
    'delete from public.business_suggestions where user_id = %L', a));
  insert into security_checks values (5, 'Cannot delete a suggestion',
    case when pg_temp.denied(r) or r = 'ok:0' then 'PASS' else 'FAIL' end, r);

  for i in 1..12 loop
    perform pg_temp.attempt('authenticated', ca, format(
      'insert into public.business_suggestions (user_id, name, area, category, why) values (%L, %L, %L, %L, %L)',
      a, 'zz-security-test flood ' || i, 'Test', 'food', 'zz-security-test reason'));
  end loop;
  select count(*) into n from public.business_suggestions where user_id = a and status = 'pending';
  insert into security_checks values (6, 'At most 10 suggestions waiting per user',
    case when n = 10 then 'PASS' else 'FAIL' end, n || ' waiting after trying 13');

  r := pg_temp.attempt('anon', anon_claims, 'select 1 from public.business_suggestions');
  r2 := pg_temp.attempt('anon', anon_claims, format(
    'insert into public.business_suggestions (user_id, name, area, category, why) values (%L, %L, %L, %L, %L)',
    a, 'zz-security-test anon', 'Test', 'food', 'zz-security-test reason'));
  insert into security_checks values (7, 'Visitors cannot read or add suggestions',
    case when pg_temp.denied(r) and pg_temp.denied(r2) then 'PASS' else 'FAIL' end, r || ' / ' || r2);

  -- TIPS ----------------------------------------------------------------
  r := pg_temp.attempt('anon', anon_claims,
    'select tip from public.business_tips where tip = ''zz-security-test approved tip''');
  insert into security_checks values (8, 'Visitors can read approved tips',
    case when r = 'ok:1' then 'PASS' else 'FAIL' end, r);

  r := pg_temp.attempt('anon', anon_claims,
    'select tip from public.business_tips where not approved');
  insert into security_checks values (9, 'Visitors cannot read waiting tips',
    case when r = 'ok:0' then 'PASS' else 'FAIL' end, r);

  r := pg_temp.attempt('anon', anon_claims, 'select user_id from public.business_tips');
  insert into security_checks values (10, 'Visitors cannot see who wrote a tip',
    case when pg_temp.denied(r) then 'PASS' else 'FAIL' end, r);

  r := pg_temp.attempt('authenticated', ca, format(
    'insert into public.business_tips (business_id, user_id, tip) values (%L, %L, %L)',
    live_biz, a, 'zz-security-test new tip by A'));
  insert into security_checks values (11, 'Can add a tip to a live business',
    case when r = 'ok:1' then 'PASS' else 'FAIL' end, r);

  r := pg_temp.attempt('authenticated', ca, format(
    'insert into public.business_tips (business_id, user_id, tip, approved) values (%L, %L, %L, true)',
    live_biz, a, 'zz-security-test self-approved'));
  insert into security_checks values (12, 'Cannot add an already-approved tip',
    case when pg_temp.denied(r) then 'PASS' else 'FAIL' end, r);

  r := pg_temp.attempt('authenticated', ca, format(
    'insert into public.business_tips (business_id, user_id, tip) values (%L, %L, %L)',
    hidden_biz, a, 'zz-security-test on hidden business'));
  insert into security_checks values (13, 'Cannot tip an unverified business',
    case when pg_temp.denied(r) then 'PASS' else 'FAIL' end, r);

  r := pg_temp.attempt('authenticated', ca, format(
    'select 1 from public.business_tips where not approved and user_id <> %L', a));
  insert into security_checks values (14, 'Cannot see other people''s waiting tips',
    case when b is null then 'SKIPPED' when r = 'ok:0' then 'PASS' else 'FAIL' end,
    case when b is null then 'needs a second account' else r end);

  r := pg_temp.attempt('authenticated', ca, format(
    'update public.business_tips set approved = true where user_id = %L', a));
  r2 := pg_temp.attempt('authenticated', ca, format(
    'delete from public.business_tips where user_id = %L', a));
  insert into security_checks values (15, 'Cannot approve or delete a tip',
    case when (pg_temp.denied(r) or r = 'ok:0') and (pg_temp.denied(r2) or r2 = 'ok:0') then 'PASS' else 'FAIL' end,
    r || ' / ' || r2);

  for i in 1..12 loop
    perform pg_temp.attempt('authenticated', ca, format(
      'insert into public.business_tips (business_id, user_id, tip) values (%L, %L, %L)',
      live_biz, a, 'zz-security-test flood tip ' || i));
  end loop;
  select count(*) into n from public.business_tips where user_id = a and not approved;
  insert into security_checks values (16, 'At most 10 tips waiting per user',
    case when n = 10 then 'PASS' else 'FAIL' end, n || ' waiting after trying 14');

  r := pg_temp.attempt('anon', anon_claims, format(
    'insert into public.business_tips (business_id, user_id, tip) values (%L, %L, %L)',
    live_biz, a, 'zz-security-test anon tip'));
  insert into security_checks values (17, 'Visitors cannot add tips',
    case when pg_temp.denied(r) then 'PASS' else 'FAIL' end, r);

  -- CREDIT --------------------------------------------------------------
  r := pg_temp.attempt('anon', anon_claims, format(
    'select suggested_by_local from public.local_businesses where id = %L', live_biz));
  insert into security_checks values (18, 'Visitors can read the "Suggested by a local" credit',
    case when r = 'ok:1' then 'PASS' else 'FAIL' end, r);

  -- Remove every test row, whatever happened above.
  delete from public.business_tips where tip like 'zz-security-test%';
  delete from public.business_suggestions where name like 'zz-security-test%';
  delete from public.local_businesses where name like '\_\_security\_test%';
end $$;

select step, check_name, result, detail from security_checks order by step;
