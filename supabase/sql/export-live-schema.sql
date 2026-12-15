-- Mahara: print what is actually live in the public schema.
-- Read-only: it only reads Postgres' catalog and changes nothing.
-- Run it in the Supabase SQL Editor; it returns ONE cell. Copy that cell.
-- Covers: tables, columns, constraints, indexes, RLS on/off, policies,
-- grants to the API roles, function definitions and who can execute them.
-- Objects that belong to extensions are skipped.
with
tbl as (
  select c.oid, c.relname::text as name, c.relrowsecurity as rls
  from pg_class c
  where c.relnamespace = 'public'::regnamespace
    and c.relkind = 'r'
    and not exists (select 1 from pg_depend d where d.objid = c.oid and d.deptype = 'e')
),
fns as (
  select p.oid, p.proname::text as name
  from pg_proc p
  where p.pronamespace = 'public'::regnamespace
    and p.prokind = 'f'
    and not exists (select 1 from pg_depend d where d.objid = p.oid and d.deptype = 'e')
),
lines as (
  select t.name as obj, 1 as sec, 0 as pos,
         '-- TABLE public.' || t.name || '  (RLS ' || case when t.rls then 'ON' else 'OFF' end || ')' as line
  from tbl t

  union all
  select t.name, 2, a.attnum::int,
         '--   column ' || a.attname::text || ' ' || format_type(a.atttypid, a.atttypmod)
         || case when a.attnotnull then ' not null' else '' end
         || coalesce(' default ' || pg_get_expr(ad.adbin, ad.adrelid), '')
  from tbl t
  join pg_attribute a on a.attrelid = t.oid and a.attnum > 0 and not a.attisdropped
  left join pg_attrdef ad on ad.adrelid = a.attrelid and ad.adnum = a.attnum

  union all
  select t.name, 3, 0, '--   constraint ' || con.conname::text || ': ' || pg_get_constraintdef(con.oid)
  from tbl t
  join pg_constraint con on con.conrelid = t.oid

  union all
  select t.name, 4, 0, '--   index: ' || pg_get_indexdef(i.indexrelid)
  from tbl t
  join pg_index i on i.indrelid = t.oid

  union all
  select t.name, 5, 0,
         '--   policy "' || pol.policyname::text || '" for ' || pol.cmd
         || ' to ' || array_to_string(pol.roles, ', ')
         || coalesce(' using (' || pol.qual || ')', '')
         || coalesce(' with check (' || pol.with_check || ')', '')
  from tbl t
  join pg_policies pol on pol.schemaname = 'public' and pol.tablename = t.name

  union all
  select t.name, 6, 0,
         '--   grant ' || string_agg(g.privilege_type::text, ', ' order by g.privilege_type::text)
         || ' to ' || g.grantee::text
  from tbl t
  join information_schema.role_table_grants g
    on g.table_schema = 'public'
   and g.table_name::text = t.name
   and g.grantee::text in ('anon', 'authenticated', 'service_role')
  group by t.name, g.grantee::text

  union all
  select 'zz ' || f.name, 7, 0, pg_get_functiondef(f.oid) || ';'
  from fns f

  union all
  select 'zz ' || f.name, 8, 0, '-- execute on ' || f.name || ' granted to: '
         || coalesce(
              (select string_agg(case when acl.grantee = 0 then 'PUBLIC (everyone)' else acl.grantee::regrole::text end,
                                 ', ' order by 1)
               from pg_proc p2, aclexplode(coalesce(p2.proacl, acldefault('f', p2.proowner))) acl
               where p2.oid = f.oid and acl.privilege_type = 'EXECUTE'),
              'nobody')
  from fns f
)
select string_agg(line, E'\n' order by obj, sec, pos, line) as live_schema
from lines;
