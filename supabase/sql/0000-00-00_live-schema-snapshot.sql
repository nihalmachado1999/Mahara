-- Live schema snapshot: public schema of Mahara's Supabase project.
-- Taken 15 Dec 2026 by running export-live-schema.sql in the SQL Editor.
-- A record of what exists, not a script to re-run: table lines are
-- comments; only the CREATE FUNCTION blocks are runnable SQL.
--
-- Notes from reading it (15 Dec 2026):
-- - local_businesses exists, with a read policy for verified + active rows.
--   anon/authenticated held every privilege on it; fixed by
--   2026-12-15_tighten-local-businesses-grants.sql.
-- - check_rate_limit is SECURITY INVOKER and anon/authenticated have no
--   SELECT/INSERT/UPDATE on rate_limits, so calling it through the API
--   fails. The edge functions call it as service_role, which has them.
-- - chat_logs, knowledge_base and match_documents are not used anywhere
--   in Mahara's code. Owner to confirm which project they belong to.
-- - rls_auto_enable is an event trigger that turns RLS on for new tables
--   in public. Event trigger functions can't be called through the API.

-- TABLE public.chat_logs  (RLS ON)
--   column id uuid not null default gen_random_uuid()
--   column user_id uuid not null
--   column created_at timestamp with time zone default now()
--   constraint chat_logs_pkey: PRIMARY KEY (id)
--   index: CREATE INDEX chat_logs_user_time_idx ON public.chat_logs USING btree (user_id, created_at DESC)
--   index: CREATE UNIQUE INDEX chat_logs_pkey ON public.chat_logs USING btree (id)
--   policy "Users can insert their own chat_logs" for INSERT to authenticated with check ((auth.uid() = user_id))
--   policy "Users can read their own chat_logs" for SELECT to authenticated using ((auth.uid() = user_id))
--   grant INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE to service_role
--   grant REFERENCES, TRIGGER, TRUNCATE to anon
--   grant REFERENCES, TRIGGER, TRUNCATE to authenticated
-- TABLE public.knowledge_base  (RLS ON)
--   column id uuid not null default gen_random_uuid()
--   column venue_id text not null
--   column venue_name text not null
--   column category text not null
--   column chunk_index integer not null
--   column content text not null
--   column source_url text
--   column last_verified date
--   column metadata jsonb default '{}'::jsonb
--   column embedding vector(1536) not null
--   column created_at timestamp with time zone default now()
--   constraint knowledge_base_pkey: PRIMARY KEY (id)
--   constraint knowledge_base_venue_id_chunk_index_key: UNIQUE (venue_id, chunk_index)
--   index: CREATE INDEX knowledge_base_category_idx ON public.knowledge_base USING btree (category)
--   index: CREATE INDEX knowledge_base_embedding_idx ON public.knowledge_base USING hnsw (embedding vector_cosine_ops)
--   index: CREATE INDEX knowledge_base_venue_idx ON public.knowledge_base USING btree (venue_id)
--   index: CREATE UNIQUE INDEX knowledge_base_pkey ON public.knowledge_base USING btree (id)
--   index: CREATE UNIQUE INDEX knowledge_base_venue_id_chunk_index_key ON public.knowledge_base USING btree (venue_id, chunk_index)
--   policy "Public can read knowledge_base" for SELECT to anon, authenticated using (true)
--   grant INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE to service_role
--   grant REFERENCES, TRIGGER, TRUNCATE to anon
--   grant REFERENCES, TRIGGER, TRUNCATE to authenticated
-- TABLE public.local_businesses  (RLS ON)
--   column id uuid not null default gen_random_uuid()
--   column name text not null
--   column category text not null
--   column area text not null
--   column address text
--   column latitude double precision
--   column longitude double precision
--   column story text not null
--   column why_visit text
--   column typical_spend_bd numeric
--   column hours_note text
--   column verified boolean not null default false
--   column verified_at timestamp with time zone
--   column active boolean not null default true
--   column created_at timestamp with time zone not null default now()
--   constraint local_businesses_category_check: CHECK ((category = ANY (ARRAY['food'::text, 'shopping'::text, 'craft'::text, 'experience'::text])))
--   constraint local_businesses_pkey: PRIMARY KEY (id)
--   index: CREATE UNIQUE INDEX local_businesses_pkey ON public.local_businesses USING btree (id)
--   policy "Anyone can read verified, active businesses" for SELECT to public using ((verified AND active))
--   grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE to anon
--   grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE to authenticated
--   grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE to service_role
-- TABLE public.rate_limits  (RLS ON)
--   column key text not null
--   column count integer not null default 1
--   column window_start timestamp with time zone not null default now()
--   constraint rate_limits_pkey: PRIMARY KEY (key)
--   index: CREATE UNIQUE INDEX rate_limits_pkey ON public.rate_limits USING btree (key)
--   grant INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE to service_role
--   grant REFERENCES, TRIGGER, TRUNCATE to anon
--   grant REFERENCES, TRIGGER, TRUNCATE to authenticated
-- TABLE public.saved_itineraries  (RLS ON)
--   column id uuid not null default gen_random_uuid()
--   column user_id uuid not null
--   column itinerary jsonb not null
--   column created_at timestamp with time zone not null default now()
--   constraint saved_itineraries_pkey: PRIMARY KEY (id)
--   constraint saved_itineraries_user_id_fkey: FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
--   index: CREATE UNIQUE INDEX saved_itineraries_pkey ON public.saved_itineraries USING btree (id)
--   policy "Users can delete their own itineraries" for DELETE to public using ((auth.uid() = user_id))
--   policy "Users can insert their own itineraries" for INSERT to public with check ((auth.uid() = user_id))
--   policy "Users can update their own itineraries" for UPDATE to public using ((auth.uid() = user_id))
--   policy "Users can view their own itineraries" for SELECT to public using ((auth.uid() = user_id))
--   grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE to authenticated
--   grant REFERENCES, TRIGGER, TRUNCATE to anon
--   grant REFERENCES, TRIGGER, TRUNCATE to service_role
CREATE OR REPLACE FUNCTION public.check_rate_limit(p_key text, p_limit integer, p_window_seconds integer)
 RETURNS boolean
 LANGUAGE plpgsql
AS $function$
declare
  v_count integer;
  v_window_start timestamptz;
begin
  select count, window_start into v_count, v_window_start
  from public.rate_limits
  where key = p_key
  for update;

  if not found then
    insert into public.rate_limits (key, count, window_start)
    values (p_key, 1, now());
    return true;
  end if;

  if now() - v_window_start > (p_window_seconds || ' seconds')::interval then
    update public.rate_limits
    set count = 1, window_start = now()
    where key = p_key;
    return true;
  end if;

  if v_count >= p_limit then
    return false;
  end if;

  update public.rate_limits
  set count = count + 1
  where key = p_key;
  return true;
end;
$function$
;
-- execute on check_rate_limit granted to: PUBLIC (everyone), postgres, service_role
CREATE OR REPLACE FUNCTION public.match_documents(query_embedding vector, match_threshold double precision DEFAULT 0.75, match_count integer DEFAULT 5)
 RETURNS TABLE(id uuid, venue_id text, venue_name text, category text, content text, similarity double precision)
 LANGUAGE sql
 STABLE
AS $function$
  select
    kb.id,
    kb.venue_id,
    kb.venue_name,
    kb.category,
    kb.content,
    1 - (kb.embedding <=> query_embedding) as similarity
  from knowledge_base kb
  where 1 - (kb.embedding <=> query_embedding) > match_threshold
  order by kb.embedding <=> query_embedding
  limit match_count;
$function$
;
-- execute on match_documents granted to: PUBLIC (everyone), postgres
CREATE OR REPLACE FUNCTION public.rls_auto_enable()
 RETURNS event_trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog'
AS $function$
DECLARE
  cmd record;
BEGIN
  FOR cmd IN
    SELECT *
    FROM pg_event_trigger_ddl_commands()
    WHERE command_tag IN ('CREATE TABLE', 'CREATE TABLE AS', 'SELECT INTO')
      AND object_type IN ('table','partitioned table')
  LOOP
     IF cmd.schema_name IS NOT NULL AND cmd.schema_name IN ('public') AND cmd.schema_name NOT IN ('pg_catalog','information_schema') AND cmd.schema_name NOT LIKE 'pg_toast%' AND cmd.schema_name NOT LIKE 'pg_temp%' THEN
      BEGIN
        EXECUTE format('alter table if exists %s enable row level security', cmd.object_identity);
        RAISE LOG 'rls_auto_enable: enabled RLS on %', cmd.object_identity;
      EXCEPTION
        WHEN OTHERS THEN
          RAISE LOG 'rls_auto_enable: failed to enable RLS on %', cmd.object_identity;
      END;
     ELSE
        RAISE LOG 'rls_auto_enable: skip % (either system schema or not in enforced list: %.)', cmd.object_identity, cmd.schema_name;
     END IF;
  END LOOP;
END;
$function$
;
-- execute on rls_auto_enable granted to: PUBLIC (everyone), postgres
