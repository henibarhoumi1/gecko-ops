-- The few things of Supabase that the new app's database leans on, for the robots and the try-it mode only.
create role anon nologin; create role authenticated nologin; create role service_role nologin;
create schema auth; grant usage on schema auth to anon, authenticated, service_role;
create table auth.users (id uuid primary key);
create function auth.uid() returns uuid language sql stable as $$ select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid $$;
grant execute on function auth.uid() to anon, authenticated, service_role;
create table public.workspace_members (user_id uuid, role text);
create schema realtime;
create function realtime.send(payload jsonb, event text, topic text, private boolean default true) returns void language sql as $$
  select pg_notify('line', jsonb_build_object('topic', topic, 'n', payload->'n')::text) $$;
