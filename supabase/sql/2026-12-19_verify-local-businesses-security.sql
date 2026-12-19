-- 2026-12-19_verify-local-businesses-security.sql
--
-- What it does: proves, on the live database, that visitors can only READ
-- the verified, active rows of local_businesses. Roadmap item 1 asks for this.
-- It runs four checks for each visitor role: anon (logged out) and
-- authenticated (logged in). The result is one table of 8 rows, each PASS
-- or FAIL.
--
-- It changes nothing. The DO block below adds two test rows, tries to read,
-- add, change and delete as a visitor, then removes the test rows. A DO
-- block is one statement, so if anything goes wrong in it, all of it is
-- undone. Other users never see the test rows.
--
-- Run it in the Supabase SQL Editor: paste all of it and click Run.
-- Every row should say PASS. If one says FAIL, send a screenshot.

drop table if exists pg_temp.security_checks;
create temp table security_checks (
  step int,
  visitor text,
  check_name text,
  result text,
  detail text
);

do $$
declare
  visitor_role text;
  expected int;
  seen int;
  hidden_seen int;
  affected int;
  outcome text;
begin
  -- Two test rows: one a visitor should see, one they should not.
  insert into public.local_businesses (name, category, area, story, verified, active)
  values
    ('__security_test_visible__', 'food', 'Test', 'Temporary row for the security check.', true, true),
    ('__security_test_hidden__', 'food', 'Test', 'Temporary row for the security check.', false, true);

  -- What a visitor should see: every verified, active row (test rows left out).
  select count(*) into expected
  from public.local_businesses
  where verified and active and name not like '\_\_security\_test%';

  foreach visitor_role in array array['anon', 'authenticated'] loop
    -- Put the visible test row back if the previous visitor managed to
    -- delete it, so each visitor is tested against the same rows.
    insert into public.local_businesses (name, category, area, story, verified, active)
    select '__security_test_visible__', 'food', 'Test', 'Temporary row for the security check.', true, true
    where not exists (
      select 1 from public.local_businesses where name = '__security_test_visible__'
    );

    execute format('set local role %I', visitor_role);

    -- 1. Reads every verified, active business.
    select count(*) into seen
    from public.local_businesses
    where name not like '\_\_security\_test%';

    -- 2. Can't see an unverified one.
    select count(*) into hidden_seen
    from public.local_businesses
    where name = '__security_test_hidden__';

    reset role;
    insert into security_checks values
      (1, visitor_role, 'Sees every verified, active business',
       case when seen = expected then 'PASS' else 'FAIL' end,
       seen || ' of ' || expected || ' visible'),
      (2, visitor_role, 'Cannot see an unverified business',
       case when hidden_seen = 0 then 'PASS' else 'FAIL' end,
       case when hidden_seen = 0 then 'hidden' else 'VISIBLE' end);

    -- 3. Can't add a business.
    execute format('set local role %I', visitor_role);
    begin
      insert into public.local_businesses (name, category, area, story)
      values ('__security_test_insert__', 'food', 'Test', 'Should never be saved.');
      outcome := 'FAIL';
    exception when others then
      outcome := 'PASS: ' || sqlerrm;
    end;
    reset role;
    insert into security_checks values
      (3, visitor_role, 'Cannot add a business',
       split_part(outcome, ':', 1),
       case when outcome = 'FAIL' then 'insert was allowed'
            else substr(outcome, 7) end);

    -- 4. Can't change or delete a business (aimed only at the visible test row).
    execute format('set local role %I', visitor_role);
    begin
      update public.local_businesses
      set story = 'changed by a visitor'
      where name = '__security_test_visible__';
      get diagnostics affected = row_count;
      outcome := case when affected = 0 then 'PASS: update changed 0 rows'
                      else 'FAIL' end;
    exception when others then
      outcome := 'PASS: ' || sqlerrm;
    end;
    if outcome <> 'FAIL' then
      begin
        delete from public.local_businesses
        where name = '__security_test_visible__';
        get diagnostics affected = row_count;
        outcome := case when affected = 0 then outcome || '; delete removed 0 rows'
                        else 'FAIL' end;
      exception when others then
        outcome := outcome || '; delete: ' || sqlerrm;
      end;
    end if;
    reset role;
    insert into security_checks values
      (4, visitor_role, 'Cannot change or delete a business',
       split_part(outcome, ':', 1),
       case when outcome = 'FAIL' then 'a change or delete went through'
            else substr(outcome, 7) end);
  end loop;

  -- Remove every test row, whatever happened above.
  delete from public.local_businesses where name like '\_\_security\_test%';
end $$;

select visitor, step, check_name, result, detail
from security_checks
order by visitor, step;
