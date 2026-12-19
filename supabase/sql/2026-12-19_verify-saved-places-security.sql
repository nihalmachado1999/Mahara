-- 2026-12-19_verify-saved-places-security.sql
--
-- What it does: proves, on the live database, that saved places are
-- private. It acts as a real logged-in user (user A, the oldest account)
-- and as a visitor who isn't logged in (anon), and checks:
--   1. A can save a place for themselves.
--   2. A can't see anyone else's saved places.
--   3. A can't save a place for someone else.
--   4. A can't remove someone else's saved place.
--   5. A can remove their own saved place.
--   6. A visitor can't read saved places.
--   7. A visitor can't save a place.
-- Checks 2 and 4 need a second account (user B). With only one account
-- they say SKIPPED; make a second account and run this again.
--
-- A "can't" check passes only when the database refuses with a permission
-- or row-security error. Any other error (a typo, a missing column) is a
-- FAIL, so a broken check can't pass by accident.
--
-- It changes nothing. Test rows use the place id 'zz-security-test', which
-- no real place has, and are removed at the end. The DO block is one
-- statement, so if anything in it fails, all of it is undone.
--
-- Run it in the Supabase SQL Editor after 2026-12-19_create-saved-places.sql.
-- Every row should say PASS (or SKIPPED for 2 and 4 with one account).

drop table if exists pg_temp.security_checks;
create temp table security_checks (step int, check_name text, result text, detail text);

do $$
declare
  user_a uuid;
  user_b uuid;
  stranger uuid;
  n int;
  outcome text;
begin
  select id into user_a from auth.users order by created_at limit 1;
  select id into user_b from auth.users where id <> user_a order by created_at limit 1;
  if user_a is null then
    raise exception 'There are no accounts yet. Sign up once, then run this again.';
  end if;
  -- Someone who isn't user A: user B if there is one, otherwise a made-up id.
  stranger := coalesce(user_b, gen_random_uuid());

  -- User B's saved place, added as the database owner, so A has something
  -- to try to see and remove.
  if user_b is not null then
    insert into public.saved_places (user_id, place_id) values (user_b, 'zz-security-test');
  end if;

  -- From here, act as user A, logged in.
  perform set_config('request.jwt.claims',
    json_build_object('sub', user_a, 'role', 'authenticated')::text, true);

  -- 1
  set local role authenticated;
  begin
    insert into public.saved_places (user_id, place_id) values (user_a, 'zz-security-test');
    outcome := 'PASS|saved';
  exception when others then
    outcome := 'FAIL|' || sqlerrm;
  end;
  reset role;
  insert into security_checks values (1, 'Can save a place for yourself',
    split_part(outcome, '|', 1), split_part(outcome, '|', 2));

  -- 2
  set local role authenticated;
  begin
    select count(*) into n from public.saved_places where user_id <> user_a;
    outcome := case when n = 0 then 'PASS|0 rows visible' else 'FAIL|' || n || ' other people''s rows visible' end;
  exception when others then
    outcome := 'FAIL|' || sqlerrm;
  end;
  reset role;
  insert into security_checks values (2, 'Cannot see anyone else''s saved places',
    case when user_b is null then 'SKIPPED' else split_part(outcome, '|', 1) end,
    case when user_b is null then 'needs a second account' else split_part(outcome, '|', 2) end);

  -- 3
  set local role authenticated;
  begin
    insert into public.saved_places (user_id, place_id) values (stranger, 'zz-security-test-2');
    outcome := 'FAIL|the insert went through';
  exception when others then
    outcome := case when sqlerrm ilike '%row-level security%' or sqlerrm ilike '%permission denied%'
      then 'PASS|' else 'FAIL|' end || sqlerrm;
  end;
  reset role;
  insert into security_checks values (3, 'Cannot save a place for someone else',
    split_part(outcome, '|', 1), split_part(outcome, '|', 2));

  -- 4 (row security hides B's row, so the delete quietly removes nothing)
  set local role authenticated;
  begin
    delete from public.saved_places where user_id = stranger and place_id = 'zz-security-test';
    get diagnostics n = row_count;
    outcome := case when n = 0 then 'PASS|removed 0 rows' else 'FAIL|removed ' || n || ' rows' end;
  exception when others then
    outcome := case when sqlerrm ilike '%row-level security%' or sqlerrm ilike '%permission denied%'
      then 'PASS|' else 'FAIL|' end || sqlerrm;
  end;
  reset role;
  if user_b is not null then
    select count(*) into n from public.saved_places where user_id = user_b and place_id = 'zz-security-test';
    if n = 0 then
      outcome := 'FAIL|user B''s row is gone';
    end if;
  end if;
  insert into security_checks values (4, 'Cannot remove someone else''s saved place',
    case when user_b is null then 'SKIPPED' else split_part(outcome, '|', 1) end,
    case when user_b is null then 'needs a second account' else split_part(outcome, '|', 2) end);

  -- 5
  set local role authenticated;
  begin
    delete from public.saved_places where user_id = user_a and place_id = 'zz-security-test';
    get diagnostics n = row_count;
    outcome := case when n = 1 then 'PASS|removed 1 row' else 'FAIL|removed ' || n || ' rows' end;
  exception when others then
    outcome := 'FAIL|' || sqlerrm;
  end;
  reset role;
  insert into security_checks values (5, 'Can remove your own saved place',
    split_part(outcome, '|', 1), split_part(outcome, '|', 2));

  -- From here, act as a visitor who isn't logged in.
  perform set_config('request.jwt.claims', json_build_object('role', 'anon')::text, true);

  -- 6
  set local role anon;
  begin
    select count(*) into n from public.saved_places;
    outcome := 'FAIL|could read ' || n || ' rows';
  exception when others then
    outcome := case when sqlerrm ilike '%permission denied%' then 'PASS|' else 'FAIL|' end || sqlerrm;
  end;
  reset role;
  insert into security_checks values (6, 'Visitor cannot read saved places',
    split_part(outcome, '|', 1), split_part(outcome, '|', 2));

  -- 7
  set local role anon;
  begin
    insert into public.saved_places (user_id, place_id) values (user_a, 'zz-security-test-3');
    outcome := 'FAIL|the insert went through';
  exception when others then
    outcome := case when sqlerrm ilike '%row-level security%' or sqlerrm ilike '%permission denied%'
      then 'PASS|' else 'FAIL|' end || sqlerrm;
  end;
  reset role;
  insert into security_checks values (7, 'Visitor cannot save a place',
    split_part(outcome, '|', 1), split_part(outcome, '|', 2));

  -- Remove every test row, whatever happened above.
  delete from public.saved_places where place_id like 'zz-security-test%';
end $$;

select step, check_name, result, detail from security_checks order by step;
