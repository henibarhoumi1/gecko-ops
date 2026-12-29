-- The few things of Supabase that the new app's database leans on, for the robots and the try-it mode only.
create role anon nologin; create role authenticated nologin; create role service_role nologin;
create schema auth; grant usage on schema auth to anon, authenticated, service_role;
create table auth.users (id uuid primary key);
create function auth.uid() returns uuid language sql stable as $$ select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid $$;
grant execute on function auth.uid() to anon, authenticated, service_role;
create table public.workspace_members (user_id uuid, role text, workspace_id uuid default '10000000-0000-4000-8000-000000000001');
-- The live app's tables, as far as a campaign is read out of them (g.bring). The real ones are tested in supabase/tests/next_bring.test.sql.
create table public.clients (workspace_id uuid, id text, brand text, removed_at timestamptz);
create table public.projects (workspace_id uuid, id text, client_id text, name text, status text default 'active', created_at timestamptz default now());
create table public.client_accounts (workspace_id uuid, client_id text, email text, display_name text default '', role text default 'owner', revoked_at timestamptz, created_at timestamptz default now());
create table public.client_portals (workspace_id uuid, client_id text, price numeric, deposit_status text default 'due', balance_status text default 'later');
create table public.production_options (id uuid, workspace_id uuid, client_id text, kind text, name text);
create table public.concepts (id uuid, workspace_id uuid, client_id text, project_id text, title text, body text default '', refs text default '', hook text default '', format text default 'reel', status text default 'draft', version int default 1, approved_at timestamptz, approved_by text, position int default 0, from_client boolean default false, author_name text default '', created_at timestamptz default now());
create table public.scripts (id uuid, workspace_id uuid, client_id text, project_id text, concept_id uuid, title text, seconds int default 30, goal text default '', hooks jsonb default '[]', beats jsonb default '[]', cta text default '', status text default 'draft', version int default 1, hook int, approved_at timestamptz, approved_by text, position int default 0, written_by text default 'gecko', author_name text default '', shoot jsonb default '{}', treatment jsonb default '{}', created_at timestamptz default now());
create table public.script_notes (script_id uuid, kind text default 'comment', line text, from_client boolean default true, author_name text, body text, version int default 1, created_at timestamptz default now());
create table public.concept_notes (concept_id uuid, kind text default 'comment', from_client boolean default true, author_name text, body text, version int default 1, created_at timestamptz default now());
create table public.shoot_days (id uuid default gen_random_uuid(), workspace_id uuid, client_id text, project_id text, day date, call_time time, place text default '', removed_at timestamptz);
create table public.shoot_day_reels (script_id uuid, status text default 'todo', note text default '', line_changes jsonb default '{}', removed_at timestamptz);
create table public.cuts (id uuid, workspace_id uuid, client_id text, project_id text, title text, position int default 0, status text default 'draft', version int default 0, approved_version int, approved_at timestamptz, approved_by text, final_link text, final_note text default '', delivered_at timestamptz);
create table public.cut_versions (cut_id uuid, version int, path text, seconds numeric, what_changed text default '', created_at timestamptz default now());
create table public.cut_notes (cut_id uuid, version int, at_seconds numeric, kind text default 'comment', from_client boolean default true, author_name text, body text default '', done boolean default false, created_at timestamptz default now());
create table public.posts (cut_id uuid);
create table public.invoices (workspace_id uuid, client_id text, kind text, status text, paid_on date);
create table public.leads (workspace_id uuid, id text primary key, brand text, stage text default 'prospect', channel text, contact text, phone text, whatsapp text, url text, sector text, pack text, extra jsonb default '{}', created_at timestamptz default now());
create table public.site_events (day date default current_date, kind text, lang text default '', count int default 0, primary key (day, kind, lang));
create schema realtime;
create function realtime.send(payload jsonb, event text, topic text, private boolean default true) returns void language sql as $$
  select pg_notify('line', jsonb_build_object('topic', topic, 'n', payload->'n')::text) $$;
