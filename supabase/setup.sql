-- Gecko Ops database schema, generated from supabase/migrations by supabase/tools/gen-setup.sh.
-- Do not edit by hand and do not paste into the live database: changes go through the migration pipeline.

-- ==== 202610140001_phase0_foundation.sql ====
create extension if not exists pgcrypto with schema extensions;

create table public.workspaces (
  id uuid primary key default gen_random_uuid(),
  name text not null check (length(trim(name)) between 1 and 120),
  created_at timestamptz not null default now()
);

create table public.workspace_members (
  workspace_id uuid not null references public.workspaces(id) on delete cascade,
  member_id text not null check (length(member_id) between 1 and 64),
  user_id uuid references auth.users(id) on delete cascade,
  email text not null,
  display_name text not null default '',
  role text not null check (role in ('founder', 'sales', 'editor', 'assistant')),
  active boolean not null default true,
  created_at timestamptz not null default now(),
  primary key (workspace_id, member_id),
  unique (workspace_id, user_id),
  unique (workspace_id, email)
);

create unique index workspace_one_founder_per_workspace
  on public.workspace_members(workspace_id)
  where role = 'founder' and active;

create table public.clients (
  workspace_id uuid not null references public.workspaces(id) on delete cascade,
  id text not null check (length(id) between 1 and 64),
  brand text not null check (length(trim(brand)) between 1 and 160),
  data jsonb not null default '{}'::jsonb check (jsonb_typeof(data) = 'object'),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (workspace_id, id)
);

create table public.projects (
  workspace_id uuid not null references public.workspaces(id) on delete cascade,
  id text not null check (length(id) between 1 and 64),
  client_id text not null,
  data jsonb not null default '{}'::jsonb check (jsonb_typeof(data) = 'object'),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (workspace_id, id),
  foreign key (workspace_id, client_id)
    references public.clients(workspace_id, id) on delete restrict
);

create table public.client_assignments (
  workspace_id uuid not null,
  client_id text not null,
  member_id text not null,
  created_at timestamptz not null default now(),
  primary key (workspace_id, client_id, member_id),
  foreign key (workspace_id, client_id)
    references public.clients(workspace_id, id) on delete cascade,
  foreign key (workspace_id, member_id)
    references public.workspace_members(workspace_id, member_id) on delete cascade
);

create table public.project_assignments (
  workspace_id uuid not null,
  project_id text not null,
  member_id text not null,
  created_at timestamptz not null default now(),
  primary key (workspace_id, project_id, member_id),
  foreign key (workspace_id, project_id)
    references public.projects(workspace_id, id) on delete cascade,
  foreign key (workspace_id, member_id)
    references public.workspace_members(workspace_id, member_id) on delete cascade
);

-- Temporary compatibility storage for non-core collections while existing
-- modules are moved incrementally to relational tables. Scope and ownership
-- are stored in indexed, constrained columns, never inferred from JSON alone.
create table public.workspace_records (
  workspace_id uuid not null references public.workspaces(id) on delete cascade,
  collection text not null check (collection in (
    'leads', 'outreach', 'contracts', 'invoices', 'tasks', 'msgs',
    'ideas', 'boards', 'expenses', 'quotes'
  )),
  id text not null check (length(id) between 1 and 128),
  client_id text,
  project_id text,
  assigned_member_id text,
  data jsonb not null check (jsonb_typeof(data) = 'object'),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (workspace_id, collection, id),
  foreign key (workspace_id, client_id)
    references public.clients(workspace_id, id) on delete restrict,
  foreign key (workspace_id, project_id)
    references public.projects(workspace_id, id) on delete restrict,
  foreign key (workspace_id, assigned_member_id)
    references public.workspace_members(workspace_id, member_id) on delete restrict,
  check (project_id is null or client_id is not null)
);

create table public.client_shares (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.workspaces(id) on delete cascade,
  client_id text not null,
  project_id text,
  token_hash bytea not null unique check (octet_length(token_hash) = 32),
  snapshot jsonb not null check (jsonb_typeof(snapshot) = 'object'),
  feedback_targets jsonb not null default '{}'::jsonb
    check (jsonb_typeof(feedback_targets) = 'object'),
  expires_at timestamptz,
  revoked_at timestamptz,
  published_at timestamptz not null default now(),
  published_by uuid not null references auth.users(id),
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  foreign key (workspace_id, client_id)
    references public.clients(workspace_id, id) on delete cascade,
  foreign key (workspace_id, project_id)
    references public.projects(workspace_id, id) on delete restrict
);

create table public.client_feedback (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.workspaces(id) on delete cascade,
  share_id uuid not null references public.client_shares(id) on delete cascade,
  client_id text not null,
  project_id text,
  kind text not null check (kind in ('comment', 'approve', 'changes')),
  target text not null check (length(target) between 1 and 256),
  text text not null default '' check (length(text) <= 4000),
  who text not null default 'Client' check (length(who) <= 120),
  created_at timestamptz not null default now(),
  foreign key (workspace_id, client_id)
    references public.clients(workspace_id, id) on delete cascade,
  foreign key (workspace_id, project_id)
    references public.projects(workspace_id, id) on delete restrict
);

create table public.workspace_invites (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.workspaces(id) on delete cascade,
  email text not null,
  role text not null check (role in ('sales', 'editor', 'assistant')),
  token_hash bytea not null unique check (octet_length(token_hash) = 32),
  expires_at timestamptz not null,
  accepted_at timestamptz,
  invited_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  unique (workspace_id, email)
);

create table public.workspace_settings (
  workspace_id uuid primary key references public.workspaces(id) on delete cascade,
  data jsonb not null default '{}'::jsonb check (jsonb_typeof(data) = 'object'),
  updated_at timestamptz not null default now()
);

create table public.invoice_sequences (
  workspace_id uuid not null references public.workspaces(id) on delete cascade,
  year integer not null check (year between 2000 and 9999),
  next_number integer not null default 1 check (next_number > 0),
  primary key (workspace_id, year)
);

create index projects_client_idx on public.projects(workspace_id, client_id);
create index records_project_idx on public.workspace_records(workspace_id, project_id);
create index records_client_idx on public.workspace_records(workspace_id, client_id);
create index records_assignee_idx on public.workspace_records(workspace_id, assigned_member_id);
create index shares_client_idx on public.client_shares(workspace_id, client_id);
create index feedback_share_idx on public.client_feedback(share_id, created_at desc);
create index invites_workspace_idx on public.workspace_invites(workspace_id, email);

create function public.validate_workspace_record()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  project_client text;
  client_in_data text := nullif(new.data->>'clientId', '');
  project_in_data text := nullif(new.data->>'projectId', '');
begin
  if jsonb_typeof(new.data) is distinct from 'object'
     or (new.data ? 'id' and new.data->>'id' <> new.id) then
    raise exception 'invalid_record';
  end if;
  if project_in_data is not null and project_in_data <> coalesce(new.project_id, '') then
    raise exception 'invalid_project_reference';
  end if;
  if client_in_data is not null and client_in_data <> coalesce(new.client_id, '') then
    raise exception 'invalid_client_reference';
  end if;
  if new.project_id is not null then
    select p.client_id into project_client
    from public.projects p
    where p.workspace_id = new.workspace_id and p.id = new.project_id;
    if project_client is null or new.client_id is distinct from project_client then
      raise exception 'project_client_mismatch';
    end if;
  end if;
  if new.client_id is not null and not exists (
    select 1 from public.clients c
    where c.workspace_id = new.workspace_id and c.id = new.client_id
  ) then raise exception 'unknown_client'; end if;

  case new.collection
    when 'leads' then
      if length(trim(coalesce(new.data->>'brand', ''))) not between 1 and 160
         or new.data->>'stage' not in (
           'prospect', 'contacted', 'conversation', 'meeting_booked', 'qualified',
           'proposal_sent', 'negotiation', 'accepted', 'signed', 'won', 'lost', 'nurture'
         ) then raise exception 'invalid_lead'; end if;
    when 'outreach' then
      if new.data->>'date' is null or
         jsonb_typeof(new.data->'dms') is distinct from 'number' or
         jsonb_typeof(new.data->'replies') is distinct from 'number' or
         jsonb_typeof(new.data->'calls') is distinct from 'number' then raise exception 'invalid_outreach'; end if;
    when 'contracts' then
      if new.client_id is null or new.data->>'pack' is null
         or new.data->>'start' is null
         or new.data->>'status' not in ('active', 'ended') then raise exception 'invalid_contract'; end if;
    when 'invoices' then
      if new.client_id is null
         or new.data->>'kind' not in ('deposit', 'balance', 'month', 'extra', 'credit')
         or jsonb_typeof(new.data->'amount') is distinct from 'number'
         or jsonb_typeof(new.data->'payments') is distinct from 'array'
         or coalesce(new.data->>'no', '') <> '' then raise exception 'invalid_invoice'; end if;
    when 'tasks' then
      if length(trim(coalesce(new.data->>'title', ''))) not between 1 and 200 then
        raise exception 'invalid_task';
      end if;
    when 'msgs' then
      if length(trim(coalesce(new.data->>'text', ''))) not between 1 and 2000
         or new.data->>'ch' is null then raise exception 'invalid_message'; end if;
    when 'ideas' then
      if new.data->>'stage' not in ('idea', 'concept', 'script', 'ready', 'shot', 'parked') then
        raise exception 'invalid_idea';
      end if;
    when 'boards' then
      if jsonb_typeof(new.data->'items') is distinct from 'array'
         or jsonb_array_length(new.data->'items') > 500 then raise exception 'invalid_board'; end if;
    when 'expenses' then
      if length(trim(coalesce(new.data->>'label', ''))) not between 1 and 200
         or (new.data->>'amount') !~ '^[0-9]+(\.[0-9]{1,3})?$'
         or (new.data->>'amount')::numeric <= 0
         or new.data->>'date' is null then raise exception 'invalid_expense'; end if;
    when 'quotes' then
      if new.client_id is null or jsonb_typeof(new.data->'lines') is distinct from 'array'
         or new.data->>'status' not in ('draft', 'sent', 'accepted', 'declined', 'expired') then
        raise exception 'invalid_quote';
      end if;
  end case;
  new.updated_at := now();
  return new;
end
$$;

create function public.add_team_client_feedback(
  p_workspace_id uuid, p_share_id uuid, p_project_id text,
  p_kind text, p_target text, p_text text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.client_shares%rowtype;
  f_id uuid;
  feedback_project text;
begin
  if public.member_role(p_workspace_id) not in ('founder', 'sales') then raise exception 'forbidden'; end if;
  if p_kind not in ('comment', 'approve', 'changes')
     or p_target is null or length(p_target) not between 1 and 256
     or p_text is null or length(p_text) > 4000 then raise exception 'invalid_feedback'; end if;
  select * into s from public.client_shares
  where workspace_id = p_workspace_id and id = p_share_id and revoked_at is null
    and public.has_client_access(workspace_id, client_id);
  if not found or not coalesce(s.feedback_targets->p_target, '[]'::jsonb) @> jsonb_build_array(p_kind) then
    raise exception 'invalid_share_or_target';
  end if;
  feedback_project := coalesce(nullif(p_project_id, ''), s.project_id);
  if feedback_project is not null and (
    (s.project_id is not null and feedback_project <> s.project_id)
    or not exists (
      select 1 from jsonb_array_elements(coalesce(s.snapshot->'projects', '[]'::jsonb)) as projects(project)
      where project->>'id' = feedback_project
    )
  ) then raise exception 'invalid_feedback_project'; end if;
  insert into public.client_feedback(
    workspace_id, share_id, client_id, project_id, kind, target, text, who
  ) values (s.workspace_id, s.id, s.client_id, feedback_project, p_kind, p_target, p_text, 'Client (WhatsApp)')
  returning id into f_id;
  return f_id;
end
$$;

create trigger workspace_records_validate
  before insert or update on public.workspace_records
  for each row execute function public.validate_workspace_record();

create function public.member_role(p_workspace_id uuid)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select wm.role
  from public.workspace_members wm
  where wm.workspace_id = p_workspace_id
    and wm.user_id = (select auth.uid())
    and wm.active
  limit 1
$$;

create function public.is_workspace_member(p_workspace_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.member_role(p_workspace_id) is not null
$$;

create function public.has_client_access(p_workspace_id uuid, p_client_id text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select case
    when public.member_role(p_workspace_id) in ('founder', 'sales') then true
    when public.member_role(p_workspace_id) in ('editor', 'assistant') then
      exists (
        select 1 from public.client_assignments ca
        join public.workspace_members wm
          on wm.workspace_id = ca.workspace_id and wm.member_id = ca.member_id
        where ca.workspace_id = p_workspace_id
          and ca.client_id = p_client_id
          and wm.user_id = (select auth.uid())
          and wm.active
      ) or exists (
        select 1 from public.project_assignments pa
        join public.projects p
          on p.workspace_id = pa.workspace_id and p.id = pa.project_id
        join public.workspace_members wm
          on wm.workspace_id = pa.workspace_id and wm.member_id = pa.member_id
        where pa.workspace_id = p_workspace_id and p.client_id = p_client_id
          and wm.user_id = (select auth.uid()) and wm.active
      )
    else false
  end
$$;

create function public.has_project_access(p_workspace_id uuid, p_project_id text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select case
    when public.member_role(p_workspace_id) in ('founder', 'sales') then true
    when public.member_role(p_workspace_id) in ('editor', 'assistant') then
      exists (
        select 1 from public.project_assignments pa
        join public.workspace_members wm
          on wm.workspace_id = pa.workspace_id and wm.member_id = pa.member_id
        where pa.workspace_id = p_workspace_id and pa.project_id = p_project_id
          and wm.user_id = (select auth.uid()) and wm.active
      )
    else false
  end
$$;

create function public.can_read_collection(p_workspace_id uuid, p_collection text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select case public.member_role(p_workspace_id)
    when 'founder' then true
    when 'sales' then p_collection in (
      'clients', 'projects', 'leads', 'outreach', 'contracts', 'tasks',
      'msgs', 'ideas', 'boards', 'shares', 'feedback', 'quotes', 'team'
    )
    when 'editor' then p_collection in (
      'clients', 'projects', 'tasks', 'msgs', 'ideas', 'boards', 'team'
    )
    when 'assistant' then p_collection in (
      'clients', 'projects', 'tasks', 'msgs', 'boards', 'team'
    )
    else false
  end
$$;

create function public.can_write_collection(p_workspace_id uuid, p_collection text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select case public.member_role(p_workspace_id)
    when 'founder' then true
    when 'sales' then p_collection in (
      'clients', 'projects', 'leads', 'outreach', 'tasks', 'msgs',
      'ideas', 'boards', 'shares', 'feedback', 'quotes'
    )
    when 'editor' then p_collection in (
      'projects', 'tasks', 'msgs', 'ideas', 'boards'
    )
    when 'assistant' then p_collection in ('tasks', 'msgs', 'boards')
    else false
  end
$$;

create function public.sanitize_public_snapshot(p_snapshot jsonb)
returns jsonb
language plpgsql
immutable
set search_path = ''
as $$
declare
  out_snapshot jsonb;
  brand_out jsonb;
  contact_out jsonb;
  company_out jsonb;
  sections_out jsonb;
  progress_out jsonb;
  project_item jsonb;
  reel_item jsonb;
  hook_item jsonb;
  carousel_item jsonb;
  idea_item jsonb;
  need_item jsonb;
  timeline_item jsonb;
  invoice_item jsonb;
  board_item jsonb;
  projects_out jsonb := '[]'::jsonb;
  invoices_out jsonb := '[]'::jsonb;
  boards_out jsonb := '[]'::jsonb;
  reels_out jsonb;
  hooks_out jsonb;
  carousels_out jsonb;
  ideas_out jsonb;
  needs_out jsonb;
  timeline_out jsonb;
  angles_out jsonb;
  angles_item jsonb;
  filtered_projects jsonb := '[]'::jsonb;
  filtered_project jsonb;
  filtered_reels jsonb;
  filtered_reel jsonb;
  has_scripts boolean;
  has_files boolean;
  has_plan boolean;
  has_timeline boolean;
  has_invoices boolean;
  has_boards boolean;
begin
  if jsonb_typeof(p_snapshot) is distinct from 'object' then
    raise exception 'invalid_snapshot';
  end if;
  brand_out := jsonb_strip_nulls(jsonb_build_object('name', p_snapshot->'brand'->'name'));
  contact_out := jsonb_strip_nulls(jsonb_build_object('name', p_snapshot->'contact'->'name'));
  company_out := jsonb_strip_nulls(jsonb_build_object(
    'name', p_snapshot->'company'->'name', 'phone', p_snapshot->'company'->'phone',
    'email', p_snapshot->'company'->'email', 'instagram', p_snapshot->'company'->'instagram'
  ));
  sections_out := jsonb_build_object(
    'plan', coalesce((p_snapshot->'sections'->>'plan')::boolean, false),
    'scripts', coalesce((p_snapshot->'sections'->>'scripts')::boolean, false),
    'files', coalesce((p_snapshot->'sections'->>'files')::boolean, false),
    'timeline', coalesce((p_snapshot->'sections'->>'timeline')::boolean, false),
    'invoices', coalesce((p_snapshot->'sections'->>'invoices')::boolean, false),
    'boards', coalesce((p_snapshot->'sections'->>'boards')::boolean, false)
  );
  has_plan := (sections_out->>'plan')::boolean;
  has_scripts := (sections_out->>'scripts')::boolean;
  has_files := (sections_out->>'files')::boolean;
  has_timeline := (sections_out->>'timeline')::boolean;
  has_invoices := (sections_out->>'invoices')::boolean;
  has_boards := (sections_out->>'boards')::boolean;
  for project_item in
    select value from jsonb_array_elements(coalesce(p_snapshot->'projects', '[]'::jsonb))
  loop
    reels_out := '[]'::jsonb;
    for reel_item in select value from jsonb_array_elements(coalesce(project_item->'reels', '[]'::jsonb))
    loop
      hooks_out := '[]'::jsonb;
      for hook_item in select value from jsonb_array_elements(coalesce(reel_item->'hooks', '[]'::jsonb))
      loop
        hooks_out := hooks_out || jsonb_build_array(jsonb_strip_nulls(jsonb_build_object(
          'text', hook_item->'text', 'status', hook_item->'status'
        )));
      end loop;
      reels_out := reels_out || jsonb_build_array(
        jsonb_strip_nulls(jsonb_build_object(
          'id', reel_item->'id', 'angle', reel_item->'angle', 'mode', reel_item->'mode',
          'script', reel_item->'script', 'ideaId', reel_item->'ideaId', 'hooks', hooks_out,
          'files', (
            select coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object(
              'code', f->'code', 'status', f->'status', 'drive', f->'drive', 'clientOk', f->'clientOk'
            ))), '[]'::jsonb)
            from jsonb_array_elements(coalesce(reel_item->'files', '[]'::jsonb)) f
          )
        ))
      );
    end loop;
    carousels_out := '[]'::jsonb;
    for carousel_item in select value from jsonb_array_elements(coalesce(project_item->'carousels', '[]'::jsonb))
    loop
      carousels_out := carousels_out || jsonb_build_array(jsonb_strip_nulls(jsonb_build_object(
        'id', carousel_item->'id', 'angle', carousel_item->'angle', 'title', carousel_item->'title',
        'status', carousel_item->'status', 'code', carousel_item->'code', 'drive', carousel_item->'drive',
        'clientOk', carousel_item->'clientOk'
      )));
    end loop;
    ideas_out := '[]'::jsonb;
    for idea_item in select value from jsonb_array_elements(coalesce(project_item->'ideas', '[]'::jsonb))
    loop
      ideas_out := ideas_out || jsonb_build_array(jsonb_strip_nulls(jsonb_build_object(
        'id', idea_item->'id', 'title', idea_item->'title', 'hook', idea_item->'hook',
        'concept', idea_item->'concept', 'script', idea_item->'script', 'mode', idea_item->'mode'
      )));
    end loop;
    needs_out := '[]'::jsonb;
    for need_item in select value from jsonb_array_elements(coalesce(project_item->'needs', '[]'::jsonb))
    loop
      needs_out := needs_out || jsonb_build_array(jsonb_strip_nulls(jsonb_build_object(
        'kind', need_item->'kind', 'project', need_item->'project', 'no', need_item->'no',
        'amount', need_item->'amount', 'due', need_item->'due', 'late', need_item->'late',
        'date', need_item->'date', 'text', need_item->'text'
      )));
    end loop;
    timeline_out := '[]'::jsonb;
    for timeline_item in select value from jsonb_array_elements(coalesce(project_item->'timeline', '[]'::jsonb))
    loop
      timeline_out := timeline_out || jsonb_build_array(jsonb_strip_nulls(jsonb_build_object(
        'key', timeline_item->'key', 'label', timeline_item->'label',
        'date', timeline_item->'date', 'done', timeline_item->'done'
      )));
    end loop;
    angles_out := '[]'::jsonb;
    for angles_item in select value from jsonb_array_elements(coalesce(project_item->'angles', '[]'::jsonb))
    loop
      angles_out := angles_out || jsonb_build_array(jsonb_strip_nulls(jsonb_build_object(
        'name', angles_item->'name', 'why', angles_item->'why'
      )));
    end loop;
    progress_out := jsonb_strip_nulls(jsonb_build_object(
      'done', project_item->'progress'->'done',
      'total', project_item->'progress'->'total'
    ));
    projects_out := projects_out || jsonb_build_array(jsonb_strip_nulls(jsonb_build_object(
      'id', project_item->'id', 'name', project_item->'name', 'pack', project_item->'pack',
      'monthly', project_item->'monthly', 'stage', project_item->'stage',
      'stageIdx', project_item->'stageIdx', 'shootDate', project_item->'shootDate',
      'planApproved', project_item->'planApproved', 'planApprovedOn', project_item->'planApprovedOn',
      'unlocked', project_item->'unlocked', 'progress', progress_out,
      'angles', angles_out, 'reels', reels_out, 'carousels', carousels_out,
      'ideas', ideas_out, 'needs', needs_out, 'timeline', timeline_out
    )));
  end loop;
  for invoice_item in select value from jsonb_array_elements(coalesce(p_snapshot->'invoices', '[]'::jsonb))
  loop
    invoices_out := invoices_out || jsonb_build_array(jsonb_strip_nulls(jsonb_build_object(
      'no', invoice_item->'no', 'label', invoice_item->'label', 'project', invoice_item->'project',
      'kind', invoice_item->'kind', 'amount', invoice_item->'amount', 'total', invoice_item->'total',
      'status', invoice_item->'status', 'issued', invoice_item->'issued', 'due', invoice_item->'due',
      'balance', invoice_item->'balance'
    )));
  end loop;
  for board_item in select value from jsonb_array_elements(coalesce(p_snapshot->'boards', '[]'::jsonb))
  loop
    boards_out := boards_out || jsonb_build_array(jsonb_strip_nulls(jsonb_build_object(
      'title', board_item->'title', 'svg', board_item->'svg'
    )));
  end loop;
  for filtered_project in select value from jsonb_array_elements(projects_out)
  loop
    filtered_reels := '[]'::jsonb;
    for filtered_reel in
      select value from jsonb_array_elements(coalesce(filtered_project->'reels', '[]'::jsonb))
    loop
      if not has_scripts then
        filtered_reel := filtered_reel - 'hooks' - 'script' - 'ideaId';
      end if;
      if not has_files then
        filtered_reel := filtered_reel - 'files';
      end if;
      filtered_reels := filtered_reels || jsonb_build_array(filtered_reel);
    end loop;
    filtered_project := jsonb_set(filtered_project, '{angles}',
      case when has_plan then filtered_project->'angles' else '[]'::jsonb end, true);
    filtered_project := jsonb_set(filtered_project, '{reels}',
      case when has_scripts or has_files then filtered_reels else '[]'::jsonb end, true);
    filtered_project := jsonb_set(filtered_project, '{carousels}',
      case when has_scripts or has_files then filtered_project->'carousels' else '[]'::jsonb end, true);
    filtered_project := jsonb_set(filtered_project, '{ideas}',
      case when has_scripts then filtered_project->'ideas' else '[]'::jsonb end, true);
    filtered_project := jsonb_set(filtered_project, '{needs}',
      case when has_invoices then filtered_project->'needs' else (
        select coalesce(jsonb_agg(n), '[]'::jsonb)
        from jsonb_array_elements(coalesce(filtered_project->'needs', '[]'::jsonb)) n
        where n->>'kind' not in ('deposit', 'balance', 'month', 'invoice')
      ) end, true);
    filtered_project := jsonb_set(filtered_project, '{timeline}',
      case when has_timeline then filtered_project->'timeline' else '[]'::jsonb end, true);
    filtered_projects := filtered_projects || jsonb_build_array(filtered_project);
  end loop;
  out_snapshot := jsonb_strip_nulls(jsonb_build_object(
    'v', p_snapshot->'v', 'brand', brand_out, 'contact', contact_out,
    'company', company_out, 'lang', p_snapshot->'lang', 'title', p_snapshot->'title',
    'sections', sections_out, 'projects', filtered_projects,
    'invoices', case when has_invoices then invoices_out else '[]'::jsonb end,
    'boards', case when has_boards then boards_out else '[]'::jsonb end
  ));
  return out_snapshot;
end
$$;

create function public.validate_feedback_targets(p_snapshot jsonb, p_targets jsonb)
returns void
language plpgsql
immutable
set search_path = ''
as $$
declare
  target_key text;
  allowed_kinds jsonb;
begin
  if jsonb_typeof(p_targets) is distinct from 'object' then raise exception 'invalid_targets'; end if;
  for target_key, allowed_kinds in select key, value from jsonb_each(p_targets)
  loop
    if jsonb_typeof(allowed_kinds) is distinct from 'array'
       or jsonb_array_length(allowed_kinds) = 0
       or exists (
         select 1 from jsonb_array_elements_text(allowed_kinds) as kinds(kind)
         where kind not in ('comment', 'approve', 'changes')
       ) then raise exception 'invalid_targets'; end if;
    if target_key = 'plan' then
      if coalesce((p_snapshot->'sections'->>'plan')::boolean, false) is not true then
        raise exception 'invalid_target';
      end if;
    elsif target_key <> 'other' then
      if not (
        target_key like 'reel:%' and exists (
          select 1 from jsonb_array_elements(coalesce(p_snapshot->'projects', '[]'::jsonb)) as projects(project)
          cross join lateral jsonb_array_elements(coalesce(project->'reels', '[]'::jsonb)) as reels(reel)
          where 'reel:' || coalesce(reel->>'id', '') = target_key
        )
      ) and not (
        target_key like 'idea:%' and exists (
          select 1 from jsonb_array_elements(coalesce(p_snapshot->'projects', '[]'::jsonb)) as projects(project)
          where exists (
            select 1 from jsonb_array_elements(coalesce(project->'ideas', '[]'::jsonb)) as ideas(idea)
            where 'idea:' || coalesce(idea->>'id', '') = target_key
          ) or exists (
            select 1 from jsonb_array_elements(coalesce(project->'reels', '[]'::jsonb)) as reels(reel)
            where 'idea:' || coalesce(reel->>'ideaId', '') = target_key
          )
        )
      ) then raise exception 'invalid_target'; end if;
    end if;
  end loop;
end
$$;

alter table public.workspaces enable row level security;
alter table public.workspace_members enable row level security;
alter table public.workspace_invites enable row level security;
alter table public.clients enable row level security;
alter table public.projects enable row level security;
alter table public.client_assignments enable row level security;
alter table public.project_assignments enable row level security;
alter table public.workspace_records enable row level security;
alter table public.client_shares enable row level security;
alter table public.client_feedback enable row level security;
alter table public.workspace_settings enable row level security;
alter table public.invoice_sequences enable row level security;

create policy workspaces_member_read on public.workspaces
  for select to authenticated using (public.is_workspace_member(id));
create policy members_same_workspace_read on public.workspace_members
  for select to authenticated using (public.is_workspace_member(workspace_id));
create policy invites_founder_read on public.workspace_invites
  for select to authenticated using (public.member_role(workspace_id) = 'founder');
create policy clients_assigned_read on public.clients
  for select to authenticated using (public.has_client_access(workspace_id, id));
create policy projects_assigned_read on public.projects
  for select to authenticated using (public.has_project_access(workspace_id, id));
create policy client_assignments_founder_manage on public.client_assignments
  for all to authenticated
  using (public.member_role(workspace_id) = 'founder')
  with check (public.member_role(workspace_id) = 'founder');
create policy project_assignments_founder_manage on public.project_assignments
  for all to authenticated
  using (public.member_role(workspace_id) = 'founder')
  with check (public.member_role(workspace_id) = 'founder');
create policy records_role_read on public.workspace_records
  for select to authenticated
  using (
    public.can_read_collection(workspace_id, collection)
    and (project_id is null or public.has_project_access(workspace_id, project_id))
    and (client_id is null or public.has_client_access(workspace_id, client_id))
    and (assigned_member_id is null or assigned_member_id in (
      select wm.member_id from public.workspace_members wm
      where wm.workspace_id = workspace_records.workspace_id
        and wm.user_id = (select auth.uid()) and wm.active
    ) or public.member_role(workspace_id) in ('founder', 'sales'))
  );
create policy shares_team_read on public.client_shares
  for select to authenticated using (
    public.can_read_collection(workspace_id, 'shares')
    and public.has_client_access(workspace_id, client_id)
  );
create policy feedback_team_read on public.client_feedback
  for select to authenticated using (
    public.can_read_collection(workspace_id, 'feedback')
    and public.has_client_access(workspace_id, client_id)
  );
create policy settings_founder_read on public.workspace_settings
  for select to authenticated using (public.member_role(workspace_id) = 'founder');
create policy invoice_sequence_founder_read on public.invoice_sequences
  for select to authenticated using (public.member_role(workspace_id) = 'founder');

-- Browser roles cannot read JSONB rows directly. All app data is served by
-- role-aware RPCs, which also strip sensitive project fields for non-founders.
revoke all on public.workspaces, public.workspace_members, public.clients,
  public.projects, public.client_assignments, public.project_assignments,
  public.workspace_records, public.client_shares, public.client_feedback
  , public.workspace_invites, public.workspace_settings, public.invoice_sequences
  from anon, authenticated;

create function public.get_public_client_share(p_token text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_snapshot jsonb;
begin
  if p_token is null or length(p_token) < 40 or length(p_token) > 128 then
    return null;
  end if;
  select jsonb_build_object(
    'v', s.snapshot->'v',
    'brand', s.snapshot->'brand',
    'contact', s.snapshot->'contact',
    'company', s.snapshot->'company',
    'lang', s.snapshot->'lang',
    'title', s.snapshot->'title',
    'sections', s.snapshot->'sections',
    'projects', s.snapshot->'projects',
    'invoices', s.snapshot->'invoices',
    'boards', s.snapshot->'boards'
  )
  into v_snapshot
  from public.client_shares s
  where s.token_hash = extensions.digest(convert_to(p_token, 'UTF8'), 'sha256')
    and s.revoked_at is null
    and (s.expires_at is null or s.expires_at > now());
  if v_snapshot is null then return null; end if;
  return jsonb_build_object(
    'enabled', true, 'snapshot', v_snapshot,
    'publishedAt', (
      select s.published_at from public.client_shares s
      where s.token_hash = extensions.digest(convert_to(p_token, 'UTF8'), 'sha256')
        and s.revoked_at is null and (s.expires_at is null or s.expires_at > now())
    )
  );
end
$$;

create function public.submit_client_feedback(
  p_token text, p_kind text, p_target text, p_text text,
  p_who text default 'Client', p_project_id text default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.client_shares%rowtype;
  f_id uuid;
  feedback_project text;
begin
  if p_token is null or length(p_token) < 40 or length(p_token) > 128 then
    raise exception 'invalid_share';
  end if;
  if p_kind not in ('comment', 'approve', 'changes')
     or p_target is null or length(p_target) not between 1 and 256
     or p_text is null or length(p_text) > 4000 then
    raise exception 'invalid_feedback';
  end if;
  select * into s from public.client_shares
  where token_hash = extensions.digest(convert_to(p_token, 'UTF8'), 'sha256')
    and revoked_at is null
    and (expires_at is null or expires_at > now());
  if not found or not (s.feedback_targets ? p_target)
     or not coalesce(s.feedback_targets->p_target, '[]'::jsonb) @> jsonb_build_array(p_kind) then
    raise exception 'invalid_share_or_target';
  end if;
  if p_target = 'other' then raise exception 'invalid_share_or_target'; end if;
  feedback_project := coalesce(nullif(p_project_id, ''), s.project_id);
  if feedback_project is not null and (
    (s.project_id is not null and feedback_project <> s.project_id)
    or not exists (
      select 1 from jsonb_array_elements(coalesce(s.snapshot->'projects', '[]'::jsonb)) as projects(project)
      where project->>'id' = feedback_project
    )
  ) then raise exception 'invalid_feedback_project'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(s.id::text, 0));
  if (
    select count(*) from public.client_feedback f
    where f.share_id = s.id and f.created_at > now() - interval '1 hour'
  ) >= 10 then raise exception 'feedback_rate_limited'; end if;
  insert into public.client_feedback(
    workspace_id, share_id, client_id, project_id, kind, target, text, who
  ) values (
    s.workspace_id, s.id, s.client_id, feedback_project, p_kind, p_target,
    p_text, 'Client'
  ) returning id into f_id;
  return f_id;
end
$$;

create function public.create_workspace(p_name text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  w_id uuid;
  member_key text;
  user_email text;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  user_email := lower(coalesce((select auth.jwt()->>'email'), ''));
  if user_email = '' or not exists (
    select 1 from auth.users u where u.id = (select auth.uid()) and u.email_confirmed_at is not null
  ) then raise exception 'verified_email_required'; end if;
  insert into public.workspaces(name) values (trim(p_name)) returning id into w_id;
  member_key := 'm' || left(replace((select auth.uid())::text, '-', ''), 16);
  insert into public.workspace_members(
    workspace_id, member_id, user_id, email, display_name, role
  ) values (
    w_id, member_key, (select auth.uid()), user_email,
    coalesce(nullif(trim((select auth.jwt()->>'user_metadata')::jsonb->>'name'), ''), 'Founder'),
    'founder'
  );
  insert into public.workspace_settings(workspace_id, data) values (w_id, '{}'::jsonb);
  return w_id;
end
$$;

create function public.get_my_workspaces()
returns table (id uuid, name text, role text)
language sql
stable
security definer
set search_path = ''
as $$
  select w.id, w.name, wm.role
  from public.workspace_members wm
  join public.workspaces w on w.id = wm.workspace_id
  where wm.user_id = (select auth.uid()) and wm.active
  order by w.created_at
$$;

create function public.invite_workspace_member(
  p_workspace_id uuid, p_email text, p_role text
)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  raw_token text;
begin
  if public.member_role(p_workspace_id) is distinct from 'founder' then raise exception 'forbidden'; end if;
  if p_role not in ('sales', 'editor', 'assistant')
     or p_email !~* '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$' then
    raise exception 'invalid_invite';
  end if;
  raw_token := encode(extensions.gen_random_bytes(32), 'hex');
  insert into public.workspace_invites(
    workspace_id, email, role, token_hash, expires_at, invited_by
  ) values (
    p_workspace_id, lower(trim(p_email)), p_role,
    extensions.digest(convert_to(raw_token, 'UTF8'), 'sha256'),
    now() + interval '7 days', (select auth.uid())
  )
  on conflict (workspace_id, email) do update set
    role = excluded.role, token_hash = excluded.token_hash,
    expires_at = excluded.expires_at, accepted_at = null,
    invited_by = excluded.invited_by, created_at = now();
  return raw_token;
end
$$;

create function public.accept_workspace_invite(p_token text, p_display_name text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  inv public.workspace_invites%rowtype;
  user_email text;
  member_key text;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  user_email := lower(coalesce((select auth.jwt()->>'email'), ''));
  if p_token is null or length(p_token) <> 64 or not exists (
    select 1 from auth.users u where u.id = (select auth.uid()) and u.email_confirmed_at is not null
  ) then raise exception 'invalid_invite'; end if;
  select * into inv from public.workspace_invites
  where token_hash = extensions.digest(convert_to(p_token, 'UTF8'), 'sha256')
    and accepted_at is null and expires_at > now()
    and email = user_email
  for update;
  if not found then raise exception 'invalid_invite'; end if;
  member_key := 'm' || left(replace((select auth.uid())::text, '-', ''), 16);
  insert into public.workspace_members(
    workspace_id, member_id, user_id, email, display_name, role
  ) values (
    inv.workspace_id, member_key, (select auth.uid()), user_email,
    left(coalesce(nullif(trim(p_display_name), ''), 'Team member'), 120), inv.role
  );
  update public.workspace_invites set accepted_at = now() where id = inv.id;
  return inv.workspace_id;
end
$$;

create function public.remove_workspace_member(p_workspace_id uuid, p_member_id text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if public.member_role(p_workspace_id) is distinct from 'founder' then raise exception 'forbidden'; end if;
  update public.workspace_members set active = false
  where workspace_id = p_workspace_id and member_id = p_member_id and role <> 'founder';
  if not found then raise exception 'member_not_found'; end if;
end
$$;

create function public.get_workspace_config(p_workspace_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  role_name text := public.member_role(p_workspace_id);
  cfg jsonb;
  safe_packs jsonb;
begin
  if role_name is null then raise exception 'forbidden'; end if;
  select data into cfg from public.workspace_settings where workspace_id = p_workspace_id;
  if role_name = 'founder' then return cfg; end if;
  -- Non-founders get operational offer data, not costs, payroll, tax, cap,
  -- commission, or opening-cash figures.
  cfg := coalesce(cfg, '{}'::jsonb) - array['rates', 'levels']::text[];
  select coalesce(jsonb_object_agg(k, v - 'cost'), '{}'::jsonb)
    into safe_packs from jsonb_each(coalesce(cfg->'packs', '{}'::jsonb)) e(k, v);
  cfg := jsonb_set(cfg, '{packs}', safe_packs, true);
  cfg := jsonb_set(cfg, '{company}',
    coalesce(cfg->'company', '{}'::jsonb) - array['mf', 'legal', 'address', 'invoiceNote']::text[], true);
  return jsonb_set(
    cfg,
    '{rules}',
    coalesce(cfg->'rules', '{}'::jsonb) - array[
      'salary', 'commission', 'finderPct', 'shareClients', 'retainer',
      'retainerFrom', 'sharePayee', 'cap', 'reserve', 'stamp',
      'withholding', 'vat', 'openingCash', 'dueDays', 'extrasDirect',
      'floor', 'adBudget', 'spendApproval'
    ]::text[],
    true
  );
end
$$;

create function public.set_workspace_config(p_workspace_id uuid, p_data jsonb)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if public.member_role(p_workspace_id) is distinct from 'founder' then raise exception 'forbidden'; end if;
  if jsonb_typeof(p_data) <> 'object' then raise exception 'invalid_config'; end if;
  insert into public.workspace_settings(workspace_id, data, updated_at)
  values (p_workspace_id, p_data, now())
  on conflict (workspace_id) do update set data = excluded.data, updated_at = now();
end
$$;

create function public.get_workspace_records(p_workspace_id uuid, p_collection text)
returns setof jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  role_name text := public.member_role(p_workspace_id);
begin
  if role_name is null or not public.can_read_collection(p_workspace_id, p_collection) then
    raise exception 'forbidden';
  end if;
  if p_collection = 'clients' then
    return query
      select jsonb_set(c.data, '{id}', to_jsonb(c.id), true)
      from public.clients c
      where c.workspace_id = p_workspace_id
        and public.has_client_access(c.workspace_id, c.id);
  elsif p_collection = 'projects' then
    return query
      select jsonb_set(
        case when role_name = 'founder' then p.data
          else p.data - array['costs', 'payout', 'mohamed', 'commission', 'profit']::text[]
        end,
        '{clientId}', to_jsonb(p.client_id), true
      ) || jsonb_build_object('id', p.id)
      from public.projects p
      where p.workspace_id = p_workspace_id
        and public.has_project_access(p.workspace_id, p.id);
  elsif p_collection = 'team' then
    return query
      select jsonb_build_object(
        'id', wm.member_id, 'name', wm.display_name, 'role', wm.role,
        'userId', case when wm.user_id = (select auth.uid()) then wm.user_id::text else null end
      )
      from public.workspace_members wm
      where wm.workspace_id = p_workspace_id and wm.active
        and public.is_workspace_member(wm.workspace_id);
  elsif p_collection = 'shares' then
    return query
      select jsonb_build_object(
        'id', s.id::text, 'clientId', s.client_id,
        'projectId', coalesce(s.project_id, ''),
        'enabled', s.revoked_at is null and (s.expires_at is null or s.expires_at > now()),
        'expiresAt', s.expires_at, 'snapshot', public.sanitize_public_snapshot(s.snapshot),
        'feedbackTargets', s.feedback_targets, 'publishedAt', s.published_at,
        'publishedBy', s.published_by::text
      )
      from public.client_shares s
      where s.workspace_id = p_workspace_id
        and public.has_client_access(s.workspace_id, s.client_id);
  elsif p_collection = 'feedback' then
    return query
      select jsonb_build_object(
        'id', f.id::text, 'shareId', f.share_id::text, 'clientId', f.client_id,
        'projectId', coalesce(f.project_id, ''), 'kind', f.kind, 'target', f.target,
        'text', f.text, 'who', f.who, 'at', f.created_at
      )
      from public.client_feedback f
      where f.workspace_id = p_workspace_id
        and public.has_client_access(f.workspace_id, f.client_id);
  else
    return query
      select r.data || jsonb_build_object('id', r.id)
      from public.workspace_records r
      where r.workspace_id = p_workspace_id and r.collection = p_collection
        and public.can_read_collection(r.workspace_id, r.collection)
        and (r.project_id is null or public.has_project_access(r.workspace_id, r.project_id))
        and (r.client_id is null or public.has_client_access(r.workspace_id, r.client_id))
        and (r.assigned_member_id is null or r.assigned_member_id in (
          select wm.member_id from public.workspace_members wm
          where wm.workspace_id = r.workspace_id
            and wm.user_id = (select auth.uid()) and wm.active
        ) or role_name in ('founder', 'sales'));
  end if;
end
$$;

create function public.put_workspace_record(
  p_workspace_id uuid, p_collection text, p_id text, p_data jsonb
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  role_name text := public.member_role(p_workspace_id);
  c_id text;
  p_id_ref text;
  assigned_id text;
  old_data jsonb;
  old_client_id text;
  old_project_id text;
  old_assigned_id text;
  old_record boolean := false;
  saved jsonb;
begin
  if role_name is null or not public.can_write_collection(p_workspace_id, p_collection) then
    raise exception 'forbidden';
  end if;
  if p_id is null or length(p_id) not between 1 and 128
     or jsonb_typeof(p_data) <> 'object' then raise exception 'invalid_record'; end if;
  if p_data ? 'id' and p_data->>'id' <> p_id then raise exception 'id_mismatch'; end if;

  if p_collection = 'clients' then
    if role_name not in ('founder', 'sales') then raise exception 'forbidden'; end if;
    if not public.has_client_access(p_workspace_id, p_id) then raise exception 'forbidden_client'; end if;
    if length(trim(coalesce(p_data->>'brand', ''))) not between 1 and 160 then raise exception 'invalid_client'; end if;
    insert into public.clients(workspace_id, id, brand, data, updated_at)
    values (p_workspace_id, p_id, trim(p_data->>'brand'), p_data, now())
    on conflict (workspace_id, id) do update set
      brand = excluded.brand, data = excluded.data, updated_at = now()
    where public.has_client_access(p_workspace_id, p_id);
    return p_data || jsonb_build_object('id', p_id);
  elsif p_collection = 'projects' then
    c_id := p_data->>'clientId';
    if c_id is null or not public.has_client_access(p_workspace_id, c_id) then raise exception 'invalid_client_scope'; end if;
    select data into old_data from public.projects
      where workspace_id = p_workspace_id and id = p_id;
    if role_name = 'editor' then
      if old_data is null or not public.has_project_access(p_workspace_id, p_id)
         or p_data ?| array['costs', 'payout', 'mohamed', 'commission', 'profit']
         or (old_data - array['reels', 'carousels', 'log', 'costs', 'payout', 'mohamed', 'commission', 'profit', 'id']::text[])
            <> (p_data - array['reels', 'carousels', 'log', 'costs', 'payout', 'mohamed', 'commission', 'profit', 'id']::text[]) then
        raise exception 'forbidden_project_update';
      end if;
      p_data := old_data || p_data;
    elsif role_name = 'sales' then
      if p_data ?| array['costs', 'payout', 'mohamed', 'commission', 'profit'] then
        raise exception 'forbidden_finance_fields';
      end if;
      if old_data is not null then
        p_data := p_data || coalesce((
          select jsonb_object_agg(k, v)
          from jsonb_each(old_data) as fields(k, v)
          where k = any(array['costs', 'payout', 'mohamed', 'commission', 'profit'])
        ), '{}'::jsonb);
      end if;
    elsif role_name not in ('founder', 'editor') then
      raise exception 'forbidden';
    end if;
    insert into public.projects(workspace_id, id, client_id, data, updated_at)
    values (p_workspace_id, p_id, c_id, p_data, now())
    on conflict (workspace_id, id) do update set
      client_id = excluded.client_id, data = excluded.data, updated_at = now();
    return p_data || jsonb_build_object('id', p_id, 'clientId', c_id);
  elsif p_collection = 'team' or p_collection in ('settings', 'finance') then
    raise exception 'use_dedicated_operation';
  end if;

  c_id := nullif(p_data->>'clientId', '');
  p_id_ref := nullif(p_data->>'projectId', '');
  if p_collection = 'tasks' then
    assigned_id := nullif(p_data->>'who', '');
  end if;
  if p_id_ref is not null then
    select client_id into c_id from public.projects
    where workspace_id = p_workspace_id and id = p_id_ref;
    if c_id is null then raise exception 'invalid_project_scope'; end if;
  end if;
  if c_id is not null and not public.has_client_access(p_workspace_id, c_id) then raise exception 'forbidden_client'; end if;
  if p_id_ref is not null and not public.has_project_access(p_workspace_id, p_id_ref) then raise exception 'forbidden_project'; end if;
  if assigned_id is not null and not exists (
    select 1 from public.workspace_members wm where wm.workspace_id = p_workspace_id
      and wm.member_id = assigned_id and wm.active
  ) then raise exception 'invalid_assignee'; end if;

  select r.client_id, r.project_id, r.assigned_member_id
    into old_client_id, old_project_id, old_assigned_id
  from public.workspace_records r
  where r.workspace_id = p_workspace_id
    and r.collection = p_collection and r.id = p_id;
  old_record := found;
  if old_record and role_name in ('editor', 'assistant') then
    if (old_client_id is not null and not public.has_client_access(p_workspace_id, old_client_id))
       or (old_project_id is not null and not public.has_project_access(p_workspace_id, old_project_id))
       or (old_assigned_id is not null and old_assigned_id <> (
         select wm.member_id from public.workspace_members wm
         where wm.workspace_id = p_workspace_id and wm.user_id = (select auth.uid()) and wm.active
       )) then raise exception 'forbidden_record'; end if;
    if old_client_id is distinct from c_id
       or old_project_id is distinct from p_id_ref
       or old_assigned_id is distinct from assigned_id then
      raise exception 'record_scope_immutable';
    end if;
  end if;

  if role_name in ('editor', 'assistant') and p_collection = 'tasks'
     and assigned_id is not null and assigned_id <> (
       select wm.member_id from public.workspace_members wm
       where wm.workspace_id = p_workspace_id and wm.user_id = (select auth.uid()) and wm.active
     ) then raise exception 'cannot_assign_other_member'; end if;

  insert into public.workspace_records(
    workspace_id, collection, id, client_id, project_id, assigned_member_id, data, updated_at
  ) values (
    p_workspace_id, p_collection, p_id, c_id, p_id_ref, assigned_id, p_data, now()
  )
  on conflict (workspace_id, collection, id) do update set
    client_id = excluded.client_id, project_id = excluded.project_id,
    assigned_member_id = excluded.assigned_member_id, data = excluded.data, updated_at = now()
  where public.can_write_collection(p_workspace_id, p_collection)
    and (excluded.project_id is null or public.has_project_access(p_workspace_id, excluded.project_id))
    and (excluded.client_id is null or public.has_client_access(p_workspace_id, excluded.client_id));
  saved := p_data || jsonb_build_object('id', p_id);
  return saved;
end
$$;

create function public.delete_workspace_record(
  p_workspace_id uuid, p_collection text, p_id text
)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
begin
  if public.member_role(p_workspace_id) is null
     or not public.can_write_collection(p_workspace_id, p_collection) then raise exception 'forbidden'; end if;
  if p_collection = 'clients' then
    if public.member_role(p_workspace_id) not in ('founder', 'sales') then raise exception 'forbidden'; end if;
    delete from public.clients where workspace_id = p_workspace_id and id = p_id;
  elsif p_collection = 'projects' then
    if public.member_role(p_workspace_id) not in ('founder', 'sales') then raise exception 'forbidden'; end if;
    delete from public.projects where workspace_id = p_workspace_id and id = p_id;
  elsif p_collection in ('shares', 'feedback', 'team', 'invoices', 'expenses', 'quotes') then
    raise exception 'use_dedicated_operation';
  else
    delete from public.workspace_records
      where workspace_id = p_workspace_id and collection = p_collection and id = p_id
        and (project_id is null or public.has_project_access(p_workspace_id, project_id))
        and (client_id is null or public.has_client_access(p_workspace_id, client_id))
        and (assigned_member_id is null or assigned_member_id in (
          select wm.member_id from public.workspace_members wm where wm.workspace_id = p_workspace_id
            and wm.user_id = (select auth.uid()) and wm.active
        ) or public.member_role(p_workspace_id) in ('founder', 'sales'));
  end if;
  return found;
end
$$;

create function public.create_client_share(
  p_workspace_id uuid, p_client_id text, p_project_id text,
  p_snapshot jsonb, p_feedback_targets jsonb, p_expires_at timestamptz default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  raw_token text := encode(extensions.gen_random_bytes(32), 'hex');
  share_id uuid;
  safe_snapshot jsonb;
begin
  if public.member_role(p_workspace_id) not in ('founder', 'sales')
     or not public.can_write_collection(p_workspace_id, 'shares')
     or not public.has_client_access(p_workspace_id, p_client_id) then raise exception 'forbidden'; end if;
  if p_project_id is not null and not exists (
    select 1 from public.projects p where p.workspace_id = p_workspace_id
      and p.id = p_project_id and p.client_id = p_client_id
  ) then
    raise exception 'invalid_project_scope';
  end if;
  safe_snapshot := public.sanitize_public_snapshot(p_snapshot);
  perform public.validate_feedback_targets(safe_snapshot, p_feedback_targets);
  if p_expires_at is not null and p_expires_at <= now() then raise exception 'invalid_expiry'; end if;
  insert into public.client_shares(
    workspace_id, client_id, project_id, token_hash, snapshot,
    feedback_targets, expires_at, published_at, published_by, created_by
  ) values (
    p_workspace_id, p_client_id, nullif(p_project_id, ''),
    extensions.digest(convert_to(raw_token, 'UTF8'), 'sha256'),
    safe_snapshot, p_feedback_targets,
    p_expires_at, now(), (select auth.uid()), (select auth.uid())
  ) returning id into share_id;
  return jsonb_build_object('id', share_id, 'token', raw_token);
end
$$;

create function public.update_client_share(
  p_workspace_id uuid, p_share_id uuid, p_snapshot jsonb,
  p_feedback_targets jsonb, p_expires_at timestamptz default null,
  p_publish boolean default true
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  safe_snapshot jsonb;
begin
  if public.member_role(p_workspace_id) not in ('founder', 'sales') then raise exception 'forbidden'; end if;
  if p_expires_at is not null and p_expires_at <= now() then raise exception 'invalid_expiry'; end if;
  if p_publish and jsonb_typeof(p_snapshot) is distinct from 'object' then raise exception 'invalid_snapshot'; end if;
  if p_publish then safe_snapshot := public.sanitize_public_snapshot(p_snapshot); else
    select s.snapshot into safe_snapshot from public.client_shares s
    where s.workspace_id = p_workspace_id and s.id = p_share_id;
  end if;
  perform public.validate_feedback_targets(safe_snapshot, p_feedback_targets);
  update public.client_shares set
    snapshot = case when p_publish then safe_snapshot else snapshot end,
    feedback_targets = p_feedback_targets,
    expires_at = p_expires_at,
    published_at = case when p_publish then now() else published_at end,
    published_by = case when p_publish then (select auth.uid()) else published_by end,
    updated_at = now()
  where workspace_id = p_workspace_id and id = p_share_id and revoked_at is null
    and public.has_client_access(workspace_id, client_id);
  if not found then raise exception 'share_not_found'; end if;
end
$$;

create function public.revoke_client_share(p_workspace_id uuid, p_share_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if public.member_role(p_workspace_id) not in ('founder', 'sales') then raise exception 'forbidden'; end if;
  update public.client_shares set revoked_at = now(), updated_at = now()
  where workspace_id = p_workspace_id and id = p_share_id and revoked_at is null
    and public.has_client_access(workspace_id, client_id);
  if not found then raise exception 'share_not_found'; end if;
end
$$;

create function public.rotate_client_share_token(p_workspace_id uuid, p_share_id uuid)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  raw_token text := encode(extensions.gen_random_bytes(32), 'hex');
begin
  if public.member_role(p_workspace_id) not in ('founder', 'sales') then raise exception 'forbidden'; end if;
  update public.client_shares set
    token_hash = extensions.digest(convert_to(raw_token, 'UTF8'), 'sha256'),
    updated_at = now()
  where workspace_id = p_workspace_id and id = p_share_id and revoked_at is null
    and public.has_client_access(workspace_id, client_id);
  if not found then raise exception 'share_not_found'; end if;
  return raw_token;
end
$$;

create function public.enable_client_share(p_workspace_id uuid, p_share_id uuid)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  raw_token text := encode(extensions.gen_random_bytes(32), 'hex');
begin
  if public.member_role(p_workspace_id) not in ('founder', 'sales') then raise exception 'forbidden'; end if;
  update public.client_shares set
    token_hash = extensions.digest(convert_to(raw_token, 'UTF8'), 'sha256'),
    revoked_at = null, updated_at = now()
  where workspace_id = p_workspace_id and id = p_share_id
    and (expires_at is null or expires_at > now())
    and public.has_client_access(workspace_id, client_id);
  if not found then raise exception 'share_not_found_or_expired'; end if;
  return raw_token;
end
$$;

create function public.allocate_invoice_number(p_workspace_id uuid, p_year integer)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  n integer;
begin
  if public.member_role(p_workspace_id) is distinct from 'founder' then raise exception 'forbidden'; end if;
  if p_year not between 2000 and 9999 then raise exception 'invalid_year'; end if;
  insert into public.invoice_sequences(workspace_id, year, next_number)
  values (p_workspace_id, p_year, 2)
  on conflict (workspace_id, year) do update
    set next_number = public.invoice_sequences.next_number + 1
  returning next_number - 1 into n;
  return 'GK-' || p_year::text || '-' || lpad(n::text, 3, '0');
end
$$;

create function public.assign_client_member(
  p_workspace_id uuid, p_client_id text, p_member_id text, p_assigned boolean
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if public.member_role(p_workspace_id) is distinct from 'founder' then raise exception 'forbidden'; end if;
  if not exists (
    select 1 from public.workspace_members wm
    where wm.workspace_id = p_workspace_id and wm.member_id = p_member_id
      and wm.role in ('editor', 'assistant') and wm.active
  ) then raise exception 'invalid_assignee'; end if;
  if p_assigned then
    insert into public.client_assignments(workspace_id, client_id, member_id)
    values (p_workspace_id, p_client_id, p_member_id) on conflict do nothing;
  else
    delete from public.client_assignments
      where workspace_id = p_workspace_id and client_id = p_client_id and member_id = p_member_id;
  end if;
end
$$;

create function public.assign_project_member(
  p_workspace_id uuid, p_project_id text, p_member_id text, p_assigned boolean
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if public.member_role(p_workspace_id) is distinct from 'founder' then raise exception 'forbidden'; end if;
  if not exists (
    select 1 from public.workspace_members wm
    where wm.workspace_id = p_workspace_id and wm.member_id = p_member_id
      and wm.role in ('editor', 'assistant') and wm.active
  ) then raise exception 'invalid_assignee'; end if;
  if p_assigned then
    insert into public.project_assignments(workspace_id, project_id, member_id)
    values (p_workspace_id, p_project_id, p_member_id) on conflict do nothing;
  else
    delete from public.project_assignments
      where workspace_id = p_workspace_id and project_id = p_project_id and member_id = p_member_id;
  end if;
end
$$;

create function public.get_workspace_assignments(p_workspace_id uuid)
returns setof jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if public.member_role(p_workspace_id) is distinct from 'founder' then raise exception 'forbidden'; end if;
  return query
    select jsonb_build_object(
      'type', 'client', 'entityId', ca.client_id, 'memberId', ca.member_id
    ) from public.client_assignments ca where ca.workspace_id = p_workspace_id
    union all
    select jsonb_build_object(
      'type', 'project', 'entityId', pa.project_id, 'memberId', pa.member_id
    ) from public.project_assignments pa where pa.workspace_id = p_workspace_id;
end
$$;

revoke all on function public.get_public_client_share(text) from public;
revoke all on function public.submit_client_feedback(text, text, text, text, text, text) from public;
revoke all on function public.member_role(uuid), public.is_workspace_member(uuid),
  public.has_client_access(uuid, text), public.has_project_access(uuid, text),
  public.can_read_collection(uuid, text), public.can_write_collection(uuid, text),
  public.sanitize_public_snapshot(jsonb), public.validate_feedback_targets(jsonb, jsonb),
  public.create_workspace(text),
  public.get_my_workspaces(),
  public.invite_workspace_member(uuid, text, text),
  public.accept_workspace_invite(text, text), public.get_workspace_config(uuid),
  public.remove_workspace_member(uuid, text),
  public.set_workspace_config(uuid, jsonb), public.get_workspace_records(uuid, text),
  public.put_workspace_record(uuid, text, text, jsonb),
  public.delete_workspace_record(uuid, text, text),
  public.create_client_share(uuid, text, text, jsonb, jsonb, timestamptz),
  public.update_client_share(uuid, uuid, jsonb, jsonb, timestamptz, boolean),
  public.add_team_client_feedback(uuid, uuid, text, text, text, text),
  public.revoke_client_share(uuid, uuid), public.rotate_client_share_token(uuid, uuid),
  public.enable_client_share(uuid, uuid),
  public.allocate_invoice_number(uuid, integer),
  public.assign_client_member(uuid, text, text, boolean),
  public.assign_project_member(uuid, text, text, boolean),
  public.get_workspace_assignments(uuid)
  from public;
grant execute on function public.get_public_client_share(text) to anon, authenticated;
grant execute on function public.submit_client_feedback(text, text, text, text, text, text) to anon, authenticated;
grant execute on function public.member_role(uuid), public.is_workspace_member(uuid),
  public.has_client_access(uuid, text), public.has_project_access(uuid, text),
  public.can_read_collection(uuid, text), public.can_write_collection(uuid, text)
  to authenticated;
grant execute on function public.create_workspace(text), public.invite_workspace_member(uuid, text, text),
  public.accept_workspace_invite(text, text), public.get_my_workspaces(),
  public.remove_workspace_member(uuid, text),
  public.get_workspace_config(uuid),
  public.set_workspace_config(uuid, jsonb), public.get_workspace_records(uuid, text),
  public.put_workspace_record(uuid, text, text, jsonb),
  public.delete_workspace_record(uuid, text, text),
  public.create_client_share(uuid, text, text, jsonb, jsonb, timestamptz),
  public.update_client_share(uuid, uuid, jsonb, jsonb, timestamptz, boolean),
  public.add_team_client_feedback(uuid, uuid, text, text, text, text),
  public.revoke_client_share(uuid, uuid), public.rotate_client_share_token(uuid, uuid),
  public.enable_client_share(uuid, uuid),
  public.allocate_invoice_number(uuid, integer),
  public.assign_client_member(uuid, text, text, boolean),
  public.assign_project_member(uuid, text, text, boolean),
  public.get_workspace_assignments(uuid)
  to authenticated;

-- ==== 202610160001_production_scripts.sql ====
-- Production (the assistant role) runs the shoot day: it reads the scripts of its assigned
-- projects and saves takes and shot ticks on them. Money collections stay closed to it.
-- Record scope is unchanged: put_workspace_record still checks client and project access.

create or replace function public.can_read_collection(p_workspace_id uuid, p_collection text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select case public.member_role(p_workspace_id)
    when 'founder' then true
    when 'sales' then p_collection in (
      'clients', 'projects', 'leads', 'outreach', 'contracts', 'tasks',
      'msgs', 'ideas', 'boards', 'shares', 'feedback', 'quotes', 'team'
    )
    when 'editor' then p_collection in (
      'clients', 'projects', 'tasks', 'msgs', 'ideas', 'boards', 'team'
    )
    when 'assistant' then p_collection in (
      'clients', 'projects', 'tasks', 'msgs', 'ideas', 'boards', 'team'
    )
    else false
  end
$$;

create or replace function public.can_write_collection(p_workspace_id uuid, p_collection text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select case public.member_role(p_workspace_id)
    when 'founder' then true
    when 'sales' then p_collection in (
      'clients', 'projects', 'leads', 'outreach', 'tasks', 'msgs',
      'ideas', 'boards', 'shares', 'feedback', 'quotes'
    )
    when 'editor' then p_collection in (
      'projects', 'tasks', 'msgs', 'ideas', 'boards'
    )
    when 'assistant' then p_collection in ('tasks', 'msgs', 'ideas', 'boards')
    else false
  end
$$;

-- ==== 202610180001_private_config.sql ====
-- Team pay, credentials, role pay defaults and the cash book live in workspace config.
-- Only the founder may read them: strip them for every other role.
create or replace function public.get_workspace_config(p_workspace_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  role_name text := public.member_role(p_workspace_id);
  cfg jsonb;
  safe_packs jsonb;
begin
  if role_name is null then raise exception 'forbidden'; end if;
  select data into cfg from public.workspace_settings where workspace_id = p_workspace_id;
  if role_name = 'founder' then return cfg; end if;
  -- Non-founders get operational offer data, not costs, payroll, tax, cap,
  -- commission, or opening-cash figures.
  cfg := coalesce(cfg, '{}'::jsonb) - array['rates', 'levels', 'teamPrivate', 'rolePay', 'cash']::text[];
  select coalesce(jsonb_object_agg(k, v - 'cost'), '{}'::jsonb)
    into safe_packs from jsonb_each(coalesce(cfg->'packs', '{}'::jsonb)) e(k, v);
  cfg := jsonb_set(cfg, '{packs}', safe_packs, true);
  cfg := jsonb_set(cfg, '{company}',
    coalesce(cfg->'company', '{}'::jsonb) - array['mf', 'legal', 'address', 'invoiceNote']::text[], true);
  return jsonb_set(
    cfg,
    '{rules}',
    coalesce(cfg->'rules', '{}'::jsonb) - array[
      'salary', 'commission', 'finderPct', 'shareClients', 'retainer',
      'retainerFrom', 'sharePayee', 'cap', 'reserve', 'stamp',
      'withholding', 'vat', 'openingCash', 'dueDays', 'extrasDirect',
      'floor', 'adBudget', 'spendApproval'
    ]::text[],
    true
  );
end
$$;

-- ==== 202610180002_shared_config_keys.sql ====
-- Marketing plans and the creative reference library are team data kept in workspace config.
-- set_workspace_config stays founder-only; this writes one shared key for the roles that own it.
create or replace function public.set_workspace_config_key(p_workspace_id uuid, p_key text, p_value jsonb)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  role_name text := public.member_role(p_workspace_id);
begin
  if role_name is null then raise exception 'forbidden'; end if;
  if not (
    (p_key = 'marketing' and role_name in ('founder', 'sales')) or
    (p_key = 'creativeRefs' and role_name in ('founder', 'sales', 'editor', 'assistant'))
  ) then raise exception 'forbidden'; end if;
  insert into public.workspace_settings(workspace_id, data, updated_at)
  values (p_workspace_id, jsonb_build_object(p_key, p_value), now())
  on conflict (workspace_id) do update
    set data = coalesce(public.workspace_settings.data, '{}'::jsonb) || jsonb_build_object(p_key, p_value),
        updated_at = now();
end
$$;

revoke all on function public.set_workspace_config_key(uuid, text, jsonb) from public, anon;
grant execute on function public.set_workspace_config_key(uuid, text, jsonb) to authenticated;

-- ==== 202610260001_client_accounts.sql ====
-- Client accounts: a client signs in with their own email and sees only their own published client page.
-- One Gecko workspace per install: only the first workspace can be created from the app.

create or replace function public.create_workspace(p_name text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  w_id uuid;
  member_key text;
  user_email text;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  user_email := lower(coalesce((select auth.jwt()->>'email'), ''));
  if user_email = '' or not exists (
    select 1 from auth.users u where u.id = (select auth.uid()) and u.email_confirmed_at is not null
  ) then raise exception 'verified_email_required'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('gecko.create_workspace', 0));
  if exists (select 1 from public.workspaces) then raise exception 'workspace_exists'; end if;
  insert into public.workspaces(name) values (trim(p_name)) returning id into w_id;
  member_key := 'm' || left(replace((select auth.uid())::text, '-', ''), 16);
  insert into public.workspace_members(
    workspace_id, member_id, user_id, email, display_name, role
  ) values (
    w_id, member_key, (select auth.uid()), user_email,
    coalesce(nullif(trim((select auth.jwt()->>'user_metadata')::jsonb->>'name'), ''), 'Founder'),
    'founder'
  );
  insert into public.workspace_settings(workspace_id, data) values (w_id, '{}'::jsonb);
  return w_id;
end
$$;

create table public.client_accounts (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.workspaces(id) on delete cascade,
  client_id text not null,
  email text not null check (email ~* '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$'),
  display_name text not null default '' check (length(display_name) <= 120),
  user_id uuid references auth.users(id) on delete set null,
  token_hash bytea unique check (token_hash is null or octet_length(token_hash) = 32),
  expires_at timestamptz,
  accepted_at timestamptz,
  revoked_at timestamptz,
  invited_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  unique (workspace_id, client_id, email),
  foreign key (workspace_id, client_id)
    references public.clients(workspace_id, id) on delete cascade
);
alter table public.client_accounts enable row level security;
revoke all on public.client_accounts from anon, authenticated;

-- Team side: founder or sales (with access to that client) invites a client email. Returns the one-time invite code.
create function public.invite_client_account(p_workspace_id uuid, p_client_id text, p_email text)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  raw_token text;
begin
  if public.member_role(p_workspace_id) not in ('founder', 'sales')
     or not public.has_client_access(p_workspace_id, p_client_id) then raise exception 'forbidden'; end if;
  if p_email is null or p_email !~* '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$' then raise exception 'invalid_invite'; end if;
  raw_token := encode(extensions.gen_random_bytes(32), 'hex');
  insert into public.client_accounts(workspace_id, client_id, email, token_hash, expires_at, invited_by)
  values (p_workspace_id, p_client_id, lower(trim(p_email)),
    extensions.digest(convert_to(raw_token, 'UTF8'), 'sha256'), now() + interval '14 days', (select auth.uid()))
  on conflict (workspace_id, client_id, email) do update set
    token_hash = excluded.token_hash, expires_at = excluded.expires_at,
    revoked_at = null, invited_by = excluded.invited_by,
    accepted_at = case when public.client_accounts.user_id is null then null else public.client_accounts.accepted_at end;
  return raw_token;
end
$$;

create function public.list_client_accounts(p_workspace_id uuid, p_client_id text)
returns setof jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if public.member_role(p_workspace_id) not in ('founder', 'sales')
     or not public.has_client_access(p_workspace_id, p_client_id) then raise exception 'forbidden'; end if;
  return query
    select jsonb_build_object('id', a.id, 'email', a.email, 'name', a.display_name,
      'joined', a.accepted_at is not null and a.user_id is not null,
      'expires', a.expires_at, 'revoked', a.revoked_at is not null, 'createdAt', a.created_at)
    from public.client_accounts a
    where a.workspace_id = p_workspace_id and a.client_id = p_client_id
    order by a.created_at;
end
$$;

create function public.revoke_client_account(p_workspace_id uuid, p_account_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  c_id text;
begin
  select client_id into c_id from public.client_accounts where workspace_id = p_workspace_id and id = p_account_id;
  if c_id is null or public.member_role(p_workspace_id) not in ('founder', 'sales')
     or not public.has_client_access(p_workspace_id, c_id) then raise exception 'forbidden'; end if;
  update public.client_accounts set revoked_at = now(), token_hash = null
  where workspace_id = p_workspace_id and id = p_account_id;
end
$$;

-- Client side: the signed-in client claims the invite sent to their verified email.
create function public.accept_client_invite(p_token text, p_display_name text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  acc public.client_accounts%rowtype;
  user_email text;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  user_email := lower(coalesce((select auth.jwt()->>'email'), ''));
  if p_token is null or length(p_token) <> 64 or not exists (
    select 1 from auth.users u where u.id = (select auth.uid()) and u.email_confirmed_at is not null
  ) then raise exception 'invalid_invite'; end if;
  select * into acc from public.client_accounts
  where token_hash = extensions.digest(convert_to(p_token, 'UTF8'), 'sha256')
    and revoked_at is null and expires_at > now() and email = user_email
  for update;
  if not found then raise exception 'invalid_invite'; end if;
  update public.client_accounts set user_id = (select auth.uid()), accepted_at = now(), token_hash = null,
    display_name = left(coalesce(nullif(trim(p_display_name), ''), display_name), 120)
  where id = acc.id;
  return jsonb_build_object('workspaceId', acc.workspace_id, 'clientId', acc.client_id);
end
$$;

create function public.get_my_client_portals()
returns table (workspace_id uuid, client_id text, brand text)
language sql
stable
security definer
set search_path = ''
as $$
  select a.workspace_id, a.client_id, c.brand
  from public.client_accounts a
  join public.clients c on c.workspace_id = a.workspace_id and c.id = a.client_id
  where a.user_id = (select auth.uid()) and a.accepted_at is not null and a.revoked_at is null
  order by c.brand
$$;

-- The newest live client page (whole-client share preferred) for a client this account belongs to.
create function public.my_client_share_id(p_workspace_id uuid, p_client_id text)
returns uuid
language sql
stable
security definer
set search_path = ''
as $$
  select s.id from public.client_shares s
  where s.workspace_id = p_workspace_id and s.client_id = p_client_id
    and s.revoked_at is null and (s.expires_at is null or s.expires_at > now())
    and exists (
      select 1 from public.client_accounts a
      where a.workspace_id = p_workspace_id and a.client_id = p_client_id
        and a.user_id = (select auth.uid()) and a.accepted_at is not null and a.revoked_at is null
    )
  order by (s.project_id is null) desc, s.published_at desc
  limit 1
$$;

create function public.get_my_client_share(p_workspace_id uuid, p_client_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  s public.client_shares%rowtype;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  select * into s from public.client_shares where id = public.my_client_share_id(p_workspace_id, p_client_id);
  if not found then return null; end if;
  return jsonb_build_object(
    'enabled', true,
    'snapshot', jsonb_build_object(
      'v', s.snapshot->'v', 'brand', s.snapshot->'brand', 'contact', s.snapshot->'contact',
      'company', s.snapshot->'company', 'lang', s.snapshot->'lang', 'title', s.snapshot->'title',
      'sections', s.snapshot->'sections', 'projects', s.snapshot->'projects',
      'invoices', s.snapshot->'invoices', 'boards', s.snapshot->'boards'
    ),
    'publishedAt', s.published_at
  );
end
$$;

create function public.submit_my_client_feedback(
  p_workspace_id uuid, p_client_id text, p_kind text, p_target text, p_text text, p_project_id text default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.client_shares%rowtype;
  f_id uuid;
  feedback_project text;
  who_name text;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  if p_kind not in ('comment', 'approve', 'changes')
     or p_target is null or length(p_target) not between 1 and 256
     or p_text is null or length(p_text) > 4000 then
    raise exception 'invalid_feedback';
  end if;
  select * into s from public.client_shares where id = public.my_client_share_id(p_workspace_id, p_client_id);
  if not found or p_target = 'other' or not (s.feedback_targets ? p_target)
     or not coalesce(s.feedback_targets->p_target, '[]'::jsonb) @> jsonb_build_array(p_kind) then
    raise exception 'invalid_share_or_target';
  end if;
  feedback_project := coalesce(nullif(p_project_id, ''), s.project_id);
  if feedback_project is not null and (
    (s.project_id is not null and feedback_project <> s.project_id)
    or not exists (
      select 1 from jsonb_array_elements(coalesce(s.snapshot->'projects', '[]'::jsonb)) as projects(project)
      where project->>'id' = feedback_project
    )
  ) then raise exception 'invalid_feedback_project'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(s.id::text, 0));
  if (
    select count(*) from public.client_feedback f
    where f.share_id = s.id and f.created_at > now() - interval '1 hour'
  ) >= 30 then raise exception 'feedback_rate_limited'; end if;
  select left(coalesce(nullif(a.display_name, ''), a.email), 120) into who_name
  from public.client_accounts a
  where a.workspace_id = p_workspace_id and a.client_id = p_client_id and a.user_id = (select auth.uid())
  limit 1;
  insert into public.client_feedback(workspace_id, share_id, client_id, project_id, kind, target, text, who)
  values (s.workspace_id, s.id, s.client_id, feedback_project, p_kind, p_target, p_text, coalesce(who_name, 'Client'))
  returning id into f_id;
  return f_id;
end
$$;

revoke all on function public.invite_client_account(uuid, text, text), public.list_client_accounts(uuid, text),
  public.revoke_client_account(uuid, uuid), public.accept_client_invite(text, text),
  public.get_my_client_portals(), public.my_client_share_id(uuid, text),
  public.get_my_client_share(uuid, text),
  public.submit_my_client_feedback(uuid, text, text, text, text, text)
  from public, anon, authenticated;
grant execute on function public.invite_client_account(uuid, text, text), public.list_client_accounts(uuid, text),
  public.revoke_client_account(uuid, uuid), public.accept_client_invite(text, text),
  public.get_my_client_portals(), public.get_my_client_share(uuid, text),
  public.submit_my_client_feedback(uuid, text, text, text, text, text)
  to authenticated;

-- ==== 202610290001_client_onboarding.sql ====
-- Client onboarding: one sheet per client, filled by the client in their portal (signed in, or through their live page link)
-- and by the team in the client workspace. Answers are merged key by key, so two people can type at the same time.

create table public.client_onboarding (
  workspace_id uuid not null,
  client_id text not null,
  data jsonb not null default '{}'::jsonb check (jsonb_typeof(data) = 'object'),
  updated_at timestamptz not null default now(),
  sent_at timestamptz,
  primary key (workspace_id, client_id),
  foreign key (workspace_id, client_id) references public.clients(workspace_id, id) on delete cascade
);
alter table public.client_onboarding enable row level security;
revoke all on public.client_onboarding from anon, authenticated;

-- Who may read and write a client's sheet: the founder or sales with access to the client, or a signed-in account of that client.
create function public.can_onboard(p_workspace_id uuid, p_client_id text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select (public.member_role(p_workspace_id) in ('founder', 'sales') and public.has_client_access(p_workspace_id, p_client_id))
    or exists (
      select 1 from public.client_accounts a
      where a.workspace_id = p_workspace_id and a.client_id = p_client_id
        and a.user_id = (select auth.uid()) and a.accepted_at is not null and a.revoked_at is null
    )
$$;

-- The client behind a live page link, or nothing.
create function public.onboarding_share_client(p_token text)
returns table (workspace_id uuid, client_id text)
language sql
stable
security definer
set search_path = ''
as $$
  select s.workspace_id, s.client_id from public.client_shares s
  where p_token is not null and length(p_token) between 40 and 128
    and s.token_hash = extensions.digest(convert_to(p_token, 'UTF8'), 'sha256')
    and s.revoked_at is null and (s.expires_at is null or s.expires_at > now())
  limit 1
$$;

create function public.onboarding_row(p_workspace_id uuid, p_client_id text)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(
    (select jsonb_build_object('data', o.data, 'updatedAt', o.updated_at, 'sentAt', o.sent_at)
     from public.client_onboarding o where o.workspace_id = p_workspace_id and o.client_id = p_client_id),
    jsonb_build_object('data', '{}'::jsonb, 'updatedAt', null, 'sentAt', null))
$$;

-- Merge changed answers (a key set to null is removed). p_sent marks the sheet as sent to Gecko.
create function public.onboarding_merge(p_workspace_id uuid, p_client_id text, p_patch jsonb, p_sent boolean)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
begin
  if p_patch is null or jsonb_typeof(p_patch) <> 'object' or pg_catalog.pg_column_size(p_patch) > 200000 then
    raise exception 'invalid_onboarding';
  end if;
  insert into public.client_onboarding(workspace_id, client_id, data, sent_at)
  values (p_workspace_id, p_client_id, jsonb_strip_nulls(p_patch), case when p_sent then now() end)
  on conflict (workspace_id, client_id) do update set
    data = jsonb_strip_nulls(public.client_onboarding.data || p_patch),
    updated_at = now(),
    sent_at = case when p_sent then now() else public.client_onboarding.sent_at end;
  if pg_catalog.pg_column_size((select o.data from public.client_onboarding o
      where o.workspace_id = p_workspace_id and o.client_id = p_client_id)) > 400000 then
    raise exception 'onboarding_too_large';
  end if;
  return public.onboarding_row(p_workspace_id, p_client_id);
end
$$;

-- Team or signed-in client.
create function public.get_client_onboarding(p_workspace_id uuid, p_client_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not public.can_onboard(p_workspace_id, p_client_id) then raise exception 'forbidden'; end if;
  return public.onboarding_row(p_workspace_id, p_client_id);
end
$$;

create function public.save_client_onboarding(p_workspace_id uuid, p_client_id text, p_patch jsonb, p_sent boolean default false)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not public.can_onboard(p_workspace_id, p_client_id) then raise exception 'forbidden'; end if;
  return public.onboarding_merge(p_workspace_id, p_client_id, p_patch, coalesce(p_sent, false));
end
$$;

-- Anyone holding the client's live page link.
create function public.get_shared_onboarding(p_token text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  w uuid; c text;
begin
  select s.workspace_id, s.client_id into w, c from public.onboarding_share_client(p_token) s;
  if w is null then raise exception 'invalid_share'; end if;
  return public.onboarding_row(w, c);
end
$$;

create function public.save_shared_onboarding(p_token text, p_patch jsonb, p_sent boolean default false)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  w uuid; c text;
begin
  select s.workspace_id, s.client_id into w, c from public.onboarding_share_client(p_token) s;
  if w is null then raise exception 'invalid_share'; end if;
  return public.onboarding_merge(w, c, p_patch, coalesce(p_sent, false));
end
$$;

revoke all on function public.can_onboard(uuid, text), public.onboarding_share_client(text), public.onboarding_row(uuid, text),
  public.onboarding_merge(uuid, text, jsonb, boolean), public.get_client_onboarding(uuid, text),
  public.save_client_onboarding(uuid, text, jsonb, boolean), public.get_shared_onboarding(text),
  public.save_shared_onboarding(text, jsonb, boolean)
  from public, anon, authenticated;
grant execute on function public.get_client_onboarding(uuid, text), public.save_client_onboarding(uuid, text, jsonb, boolean)
  to authenticated;
grant execute on function public.get_shared_onboarding(text), public.save_shared_onboarding(text, jsonb, boolean)
  to anon, authenticated;

-- ==== 202610300001_leads_table.sql ====
-- Leads get their own table with real columns instead of a JSON blob in workspace_records.
-- The new app reads and writes this table directly, guarded by row level security.
-- The current app keeps working: get/put/delete_workspace_record route the 'leads' collection here.

create table public.leads (
  workspace_id uuid not null references public.workspaces(id) on delete cascade,
  id text not null check (length(id) between 1 and 128),
  brand text not null check (length(trim(brand)) between 1 and 160),
  stage text not null default 'prospect' check (stage in (
    'prospect', 'contacted', 'conversation', 'meeting_booked', 'qualified',
    'proposal_sent', 'negotiation', 'accepted', 'signed', 'won', 'lost', 'nurture'
  )),
  channel text check (length(channel) <= 60),
  contact text check (length(contact) <= 160),
  handle text check (length(handle) <= 160),
  phone text check (length(phone) <= 60),
  whatsapp text check (length(whatsapp) <= 60),
  url text check (length(url) <= 500),
  sector text check (length(sector) <= 120),
  pack text check (length(pack) <= 60),
  value numeric(12, 3) check (value >= 0),
  client_id text,
  owner_member_id text,
  next_step text check (length(next_step) <= 500),
  next_date date,
  lost_reason text check (length(lost_reason) <= 60),
  qualification boolean[] not null default '{}' check (cardinality(qualification) <= 12),
  history jsonb not null default '[]' check (jsonb_typeof(history) = 'array'),
  log jsonb not null default '[]' check (jsonb_typeof(log) = 'array'),
  -- Fields the old app stored that have no column yet; kept so nothing is lost.
  extra jsonb not null default '{}' check (jsonb_typeof(extra) = 'object'),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (workspace_id, id),
  foreign key (workspace_id, client_id)
    references public.clients(workspace_id, id) on delete set null (client_id),
  foreign key (workspace_id, owner_member_id)
    references public.workspace_members(workspace_id, member_id) on delete set null (owner_member_id)
);

create index leads_workspace_stage on public.leads(workspace_id, stage);

create function public.touch_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end
$$;

create trigger leads_touch before update on public.leads
  for each row execute function public.touch_updated_at();

alter table public.leads enable row level security;
revoke all on public.leads from public, anon, authenticated;
grant select, insert, update, delete on public.leads to authenticated;

create policy leads_read on public.leads for select to authenticated
  using (
    public.can_read_collection(workspace_id, 'leads')
    and (client_id is null or public.has_client_access(workspace_id, client_id))
  );
create policy leads_insert on public.leads for insert to authenticated
  with check (
    public.can_write_collection(workspace_id, 'leads')
    and (client_id is null or public.has_client_access(workspace_id, client_id))
  );
create policy leads_update on public.leads for update to authenticated
  using (
    public.can_write_collection(workspace_id, 'leads')
    and (client_id is null or public.has_client_access(workspace_id, client_id))
  )
  with check (
    public.can_write_collection(workspace_id, 'leads')
    and (client_id is null or public.has_client_access(workspace_id, client_id))
  );
create policy leads_delete on public.leads for delete to authenticated
  using (
    public.can_write_collection(workspace_id, 'leads')
    and (client_id is null or public.has_client_access(workspace_id, client_id))
  );

-- The JSON shape the current app uses, built from a row.
create function public.lead_to_json(l public.leads)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select l.extra || jsonb_build_object(
    'id', l.id, 'brand', l.brand, 'stage', l.stage,
    'channel', coalesce(l.channel, ''), 'contact', coalesce(l.contact, ''),
    'handle', coalesce(l.handle, ''), 'phone', coalesce(l.phone, ''),
    'whatsapp', coalesce(l.whatsapp, ''), 'url', coalesce(l.url, ''),
    'sector', coalesce(l.sector, ''), 'pack', coalesce(l.pack, ''),
    'value', l.value, 'owner', coalesce(l.owner_member_id, ''),
    'next', coalesce(l.next_step, ''), 'nextDate', coalesce(l.next_date::text, ''),
    'lostReason', coalesce(l.lost_reason, ''), 'q', to_jsonb(l.qualification),
    'history', l.history, 'log', l.log
  ) || case when l.client_id is null then '{}'::jsonb else jsonb_build_object('clientId', l.client_id) end
$$;

-- A row from the current app's JSON shape. Unknown fields go to `extra`; an owner who is not an active member is dropped.
create function public.lead_from_json(p_workspace_id uuid, p_id text, p_data jsonb)
returns public.leads
language plpgsql
stable
set search_path = ''
as $$
declare
  l public.leads;
  next_date_text text := nullif(p_data->>'nextDate', '');
  value_json jsonb := p_data->'value';
begin
  if next_date_text is not null and next_date_text !~ '^\d{4}-\d{2}-\d{2}$' then
    raise exception 'invalid_lead';
  end if;
  if value_json is not null and jsonb_typeof(value_json) not in ('number', 'null')
     and not (jsonb_typeof(value_json) = 'string' and (value_json #>> '{}') in ('', '0')) then
    raise exception 'invalid_lead';
  end if;
  l.workspace_id := p_workspace_id;
  l.id := p_id;
  l.brand := trim(coalesce(p_data->>'brand', ''));
  l.stage := coalesce(nullif(p_data->>'stage', ''), 'prospect');
  l.channel := nullif(p_data->>'channel', '');
  l.contact := nullif(p_data->>'contact', '');
  l.handle := nullif(p_data->>'handle', '');
  l.phone := nullif(p_data->>'phone', '');
  l.whatsapp := nullif(p_data->>'whatsapp', '');
  l.url := nullif(p_data->>'url', '');
  l.sector := nullif(p_data->>'sector', '');
  l.pack := nullif(p_data->>'pack', '');
  l.value := case when jsonb_typeof(value_json) = 'number' then (value_json #>> '{}')::numeric end;
  l.client_id := nullif(p_data->>'clientId', '');
  l.owner_member_id := (
    select wm.member_id from public.workspace_members wm
    where wm.workspace_id = p_workspace_id and wm.member_id = nullif(p_data->>'owner', '') and wm.active
  );
  l.next_step := nullif(p_data->>'next', '');
  l.next_date := next_date_text::date;
  l.lost_reason := nullif(p_data->>'lostReason', '');
  l.qualification := coalesce(
    (select array_agg(x::boolean) from jsonb_array_elements_text(
      case when jsonb_typeof(p_data->'q') = 'array' then p_data->'q' else '[]' end) as q(x)),
    '{}'
  );
  l.history := case when jsonb_typeof(p_data->'history') = 'array' then p_data->'history' else '[]' end;
  l.log := case when jsonb_typeof(p_data->'log') = 'array' then p_data->'log' else '[]' end;
  l.extra := p_data - array[
    'id', 'brand', 'stage', 'channel', 'contact', 'handle', 'phone', 'whatsapp', 'url',
    'sector', 'pack', 'value', 'clientId', 'owner', 'next', 'nextDate', 'lostReason',
    'q', 'history', 'log'
  ]::text[];
  l.created_at := now();
  l.updated_at := now();
  return l;
end
$$;

-- Copy existing leads across. The old rows stay in workspace_records untouched, as a backup.
insert into public.leads
select (public.lead_from_json(r.workspace_id, r.id, r.data)).*
from public.workspace_records r
where r.collection = 'leads'
on conflict (workspace_id, id) do nothing;
update public.leads l set created_at = r.created_at, updated_at = r.updated_at
from public.workspace_records r
where r.collection = 'leads' and r.workspace_id = l.workspace_id and r.id = l.id;

-- The current app's record functions: the originals keep handling every other collection.
alter function public.get_workspace_records(uuid, text) rename to get_workspace_records_base;
alter function public.put_workspace_record(uuid, text, text, jsonb) rename to put_workspace_record_base;
alter function public.delete_workspace_record(uuid, text, text) rename to delete_workspace_record_base;

create function public.get_workspace_records(p_workspace_id uuid, p_collection text)
returns setof jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if p_collection <> 'leads' then
    return query select * from public.get_workspace_records_base(p_workspace_id, p_collection);
    return;
  end if;
  if public.member_role(p_workspace_id) is null
     or not public.can_read_collection(p_workspace_id, 'leads') then raise exception 'forbidden'; end if;
  return query
    select public.lead_to_json(l) from public.leads l
    where l.workspace_id = p_workspace_id
      and (l.client_id is null or public.has_client_access(l.workspace_id, l.client_id));
end
$$;

create function public.put_workspace_record(
  p_workspace_id uuid, p_collection text, p_id text, p_data jsonb
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  l public.leads;
begin
  if p_collection <> 'leads' then
    return public.put_workspace_record_base(p_workspace_id, p_collection, p_id, p_data);
  end if;
  if public.member_role(p_workspace_id) is null
     or not public.can_write_collection(p_workspace_id, 'leads') then raise exception 'forbidden'; end if;
  if p_id is null or length(p_id) not between 1 and 128
     or jsonb_typeof(p_data) is distinct from 'object' then raise exception 'invalid_record'; end if;
  if p_data ? 'id' and p_data->>'id' <> p_id then raise exception 'id_mismatch'; end if;
  l := public.lead_from_json(p_workspace_id, p_id, p_data);
  if length(l.brand) not between 1 and 160 or l.stage not in (
    'prospect', 'contacted', 'conversation', 'meeting_booked', 'qualified',
    'proposal_sent', 'negotiation', 'accepted', 'signed', 'won', 'lost', 'nurture'
  ) then raise exception 'invalid_lead'; end if;
  if l.client_id is not null and not public.has_client_access(p_workspace_id, l.client_id) then
    raise exception 'forbidden_client';
  end if;
  if exists (
    select 1 from public.leads o where o.workspace_id = p_workspace_id and o.id = p_id
      and o.client_id is not null and not public.has_client_access(p_workspace_id, o.client_id)
  ) then raise exception 'forbidden_record'; end if;
  insert into public.leads values (l.*)
  on conflict (workspace_id, id) do update set
    brand = excluded.brand, stage = excluded.stage, channel = excluded.channel,
    contact = excluded.contact, handle = excluded.handle, phone = excluded.phone,
    whatsapp = excluded.whatsapp, url = excluded.url, sector = excluded.sector,
    pack = excluded.pack, value = excluded.value, client_id = excluded.client_id,
    owner_member_id = excluded.owner_member_id, next_step = excluded.next_step,
    next_date = excluded.next_date, lost_reason = excluded.lost_reason,
    qualification = excluded.qualification, history = excluded.history,
    log = excluded.log, extra = excluded.extra;
  select * into l from public.leads where workspace_id = p_workspace_id and id = p_id;
  return public.lead_to_json(l);
end
$$;

create function public.delete_workspace_record(
  p_workspace_id uuid, p_collection text, p_id text
)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
begin
  if p_collection <> 'leads' then
    return public.delete_workspace_record_base(p_workspace_id, p_collection, p_id);
  end if;
  if public.member_role(p_workspace_id) is null
     or not public.can_write_collection(p_workspace_id, 'leads') then raise exception 'forbidden'; end if;
  delete from public.leads
  where workspace_id = p_workspace_id and id = p_id
    and (client_id is null or public.has_client_access(workspace_id, client_id));
  return found;
end
$$;

revoke all on function public.get_workspace_records_base(uuid, text),
  public.put_workspace_record_base(uuid, text, text, jsonb),
  public.delete_workspace_record_base(uuid, text, text),
  public.lead_to_json(public.leads), public.lead_from_json(uuid, text, jsonb),
  public.touch_updated_at()
  from public, anon, authenticated;
revoke all on function public.get_workspace_records(uuid, text),
  public.put_workspace_record(uuid, text, text, jsonb),
  public.delete_workspace_record(uuid, text, text)
  from public, anon;
grant execute on function public.get_workspace_records(uuid, text),
  public.put_workspace_record(uuid, text, text, jsonb),
  public.delete_workspace_record(uuid, text, text)
  to authenticated;

-- ==== 202610310001_client_portal.sql ====
-- Client portal: the campaign overview each client sees, and the concepts Gecko and the client write,
-- discuss and approve together. The team reads and writes these tables directly under row level security.
-- Clients never touch the tables: they go through the get_my_portal and client_* functions below,
-- which check that the signed-in person holds a live account for that client.

-- ---------- checks used by the tables ----------

create function public.portal_items_ok(p_items text[])
returns boolean
language sql
immutable
set search_path = ''
as $$
  select cardinality(p_items) <= 20
    and coalesce((select bool_and(length(trim(x)) between 1 and 200) from unnest(p_items) as items(x)), true)
$$;

-- Milestones: [{"label": "Shoot", "date": "2026-11-12", "done": false}, ...]
create function public.portal_milestones_ok(p_items jsonb)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select jsonb_typeof(p_items) = 'array'
    and jsonb_array_length(p_items) <= 20
    and coalesce((
      select bool_and(
        jsonb_typeof(m) = 'object'
        and jsonb_typeof(m->'label') = 'string'
        and length(trim(m->>'label')) between 1 and 120
        and (m->'date' is null or jsonb_typeof(m->'date') = 'null'
             or (jsonb_typeof(m->'date') = 'string' and (m->>'date') ~ '^\d{4}-\d{2}-\d{2}$'))
        and (m->'done' is null or jsonb_typeof(m->'done') = 'boolean')
        and (select count(*) from jsonb_object_keys(m)) <= 3
      )
      from jsonb_array_elements(p_items) as items(m)
    ), true)
$$;

-- ---------- the campaign overview ----------

create table public.client_portals (
  workspace_id uuid not null,
  client_id text not null,
  campaign text not null default '' check (length(campaign) <= 160),
  summary text not null default '' check (length(summary) <= 2000),
  included text[] not null default '{}' check (public.portal_items_ok(included)),
  shoot_date date,
  shoot_place text not null default '' check (length(shoot_place) <= 200),
  next_step text not null default '' check (length(next_step) <= 500),
  milestones jsonb not null default '[]' check (public.portal_milestones_ok(milestones)),
  price numeric(12, 3) check (price >= 0),
  deposit_status text not null default 'due' check (deposit_status in ('due', 'paid')),
  balance_status text not null default 'later' check (balance_status in ('later', 'due', 'paid')),
  updated_at timestamptz not null default now(),
  primary key (workspace_id, client_id),
  foreign key (workspace_id, client_id) references public.clients(workspace_id, id) on delete cascade
);

create trigger client_portals_touch before update on public.client_portals
  for each row execute function public.touch_updated_at();

alter table public.client_portals enable row level security;
revoke all on public.client_portals from public, anon, authenticated;
grant select, insert, update, delete on public.client_portals to authenticated;

-- The overview carries the price, so like the money screens it stays with the founder and the client lead.
create policy client_portals_read on public.client_portals for select to authenticated
  using (public.member_role(workspace_id) in ('founder', 'sales') and public.has_client_access(workspace_id, client_id));
create policy client_portals_insert on public.client_portals for insert to authenticated
  with check (public.member_role(workspace_id) in ('founder', 'sales') and public.has_client_access(workspace_id, client_id));
create policy client_portals_update on public.client_portals for update to authenticated
  using (public.member_role(workspace_id) in ('founder', 'sales') and public.has_client_access(workspace_id, client_id))
  with check (public.member_role(workspace_id) in ('founder', 'sales') and public.has_client_access(workspace_id, client_id));
create policy client_portals_delete on public.client_portals for delete to authenticated
  using (public.member_role(workspace_id) in ('founder', 'sales') and public.has_client_access(workspace_id, client_id));

-- ---------- concepts ----------
-- status: draft (team only), review (waiting for the client), changes (the client asked for changes),
-- approved (the client approved this version), idea (written by the client, not a concept yet).

create table public.concepts (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null,
  client_id text not null,
  title text not null check (length(trim(title)) between 1 and 160),
  format text not null default 'reel' check (format in ('reel', 'carousel', 'static', 'other')),
  body text not null default '' check (length(body) <= 10000),
  refs text not null default '' check (length(refs) <= 2000),
  position integer not null default 0 check (position between 0 and 100000),
  from_client boolean not null default false,
  status text not null default 'draft' check (status in ('draft', 'review', 'changes', 'approved', 'idea')),
  version integer not null default 1 check (version between 1 and 10000),
  approved_version integer,
  approved_at timestamptz,
  approved_by text check (length(approved_by) <= 120),
  created_by uuid references auth.users(id) on delete set null,
  author_name text not null default '' check (length(author_name) <= 120),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  foreign key (workspace_id, client_id) references public.clients(workspace_id, id) on delete cascade,
  check ((status = 'approved') = (approved_at is not null)),
  check ((status = 'approved') = (approved_version is not null)),
  check (status <> 'idea' or from_client)
);

create index concepts_client on public.concepts(workspace_id, client_id, position);

create table public.concept_notes (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null,
  client_id text not null,
  concept_id uuid not null references public.concepts(id) on delete cascade,
  kind text not null default 'comment' check (kind in ('comment', 'approve', 'changes')),
  from_client boolean not null default false,
  author_user uuid references auth.users(id) on delete set null,
  author_name text not null default '' check (length(author_name) <= 120),
  body text not null default '' check (length(body) <= 4000),
  version integer not null default 1,
  created_at timestamptz not null default now(),
  foreign key (workspace_id, client_id) references public.clients(workspace_id, id) on delete cascade,
  check (kind = 'comment' or from_client),
  check (kind <> 'comment' or length(trim(body)) > 0)
);

create index concept_notes_concept on public.concept_notes(concept_id, created_at);

-- The signed-in team member's name, for the record of who wrote what.
create function public.my_member_name(p_workspace_id uuid)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select left(coalesce(nullif(trim(wm.display_name), ''), wm.email), 120)
  from public.workspace_members wm
  where wm.workspace_id = p_workspace_id and wm.user_id = (select auth.uid()) and wm.active
  limit 1
$$;

-- Rules for team writes (requests run as the authenticated role). The client functions below run as the
-- table owner and set every field themselves, so these rules do not apply to them. The trigger runs as the
-- caller (security invoker) so current_user tells the two apart.
create function public.concepts_guard()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
begin
  if current_user <> 'authenticated' then
    new.updated_at := now();
    return new;
  end if;
  if tg_op = 'INSERT' then
    if new.status not in ('draft', 'review') then raise exception 'client_only'; end if;
    new.from_client := false;
    new.version := 1;
    new.approved_version := null;
    new.approved_at := null;
    new.approved_by := null;
    new.created_by := (select auth.uid());
    new.author_name := coalesce(public.my_member_name(new.workspace_id), '');
    new.created_at := now();
    new.updated_at := now();
    return new;
  end if;
  -- UPDATE: who wrote it, when and which client never change.
  new.id := old.id;
  new.workspace_id := old.workspace_id;
  new.client_id := old.client_id;
  new.from_client := old.from_client;
  new.created_by := old.created_by;
  new.author_name := old.author_name;
  new.created_at := old.created_at;
  -- Only the client can approve or ask for changes; the approval record is theirs.
  if new.status is distinct from old.status and new.status in ('approved', 'changes', 'idea') then
    raise exception 'client_only';
  end if;
  new.approved_version := old.approved_version;
  new.approved_at := old.approved_at;
  new.approved_by := old.approved_by;
  if (new.title, new.format, new.body, new.refs) is distinct from (old.title, old.format, old.body, old.refs) then
    new.version := old.version + 1;
    -- A changed concept goes back to the client: an old approval no longer covers it.
    if old.status in ('approved', 'changes') and new.status = old.status then new.status := 'review'; end if;
  else
    new.version := old.version;
  end if;
  if new.status <> 'approved' then
    new.approved_version := null;
    new.approved_at := null;
    new.approved_by := null;
  end if;
  new.updated_at := now();
  return new;
end
$$;

create trigger concepts_guard before insert or update on public.concepts
  for each row execute function public.concepts_guard();

create function public.concept_notes_guard()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
declare
  c public.concepts%rowtype;
begin
  if current_user <> 'authenticated' then return new; end if;
  select * into c from public.concepts where id = new.concept_id;
  if not found or c.workspace_id <> new.workspace_id or c.client_id <> new.client_id then
    raise exception 'invalid_note';
  end if;
  if new.kind <> 'comment' then raise exception 'client_only'; end if;
  new.from_client := false;
  new.author_user := (select auth.uid());
  new.author_name := coalesce(public.my_member_name(new.workspace_id), '');
  new.version := c.version;
  new.created_at := now();
  return new;
end
$$;

create trigger concept_notes_guard before insert on public.concept_notes
  for each row execute function public.concept_notes_guard();

alter table public.concepts enable row level security;
alter table public.concept_notes enable row level security;
revoke all on public.concepts, public.concept_notes from public, anon, authenticated;
grant select, insert, update, delete on public.concepts to authenticated;
grant select, insert, delete on public.concept_notes to authenticated;

create policy concepts_read on public.concepts for select to authenticated
  using (public.member_role(workspace_id) is not null and public.has_client_access(workspace_id, client_id));
create policy concepts_insert on public.concepts for insert to authenticated
  with check (public.member_role(workspace_id) in ('founder', 'sales', 'editor') and public.has_client_access(workspace_id, client_id));
create policy concepts_update on public.concepts for update to authenticated
  using (public.member_role(workspace_id) in ('founder', 'sales', 'editor') and public.has_client_access(workspace_id, client_id))
  with check (public.member_role(workspace_id) in ('founder', 'sales', 'editor') and public.has_client_access(workspace_id, client_id));
create policy concepts_delete on public.concepts for delete to authenticated
  using (public.member_role(workspace_id) in ('founder', 'sales', 'editor') and public.has_client_access(workspace_id, client_id));

create policy concept_notes_read on public.concept_notes for select to authenticated
  using (public.member_role(workspace_id) is not null and public.has_client_access(workspace_id, client_id));
create policy concept_notes_insert on public.concept_notes for insert to authenticated
  with check (public.member_role(workspace_id) in ('founder', 'sales', 'editor') and public.has_client_access(workspace_id, client_id));
-- Team members can take back their own comments; the client's approvals and requests stay on record.
create policy concept_notes_delete on public.concept_notes for delete to authenticated
  using (author_user = (select auth.uid()) and not from_client and public.member_role(workspace_id) is not null);

-- ---------- what the client can do ----------

-- The signed-in person's live account for this client, or nothing.
create function public.my_client_account(p_workspace_id uuid, p_client_id text)
returns public.client_accounts
language sql
stable
security definer
set search_path = ''
as $$
  select a.* from public.client_accounts a
  where a.workspace_id = p_workspace_id and a.client_id = p_client_id
    and a.user_id = (select auth.uid()) and a.accepted_at is not null and a.revoked_at is null
  limit 1
$$;

create function public.concept_to_json(c public.concepts)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select jsonb_build_object(
    'id', c.id, 'title', c.title, 'format', c.format, 'body', c.body, 'refs', c.refs,
    'position', c.position, 'fromClient', c.from_client, 'status', c.status, 'version', c.version,
    'approvedVersion', c.approved_version, 'approvedAt', c.approved_at, 'approvedBy', c.approved_by,
    'authorName', c.author_name, 'createdAt', c.created_at, 'updatedAt', c.updated_at,
    'notes', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', n.id, 'kind', n.kind, 'fromClient', n.from_client, 'authorName', n.author_name,
        'body', n.body, 'version', n.version, 'createdAt', n.created_at
      ) order by n.created_at)
      from public.concept_notes n where n.concept_id = c.id
    ), '[]'::jsonb)
  )
$$;

-- Everything the portal shows: the overview, every concept the team shared (never drafts), and the client's ideas.
create function public.get_my_portal(p_workspace_id uuid, p_client_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  acc public.client_accounts;
  p public.client_portals%rowtype;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  acc := public.my_client_account(p_workspace_id, p_client_id);
  if acc.id is null then raise exception 'forbidden'; end if;
  select * into p from public.client_portals where workspace_id = p_workspace_id and client_id = p_client_id;
  return jsonb_build_object(
    'brand', (select c.brand from public.clients c where c.workspace_id = p_workspace_id and c.id = p_client_id),
    'me', left(coalesce(nullif(trim(acc.display_name), ''), acc.email), 120),
    'overview', case when p.client_id is null then null else jsonb_build_object(
      'campaign', p.campaign, 'summary', p.summary, 'included', to_jsonb(p.included),
      'shootDate', p.shoot_date, 'shootPlace', p.shoot_place, 'nextStep', p.next_step,
      'milestones', p.milestones, 'price', p.price,
      'depositStatus', p.deposit_status, 'balanceStatus', p.balance_status, 'updatedAt', p.updated_at
    ) end,
    'concepts', coalesce((
      select jsonb_agg(public.concept_to_json(c) order by c.position, c.created_at)
      from public.concepts c
      where c.workspace_id = p_workspace_id and c.client_id = p_client_id and c.status <> 'draft'
    ), '[]'::jsonb)
  );
end
$$;

-- Approve, ask for changes, or comment. Approving needs the version the client is looking at,
-- so nobody approves a concept that changed since they read it.
create function public.client_concept_note(
  p_workspace_id uuid, p_client_id text, p_concept_id uuid, p_kind text, p_body text, p_version integer
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  acc public.client_accounts;
  c public.concepts%rowtype;
  who text;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  acc := public.my_client_account(p_workspace_id, p_client_id);
  if acc.id is null then raise exception 'forbidden'; end if;
  if p_kind not in ('comment', 'approve', 'changes') or p_body is null or length(p_body) > 4000
     or (p_kind in ('comment', 'changes') and length(trim(p_body)) = 0) then
    raise exception 'invalid_note';
  end if;
  select * into c from public.concepts
  where id = p_concept_id and workspace_id = p_workspace_id and client_id = p_client_id and status <> 'draft'
  for update;
  if not found then raise exception 'invalid_note'; end if;
  if p_kind <> 'comment' and (c.status not in ('review', 'changes') or c.version is distinct from p_version) then
    raise exception 'concept_changed';
  end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('gecko.notes.' || acc.id::text, 0));
  if (select count(*) from public.concept_notes n
      where n.workspace_id = p_workspace_id and n.client_id = p_client_id and n.from_client
        and n.created_at > now() - interval '1 hour') >= 60 then
    raise exception 'feedback_rate_limited';
  end if;
  who := left(coalesce(nullif(trim(acc.display_name), ''), acc.email), 120);
  insert into public.concept_notes(workspace_id, client_id, concept_id, kind, from_client, author_user, author_name, body, version)
  values (p_workspace_id, p_client_id, c.id, p_kind, true, (select auth.uid()), who, trim(p_body), c.version);
  if p_kind = 'approve' then
    update public.concepts set status = 'approved', approved_version = c.version, approved_at = now(), approved_by = who
    where id = c.id returning * into c;
  elsif p_kind = 'changes' then
    update public.concepts set status = 'changes', approved_version = null, approved_at = null, approved_by = null
    where id = c.id returning * into c;
  end if;
  return public.concept_to_json(c);
end
$$;

-- The client writes or edits one of their own ideas (p_id null adds a new one). Ideas the team
-- has already taken into a concept can no longer be edited by the client.
create function public.client_save_idea(
  p_workspace_id uuid, p_client_id text, p_id uuid, p_title text, p_body text, p_refs text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  acc public.client_accounts;
  c public.concepts%rowtype;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  acc := public.my_client_account(p_workspace_id, p_client_id);
  if acc.id is null then raise exception 'forbidden'; end if;
  if p_title is null or length(trim(p_title)) not between 1 and 160
     or coalesce(length(p_body), 0) > 10000 or coalesce(length(p_refs), 0) > 2000 then
    raise exception 'invalid_idea';
  end if;
  if p_id is null then
    perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('gecko.ideas.' || acc.id::text, 0));
    if (select count(*) from public.concepts x
        where x.workspace_id = p_workspace_id and x.client_id = p_client_id and x.from_client) >= 200 then
      raise exception 'too_many_ideas';
    end if;
    insert into public.concepts(workspace_id, client_id, title, body, refs, position, from_client, status, created_by, author_name)
    values (p_workspace_id, p_client_id, trim(p_title), coalesce(p_body, ''), coalesce(p_refs, ''),
      coalesce((select max(x.position) + 1 from public.concepts x
        where x.workspace_id = p_workspace_id and x.client_id = p_client_id), 0),
      true, 'idea', (select auth.uid()), left(coalesce(nullif(trim(acc.display_name), ''), acc.email), 120))
    returning * into c;
  else
    update public.concepts set title = trim(p_title), body = coalesce(p_body, ''), refs = coalesce(p_refs, ''),
      version = version + 1
    where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id
      and from_client and status = 'idea' and created_by = (select auth.uid())
    returning * into c;
    if not found then raise exception 'invalid_idea'; end if;
  end if;
  return public.concept_to_json(c);
end
$$;

create function public.client_delete_idea(p_workspace_id uuid, p_client_id text, p_id uuid)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  acc public.client_accounts;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  acc := public.my_client_account(p_workspace_id, p_client_id);
  if acc.id is null then raise exception 'forbidden'; end if;
  delete from public.concepts
  where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id
    and from_client and status = 'idea' and created_by = (select auth.uid());
  return found;
end
$$;

revoke all on function public.portal_items_ok(text[]), public.portal_milestones_ok(jsonb),
  public.my_member_name(uuid), public.concepts_guard(), public.concept_notes_guard(),
  public.my_client_account(uuid, text), public.concept_to_json(public.concepts),
  public.get_my_portal(uuid, text),
  public.client_concept_note(uuid, text, uuid, text, text, integer),
  public.client_save_idea(uuid, text, uuid, text, text, text),
  public.client_delete_idea(uuid, text, uuid)
  from public, anon, authenticated;
-- The table checks and triggers call these, so every role that writes the tables needs them.
grant execute on function public.portal_items_ok(text[]), public.portal_milestones_ok(jsonb),
  public.my_member_name(uuid), public.concepts_guard(), public.concept_notes_guard() to authenticated;
grant execute on function public.get_my_portal(uuid, text),
  public.client_concept_note(uuid, text, uuid, text, text, integer),
  public.client_save_idea(uuid, text, uuid, text, text, text),
  public.client_delete_idea(uuid, text, uuid)
  to authenticated;

-- ==== 202611010001_videos.sql ====
-- Videos: each cut the team shares with the client. The client watches a watermarked preview
-- (Cloudflare Stream, signed links only), approves it or asks for changes, and downloads the clean
-- final file (Cloudflare R2) once the balance is paid. The files live at Cloudflare; this table only
-- holds their ids. The app's worker asks video_media_access before it hands out any link.

create table public.videos (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null,
  client_id text not null,
  concept_id uuid references public.concepts(id) on delete set null,
  title text not null check (length(trim(title)) between 1 and 160),
  position integer not null default 0 check (position between 0 and 100000),
  status text not null default 'draft' check (status in ('draft', 'review', 'changes', 'approved')),
  version integer not null default 1 check (version between 1 and 10000),
  -- Cloudflare Stream id of the watermarked preview.
  preview_uid text check (preview_uid ~ '^[0-9a-f]{32}$'),
  -- R2 object of the clean final, always under <workspace>/<client>/.
  final_key text check (length(final_key) <= 400),
  final_name text check (length(final_name) <= 200),
  final_size bigint check (final_size >= 0),
  approved_version integer,
  approved_at timestamptz,
  approved_by text check (length(approved_by) <= 120),
  created_by uuid references auth.users(id) on delete set null,
  author_name text not null default '' check (length(author_name) <= 120),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  foreign key (workspace_id, client_id) references public.clients(workspace_id, id) on delete cascade,
  check ((status = 'approved') = (approved_at is not null)),
  check ((status = 'approved') = (approved_version is not null)),
  -- Nothing reaches the client without a preview to watch.
  check (status = 'draft' or preview_uid is not null),
  check (final_key is null or starts_with(final_key, workspace_id::text || '/' || client_id || '/')),
  check ((final_key is null) = (final_name is null))
);

create index videos_client on public.videos(workspace_id, client_id, position);

create table public.video_notes (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null,
  client_id text not null,
  video_id uuid not null references public.videos(id) on delete cascade,
  kind text not null default 'comment' check (kind in ('comment', 'approve', 'changes')),
  from_client boolean not null default false,
  author_user uuid references auth.users(id) on delete set null,
  author_name text not null default '' check (length(author_name) <= 120),
  body text not null default '' check (length(body) <= 4000),
  version integer not null default 1,
  created_at timestamptz not null default now(),
  foreign key (workspace_id, client_id) references public.clients(workspace_id, id) on delete cascade,
  check (kind = 'comment' or from_client),
  check (kind <> 'comment' or length(trim(body)) > 0)
);

create index video_notes_video on public.video_notes(video_id, created_at);

-- Rules for team writes, as for concepts: requests from the app run as the authenticated role,
-- the client functions run as the owner and set every field themselves.
create function public.videos_guard()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
begin
  if current_user <> 'authenticated' then
    new.updated_at := now();
    return new;
  end if;
  if new.concept_id is not null and not exists (
    select 1 from public.concepts c
    where c.id = new.concept_id and c.workspace_id = new.workspace_id and c.client_id = new.client_id
  ) then
    raise exception 'invalid_video';
  end if;
  if tg_op = 'INSERT' then
    if new.status not in ('draft', 'review') then raise exception 'client_only'; end if;
    new.version := 1;
    new.approved_version := null;
    new.approved_at := null;
    new.approved_by := null;
    new.created_by := (select auth.uid());
    new.author_name := coalesce(public.my_member_name(new.workspace_id), '');
    new.created_at := now();
    new.updated_at := now();
    return new;
  end if;
  new.id := old.id;
  new.workspace_id := old.workspace_id;
  new.client_id := old.client_id;
  new.created_by := old.created_by;
  new.author_name := old.author_name;
  new.created_at := old.created_at;
  if new.status is distinct from old.status and new.status in ('approved', 'changes') then
    raise exception 'client_only';
  end if;
  new.approved_version := old.approved_version;
  new.approved_at := old.approved_at;
  new.approved_by := old.approved_by;
  -- A new cut is a new version, and it goes back to the client: an old approval no longer covers it.
  if new.preview_uid is distinct from old.preview_uid and old.preview_uid is not null then
    new.version := old.version + 1;
    if old.status in ('approved', 'changes') and new.status = old.status then new.status := 'review'; end if;
  else
    new.version := old.version;
  end if;
  if new.status <> 'approved' then
    new.approved_version := null;
    new.approved_at := null;
    new.approved_by := null;
  end if;
  new.updated_at := now();
  return new;
end
$$;

create trigger videos_guard before insert or update on public.videos
  for each row execute function public.videos_guard();

create function public.video_notes_guard()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v public.videos%rowtype;
begin
  if current_user <> 'authenticated' then return new; end if;
  select * into v from public.videos where id = new.video_id;
  if not found or v.workspace_id <> new.workspace_id or v.client_id <> new.client_id then
    raise exception 'invalid_note';
  end if;
  if new.kind <> 'comment' then raise exception 'client_only'; end if;
  new.from_client := false;
  new.author_user := (select auth.uid());
  new.author_name := coalesce(public.my_member_name(new.workspace_id), '');
  new.version := v.version;
  new.created_at := now();
  return new;
end
$$;

create trigger video_notes_guard before insert on public.video_notes
  for each row execute function public.video_notes_guard();

alter table public.videos enable row level security;
alter table public.video_notes enable row level security;
revoke all on public.videos, public.video_notes from public, anon, authenticated;
grant select, insert, update, delete on public.videos to authenticated;
grant select, insert, delete on public.video_notes to authenticated;

create policy videos_read on public.videos for select to authenticated
  using (public.member_role(workspace_id) is not null and public.has_client_access(workspace_id, client_id));
create policy videos_insert on public.videos for insert to authenticated
  with check (public.member_role(workspace_id) in ('founder', 'sales', 'editor') and public.has_client_access(workspace_id, client_id));
create policy videos_update on public.videos for update to authenticated
  using (public.member_role(workspace_id) in ('founder', 'sales', 'editor') and public.has_client_access(workspace_id, client_id))
  with check (public.member_role(workspace_id) in ('founder', 'sales', 'editor') and public.has_client_access(workspace_id, client_id));
create policy videos_delete on public.videos for delete to authenticated
  using (public.member_role(workspace_id) in ('founder', 'sales', 'editor') and public.has_client_access(workspace_id, client_id));

create policy video_notes_read on public.video_notes for select to authenticated
  using (public.member_role(workspace_id) is not null and public.has_client_access(workspace_id, client_id));
create policy video_notes_insert on public.video_notes for insert to authenticated
  with check (public.member_role(workspace_id) in ('founder', 'sales', 'editor') and public.has_client_access(workspace_id, client_id));
create policy video_notes_delete on public.video_notes for delete to authenticated
  using (author_user = (select auth.uid()) and not from_client and public.member_role(workspace_id) is not null);

-- ---------- what the client can do ----------

-- Whether the client has paid the balance, which unlocks the final files.
create function public.balance_paid(p_workspace_id uuid, p_client_id text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((
    select p.balance_status = 'paid' from public.client_portals p
    where p.workspace_id = p_workspace_id and p.client_id = p_client_id
  ), false)
$$;

create function public.video_to_json(v public.videos)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'id', v.id, 'title', v.title, 'position', v.position, 'status', v.status, 'version', v.version,
    'hasPreview', v.preview_uid is not null, 'hasFinal', v.final_key is not null,
    'finalName', v.final_name, 'finalSize', v.final_size,
    'approvedVersion', v.approved_version, 'approvedAt', v.approved_at, 'approvedBy', v.approved_by,
    'authorName', v.author_name, 'createdAt', v.created_at, 'updatedAt', v.updated_at,
    'conceptTitle', (select c.title from public.concepts c where c.id = v.concept_id and c.status <> 'draft'),
    'notes', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', n.id, 'kind', n.kind, 'fromClient', n.from_client, 'authorName', n.author_name,
        'body', n.body, 'version', n.version, 'createdAt', n.created_at
      ) order by n.created_at)
      from public.video_notes n where n.video_id = v.id
    ), '[]'::jsonb)
  )
$$;

-- Every video the team shared (never drafts), and whether the finals can be downloaded yet.
create function public.get_my_videos(p_workspace_id uuid, p_client_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  acc public.client_accounts;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  acc := public.my_client_account(p_workspace_id, p_client_id);
  if acc.id is null then raise exception 'forbidden'; end if;
  return jsonb_build_object(
    'balancePaid', public.balance_paid(p_workspace_id, p_client_id),
    'videos', coalesce((
      select jsonb_agg(public.video_to_json(v) order by v.position, v.created_at)
      from public.videos v
      where v.workspace_id = p_workspace_id and v.client_id = p_client_id and v.status <> 'draft'
    ), '[]'::jsonb)
  );
end
$$;

-- Approve, ask for changes, or comment on the version the client watched.
create function public.client_video_note(
  p_workspace_id uuid, p_client_id text, p_video_id uuid, p_kind text, p_body text, p_version integer
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  acc public.client_accounts;
  v public.videos%rowtype;
  who text;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  acc := public.my_client_account(p_workspace_id, p_client_id);
  if acc.id is null then raise exception 'forbidden'; end if;
  if p_kind not in ('comment', 'approve', 'changes') or p_body is null or length(p_body) > 4000
     or (p_kind in ('comment', 'changes') and length(trim(p_body)) = 0) then
    raise exception 'invalid_note';
  end if;
  select * into v from public.videos
  where id = p_video_id and workspace_id = p_workspace_id and client_id = p_client_id and status <> 'draft'
  for update;
  if not found then raise exception 'invalid_note'; end if;
  if p_kind <> 'comment' and (v.status not in ('review', 'changes') or v.version is distinct from p_version) then
    raise exception 'video_changed';
  end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('gecko.notes.' || acc.id::text, 0));
  if (select count(*) from public.video_notes n
      where n.workspace_id = p_workspace_id and n.client_id = p_client_id and n.from_client
        and n.created_at > now() - interval '1 hour') >= 60 then
    raise exception 'feedback_rate_limited';
  end if;
  who := left(coalesce(nullif(trim(acc.display_name), ''), acc.email), 120);
  insert into public.video_notes(workspace_id, client_id, video_id, kind, from_client, author_user, author_name, body, version)
  values (p_workspace_id, p_client_id, v.id, p_kind, true, (select auth.uid()), who, trim(p_body), v.version);
  if p_kind = 'approve' then
    update public.videos set status = 'approved', approved_version = v.version, approved_at = now(), approved_by = who
    where id = v.id returning * into v;
  elsif p_kind = 'changes' then
    update public.videos set status = 'changes', approved_version = null, approved_at = null, approved_by = null
    where id = v.id returning * into v;
  end if;
  return public.video_to_json(v);
end
$$;

-- What the app's worker may do with one video's files for the signed-in person. Team members on the
-- client can watch, upload and download. A client can watch what was shared with them, and download
-- the final once the balance is paid. Anyone else gets 'forbidden'.
create function public.video_media_access(p_video_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v public.videos%rowtype;
  role_name text;
  is_client boolean;
  download boolean;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  select * into v from public.videos where id = p_video_id;
  if not found then raise exception 'forbidden'; end if;
  role_name := public.member_role(v.workspace_id);
  if role_name is not null and public.has_client_access(v.workspace_id, v.client_id) then
    is_client := false;
    download := v.final_key is not null;
  elsif v.status <> 'draft' and (public.my_client_account(v.workspace_id, v.client_id)).id is not null then
    is_client := true;
    download := v.final_key is not null and public.balance_paid(v.workspace_id, v.client_id);
  else
    raise exception 'forbidden';
  end if;
  return jsonb_build_object(
    'workspaceId', v.workspace_id,
    'clientId', v.client_id,
    'videoId', v.id,
    'who', case when is_client then 'client' else 'team' end,
    'previewUid', v.preview_uid,
    'canUpload', not is_client and role_name in ('founder', 'sales', 'editor'),
    'canDownload', download,
    'finalKey', case when download then v.final_key end,
    'finalName', case when download then v.final_name end
  );
end
$$;

revoke all on function public.videos_guard(), public.video_notes_guard(),
  public.balance_paid(uuid, text), public.video_to_json(public.videos),
  public.get_my_videos(uuid, text),
  public.client_video_note(uuid, text, uuid, text, text, integer),
  public.video_media_access(uuid)
  from public, anon, authenticated;
grant execute on function public.videos_guard(), public.video_notes_guard() to authenticated;
grant execute on function public.get_my_videos(uuid, text),
  public.client_video_note(uuid, text, uuid, text, text, integer),
  public.video_media_access(uuid)
  to authenticated;

-- ==== 202611010002_team_reads_clients.sql ====
-- The Clients screen, a client's page and the Team screen read the client list straight from this table, but phase 0
-- revoked every privilege on it, so the read failed with "permission denied" and the screens showed an error.
-- Signed-in people may now read the plain columns. Row level security (clients_assigned_read) still limits each person
-- to the clients they can access, and the data column stays behind the role-aware RPCs.
grant select (workspace_id, id, brand, created_at, updated_at) on public.clients to authenticated;

-- ==== 202611020001_scripts.sql ====
-- Scripts: the written reel, in the shape it will be filmed. Two or three hook options, then the body as beats
-- (what we see, what we hear, the words on screen), then the call to action. The team writes them; the client
-- picks a hook, comments on any line, and approves. Every version the client is shown is frozen in
-- script_versions, so the client can see exactly what changed, and an approval always names the version it covers.

-- ---------- checks ----------

-- A list of lines: [{"see": "...", "hear": "...", "text": "..."}, ...], each field optional, at most p_max lines.
create function public.script_lines_ok(p_lines jsonb, p_max integer)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select jsonb_typeof(p_lines) = 'array'
    and jsonb_array_length(p_lines) <= p_max
    and coalesce((
      select bool_and(
        jsonb_typeof(l) = 'object'
        and (select count(*) from jsonb_object_keys(l)) <= 3
        and (select bool_and(k in ('see', 'hear', 'text')) from jsonb_object_keys(l) as keys(k))
        and (l->'see' is null or (jsonb_typeof(l->'see') = 'string' and length(l->>'see') <= 1000))
        and (l->'hear' is null or (jsonb_typeof(l->'hear') = 'string' and length(l->>'hear') <= 1000))
        and (l->'text' is null or (jsonb_typeof(l->'text') = 'string' and length(l->>'text') <= 300))
      )
      from jsonb_array_elements(p_lines) as lines(l)
    ), true)
$$;

-- ---------- scripts ----------
-- status: draft (team only), review (waiting for the client), changes (the client asked for changes),
-- approved (the client approved this version, with the hook they picked). An approved script is locked:
-- editing it makes a new version that goes back to the client.

create table public.scripts (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null,
  client_id text not null,
  concept_id uuid references public.concepts(id) on delete set null,
  title text not null check (length(trim(title)) between 1 and 160),
  style text not null default 'talking-head'
    check (style in ('talking-head', 'demo', 'problem-fix', 'skit', 'ugc', 'voiceover', 'other')),
  seconds integer not null default 30 check (seconds between 5 and 180),
  goal text not null default '' check (length(goal) <= 300),
  hooks jsonb not null default '[]' check (public.script_lines_ok(hooks, 3)),
  beats jsonb not null default '[]' check (public.script_lines_ok(beats, 40)),
  cta text not null default '' check (length(cta) <= 300),
  position integer not null default 0 check (position between 0 and 100000),
  status text not null default 'draft' check (status in ('draft', 'review', 'changes', 'approved')),
  version integer not null default 1 check (version between 1 and 10000),
  hook integer check (hook between 0 and 2),
  approved_version integer,
  approved_at timestamptz,
  approved_by text check (length(approved_by) <= 120),
  created_by uuid references auth.users(id) on delete set null,
  author_name text not null default '' check (length(author_name) <= 120),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  foreign key (workspace_id, client_id) references public.clients(workspace_id, id) on delete cascade,
  check ((status = 'approved') = (approved_at is not null)),
  check ((status = 'approved') = (approved_version is not null))
);

create index scripts_client on public.scripts(workspace_id, client_id, position);

-- What the client was shown, version by version. Written only by the trigger below.
create table public.script_versions (
  script_id uuid not null references public.scripts(id) on delete cascade,
  workspace_id uuid not null,
  client_id text not null,
  version integer not null,
  content jsonb not null,
  created_at timestamptz not null default now(),
  primary key (script_id, version)
);

-- line: which part a comment is about (hook-0..hook-2, beat-0..beat-39, goal, cta), or null for the whole script.
create table public.script_notes (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null,
  client_id text not null,
  script_id uuid not null references public.scripts(id) on delete cascade,
  kind text not null default 'comment' check (kind in ('comment', 'approve', 'changes')),
  line text check (line ~ '^(hook-[0-2]|beat-([0-9]|[1-3][0-9])|goal|cta)$'),
  hook integer check (hook between 0 and 2),
  from_client boolean not null default false,
  author_user uuid references auth.users(id) on delete set null,
  author_name text not null default '' check (length(author_name) <= 120),
  body text not null default '' check (length(body) <= 4000),
  version integer not null default 1,
  created_at timestamptz not null default now(),
  foreign key (workspace_id, client_id) references public.clients(workspace_id, id) on delete cascade,
  check (kind = 'comment' or from_client),
  check (kind <> 'comment' or length(trim(body)) > 0)
);

create index script_notes_script on public.script_notes(script_id, created_at);

create function public.script_content(s public.scripts)
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select jsonb_build_object(
    'title', s.title, 'style', s.style, 'seconds', s.seconds, 'goal', s.goal,
    'hooks', s.hooks, 'beats', s.beats, 'cta', s.cta
  )
$$;

-- Team writes run as the authenticated role; the client function below runs as the owner and sets every field
-- itself, so these rules only bind the team. Same pattern as concepts_guard.
create function public.scripts_guard()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
begin
  if current_user <> 'authenticated' then
    new.updated_at := now();
    return new;
  end if;
  if new.concept_id is not null and not exists (
    select 1 from public.concepts c
    where c.id = new.concept_id and c.workspace_id = new.workspace_id and c.client_id = new.client_id
  ) then
    raise exception 'invalid_script';
  end if;
  if tg_op = 'INSERT' then
    if new.status not in ('draft', 'review') then raise exception 'client_only'; end if;
    new.version := 1;
    new.hook := null;
    new.approved_version := null;
    new.approved_at := null;
    new.approved_by := null;
    new.created_by := (select auth.uid());
    new.author_name := coalesce(public.my_member_name(new.workspace_id), '');
    new.created_at := now();
    new.updated_at := now();
    return new;
  end if;
  new.id := old.id;
  new.workspace_id := old.workspace_id;
  new.client_id := old.client_id;
  new.created_by := old.created_by;
  new.author_name := old.author_name;
  new.created_at := old.created_at;
  if new.status is distinct from old.status and new.status in ('approved', 'changes') then
    raise exception 'client_only';
  end if;
  new.hook := old.hook;
  new.approved_version := old.approved_version;
  new.approved_at := old.approved_at;
  new.approved_by := old.approved_by;
  if public.script_content(new) is distinct from public.script_content(old) then
    new.version := old.version + 1;
    -- A changed script goes back to the client: the old approval no longer covers it.
    if old.status in ('approved', 'changes') and new.status = old.status then new.status := 'review'; end if;
  else
    new.version := old.version;
  end if;
  if new.status <> 'approved' then
    new.hook := null;
    new.approved_version := null;
    new.approved_at := null;
    new.approved_by := null;
  end if;
  new.updated_at := now();
  return new;
end
$$;

create trigger scripts_guard before insert or update on public.scripts
  for each row execute function public.scripts_guard();

-- Freeze each version the client can see. A draft is never kept; the version it becomes when shared is.
create function public.scripts_keep_version()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.status <> 'draft' and (tg_op = 'INSERT' or old.status = 'draft' or old.version <> new.version) then
    insert into public.script_versions(script_id, workspace_id, client_id, version, content)
    values (new.id, new.workspace_id, new.client_id, new.version, public.script_content(new))
    on conflict (script_id, version) do update set content = excluded.content, created_at = now();
  end if;
  return null;
end
$$;

create trigger scripts_keep_version after insert or update on public.scripts
  for each row execute function public.scripts_keep_version();

create function public.script_notes_guard()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
declare
  s public.scripts%rowtype;
begin
  if current_user <> 'authenticated' then return new; end if;
  select * into s from public.scripts where id = new.script_id;
  if not found or s.workspace_id <> new.workspace_id or s.client_id <> new.client_id then
    raise exception 'invalid_note';
  end if;
  if new.kind <> 'comment' then raise exception 'client_only'; end if;
  new.from_client := false;
  new.hook := null;
  new.author_user := (select auth.uid());
  new.author_name := coalesce(public.my_member_name(new.workspace_id), '');
  new.version := s.version;
  new.created_at := now();
  return new;
end
$$;

create trigger script_notes_guard before insert on public.script_notes
  for each row execute function public.script_notes_guard();

alter table public.scripts enable row level security;
alter table public.script_versions enable row level security;
alter table public.script_notes enable row level security;
revoke all on public.scripts, public.script_versions, public.script_notes from public, anon, authenticated;
grant select, insert, update, delete on public.scripts to authenticated;
grant select on public.script_versions to authenticated;
grant select, insert, delete on public.script_notes to authenticated;

create policy scripts_read on public.scripts for select to authenticated
  using (public.member_role(workspace_id) is not null and public.has_client_access(workspace_id, client_id));
create policy scripts_insert on public.scripts for insert to authenticated
  with check (public.member_role(workspace_id) in ('founder', 'sales', 'editor') and public.has_client_access(workspace_id, client_id));
create policy scripts_update on public.scripts for update to authenticated
  using (public.member_role(workspace_id) in ('founder', 'sales', 'editor') and public.has_client_access(workspace_id, client_id))
  with check (public.member_role(workspace_id) in ('founder', 'sales', 'editor') and public.has_client_access(workspace_id, client_id));
create policy scripts_delete on public.scripts for delete to authenticated
  using (public.member_role(workspace_id) in ('founder', 'sales', 'editor') and public.has_client_access(workspace_id, client_id));

create policy script_versions_read on public.script_versions for select to authenticated
  using (public.member_role(workspace_id) is not null and public.has_client_access(workspace_id, client_id));

create policy script_notes_read on public.script_notes for select to authenticated
  using (public.member_role(workspace_id) is not null and public.has_client_access(workspace_id, client_id));
create policy script_notes_insert on public.script_notes for insert to authenticated
  with check (public.member_role(workspace_id) in ('founder', 'sales', 'editor') and public.has_client_access(workspace_id, client_id));
create policy script_notes_delete on public.script_notes for delete to authenticated
  using (author_user = (select auth.uid()) and not from_client and public.member_role(workspace_id) is not null);

-- ---------- what the client sees and does ----------

create function public.script_to_json(s public.scripts)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select public.script_content(s) || jsonb_build_object(
    'id', s.id, 'conceptId', s.concept_id, 'position', s.position, 'status', s.status, 'version', s.version,
    'hook', s.hook, 'approvedVersion', s.approved_version, 'approvedAt', s.approved_at, 'approvedBy', s.approved_by,
    'authorName', s.author_name, 'createdAt', s.created_at, 'updatedAt', s.updated_at,
    -- The version the client saw before this one, so the portal can show what changed.
    'previous', (
      select v.content from public.script_versions v
      where v.script_id = s.id and v.version < s.version
      order by v.version desc limit 1
    ),
    'notes', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', n.id, 'kind', n.kind, 'line', n.line, 'hook', n.hook, 'fromClient', n.from_client,
        'authorName', n.author_name, 'body', n.body, 'version', n.version, 'createdAt', n.created_at
      ) order by n.created_at)
      from public.script_notes n where n.script_id = s.id
    ), '[]'::jsonb)
  )
$$;

-- The portal, now with scripts. Same as before plus the 'scripts' key (never drafts).
create or replace function public.get_my_portal(p_workspace_id uuid, p_client_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  acc public.client_accounts;
  p public.client_portals%rowtype;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  acc := public.my_client_account(p_workspace_id, p_client_id);
  if acc.id is null then raise exception 'forbidden'; end if;
  select * into p from public.client_portals where workspace_id = p_workspace_id and client_id = p_client_id;
  return jsonb_build_object(
    'brand', (select c.brand from public.clients c where c.workspace_id = p_workspace_id and c.id = p_client_id),
    'me', left(coalesce(nullif(trim(acc.display_name), ''), acc.email), 120),
    'overview', case when p.client_id is null then null else jsonb_build_object(
      'campaign', p.campaign, 'summary', p.summary, 'included', to_jsonb(p.included),
      'shootDate', p.shoot_date, 'shootPlace', p.shoot_place, 'nextStep', p.next_step,
      'milestones', p.milestones, 'price', p.price,
      'depositStatus', p.deposit_status, 'balanceStatus', p.balance_status, 'updatedAt', p.updated_at
    ) end,
    'concepts', coalesce((
      select jsonb_agg(public.concept_to_json(c) order by c.position, c.created_at)
      from public.concepts c
      where c.workspace_id = p_workspace_id and c.client_id = p_client_id and c.status <> 'draft'
    ), '[]'::jsonb),
    'scripts', coalesce((
      select jsonb_agg(public.script_to_json(s) order by s.position, s.created_at)
      from public.scripts s
      where s.workspace_id = p_workspace_id and s.client_id = p_client_id and s.status <> 'draft'
    ), '[]'::jsonb)
  );
end
$$;

-- Approve (with the hook picked), ask for changes, or comment on the whole script or one line. Approving and
-- asking for changes name the version the client read, so nobody signs off on a script that changed under them.
create function public.client_script_note(
  p_workspace_id uuid, p_client_id text, p_script_id uuid, p_kind text, p_body text, p_version integer,
  p_line text, p_hook integer
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  acc public.client_accounts;
  s public.scripts%rowtype;
  who text;
  hooks integer;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  acc := public.my_client_account(p_workspace_id, p_client_id);
  if acc.id is null then raise exception 'forbidden'; end if;
  if p_kind not in ('comment', 'approve', 'changes') or p_body is null or length(p_body) > 4000
     or (p_kind in ('comment', 'changes') and length(trim(p_body)) = 0)
     or (p_line is not null and p_line !~ '^(hook-[0-2]|beat-([0-9]|[1-3][0-9])|goal|cta)$')
     or (p_line is not null and p_kind = 'approve') then
    raise exception 'invalid_note';
  end if;
  select * into s from public.scripts
  where id = p_script_id and workspace_id = p_workspace_id and client_id = p_client_id and status <> 'draft'
  for update;
  if not found then raise exception 'invalid_note'; end if;
  if p_kind <> 'comment' and (s.status not in ('review', 'changes') or s.version is distinct from p_version) then
    raise exception 'script_changed';
  end if;
  hooks := jsonb_array_length(s.hooks);
  if p_kind = 'approve' then
    if hooks > 1 and (p_hook is null or p_hook < 0 or p_hook >= hooks) then raise exception 'hook_required'; end if;
    if hooks <= 1 then p_hook := case when hooks = 1 then 0 else null end; end if;
  else
    p_hook := null;
  end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('gecko.notes.' || acc.id::text, 0));
  if (select count(*) from public.script_notes n
      where n.workspace_id = p_workspace_id and n.client_id = p_client_id and n.from_client
        and n.created_at > now() - interval '1 hour') >= 120 then
    raise exception 'feedback_rate_limited';
  end if;
  who := left(coalesce(nullif(trim(acc.display_name), ''), acc.email), 120);
  insert into public.script_notes(workspace_id, client_id, script_id, kind, line, hook, from_client, author_user, author_name, body, version)
  values (p_workspace_id, p_client_id, s.id, p_kind, p_line, p_hook, true, (select auth.uid()), who, trim(p_body), s.version);
  if p_kind = 'approve' then
    update public.scripts set status = 'approved', hook = p_hook, approved_version = s.version, approved_at = now(), approved_by = who
    where id = s.id returning * into s;
  elsif p_kind = 'changes' then
    update public.scripts set status = 'changes', hook = null, approved_version = null, approved_at = null, approved_by = null
    where id = s.id returning * into s;
  end if;
  return public.script_to_json(s);
end
$$;

revoke all on function public.script_lines_ok(jsonb, integer), public.script_content(public.scripts),
  public.scripts_guard(), public.scripts_keep_version(), public.script_notes_guard(),
  public.script_to_json(public.scripts),
  public.client_script_note(uuid, text, uuid, text, text, integer, text, integer)
  from public, anon, authenticated;
grant execute on function public.script_lines_ok(jsonb, integer), public.script_content(public.scripts),
  public.scripts_guard(), public.scripts_keep_version(), public.script_notes_guard() to authenticated;
grant execute on function public.client_script_note(uuid, text, uuid, text, text, integer, text, integer)
  to authenticated;
-- create or replace keeps the old grants on get_my_portal; restate them so a fresh project matches.
revoke all on function public.get_my_portal(uuid, text) from public, anon;
grant execute on function public.get_my_portal(uuid, text) to authenticated;

-- ==== 202611020002_shared_space_and_invites.sql ====
-- The shared space: what Gecko and the client both fill in.
-- Brand notes: one short living page of do's and don'ts per client, edited by both sides.
-- References: links either side drops in ("this hook", "this light", "never this"), each with a note.
-- Requests: anything not tied to a script or a reel. Each gets an answer from Gecko and closes.
-- The team reads and writes the tables under row level security; clients go through the client_* functions.

-- ---------- brand notes ----------

create table public.client_brand_notes (
  workspace_id uuid not null,
  client_id text not null,
  body text not null default '' check (length(body) <= 8000),
  updated_by_name text not null default '' check (length(updated_by_name) <= 120),
  updated_at timestamptz not null default now(),
  primary key (workspace_id, client_id),
  foreign key (workspace_id, client_id) references public.clients(workspace_id, id) on delete cascade
);

create function public.brand_notes_guard()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
begin
  if current_user = 'authenticated' then
    new.updated_by_name := coalesce(public.my_member_name(new.workspace_id), '');
  end if;
  new.updated_at := now();
  return new;
end
$$;

create trigger client_brand_notes_guard before insert or update on public.client_brand_notes
  for each row execute function public.brand_notes_guard();

-- ---------- references and requests ----------

create table public.shared_items (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null,
  client_id text not null,
  kind text not null check (kind in ('reference', 'request')),
  title text not null default '' check (length(title) <= 160),
  body text not null default '' check (length(body) <= 4000),
  url text not null default '' check (length(url) <= 1000 and (url = '' or url ~* '^https?://\S+$')),
  status text check (status in ('open', 'answered', 'closed')),
  answer text not null default '' check (length(answer) <= 4000),
  answered_by text not null default '' check (length(answered_by) <= 120),
  answered_at timestamptz,
  from_client boolean not null default false,
  created_by uuid references auth.users(id) on delete set null,
  author_name text not null default '' check (length(author_name) <= 120),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  foreign key (workspace_id, client_id) references public.clients(workspace_id, id) on delete cascade,
  check ((kind = 'request') = (status is not null)),
  check (kind <> 'request' or length(trim(body)) > 0),
  check (kind <> 'reference' or length(trim(url)) > 0 or length(trim(body)) > 0)
);

create index shared_items_client on public.shared_items(workspace_id, client_id, created_at);

-- Team writes: the database sets who wrote it, and answering a request stamps who answered and when.
create function public.shared_items_guard()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
begin
  if current_user <> 'authenticated' then
    new.updated_at := now();
    return new;
  end if;
  if tg_op = 'INSERT' then
    if new.kind = 'request' then raise exception 'client_only'; end if;
    new.from_client := false;
    new.status := null;
    new.answer := '';
    new.answered_by := '';
    new.answered_at := null;
    new.created_by := (select auth.uid());
    new.author_name := coalesce(public.my_member_name(new.workspace_id), '');
    new.created_at := now();
    new.updated_at := now();
    return new;
  end if;
  new.id := old.id;
  new.workspace_id := old.workspace_id;
  new.client_id := old.client_id;
  new.kind := old.kind;
  new.from_client := old.from_client;
  new.created_by := old.created_by;
  new.author_name := old.author_name;
  new.created_at := old.created_at;
  if old.from_client then
    -- The team answers or closes a client's item but never rewrites what the client wrote.
    new.title := old.title;
    new.body := old.body;
    new.url := old.url;
  end if;
  if old.kind = 'request' then
    if new.answer is distinct from old.answer then
      new.answered_by := coalesce(public.my_member_name(new.workspace_id), '');
      new.answered_at := now();
      if new.status = 'open' and length(trim(new.answer)) > 0 then new.status := 'answered'; end if;
    else
      new.answered_by := old.answered_by;
      new.answered_at := old.answered_at;
    end if;
  else
    new.status := null;
  end if;
  new.updated_at := now();
  return new;
end
$$;

create trigger shared_items_guard before insert or update on public.shared_items
  for each row execute function public.shared_items_guard();

alter table public.client_brand_notes enable row level security;
alter table public.shared_items enable row level security;
revoke all on public.client_brand_notes, public.shared_items from public, anon, authenticated;
grant select, insert, update on public.client_brand_notes to authenticated;
grant select, insert, update, delete on public.shared_items to authenticated;

create policy brand_notes_read on public.client_brand_notes for select to authenticated
  using (public.member_role(workspace_id) is not null and public.has_client_access(workspace_id, client_id));
create policy brand_notes_insert on public.client_brand_notes for insert to authenticated
  with check (public.member_role(workspace_id) in ('founder', 'sales', 'editor') and public.has_client_access(workspace_id, client_id));
create policy brand_notes_update on public.client_brand_notes for update to authenticated
  using (public.member_role(workspace_id) in ('founder', 'sales', 'editor') and public.has_client_access(workspace_id, client_id))
  with check (public.member_role(workspace_id) in ('founder', 'sales', 'editor') and public.has_client_access(workspace_id, client_id));

create policy shared_items_read on public.shared_items for select to authenticated
  using (public.member_role(workspace_id) is not null and public.has_client_access(workspace_id, client_id));
create policy shared_items_insert on public.shared_items for insert to authenticated
  with check (public.member_role(workspace_id) in ('founder', 'sales', 'editor') and public.has_client_access(workspace_id, client_id));
create policy shared_items_update on public.shared_items for update to authenticated
  using (public.member_role(workspace_id) in ('founder', 'sales', 'editor') and public.has_client_access(workspace_id, client_id))
  with check (public.member_role(workspace_id) in ('founder', 'sales', 'editor') and public.has_client_access(workspace_id, client_id));
-- The team removes its own references; a client's items stay on record (requests close instead).
create policy shared_items_delete on public.shared_items for delete to authenticated
  using (not from_client and public.member_role(workspace_id) in ('founder', 'sales', 'editor')
    and public.has_client_access(workspace_id, client_id));

-- ---------- what the client sees and does ----------

create function public.shared_item_to_json(i public.shared_items)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select jsonb_build_object(
    'id', i.id, 'kind', i.kind, 'title', i.title, 'body', i.body, 'url', i.url, 'status', i.status,
    'answer', i.answer, 'answeredBy', i.answered_by, 'answeredAt', i.answered_at,
    'fromClient', i.from_client, 'mine', i.created_by = (select auth.uid()),
    'authorName', i.author_name, 'createdAt', i.created_at
  )
$$;

create function public.get_my_shared(p_workspace_id uuid, p_client_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  acc public.client_accounts;
  n public.client_brand_notes%rowtype;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  acc := public.my_client_account(p_workspace_id, p_client_id);
  if acc.id is null then raise exception 'forbidden'; end if;
  select * into n from public.client_brand_notes where workspace_id = p_workspace_id and client_id = p_client_id;
  return jsonb_build_object(
    'brandNotes', jsonb_build_object(
      'body', coalesce(n.body, ''), 'updatedBy', coalesce(n.updated_by_name, ''), 'updatedAt', n.updated_at
    ),
    'items', coalesce((
      select jsonb_agg(public.shared_item_to_json(i) order by i.created_at desc)
      from public.shared_items i where i.workspace_id = p_workspace_id and i.client_id = p_client_id
    ), '[]'::jsonb)
  );
end
$$;

create function public.client_save_brand_notes(p_workspace_id uuid, p_client_id text, p_body text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  acc public.client_accounts;
  who text;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  acc := public.my_client_account(p_workspace_id, p_client_id);
  if acc.id is null then raise exception 'forbidden'; end if;
  if p_body is null or length(p_body) > 8000 then raise exception 'invalid_notes'; end if;
  who := left(coalesce(nullif(trim(acc.display_name), ''), acc.email), 120);
  insert into public.client_brand_notes(workspace_id, client_id, body, updated_by_name)
  values (p_workspace_id, p_client_id, p_body, who)
  on conflict (workspace_id, client_id) do update set body = excluded.body, updated_by_name = excluded.updated_by_name;
  return public.get_my_shared(p_workspace_id, p_client_id);
end
$$;

-- Add a reference or a request.
create function public.client_add_shared(
  p_workspace_id uuid, p_client_id text, p_kind text, p_title text, p_body text, p_url text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  acc public.client_accounts;
  i public.shared_items%rowtype;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  acc := public.my_client_account(p_workspace_id, p_client_id);
  if acc.id is null then raise exception 'forbidden'; end if;
  if p_kind not in ('reference', 'request') then raise exception 'invalid_item'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('gecko.shared.' || acc.id::text, 0));
  if (select count(*) from public.shared_items x
      where x.workspace_id = p_workspace_id and x.client_id = p_client_id and x.from_client
        and x.created_at > now() - interval '1 hour') >= 60 then
    raise exception 'feedback_rate_limited';
  end if;
  begin
    insert into public.shared_items(workspace_id, client_id, kind, title, body, url, status, from_client, created_by, author_name)
    values (p_workspace_id, p_client_id, p_kind, trim(coalesce(p_title, '')), trim(coalesce(p_body, '')),
      trim(coalesce(p_url, '')), case when p_kind = 'request' then 'open' end, true, (select auth.uid()),
      left(coalesce(nullif(trim(acc.display_name), ''), acc.email), 120))
    returning * into i;
  exception when check_violation then
    raise exception 'invalid_item';
  end;
  return public.shared_item_to_json(i);
end
$$;

-- The client removes a reference they added, or withdraws a request nobody has answered yet.
create function public.client_remove_shared(p_workspace_id uuid, p_client_id text, p_id uuid)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  acc public.client_accounts;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  acc := public.my_client_account(p_workspace_id, p_client_id);
  if acc.id is null then raise exception 'forbidden'; end if;
  delete from public.shared_items
  where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id
    and from_client and created_by = (select auth.uid())
    and (kind = 'reference' or status = 'open');
  return found;
end
$$;

revoke all on function public.brand_notes_guard(), public.shared_items_guard(),
  public.shared_item_to_json(public.shared_items), public.get_my_shared(uuid, text),
  public.client_save_brand_notes(uuid, text, text),
  public.client_add_shared(uuid, text, text, text, text, text),
  public.client_remove_shared(uuid, text, uuid)
  from public, anon, authenticated;
grant execute on function public.brand_notes_guard(), public.shared_items_guard() to authenticated;
grant execute on function public.get_my_shared(uuid, text),
  public.client_save_brand_notes(uuid, text, text),
  public.client_add_shared(uuid, text, text, text, text, text),
  public.client_remove_shared(uuid, text, uuid)
  to authenticated;

-- ---------- a friendlier invite ----------
-- Whoever holds a live invite link may see which brand it is for and which email it was sent to, so the invite
-- page can greet them by brand and fill in the email for them. Nothing else, and nothing for a used, revoked or
-- expired link. The link itself is the secret: it was sent only to that person.
create function public.peek_client_invite(p_token text)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object('brand', c.brand, 'email', a.email)
  from public.client_accounts a
  join public.clients c on c.workspace_id = a.workspace_id and c.id = a.client_id
  where p_token ~ '^[0-9a-f]{64}$'
    and a.token_hash = extensions.digest(convert_to(p_token, 'UTF8'), 'sha256')
    and a.revoked_at is null and a.accepted_at is null and a.expires_at > now()
  limit 1
$$;

revoke all on function public.peek_client_invite(text) from public;
grant execute on function public.peek_client_invite(text) to anon, authenticated;

-- ==== 202611020003_plans.sql ====
-- Plans: which Gecko offer a client is on (the Test, a monthly plan, or something custom) and how many reels it
-- holds. The client's Home counts reels against it: scripts approved, and later videos delivered.
-- Moving a client from the Test to a monthly plan is a change of plan on the same overview.

alter table public.client_portals
  add column plan text not null default 'custom'
    check (plan in ('test', 'regular', 'pro', 'partner', 'custom')),
  add column reels integer check (reels between 0 and 200);

create or replace function public.get_my_portal(p_workspace_id uuid, p_client_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  acc public.client_accounts;
  p public.client_portals%rowtype;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  acc := public.my_client_account(p_workspace_id, p_client_id);
  if acc.id is null then raise exception 'forbidden'; end if;
  select * into p from public.client_portals where workspace_id = p_workspace_id and client_id = p_client_id;
  return jsonb_build_object(
    'brand', (select c.brand from public.clients c where c.workspace_id = p_workspace_id and c.id = p_client_id),
    'me', left(coalesce(nullif(trim(acc.display_name), ''), acc.email), 120),
    'overview', case when p.client_id is null then null else jsonb_build_object(
      'campaign', p.campaign, 'summary', p.summary, 'included', to_jsonb(p.included),
      'shootDate', p.shoot_date, 'shootPlace', p.shoot_place, 'nextStep', p.next_step,
      'milestones', p.milestones, 'price', p.price,
      'depositStatus', p.deposit_status, 'balanceStatus', p.balance_status, 'updatedAt', p.updated_at,
      'plan', p.plan, 'reels', p.reels
    ) end,
    'concepts', coalesce((
      select jsonb_agg(public.concept_to_json(c) order by c.position, c.created_at)
      from public.concepts c
      where c.workspace_id = p_workspace_id and c.client_id = p_client_id and c.status <> 'draft'
    ), '[]'::jsonb),
    'scripts', coalesce((
      select jsonb_agg(public.script_to_json(s) order by s.position, s.created_at)
      from public.scripts s
      where s.workspace_id = p_workspace_id and s.client_id = p_client_id and s.status <> 'draft'
    ), '[]'::jsonb)
  );
end
$$;

revoke all on function public.get_my_portal(uuid, text) from public, anon;
grant execute on function public.get_my_portal(uuid, text) to authenticated;

-- ==== 202611030001_boards.sql ====
-- Boards: a shared canvas per client, for moodboards, shot lists, call sheets and anything else Gecko and the
-- client plan together. A board holds cards (notes, to-dos, links, videos played from their link, images,
-- tables, columns, arrows) and other boards. The team and the client both edit it.
--
-- Nobody touches the tables directly. Everyone goes through the functions below, which let in a team member with
-- access to the client, or a live client account for that client. Every change bumps the board's rev, so open
-- screens can poll one number and reload only when something changed.

create table public.boards (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null,
  client_id text not null,
  parent_id uuid references public.boards(id) on delete cascade,
  title text not null default '' check (length(title) <= 120),
  rev bigint not null default 1,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  foreign key (workspace_id, client_id) references public.clients(workspace_id, id) on delete cascade
);

create unique index boards_one_root on public.boards (workspace_id, client_id) where parent_id is null;
create index boards_parent on public.boards (parent_id);

create table public.board_items (
  id uuid primary key,
  board_id uuid not null references public.boards(id) on delete cascade,
  kind text not null check (kind in ('note', 'todo', 'link', 'video', 'image', 'table', 'column', 'board', 'arrow')),
  x double precision not null default 0 check (x between -100000 and 100000),
  y double precision not null default 0 check (y between -100000 and 100000),
  w double precision not null default 280 check (w between 40 and 4000),
  h double precision check (h is null or h between 40 and 4000),
  z integer not null default 0,
  column_id uuid,
  position double precision not null default 0,
  data jsonb not null default '{}' check (jsonb_typeof(data) = 'object' and length(data::text) <= 20000),
  author_name text not null default '' check (length(author_name) <= 120),
  from_client boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index board_items_board on public.board_items (board_id);

alter table public.boards enable row level security;
alter table public.board_items enable row level security;
revoke all on public.boards from public, anon, authenticated;
revoke all on public.board_items from public, anon, authenticated;

-- Who is asking: a team member with access to this client, or the client. Raises when neither.
create function public.board_actor(p_workspace_id uuid, p_client_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  acc public.client_accounts;
  who text;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  if public.has_client_access(p_workspace_id, p_client_id) then
    select coalesce(nullif(trim(wm.display_name), ''), wm.email) into who
    from public.workspace_members wm
    where wm.workspace_id = p_workspace_id and wm.user_id = (select auth.uid()) and wm.active
    limit 1;
    return jsonb_build_object('name', left(coalesce(who, 'Gecko'), 120), 'client', false);
  end if;
  acc := public.my_client_account(p_workspace_id, p_client_id);
  if acc.id is null then raise exception 'forbidden'; end if;
  return jsonb_build_object('name', left(coalesce(nullif(trim(acc.display_name), ''), acc.email), 120), 'client', true);
end
$$;

-- Used by the storage policies on the board images bucket: true for the team with access, and for the client.
create function public.board_access(p_workspace_id text, p_client_id text)
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  ws uuid;
begin
  if p_workspace_id !~ '^[0-9a-f-]{36}$' then return false; end if;
  ws := p_workspace_id::uuid;
  return public.has_client_access(ws, p_client_id) or (public.my_client_account(ws, p_client_id)).id is not null;
end
$$;

create function public.board_item_to_json(i public.board_items)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select jsonb_build_object(
    'id', i.id, 'kind', i.kind, 'x', i.x, 'y', i.y, 'w', i.w, 'h', i.h, 'z', i.z,
    'columnId', i.column_id, 'position', i.position, 'data', i.data,
    'author', i.author_name, 'fromClient', i.from_client, 'updatedAt', i.updated_at,
    'count', case when i.kind = 'board' then (
      select count(*) from public.board_items c
      where c.board_id = (case when i.data->>'boardId' ~ '^[0-9a-f-]{36}$' then (i.data->>'boardId')::uuid end)
        and c.kind <> 'arrow'
    ) end
  )
$$;

-- Finds the board and checks it belongs to this client. A null board means the client's top board, made on first open.
create function public.board_for(p_workspace_id uuid, p_client_id text, p_board_id uuid)
returns public.boards
language plpgsql
security definer
set search_path = ''
as $$
declare
  b public.boards;
begin
  if p_board_id is null then
    select * into b from public.boards
    where workspace_id = p_workspace_id and client_id = p_client_id and parent_id is null;
    if b.id is null then
      insert into public.boards (workspace_id, client_id, title)
      values (p_workspace_id, p_client_id,
        coalesce((select c.brand from public.clients c where c.workspace_id = p_workspace_id and c.id = p_client_id), 'Board'))
      on conflict do nothing;
      select * into b from public.boards
      where workspace_id = p_workspace_id and client_id = p_client_id and parent_id is null;
    end if;
  else
    select * into b from public.boards
    where id = p_board_id and workspace_id = p_workspace_id and client_id = p_client_id;
  end if;
  if b.id is null then raise exception 'board_not_found'; end if;
  return b;
end
$$;

create function public.get_board(p_workspace_id uuid, p_client_id text, p_board_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  b public.boards;
begin
  perform public.board_actor(p_workspace_id, p_client_id);
  b := public.board_for(p_workspace_id, p_client_id, p_board_id);
  return jsonb_build_object(
    'board', jsonb_build_object('id', b.id, 'title', b.title, 'parentId', b.parent_id, 'rev', b.rev),
    'path', (
      with recursive up as (
        select p.id, p.parent_id, p.title, 0 as depth from public.boards p where p.id = b.parent_id
        union all
        select p.id, p.parent_id, p.title, up.depth + 1 from public.boards p join up on p.id = up.parent_id
        where up.depth < 50
      )
      select coalesce(jsonb_agg(jsonb_build_object('id', id, 'title', title) order by depth desc), '[]'::jsonb) from up
    ),
    'items', coalesce((
      select jsonb_agg(public.board_item_to_json(i) order by i.z, i.created_at)
      from public.board_items i where i.board_id = b.id
    ), '[]'::jsonb)
  );
end
$$;

-- One cheap number for open screens to poll.
create function public.board_rev(p_workspace_id uuid, p_client_id text, p_board_id uuid)
returns bigint
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  r bigint;
begin
  perform public.board_actor(p_workspace_id, p_client_id);
  select rev into r from public.boards
  where id = p_board_id and workspace_id = p_workspace_id and client_id = p_client_id;
  if r is null then raise exception 'board_not_found'; end if;
  return r;
end
$$;

-- Adds or updates cards, many at once (a template, a drag of several cards). Each card is a JSON object with an
-- id made by the app. A new board card gets its board made here. Returns the new rev.
create function public.save_board_items(p_workspace_id uuid, p_client_id text, p_board_id uuid, p_items jsonb)
returns bigint
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor jsonb := public.board_actor(p_workspace_id, p_client_id);
  b public.boards := public.board_for(p_workspace_id, p_client_id, p_board_id);
  it jsonb;
  item_id uuid;
  d jsonb;
  child uuid;
  r bigint;
begin
  if jsonb_typeof(p_items) <> 'array' or jsonb_array_length(p_items) > 200 then raise exception 'invalid_card'; end if;
  for it in select * from jsonb_array_elements(p_items) loop
    if jsonb_typeof(it) <> 'object' or coalesce(it->>'id', '') !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
       or (it ? 'data' and jsonb_typeof(it->'data') <> 'object') then
      raise exception 'invalid_card';
    end if;
    item_id := (it->>'id')::uuid;
    if exists (select 1 from public.board_items where id = item_id and board_id <> b.id) then
      raise exception 'invalid_card';
    end if;
    d := coalesce(it->'data', (select data from public.board_items where id = item_id), '{}'::jsonb);

    if it->>'kind' = 'board' and not exists (select 1 from public.board_items where id = item_id) then
      if (select count(*) from public.boards where workspace_id = p_workspace_id and client_id = p_client_id) >= 200 then
        raise exception 'too_many_boards';
      end if;
      insert into public.boards (workspace_id, client_id, parent_id, title)
      values (p_workspace_id, p_client_id, b.id, left(coalesce(nullif(trim(d->>'title'), ''), 'Untitled board'), 120))
      returning id into child;
      d := d || jsonb_build_object('boardId', child);
    elsif exists (select 1 from public.board_items where id = item_id and kind = 'board') then
      -- the card keeps pointing at its own board, whatever the app sends
      d := d || jsonb_build_object('boardId', (select data->'boardId' from public.board_items where id = item_id));
    end if;

    insert into public.board_items as i (id, board_id, kind, x, y, w, h, z, column_id, position, data, author_name, from_client)
    values (
      item_id, b.id, it->>'kind',
      coalesce((it->>'x')::double precision, 0), coalesce((it->>'y')::double precision, 0),
      coalesce((it->>'w')::double precision, 280), (it->>'h')::double precision,
      coalesce((it->>'z')::integer, 0),
      case when it->>'columnId' ~ '^[0-9a-f-]{36}$' then (it->>'columnId')::uuid end,
      coalesce((it->>'position')::double precision, 0),
      d, actor->>'name', (actor->>'client')::boolean
    )
    on conflict (id) do update set
      x = coalesce((it->>'x')::double precision, i.x),
      y = coalesce((it->>'y')::double precision, i.y),
      w = coalesce((it->>'w')::double precision, i.w),
      h = case when it ? 'h' then (it->>'h')::double precision else i.h end,
      z = coalesce((it->>'z')::integer, i.z),
      column_id = case when it ? 'columnId' then
        case when it->>'columnId' ~ '^[0-9a-f-]{36}$' then (it->>'columnId')::uuid end else i.column_id end,
      position = coalesce((it->>'position')::double precision, i.position),
      data = excluded.data,
      updated_at = now();
  end loop;

  if (select count(*) from public.board_items where board_id = b.id) > 500 then raise exception 'board_full'; end if;
  -- a card can only sit in a column of the same board
  update public.board_items i set column_id = null
  where i.board_id = b.id and i.column_id is not null
    and not exists (select 1 from public.board_items c where c.id = i.column_id and c.board_id = b.id and c.kind = 'column');

  update public.boards set rev = rev + 1, updated_at = now() where id = b.id returning rev into r;
  -- a board card shows how many cards its board holds, so the parent changes too
  if b.parent_id is not null then update public.boards set rev = rev + 1 where id = b.parent_id; end if;
  return r;
end
$$;

-- Deletes cards. Cards in a deleted column stay on the board, arrows to a deleted card go with it, and a deleted
-- board card takes its board and everything in it.
create function public.delete_board_items(p_workspace_id uuid, p_client_id text, p_board_id uuid, p_ids uuid[])
returns bigint
language plpgsql
security definer
set search_path = ''
as $$
declare
  b public.boards;
  r bigint;
begin
  perform public.board_actor(p_workspace_id, p_client_id);
  b := public.board_for(p_workspace_id, p_client_id, p_board_id);
  if cardinality(p_ids) > 200 then raise exception 'invalid_card'; end if;

  update public.board_items set column_id = null where board_id = b.id and column_id = any(p_ids);
  delete from public.boards child
  using public.board_items i
  where i.board_id = b.id and i.id = any(p_ids) and i.kind = 'board'
    and i.data->>'boardId' ~ '^[0-9a-f-]{36}$' and child.id = (i.data->>'boardId')::uuid and child.parent_id = b.id;
  delete from public.board_items
  where board_id = b.id and (id = any(p_ids)
    or (kind = 'arrow' and (data->>'from' = any(p_ids::text[]) or data->>'to' = any(p_ids::text[]))));

  update public.boards set rev = rev + 1, updated_at = now() where id = b.id returning rev into r;
  if b.parent_id is not null then update public.boards set rev = rev + 1 where id = b.parent_id; end if;
  return r;
end
$$;

create function public.rename_board(p_workspace_id uuid, p_client_id text, p_board_id uuid, p_title text)
returns bigint
language plpgsql
security definer
set search_path = ''
as $$
declare
  b public.boards;
  t text := left(trim(coalesce(p_title, '')), 120);
  r bigint;
begin
  perform public.board_actor(p_workspace_id, p_client_id);
  b := public.board_for(p_workspace_id, p_client_id, p_board_id);
  if t = '' then raise exception 'invalid_card'; end if;
  update public.boards set title = t, rev = rev + 1, updated_at = now() where id = b.id returning rev into r;
  if b.parent_id is not null then
    update public.board_items set data = data || jsonb_build_object('title', t), updated_at = now()
    where board_id = b.parent_id and kind = 'board' and data->>'boardId' = b.id::text;
    update public.boards set rev = rev + 1 where id = b.parent_id;
  end if;
  return r;
end
$$;

revoke all on function public.board_actor(uuid, text) from public, anon;
revoke all on function public.board_access(text, text) from public, anon;
revoke all on function public.board_for(uuid, text, uuid) from public, anon, authenticated;
revoke all on function public.board_item_to_json(public.board_items) from public, anon, authenticated;
revoke all on function public.get_board(uuid, text, uuid) from public, anon;
revoke all on function public.board_rev(uuid, text, uuid) from public, anon;
revoke all on function public.save_board_items(uuid, text, uuid, jsonb) from public, anon;
revoke all on function public.delete_board_items(uuid, text, uuid, uuid[]) from public, anon;
revoke all on function public.rename_board(uuid, text, uuid, text) from public, anon;
grant execute on function public.board_actor(uuid, text) to authenticated;
grant execute on function public.board_access(text, text) to authenticated;
grant execute on function public.get_board(uuid, text, uuid) to authenticated;
grant execute on function public.board_rev(uuid, text, uuid) to authenticated;
grant execute on function public.save_board_items(uuid, text, uuid, jsonb) to authenticated;
grant execute on function public.delete_board_items(uuid, text, uuid, uuid[]) to authenticated;
grant execute on function public.rename_board(uuid, text, uuid, text) to authenticated;

-- Images on boards: a private bucket, 5 MB per image, paths <workspace>/<client>/<file>. Only runs where Supabase
-- storage exists (not in the local test database).
do $do$
begin
  if exists (select 1 from information_schema.tables where table_schema = 'storage' and table_name = 'buckets') then
    insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
    values ('boards', 'boards', false, 5242880, array['image/jpeg', 'image/png', 'image/webp', 'image/gif'])
    on conflict (id) do nothing;
    execute $p$create policy boards_read on storage.objects for select to authenticated
      using (bucket_id = 'boards' and public.board_access((storage.foldername(name))[1], (storage.foldername(name))[2]))$p$;
    execute $p$create policy boards_insert on storage.objects for insert to authenticated
      with check (bucket_id = 'boards' and public.board_access((storage.foldername(name))[1], (storage.foldername(name))[2]))$p$;
    execute $p$create policy boards_delete on storage.objects for delete to authenticated
      using (bucket_id = 'boards' and public.board_access((storage.foldername(name))[1], (storage.foldername(name))[2]))$p$;
  end if;
end
$do$;

-- ==== 202611040001_client_logo.sql ====
-- Client logos: the brand's own logo, shown at the top of their portal and next to their name in the team app.
-- Stored on the overview row as a small image (PNG, JPEG or WebP, trimmed and shrunk in the browser to well
-- under 300 KB), so it loads with the portal in one call and needs no storage bucket the client could write to.

alter table public.client_portals
  add column logo text check (
    logo is null
    or (length(logo) <= 300000 and logo ~ '^data:image/(png|jpeg|webp);base64,[A-Za-z0-9+/]+=*$')
  );

create or replace function public.get_my_portal(p_workspace_id uuid, p_client_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  acc public.client_accounts;
  p public.client_portals%rowtype;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  acc := public.my_client_account(p_workspace_id, p_client_id);
  if acc.id is null then raise exception 'forbidden'; end if;
  select * into p from public.client_portals where workspace_id = p_workspace_id and client_id = p_client_id;
  return jsonb_build_object(
    'brand', (select c.brand from public.clients c where c.workspace_id = p_workspace_id and c.id = p_client_id),
    'me', left(coalesce(nullif(trim(acc.display_name), ''), acc.email), 120),
    'logo', p.logo,
    -- A row that only holds a logo is not a campaign plan yet.
    'overview', case when p.client_id is null or (
        p.campaign = '' and p.summary = '' and cardinality(p.included) = 0 and p.shoot_date is null
        and p.price is null and p.milestones = '[]'::jsonb and p.reels is null and p.next_step = ''
      ) then null else jsonb_build_object(
      'campaign', p.campaign, 'summary', p.summary, 'included', to_jsonb(p.included),
      'shootDate', p.shoot_date, 'shootPlace', p.shoot_place, 'nextStep', p.next_step,
      'milestones', p.milestones, 'price', p.price,
      'depositStatus', p.deposit_status, 'balanceStatus', p.balance_status, 'updatedAt', p.updated_at,
      'plan', p.plan, 'reels', p.reels
    ) end,
    'concepts', coalesce((
      select jsonb_agg(public.concept_to_json(c) order by c.position, c.created_at)
      from public.concepts c
      where c.workspace_id = p_workspace_id and c.client_id = p_client_id and c.status <> 'draft'
    ), '[]'::jsonb),
    'scripts', coalesce((
      select jsonb_agg(public.script_to_json(s) order by s.position, s.created_at)
      from public.scripts s
      where s.workspace_id = p_workspace_id and s.client_id = p_client_id and s.status <> 'draft'
    ), '[]'::jsonb)
  );
end
$$;

revoke all on function public.get_my_portal(uuid, text) from public, anon;
grant execute on function public.get_my_portal(uuid, text) to authenticated;

-- ==== 202611050001_portal_templates_and_team.sql ====
-- Portal v2, phase A.
-- 1. Templates: each client's portal is either Performance (ads that sell a product: reels, hooks, calls to action)
--    or Cinematic (image work: films, stills, treatments). The template changes the words on every screen.
-- 2. A cover still for the top of a Cinematic portal, stored like the logo: a small image on the overview row.
-- 3. The client's own team: every client login has a role (owner, approver, finance, viewer). Owners invite and
--    remove their own people; only owners and approvers can approve or ask for changes.

-- ---------- templates and cover ----------

alter table public.client_portals
  add column template text not null default 'performance' check (template in ('performance', 'cinematic')),
  add column cover text check (
    cover is null
    or (length(cover) <= 700000 and cover ~ '^data:image/(png|jpeg|webp);base64,[A-Za-z0-9+/]+=*$')
  );

-- ---------- roles ----------

alter table public.client_accounts
  add column role text not null default 'owner' check (role in ('owner', 'approver', 'finance', 'viewer'));

-- Accounts that can still sign in (or are invited and haven't been removed), for the 5-person limit.
create function public.client_team_size(p_workspace_id uuid, p_client_id text)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select count(*)::integer from public.client_accounts
  where workspace_id = p_workspace_id and client_id = p_client_id and revoked_at is null
    and (user_id is not null or expires_at > now())
$$;

-- Team side: invite a client email with a role. The first person on a portal is its owner unless a role is given.
drop function public.invite_client_account(uuid, text, text);
create function public.invite_client_account(
  p_workspace_id uuid, p_client_id text, p_email text, p_role text default null
)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  raw_token text;
  new_role text;
begin
  if public.member_role(p_workspace_id) not in ('founder', 'sales')
     or not public.has_client_access(p_workspace_id, p_client_id) then raise exception 'forbidden'; end if;
  if p_email is null or p_email !~* '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$'
     or (p_role is not null and p_role not in ('owner', 'approver', 'finance', 'viewer')) then
    raise exception 'invalid_invite';
  end if;
  new_role := coalesce(p_role, case when exists (
    select 1 from public.client_accounts a
    where a.workspace_id = p_workspace_id and a.client_id = p_client_id and a.role = 'owner'
      and a.revoked_at is null and lower(a.email) <> lower(trim(p_email))
  ) then 'approver' else 'owner' end);
  raw_token := encode(extensions.gen_random_bytes(32), 'hex');
  insert into public.client_accounts(workspace_id, client_id, email, token_hash, expires_at, invited_by, role)
  values (p_workspace_id, p_client_id, lower(trim(p_email)),
    extensions.digest(convert_to(raw_token, 'UTF8'), 'sha256'), now() + interval '14 days', (select auth.uid()),
    new_role)
  on conflict (workspace_id, client_id, email) do update set
    token_hash = excluded.token_hash, expires_at = excluded.expires_at,
    revoked_at = null, invited_by = excluded.invited_by,
    role = coalesce(p_role, public.client_accounts.role),
    accepted_at = case when public.client_accounts.user_id is null then null else public.client_accounts.accepted_at end;
  return raw_token;
end
$$;

create or replace function public.list_client_accounts(p_workspace_id uuid, p_client_id text)
returns setof jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if public.member_role(p_workspace_id) not in ('founder', 'sales')
     or not public.has_client_access(p_workspace_id, p_client_id) then raise exception 'forbidden'; end if;
  return query
    select jsonb_build_object('id', a.id, 'email', a.email, 'name', a.display_name,
      'joined', a.accepted_at is not null and a.user_id is not null,
      'expires', a.expires_at, 'revoked', a.revoked_at is not null, 'createdAt', a.created_at,
      'role', a.role)
    from public.client_accounts a
    where a.workspace_id = p_workspace_id and a.client_id = p_client_id
    order by a.created_at;
end
$$;

-- Team side: change someone's role.
create function public.set_client_account_role(p_workspace_id uuid, p_account_id uuid, p_role text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  c_id text;
begin
  select client_id into c_id from public.client_accounts where workspace_id = p_workspace_id and id = p_account_id;
  if c_id is null or public.member_role(p_workspace_id) not in ('founder', 'sales')
     or not public.has_client_access(p_workspace_id, c_id) then raise exception 'forbidden'; end if;
  if p_role is null or p_role not in ('owner', 'approver', 'finance', 'viewer') then raise exception 'invalid_role'; end if;
  update public.client_accounts set role = p_role where workspace_id = p_workspace_id and id = p_account_id;
end
$$;

-- ---------- the client's own team ----------

-- Everyone on the portal sees who else is on it; only owners see emails and pending invites' links status.
create function public.get_my_team(p_workspace_id uuid, p_client_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  acc public.client_accounts;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  acc := public.my_client_account(p_workspace_id, p_client_id);
  if acc.id is null then raise exception 'forbidden'; end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', a.id,
      'name', left(coalesce(nullif(trim(a.display_name), ''), split_part(a.email, '@', 1)), 120),
      'email', case when acc.role = 'owner' or a.id = acc.id then a.email else null end,
      'role', a.role,
      'joined', a.user_id is not null and a.accepted_at is not null,
      'expires', case when acc.role = 'owner' then a.expires_at else null end,
      'me', a.id = acc.id
    ) order by a.user_id is null, a.created_at)
    from public.client_accounts a
    where a.workspace_id = p_workspace_id and a.client_id = p_client_id and a.revoked_at is null
      and (a.user_id is not null or a.expires_at > now())
  ), '[]'::jsonb);
end
$$;

-- An owner invites someone from their side. Returns the one-time code for the link they send on.
create function public.client_invite_teammate(p_workspace_id uuid, p_client_id text, p_email text, p_role text)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  acc public.client_accounts;
  raw_token text;
  email_in text := lower(trim(coalesce(p_email, '')));
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  acc := public.my_client_account(p_workspace_id, p_client_id);
  if acc.id is null or acc.role <> 'owner' then raise exception 'owner_only'; end if;
  if email_in !~* '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$'
     or p_role is null or p_role not in ('owner', 'approver', 'finance', 'viewer') then
    raise exception 'invalid_invite';
  end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('gecko.team.' || p_client_id, 0));
  if exists (
    select 1 from public.client_accounts a
    where a.workspace_id = p_workspace_id and a.client_id = p_client_id and a.email = email_in
      and a.revoked_at is null and a.user_id is not null
  ) then raise exception 'already_on_team'; end if;
  if public.client_team_size(p_workspace_id, p_client_id) >= 5 and not exists (
    select 1 from public.client_accounts a
    where a.workspace_id = p_workspace_id and a.client_id = p_client_id and a.email = email_in
      and a.revoked_at is null and a.expires_at > now()
  ) then raise exception 'team_full'; end if;
  raw_token := encode(extensions.gen_random_bytes(32), 'hex');
  insert into public.client_accounts(workspace_id, client_id, email, token_hash, expires_at, invited_by, role)
  values (p_workspace_id, p_client_id, email_in,
    extensions.digest(convert_to(raw_token, 'UTF8'), 'sha256'), now() + interval '14 days', (select auth.uid()), p_role)
  on conflict (workspace_id, client_id, email) do update set
    token_hash = excluded.token_hash, expires_at = excluded.expires_at, revoked_at = null,
    invited_by = excluded.invited_by, role = excluded.role,
    accepted_at = case when public.client_accounts.user_id is null then null else public.client_accounts.accepted_at end;
  return raw_token;
end
$$;

-- An owner changes someone's role. The portal always keeps at least one owner.
create function public.client_set_teammate_role(p_workspace_id uuid, p_client_id text, p_account_id uuid, p_role text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  acc public.client_accounts;
  target public.client_accounts%rowtype;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  acc := public.my_client_account(p_workspace_id, p_client_id);
  if acc.id is null or acc.role <> 'owner' then raise exception 'owner_only'; end if;
  if p_role is null or p_role not in ('owner', 'approver', 'finance', 'viewer') then raise exception 'invalid_role'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('gecko.team.' || p_client_id, 0));
  select * into target from public.client_accounts
  where id = p_account_id and workspace_id = p_workspace_id and client_id = p_client_id and revoked_at is null
  for update;
  if not found then raise exception 'member_not_found'; end if;
  if target.role = 'owner' and p_role <> 'owner' and (
    select count(*) from public.client_accounts a
    where a.workspace_id = p_workspace_id and a.client_id = p_client_id and a.role = 'owner'
      and a.revoked_at is null and a.user_id is not null and a.id <> target.id
  ) = 0 then raise exception 'last_owner'; end if;
  update public.client_accounts set role = p_role where id = target.id;
end
$$;

-- An owner removes someone (or cancels an invite). Nobody removes themselves here; Gecko can.
create function public.client_remove_teammate(p_workspace_id uuid, p_client_id text, p_account_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  acc public.client_accounts;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  acc := public.my_client_account(p_workspace_id, p_client_id);
  if acc.id is null or acc.role <> 'owner' then raise exception 'owner_only'; end if;
  if p_account_id = acc.id then raise exception 'cannot_remove_self'; end if;
  update public.client_accounts set revoked_at = now(), token_hash = null
  where id = p_account_id and workspace_id = p_workspace_id and client_id = p_client_id and revoked_at is null;
  if not found then raise exception 'member_not_found'; end if;
end
$$;

-- Only owners and approvers can approve or ask for changes, on ideas, scripts and cuts alike.
-- Checked on the notes tables themselves, so every path that records a decision is covered. Named to run after the
-- existing *_notes_guard triggers, which settle whether a note comes from the client.
create function public.client_decision_guard()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.from_client and new.kind in ('approve', 'changes') and not exists (
    select 1 from public.client_accounts a
    where a.workspace_id = new.workspace_id and a.client_id = new.client_id and a.user_id = new.author_user
      and a.revoked_at is null and a.role in ('owner', 'approver')
  ) then
    raise exception 'approver_only';
  end if;
  return new;
end
$$;

create trigger concept_notes_role_guard before insert on public.concept_notes
  for each row execute function public.client_decision_guard();
create trigger script_notes_role_guard before insert on public.script_notes
  for each row execute function public.client_decision_guard();
-- Videos may not be set up on every database yet (they are switched off live).
do $$
begin
  if to_regclass('public.video_notes') is not null then
    create trigger video_notes_role_guard before insert on public.video_notes
      for each row execute function public.client_decision_guard();
  end if;
end
$$;

-- ---------- the portal read ----------

create or replace function public.get_my_portal(p_workspace_id uuid, p_client_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  acc public.client_accounts;
  p public.client_portals%rowtype;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  acc := public.my_client_account(p_workspace_id, p_client_id);
  if acc.id is null then raise exception 'forbidden'; end if;
  select * into p from public.client_portals where workspace_id = p_workspace_id and client_id = p_client_id;
  return jsonb_build_object(
    'brand', (select c.brand from public.clients c where c.workspace_id = p_workspace_id and c.id = p_client_id),
    'me', left(coalesce(nullif(trim(acc.display_name), ''), acc.email), 120),
    'role', acc.role,
    'logo', p.logo,
    'template', coalesce(p.template, 'performance'),
    'cover', p.cover,
    -- A row that only holds a logo, cover or template is not a campaign plan yet.
    'overview', case when p.client_id is null or (
        p.campaign = '' and p.summary = '' and cardinality(p.included) = 0 and p.shoot_date is null
        and p.price is null and p.milestones = '[]'::jsonb and p.reels is null and p.next_step = ''
      ) then null else jsonb_build_object(
      'campaign', p.campaign, 'summary', p.summary, 'included', to_jsonb(p.included),
      'shootDate', p.shoot_date, 'shootPlace', p.shoot_place, 'nextStep', p.next_step,
      'milestones', p.milestones,
      -- Money is for owners and finance only.
      'price', case when acc.role in ('owner', 'finance') then p.price else null end,
      'depositStatus', p.deposit_status, 'balanceStatus', p.balance_status, 'updatedAt', p.updated_at,
      'plan', p.plan, 'reels', p.reels
    ) end,
    'concepts', coalesce((
      select jsonb_agg(public.concept_to_json(c) order by c.position, c.created_at)
      from public.concepts c
      where c.workspace_id = p_workspace_id and c.client_id = p_client_id and c.status <> 'draft'
    ), '[]'::jsonb),
    'scripts', coalesce((
      select jsonb_agg(public.script_to_json(s) order by s.position, s.created_at)
      from public.scripts s
      where s.workspace_id = p_workspace_id and s.client_id = p_client_id and s.status <> 'draft'
    ), '[]'::jsonb)
  );
end
$$;

revoke all on function public.client_team_size(uuid, text), public.client_decision_guard(),
  public.invite_client_account(uuid, text, text, text), public.set_client_account_role(uuid, uuid, text),
  public.get_my_team(uuid, text), public.client_invite_teammate(uuid, text, text, text),
  public.client_set_teammate_role(uuid, text, uuid, text), public.client_remove_teammate(uuid, text, uuid)
  from public, anon;
grant execute on function public.invite_client_account(uuid, text, text, text),
  public.set_client_account_role(uuid, uuid, text), public.get_my_team(uuid, text),
  public.client_invite_teammate(uuid, text, text, text), public.client_set_teammate_role(uuid, text, uuid, text),
  public.client_remove_teammate(uuid, text, uuid) to authenticated;
revoke all on function public.get_my_portal(uuid, text) from public, anon;
grant execute on function public.get_my_portal(uuid, text) to authenticated;

-- ==== 202611060001_production.sql ====
-- Portal v2, phase B: talent, locations, props and the production budget.
-- Gecko proposes options (a model, an Airbnb, a prop), the client approves them against one budget per client,
-- and every approved cost is something Gecko pays upfront and puts on the balance invoice.
-- Approving inside the budget takes the owner, an approver or finance. Going over takes the owner or finance,
-- and an explicit "approve over budget". Viewers read and comment only.
-- Nobody touches these tables directly: the team and the client both go through the functions below.

-- ---------- tables ----------

create table public.production_budgets (
  workspace_id uuid not null,
  client_id text not null,
  cap numeric(10, 2) check (cap is null or (cap >= 0 and cap <= 10000000)),
  note text not null default '' check (length(note) <= 500),
  updated_by_name text not null default '' check (length(updated_by_name) <= 120),
  updated_at timestamptz not null default now(),
  primary key (workspace_id, client_id),
  foreign key (workspace_id, client_id) references public.clients(workspace_id, id) on delete cascade
);

create table public.production_options (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null,
  client_id text not null,
  kind text not null check (kind in ('talent', 'location', 'prop')),
  name text not null check (length(trim(name)) between 1 and 120),
  -- Talent: main, extra, voice. Location: the area. Prop: unused.
  role text not null default '' check (length(role) <= 80),
  details text not null default '' check (length(details) <= 4000),
  link text not null default '' check (length(link) <= 1000 and (link = '' or link ~* '^https?://\S+$')),
  -- Paths in the private "production" bucket: <workspace>/<client>/<file>.
  photos text[] not null default '{}' check (cardinality(photos) <= 6),
  cost numeric(10, 2) not null default 0 check (cost >= 0 and cost <= 10000000),
  cost_note text not null default '' check (length(cost_note) <= 160),
  when_note text not null default '' check (length(when_note) <= 160),
  usage_terms text not null default '' check (length(usage_terms) <= 500),
  -- Props the client brings cost Gecko nothing and stay off the budget.
  bought_by text not null default 'gecko' check (bought_by in ('gecko', 'client')),
  status text not null default 'proposed' check (status in
    ('suggested', 'proposed', 'approved', 'passed', 'booked', 'shot', 'paid', 'invoiced')),
  over_budget boolean not null default false,
  decided_by text not null default '' check (length(decided_by) <= 120),
  decided_at timestamptz,
  -- Team only: phone numbers, owner contact, deposits.
  private_notes text not null default '' check (length(private_notes) <= 2000),
  release_on_file boolean not null default false,
  from_client boolean not null default false,
  created_by uuid references auth.users(id) on delete set null,
  author_name text not null default '' check (length(author_name) <= 120),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  foreign key (workspace_id, client_id) references public.clients(workspace_id, id) on delete cascade
);

create index production_options_client on public.production_options(workspace_id, client_id, created_at);

-- Comments and decisions, never edited or deleted: this is the record of who said yes to which cost.
create table public.production_notes (
  id uuid primary key default gen_random_uuid(),
  option_id uuid not null references public.production_options(id) on delete cascade,
  workspace_id uuid not null,
  client_id text not null,
  kind text not null check (kind in ('comment', 'approve', 'pass', 'changed')),
  body text not null default '' check (length(body) <= 2000),
  cost numeric(10, 2),
  from_client boolean not null default false,
  author_user uuid references auth.users(id) on delete set null,
  author_name text not null default '' check (length(author_name) <= 120),
  created_at timestamptz not null default now()
);

create index production_notes_option on public.production_notes(option_id, created_at);

alter table public.production_budgets enable row level security;
alter table public.production_options enable row level security;
alter table public.production_notes enable row level security;
revoke all on public.production_budgets, public.production_options, public.production_notes
  from public, anon, authenticated;

-- ---------- shared helpers ----------

-- What counts against the budget: everything said yes to that Gecko pays for.
create function public.production_committed(p_workspace_id uuid, p_client_id text, p_except uuid default null)
returns numeric
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(sum(o.cost), 0) from public.production_options o
  where o.workspace_id = p_workspace_id and o.client_id = p_client_id and o.bought_by = 'gecko'
    and o.status in ('approved', 'booked', 'shot', 'paid', 'invoiced')
    and (p_except is null or o.id <> p_except)
$$;

create function public.production_to_json(p_workspace_id uuid, p_client_id text, p_team boolean, p_money boolean)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'budget', case when p_money then jsonb_build_object(
      'cap', b.cap, 'note', coalesce(b.note, ''),
      'committed', public.production_committed(p_workspace_id, p_client_id),
      'updatedAt', b.updated_at
    ) else null end,
    'options', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', o.id, 'kind', o.kind, 'name', o.name, 'role', o.role, 'details', o.details, 'link', o.link,
        'photos', to_jsonb(o.photos),
        'cost', case when p_money then o.cost else null end,
        'costNote', case when p_money then o.cost_note else '' end,
        'when', o.when_note, 'usage', o.usage_terms, 'boughtBy', o.bought_by, 'status', o.status,
        'overBudget', o.over_budget, 'decidedBy', o.decided_by, 'decidedAt', o.decided_at,
        'fromClient', o.from_client, 'mine', o.created_by = (select auth.uid()), 'authorName', o.author_name,
        'createdAt', o.created_at,
        'privateNotes', case when p_team then o.private_notes else null end,
        'releaseOnFile', case when p_team then o.release_on_file else null end,
        'notes', coalesce((
          select jsonb_agg(jsonb_build_object(
            'id', n.id, 'kind', n.kind, 'body', n.body,
            'cost', case when p_money then n.cost else null end,
            'fromClient', n.from_client, 'authorName', n.author_name, 'createdAt', n.created_at
          ) order by n.created_at)
          from public.production_notes n where n.option_id = o.id
        ), '[]'::jsonb)
      ) order by o.kind, o.created_at)
      from public.production_options o
      where o.workspace_id = p_workspace_id and o.client_id = p_client_id
    ), '[]'::jsonb)
  )
  from (select 1) one
  left join public.production_budgets b on b.workspace_id = p_workspace_id and b.client_id = p_client_id
$$;

-- ---------- the team ----------

create function public.production_team_check(p_workspace_id uuid, p_client_id text)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if public.member_role(p_workspace_id) not in ('founder', 'sales')
     or not public.has_client_access(p_workspace_id, p_client_id) then raise exception 'forbidden'; end if;
  return coalesce(public.my_member_name(p_workspace_id), '');
end
$$;

create function public.get_production(p_workspace_id uuid, p_client_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform public.production_team_check(p_workspace_id, p_client_id);
  return public.production_to_json(p_workspace_id, p_client_id, true, true);
end
$$;

create function public.set_production_budget(p_workspace_id uuid, p_client_id text, p_cap numeric, p_note text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  who text := public.production_team_check(p_workspace_id, p_client_id);
begin
  if p_cap is not null and (p_cap < 0 or p_cap > 10000000) then raise exception 'invalid_budget'; end if;
  insert into public.production_budgets(workspace_id, client_id, cap, note, updated_by_name)
  values (p_workspace_id, p_client_id, p_cap, left(trim(coalesce(p_note, '')), 500), who)
  on conflict (workspace_id, client_id) do update set
    cap = excluded.cap, note = excluded.note, updated_by_name = excluded.updated_by_name, updated_at = now();
end
$$;

-- Add or edit an option. A new one, or a client's suggestion Gecko takes up, goes to the client as a proposal.
-- Changing the cost of something already approved sends it back for a new yes.
create function public.save_production_option(p_workspace_id uuid, p_client_id text, p_option jsonb)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  who text := public.production_team_check(p_workspace_id, p_client_id);
  old_row public.production_options%rowtype;
  new_id uuid;
  new_cost numeric := coalesce((p_option->>'cost')::numeric, 0);
  v_photos text[] := coalesce(array(select jsonb_array_elements_text(coalesce(p_option->'photos', '[]'::jsonb))), '{}');
begin
  if exists (select 1 from unnest(v_photos) p where p not like p_workspace_id::text || '/' || p_client_id || '/%') then
    raise exception 'invalid_option';
  end if;
  begin
    if p_option->>'id' is null then
      insert into public.production_options(workspace_id, client_id, kind, name, role, details, link, photos, cost,
        cost_note, when_note, usage_terms, bought_by, private_notes, release_on_file, created_by, author_name)
      values (p_workspace_id, p_client_id, p_option->>'kind', trim(coalesce(p_option->>'name', '')),
        trim(coalesce(p_option->>'role', '')), trim(coalesce(p_option->>'details', '')),
        trim(coalesce(p_option->>'link', '')), v_photos, new_cost, trim(coalesce(p_option->>'costNote', '')),
        trim(coalesce(p_option->>'when', '')), trim(coalesce(p_option->>'usage', '')),
        coalesce(p_option->>'boughtBy', 'gecko'), trim(coalesce(p_option->>'privateNotes', '')),
        coalesce((p_option->>'releaseOnFile')::boolean, false), (select auth.uid()), who)
      returning id into new_id;
      return new_id;
    end if;
    select * into old_row from public.production_options
    where id = (p_option->>'id')::uuid and workspace_id = p_workspace_id and client_id = p_client_id for update;
    if not found then raise exception 'option_not_found'; end if;
    update public.production_options set
      name = trim(coalesce(p_option->>'name', '')), role = trim(coalesce(p_option->>'role', '')),
      details = trim(coalesce(p_option->>'details', '')), link = trim(coalesce(p_option->>'link', '')),
      photos = v_photos, cost = new_cost, cost_note = trim(coalesce(p_option->>'costNote', '')),
      when_note = trim(coalesce(p_option->>'when', '')), usage_terms = trim(coalesce(p_option->>'usage', '')),
      bought_by = coalesce(p_option->>'boughtBy', old_row.bought_by),
      private_notes = trim(coalesce(p_option->>'privateNotes', '')),
      release_on_file = coalesce((p_option->>'releaseOnFile')::boolean, false),
      status = case
        when old_row.status = 'suggested' then 'proposed'
        when old_row.status in ('approved', 'booked', 'shot', 'paid', 'invoiced') and new_cost <> old_row.cost then 'proposed'
        else old_row.status end,
      over_budget = case when new_cost <> old_row.cost then false else old_row.over_budget end,
      decided_by = case when new_cost <> old_row.cost then '' else old_row.decided_by end,
      decided_at = case when new_cost <> old_row.cost then null else old_row.decided_at end,
      updated_at = now()
    where id = old_row.id;
  exception when check_violation or invalid_text_representation then
    raise exception 'invalid_option';
  end;
  if new_cost <> old_row.cost and old_row.status <> 'suggested' then
    insert into public.production_notes(option_id, workspace_id, client_id, kind, body, cost, author_user, author_name)
    values (old_row.id, p_workspace_id, p_client_id, 'changed', '', new_cost, (select auth.uid()), who);
  end if;
  return old_row.id;
end
$$;

-- Move an approved option along: booked, shot, paid by Gecko, on the invoice (or a step back).
-- Only the client approves; Gecko never sets "approved" on something that wasn't.
create function public.set_production_status(p_workspace_id uuid, p_client_id text, p_id uuid, p_status text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  cur text;
begin
  perform public.production_team_check(p_workspace_id, p_client_id);
  select status into cur from public.production_options
  where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id for update;
  if cur is null then raise exception 'option_not_found'; end if;
  if p_status not in ('approved', 'booked', 'shot', 'paid', 'invoiced')
     or cur not in ('approved', 'booked', 'shot', 'paid', 'invoiced') then raise exception 'not_approved_yet'; end if;
  update public.production_options set status = p_status, updated_at = now() where id = p_id;
end
$$;

-- Withdraw an option nobody has said yes to.
create function public.delete_production_option(p_workspace_id uuid, p_client_id text, p_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform public.production_team_check(p_workspace_id, p_client_id);
  delete from public.production_options
  where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id
    and status in ('suggested', 'proposed', 'passed');
  if not found then raise exception 'option_committed'; end if;
end
$$;

create function public.add_production_note(p_workspace_id uuid, p_client_id text, p_id uuid, p_body text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  who text := public.production_team_check(p_workspace_id, p_client_id);
begin
  if length(trim(coalesce(p_body, ''))) = 0 or length(p_body) > 2000 then raise exception 'invalid_note'; end if;
  if not exists (select 1 from public.production_options
                 where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id) then
    raise exception 'option_not_found';
  end if;
  insert into public.production_notes(option_id, workspace_id, client_id, kind, body, author_user, author_name)
  values (p_id, p_workspace_id, p_client_id, 'comment', trim(p_body), (select auth.uid()), who);
end
$$;

-- ---------- the client ----------

create function public.get_my_production(p_workspace_id uuid, p_client_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  acc public.client_accounts;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  acc := public.my_client_account(p_workspace_id, p_client_id);
  if acc.id is null then raise exception 'forbidden'; end if;
  -- Viewers see who and where, not what it costs.
  return public.production_to_json(p_workspace_id, p_client_id, false, acc.role <> 'viewer');
end
$$;

-- Approve or pass on an option. Going over the budget needs p_over = true and the owner or finance.
create function public.client_decide_option(
  p_workspace_id uuid, p_client_id text, p_id uuid, p_decision text, p_body text, p_over boolean default false
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  acc public.client_accounts;
  o public.production_options%rowtype;
  v_cap numeric;
  v_over boolean := false;
  who text;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  acc := public.my_client_account(p_workspace_id, p_client_id);
  if acc.id is null then raise exception 'forbidden'; end if;
  if acc.role = 'viewer' then raise exception 'spend_approver_only'; end if;
  if p_decision not in ('approve', 'pass') or length(coalesce(p_body, '')) > 2000 then raise exception 'invalid_note'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('gecko.budget.' || p_client_id, 0));
  select * into o from public.production_options
  where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id for update;
  if not found then raise exception 'option_not_found'; end if;
  who := left(coalesce(nullif(trim(acc.display_name), ''), acc.email), 120);
  if p_decision = 'approve' then
    if o.status not in ('proposed', 'passed') then raise exception 'not_waiting'; end if;
    select b.cap into v_cap from public.production_budgets b
    where b.workspace_id = p_workspace_id and b.client_id = p_client_id;
    v_over := o.bought_by = 'gecko' and v_cap is not null
      and public.production_committed(p_workspace_id, p_client_id, o.id) + o.cost > v_cap;
    if v_over and not coalesce(p_over, false) then raise exception 'over_budget'; end if;
    if v_over and acc.role not in ('owner', 'finance') then raise exception 'over_budget_owner'; end if;
    update public.production_options set status = 'approved', over_budget = v_over, decided_by = who,
      decided_at = now(), updated_at = now() where id = o.id;
  else
    if o.status not in ('proposed', 'approved') then raise exception 'not_waiting'; end if;
    update public.production_options set status = 'passed', over_budget = false, decided_by = who,
      decided_at = now(), updated_at = now() where id = o.id;
  end if;
  insert into public.production_notes(option_id, workspace_id, client_id, kind, body, cost, from_client, author_user, author_name)
  values (o.id, p_workspace_id, p_client_id, p_decision, trim(coalesce(p_body, '')), o.cost, true, (select auth.uid()), who);
  return public.get_my_production(p_workspace_id, p_client_id);
end
$$;

create function public.client_comment_option(p_workspace_id uuid, p_client_id text, p_id uuid, p_body text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  acc public.client_accounts;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  acc := public.my_client_account(p_workspace_id, p_client_id);
  if acc.id is null then raise exception 'forbidden'; end if;
  if length(trim(coalesce(p_body, ''))) = 0 or length(p_body) > 2000 then raise exception 'invalid_note'; end if;
  if not exists (select 1 from public.production_options
                 where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id) then
    raise exception 'option_not_found';
  end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('gecko.prodnote.' || acc.id::text, 0));
  if (select count(*) from public.production_notes n
      where n.workspace_id = p_workspace_id and n.client_id = p_client_id and n.author_user = (select auth.uid())
        and n.created_at > now() - interval '1 hour') >= 60 then
    raise exception 'feedback_rate_limited';
  end if;
  insert into public.production_notes(option_id, workspace_id, client_id, kind, body, from_client, author_user, author_name)
  values (p_id, p_workspace_id, p_client_id, 'comment', trim(p_body), true, (select auth.uid()),
    left(coalesce(nullif(trim(acc.display_name), ''), acc.email), 120));
end
$$;

-- The client suggests someone or somewhere. Gecko prices it and sends it back as a proposal.
create function public.client_suggest_option(
  p_workspace_id uuid, p_client_id text, p_kind text, p_name text, p_details text, p_link text, p_photos text[]
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  acc public.client_accounts;
  new_id uuid;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  acc := public.my_client_account(p_workspace_id, p_client_id);
  if acc.id is null then raise exception 'forbidden'; end if;
  if exists (select 1 from unnest(coalesce(p_photos, '{}')) p
             where p not like p_workspace_id::text || '/' || p_client_id || '/%') then
    raise exception 'invalid_option';
  end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('gecko.suggest.' || acc.id::text, 0));
  if (select count(*) from public.production_options o
      where o.workspace_id = p_workspace_id and o.client_id = p_client_id and o.from_client
        and o.created_at > now() - interval '1 hour') >= 30 then
    raise exception 'feedback_rate_limited';
  end if;
  begin
    insert into public.production_options(workspace_id, client_id, kind, name, details, link, photos, status,
      from_client, created_by, author_name)
    values (p_workspace_id, p_client_id, p_kind, trim(coalesce(p_name, '')), trim(coalesce(p_details, '')),
      trim(coalesce(p_link, '')), coalesce(p_photos, '{}'), 'suggested', true, (select auth.uid()),
      left(coalesce(nullif(trim(acc.display_name), ''), acc.email), 120))
    returning id into new_id;
  exception when check_violation then
    raise exception 'invalid_option';
  end;
  return new_id;
end
$$;

create function public.client_remove_suggestion(p_workspace_id uuid, p_client_id text, p_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  acc public.client_accounts;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  acc := public.my_client_account(p_workspace_id, p_client_id);
  if acc.id is null then raise exception 'forbidden'; end if;
  delete from public.production_options
  where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id
    and status = 'suggested' and created_by = (select auth.uid());
  if not found then raise exception 'option_not_found'; end if;
end
$$;

-- ---------- grants ----------

revoke all on function public.production_committed(uuid, text, uuid), public.production_to_json(uuid, text, boolean, boolean),
  public.production_team_check(uuid, text), public.get_production(uuid, text),
  public.set_production_budget(uuid, text, numeric, text), public.save_production_option(uuid, text, jsonb),
  public.set_production_status(uuid, text, uuid, text), public.delete_production_option(uuid, text, uuid),
  public.add_production_note(uuid, text, uuid, text), public.get_my_production(uuid, text),
  public.client_decide_option(uuid, text, uuid, text, text, boolean), public.client_comment_option(uuid, text, uuid, text),
  public.client_suggest_option(uuid, text, text, text, text, text, text[]),
  public.client_remove_suggestion(uuid, text, uuid)
  from public, anon;
grant execute on function public.get_production(uuid, text), public.set_production_budget(uuid, text, numeric, text),
  public.save_production_option(uuid, text, jsonb), public.set_production_status(uuid, text, uuid, text),
  public.delete_production_option(uuid, text, uuid), public.add_production_note(uuid, text, uuid, text),
  public.get_my_production(uuid, text), public.client_decide_option(uuid, text, uuid, text, text, boolean),
  public.client_comment_option(uuid, text, uuid, text),
  public.client_suggest_option(uuid, text, text, text, text, text, text[]),
  public.client_remove_suggestion(uuid, text, uuid)
  to authenticated;

-- ---------- photos ----------
-- A private bucket like the board's, 5 MB per photo, same access rule (the team with access, and the client).
do $$
begin
  if exists (select 1 from information_schema.tables where table_schema = 'storage' and table_name = 'buckets') then
    insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
    values ('production', 'production', false, 5242880, array['image/jpeg', 'image/png', 'image/webp'])
    on conflict (id) do nothing;
    execute $p$create policy production_read on storage.objects for select to authenticated
      using (bucket_id = 'production' and public.board_access((storage.foldername(name))[1], (storage.foldername(name))[2]))$p$;
    execute $p$create policy production_insert on storage.objects for insert to authenticated
      with check (bucket_id = 'production' and public.board_access((storage.foldername(name))[1], (storage.foldername(name))[2]))$p$;
  end if;
end
$$;

-- ==== 202611070001_two_way_writing.sql ====
-- Portal v2, phase C (writing): scripts and treatments written by either side, approved by the other.
-- The client (owner or approver) can write a script or treatment of their own. Gecko approves it, asks for changes,
-- or rewrites it as a new version, which then goes back to the client for their yes. One rule everywhere:
-- whoever wrote the version on screen waits for the other side.
-- Cinematic treatments also carry their sections (mood, story, music, styling, casting), versioned with the rest.

-- ---------- columns ----------

create function public.treatment_ok(p jsonb)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select jsonb_typeof(p) = 'object'
    and coalesce((
      select bool_and(k in ('mood', 'story', 'music', 'styling', 'casting')
        and jsonb_typeof(p->k) = 'string' and length(p->>k) <= 2000)
      from jsonb_object_keys(p) as keys(k)
    ), true)
$$;

alter table public.scripts
  add column written_by text not null default 'gecko' check (written_by in ('gecko', 'client')),
  add column treatment jsonb not null default '{}' check (public.treatment_ok(treatment));

create or replace function public.script_content(s public.scripts)
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select jsonb_build_object(
    'title', s.title, 'style', s.style, 'seconds', s.seconds, 'goal', s.goal,
    'hooks', s.hooks, 'beats', s.beats, 'cta', s.cta, 'treatment', s.treatment
  )
$$;

create or replace function public.script_to_json(s public.scripts)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select public.script_content(s) || jsonb_build_object(
    'id', s.id, 'conceptId', s.concept_id, 'position', s.position, 'status', s.status, 'version', s.version,
    'hook', s.hook, 'approvedVersion', s.approved_version, 'approvedAt', s.approved_at, 'approvedBy', s.approved_by,
    'authorName', s.author_name, 'createdAt', s.created_at, 'updatedAt', s.updated_at,
    'writtenBy', s.written_by, 'mine', s.created_by = (select auth.uid()),
    'previous', (
      select v.content from public.script_versions v
      where v.script_id = s.id and v.version < s.version
      order by v.version desc limit 1
    ),
    'notes', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', n.id, 'kind', n.kind, 'line', n.line, 'hook', n.hook, 'fromClient', n.from_client,
        'authorName', n.author_name, 'body', n.body, 'version', n.version, 'createdAt', n.created_at
      ) order by n.created_at)
      from public.script_notes n where n.script_id = s.id
    ), '[]'::jsonb)
  )
$$;

-- ---------- the team's rules ----------
-- As before, plus: on a script the client wrote, the team approves it or asks for changes; and if the team edits
-- the words, the script becomes Gecko's version and goes back to the client.
create or replace function public.scripts_guard()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
declare
  changed boolean;
  hooks integer;
begin
  if current_user <> 'authenticated' then
    new.updated_at := now();
    return new;
  end if;
  if new.concept_id is not null and not exists (
    select 1 from public.concepts c
    where c.id = new.concept_id and c.workspace_id = new.workspace_id and c.client_id = new.client_id
  ) then
    raise exception 'invalid_script';
  end if;
  if tg_op = 'INSERT' then
    if new.status not in ('draft', 'review') then raise exception 'client_only'; end if;
    new.written_by := 'gecko';
    new.version := 1;
    new.hook := null;
    new.approved_version := null;
    new.approved_at := null;
    new.approved_by := null;
    new.created_by := (select auth.uid());
    new.author_name := coalesce(public.my_member_name(new.workspace_id), '');
    new.created_at := now();
    new.updated_at := now();
    return new;
  end if;
  new.id := old.id;
  new.workspace_id := old.workspace_id;
  new.client_id := old.client_id;
  new.created_by := old.created_by;
  new.created_at := old.created_at;
  changed := public.script_content(new) is distinct from public.script_content(old);

  -- The client wrote this version: Gecko decides on it, as long as Gecko didn't also change the words.
  if old.written_by = 'client' and not changed and new.status is distinct from old.status
     and new.status in ('approved', 'changes') then
    if old.status not in ('review', 'changes') then raise exception 'script_changed'; end if;
    new.written_by := 'client';
    new.author_name := old.author_name;
    new.version := old.version;
    if new.status = 'approved' then
      hooks := jsonb_array_length(old.hooks);
      new.hook := case when hooks = 0 then null when new.hook is not null and new.hook between 0 and hooks - 1 then new.hook else 0 end;
      new.approved_version := old.version;
      new.approved_at := now();
      new.approved_by := coalesce(public.my_member_name(new.workspace_id), 'Gecko');
    else
      new.hook := null;
      new.approved_version := null;
      new.approved_at := null;
      new.approved_by := null;
    end if;
    new.updated_at := now();
    return new;
  end if;

  if new.status is distinct from old.status and new.status in ('approved', 'changes') then
    raise exception 'client_only';
  end if;
  new.hook := old.hook;
  new.approved_version := old.approved_version;
  new.approved_at := old.approved_at;
  new.approved_by := old.approved_by;
  if changed then
    new.version := old.version + 1;
    if old.written_by = 'client' then
      -- Gecko's rewrite of the client's script: now it's Gecko's version, and the client approves it.
      new.written_by := 'gecko';
      new.author_name := coalesce(public.my_member_name(new.workspace_id), '');
      if new.status <> 'draft' then new.status := 'review'; end if;
    else
      new.written_by := old.written_by;
      new.author_name := old.author_name;
    end if;
    -- A changed script goes back to the client: the old approval no longer covers it.
    if old.status in ('approved', 'changes') and new.status = old.status then new.status := 'review'; end if;
  else
    new.version := old.version;
    new.written_by := old.written_by;
    new.author_name := old.author_name;
  end if;
  if new.status <> 'approved' then
    new.hook := null;
    new.approved_version := null;
    new.approved_at := null;
    new.approved_by := null;
  end if;
  new.updated_at := now();
  return new;
end
$$;

-- ---------- the client writes ----------

-- Write a new script or treatment, or edit one of the client's own that Gecko hasn't approved yet.
-- Owners and approvers write; everyone else comments.
create function public.client_write_script(
  p_workspace_id uuid, p_client_id text, p_id uuid, p_title text, p_seconds integer, p_goal text,
  p_hooks jsonb, p_beats jsonb, p_cta text, p_treatment jsonb
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  acc public.client_accounts;
  s public.scripts%rowtype;
  who text;
  next_content jsonb;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  acc := public.my_client_account(p_workspace_id, p_client_id);
  if acc.id is null then raise exception 'forbidden'; end if;
  if acc.role not in ('owner', 'approver') then raise exception 'writer_only'; end if;
  who := left(coalesce(nullif(trim(acc.display_name), ''), acc.email), 120);
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('gecko.write.' || acc.id::text, 0));
  begin
    if p_id is null then
      if (select count(*) from public.scripts x
          where x.workspace_id = p_workspace_id and x.client_id = p_client_id and x.written_by = 'client'
            and x.created_at > now() - interval '1 hour') >= 20 then
        raise exception 'feedback_rate_limited';
      end if;
      insert into public.scripts(workspace_id, client_id, title, style, seconds, goal, hooks, beats, cta, treatment,
        position, status, written_by, created_by, author_name)
      values (p_workspace_id, p_client_id, trim(coalesce(p_title, '')), 'other', coalesce(p_seconds, 30),
        trim(coalesce(p_goal, '')), coalesce(p_hooks, '[]'), coalesce(p_beats, '[]'), trim(coalesce(p_cta, '')),
        coalesce(p_treatment, '{}'),
        coalesce((select max(x.position) + 1 from public.scripts x
                  where x.workspace_id = p_workspace_id and x.client_id = p_client_id), 0),
        'review', 'client', (select auth.uid()), who)
      returning * into s;
      return public.script_to_json(s);
    end if;
    select * into s from public.scripts
    where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id for update;
    if not found or s.written_by <> 'client' or s.status not in ('review', 'changes') then
      raise exception 'script_locked';
    end if;
    next_content := jsonb_build_object(
      'title', trim(coalesce(p_title, '')), 'style', s.style, 'seconds', coalesce(p_seconds, 30),
      'goal', trim(coalesce(p_goal, '')), 'hooks', coalesce(p_hooks, '[]'), 'beats', coalesce(p_beats, '[]'),
      'cta', trim(coalesce(p_cta, '')), 'treatment', coalesce(p_treatment, '{}'));
    if next_content is distinct from public.script_content(s) then
      update public.scripts set title = next_content->>'title', seconds = (next_content->>'seconds')::integer,
        goal = next_content->>'goal', hooks = next_content->'hooks', beats = next_content->'beats',
        cta = next_content->>'cta', treatment = next_content->'treatment',
        version = s.version + 1, status = 'review', author_name = who
      where id = s.id returning * into s;
    end if;
  exception when check_violation then
    raise exception 'invalid_script';
  end;
  return public.script_to_json(s);
end
$$;

-- The client never approves their own writing: Gecko does. Comments stay open to everyone.
create or replace function public.client_script_note(
  p_workspace_id uuid, p_client_id text, p_script_id uuid, p_kind text, p_body text, p_version integer,
  p_line text, p_hook integer
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  acc public.client_accounts;
  s public.scripts%rowtype;
  who text;
  hooks integer;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  acc := public.my_client_account(p_workspace_id, p_client_id);
  if acc.id is null then raise exception 'forbidden'; end if;
  if p_kind not in ('comment', 'approve', 'changes') or p_body is null or length(p_body) > 4000
     or (p_kind in ('comment', 'changes') and length(trim(p_body)) = 0)
     or (p_line is not null and p_line !~ '^(hook-[0-2]|beat-([0-9]|[1-3][0-9])|goal|cta)$')
     or (p_line is not null and p_kind = 'approve') then
    raise exception 'invalid_note';
  end if;
  select * into s from public.scripts
  where id = p_script_id and workspace_id = p_workspace_id and client_id = p_client_id and status <> 'draft'
  for update;
  if not found then raise exception 'invalid_note'; end if;
  if p_kind <> 'comment' and s.written_by = 'client' then raise exception 'gecko_approves'; end if;
  if p_kind <> 'comment' and (s.status not in ('review', 'changes') or s.version is distinct from p_version) then
    raise exception 'script_changed';
  end if;
  hooks := jsonb_array_length(s.hooks);
  if p_kind = 'approve' then
    if hooks > 1 and (p_hook is null or p_hook < 0 or p_hook >= hooks) then raise exception 'hook_required'; end if;
    if hooks <= 1 then p_hook := case when hooks = 1 then 0 else null end; end if;
  else
    p_hook := null;
  end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('gecko.notes.' || acc.id::text, 0));
  if (select count(*) from public.script_notes n
      where n.workspace_id = p_workspace_id and n.client_id = p_client_id and n.from_client
        and n.created_at > now() - interval '1 hour') >= 120 then
    raise exception 'feedback_rate_limited';
  end if;
  who := left(coalesce(nullif(trim(acc.display_name), ''), acc.email), 120);
  insert into public.script_notes(workspace_id, client_id, script_id, kind, line, hook, from_client, author_user, author_name, body, version)
  values (p_workspace_id, p_client_id, s.id, p_kind, p_line, p_hook, true, (select auth.uid()), who, trim(p_body), s.version);
  if p_kind = 'approve' then
    update public.scripts set status = 'approved', hook = p_hook, approved_version = s.version, approved_at = now(), approved_by = who
    where id = s.id returning * into s;
  elsif p_kind = 'changes' then
    update public.scripts set status = 'changes', hook = null, approved_version = null, approved_at = null, approved_by = null
    where id = s.id returning * into s;
  end if;
  return public.script_to_json(s);
end
$$;

revoke all on function public.treatment_ok(jsonb), public.client_write_script(uuid, text, uuid, text, integer, text, jsonb, jsonb, text, jsonb)
  from public, anon;
grant execute on function public.treatment_ok(jsonb) to authenticated;
grant execute on function public.client_write_script(uuid, text, uuid, text, integer, text, jsonb, jsonb, text, jsonb)
  to authenticated;
revoke all on function public.client_script_note(uuid, text, uuid, text, text, integer, text, integer) from public, anon;
grant execute on function public.client_script_note(uuid, text, uuid, text, text, integer, text, integer) to authenticated;
revoke all on function public.script_to_json(public.scripts) from public, anon, authenticated;

-- ==== 202611070002_whiteboards.sql ====
-- Portal v2, phase C (whiteboard): a real whiteboard on white, built on Excalidraw, replacing the green-mat board.
-- One row per board holds the drawing (Excalidraw elements) and a map of its images, which live in the private
-- "boards" bucket. Both sides draw on it; saves merge element by element (the higher version wins), so two people
-- editing different things at once never overwrite each other. The old board tables stay, read-only in the app.

create table public.whiteboards (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null,
  client_id text not null,
  title text not null check (length(trim(title)) between 1 and 80),
  elements jsonb not null default '[]' check (jsonb_typeof(elements) = 'array'),
  -- Excalidraw file id -> {"path": "<workspace>/<client>/<file>", "mimeType": "image/jpeg"}
  files jsonb not null default '{}' check (jsonb_typeof(files) = 'object'),
  position integer not null default 0,
  rev bigint not null default 1,
  updated_by_name text not null default '' check (length(updated_by_name) <= 120),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  foreign key (workspace_id, client_id) references public.clients(workspace_id, id) on delete cascade,
  check (pg_column_size(elements) <= 3000000)
);

create index whiteboards_client on public.whiteboards(workspace_id, client_id, position);

alter table public.whiteboards enable row level security;
revoke all on public.whiteboards from public, anon, authenticated;

-- Who is drawing: a team member with access to the client, or someone on the client's side. Null if neither.
create function public.whiteboard_who(p_workspace_id uuid, p_client_id text)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  acc public.client_accounts;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  if public.member_role(p_workspace_id) is not null and public.has_client_access(p_workspace_id, p_client_id) then
    return coalesce(public.my_member_name(p_workspace_id), 'Gecko');
  end if;
  acc := public.my_client_account(p_workspace_id, p_client_id);
  if acc.id is null then raise exception 'forbidden'; end if;
  return left(coalesce(nullif(trim(acc.display_name), ''), acc.email), 120);
end
$$;

create function public.list_whiteboards(p_workspace_id uuid, p_client_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform public.whiteboard_who(p_workspace_id, p_client_id);
  return coalesce((
    select jsonb_agg(jsonb_build_object('id', w.id, 'title', w.title, 'rev', w.rev, 'updatedAt', w.updated_at,
      'updatedBy', w.updated_by_name) order by w.position, w.created_at)
    from public.whiteboards w where w.workspace_id = p_workspace_id and w.client_id = p_client_id
  ), '[]'::jsonb);
end
$$;

create function public.create_whiteboard(p_workspace_id uuid, p_client_id text, p_title text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  who text := public.whiteboard_who(p_workspace_id, p_client_id);
  new_id uuid;
begin
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('gecko.wb.' || p_client_id, 0));
  if (select count(*) from public.whiteboards w where w.workspace_id = p_workspace_id and w.client_id = p_client_id) >= 20 then
    raise exception 'whiteboard_limit';
  end if;
  begin
    insert into public.whiteboards(workspace_id, client_id, title, position, updated_by_name)
    values (p_workspace_id, p_client_id, trim(coalesce(p_title, '')),
      coalesce((select max(w.position) + 1 from public.whiteboards w
                where w.workspace_id = p_workspace_id and w.client_id = p_client_id), 0), who)
    returning id into new_id;
  exception when check_violation then
    raise exception 'invalid_board';
  end;
  return new_id;
end
$$;

create function public.get_whiteboard(p_workspace_id uuid, p_client_id text, p_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  w public.whiteboards%rowtype;
begin
  perform public.whiteboard_who(p_workspace_id, p_client_id);
  select * into w from public.whiteboards where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id;
  if not found then raise exception 'board_not_found'; end if;
  return jsonb_build_object('id', w.id, 'title', w.title, 'elements', w.elements, 'files', w.files, 'rev', w.rev,
    'updatedAt', w.updated_at, 'updatedBy', w.updated_by_name);
end
$$;

-- Cheap check for the 3-second poll: has anyone saved since?
create function public.whiteboard_rev(p_workspace_id uuid, p_client_id text, p_id uuid)
returns bigint
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform public.whiteboard_who(p_workspace_id, p_client_id);
  return (select w.rev from public.whiteboards w
          where w.id = p_id and w.workspace_id = p_workspace_id and w.client_id = p_client_id);
end
$$;

-- Save what changed. Each element keeps the higher version of the two; files only ever get added.
create function public.save_whiteboard(p_workspace_id uuid, p_client_id text, p_id uuid, p_elements jsonb, p_files jsonb)
returns bigint
language plpgsql
security definer
set search_path = ''
as $$
declare
  who text := public.whiteboard_who(p_workspace_id, p_client_id);
  w public.whiteboards%rowtype;
  merged jsonb;
begin
  if jsonb_typeof(coalesce(p_elements, '[]')) <> 'array' or jsonb_typeof(coalesce(p_files, '{}')) <> 'object'
     or exists (select 1 from jsonb_array_elements(coalesce(p_elements, '[]')) e
                where jsonb_typeof(e) <> 'object' or e->>'id' is null)
     or exists (select 1 from jsonb_each(coalesce(p_files, '{}')) f
                where f.value->>'path' not like p_workspace_id::text || '/' || p_client_id || '/%') then
    raise exception 'invalid_board';
  end if;
  select * into w from public.whiteboards
  where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id for update;
  if not found then raise exception 'board_not_found'; end if;
  select coalesce(jsonb_agg(pick order by pick->>'index' collate "C" nulls last, pick->>'id'), '[]'::jsonb) into merged
  from (
    select case
      when cur.e is null then inc.e
      when inc.e is null then cur.e
      when coalesce((inc.e->>'version')::bigint, 0) > coalesce((cur.e->>'version')::bigint, 0) then inc.e
      else cur.e end as pick
    from (select e, e->>'id' as id from jsonb_array_elements(w.elements) e) cur
    full join (select e, e->>'id' as id from jsonb_array_elements(coalesce(p_elements, '[]')) e) inc
      on cur.id = inc.id
  ) picked;
  begin
    update public.whiteboards set elements = merged, files = w.files || coalesce(p_files, '{}'),
      rev = w.rev + 1, updated_by_name = who, updated_at = now()
    where id = w.id;
  exception when check_violation then
    raise exception 'board_too_big';
  end;
  return w.rev + 1;
end
$$;

create function public.rename_whiteboard(p_workspace_id uuid, p_client_id text, p_id uuid, p_title text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform public.whiteboard_who(p_workspace_id, p_client_id);
  begin
    update public.whiteboards set title = trim(coalesce(p_title, '')), rev = rev + 1, updated_at = now()
    where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id;
  exception when check_violation then
    raise exception 'invalid_board';
  end;
  if not found then raise exception 'board_not_found'; end if;
end
$$;

-- Only the team removes a whole board.
create function public.delete_whiteboard(p_workspace_id uuid, p_client_id text, p_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if public.member_role(p_workspace_id) not in ('founder', 'sales', 'editor')
     or not public.has_client_access(p_workspace_id, p_client_id) then raise exception 'forbidden'; end if;
  delete from public.whiteboards where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id;
  if not found then raise exception 'board_not_found'; end if;
end
$$;

revoke all on function public.whiteboard_who(uuid, text), public.list_whiteboards(uuid, text),
  public.create_whiteboard(uuid, text, text), public.get_whiteboard(uuid, text, uuid),
  public.whiteboard_rev(uuid, text, uuid), public.save_whiteboard(uuid, text, uuid, jsonb, jsonb),
  public.rename_whiteboard(uuid, text, uuid, text), public.delete_whiteboard(uuid, text, uuid)
  from public, anon;
grant execute on function public.list_whiteboards(uuid, text), public.create_whiteboard(uuid, text, text),
  public.get_whiteboard(uuid, text, uuid), public.whiteboard_rev(uuid, text, uuid),
  public.save_whiteboard(uuid, text, uuid, jsonb, jsonb), public.rename_whiteboard(uuid, text, uuid, text),
  public.delete_whiteboard(uuid, text, uuid)
  to authenticated;

-- ==== 202611080001_review.sql ====
-- Portal v2, phase D: review and delivery, on the free tier.
-- Each deliverable is a "cut". The team uploads preview versions (720p, watermarked in the edit, up to 50 MB) to the
-- private "previews" bucket; the client watches them, leaves notes pinned to a moment, and the owner or approver
-- approves a version or asks for changes. Every version stays on record. Once a cut is approved the team adds the
-- link to the final file (Google Drive for now); the client sees it on their delivery shelf only once the balance
-- is paid (client_portals.balance_status = 'paid').

create table public.cuts (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null,
  client_id text not null,
  title text not null check (length(trim(title)) between 1 and 160),
  position integer not null default 0 check (position between 0 and 100000),
  status text not null default 'draft' check (status in ('draft', 'review', 'changes', 'approved')),
  -- The latest version uploaded; 0 until the first one.
  version integer not null default 0 check (version between 0 and 1000),
  approved_version integer,
  approved_at timestamptz,
  approved_by text check (length(approved_by) <= 120),
  final_link text check (final_link ~ '^https://' and length(final_link) <= 600),
  final_note text not null default '' check (length(final_note) <= 500),
  delivered_at timestamptz,
  author_name text not null default '' check (length(author_name) <= 120),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  foreign key (workspace_id, client_id) references public.clients(workspace_id, id) on delete cascade,
  check ((status = 'approved') = (approved_version is not null)),
  check (status = 'draft' or version > 0),
  check (final_link is null or status = 'approved'),
  check ((final_link is null) = (delivered_at is null))
);

create index cuts_client on public.cuts(workspace_id, client_id, position);

-- One row per uploaded preview. Never edited: the record of what the client saw.
create table public.cut_versions (
  id uuid primary key default gen_random_uuid(),
  cut_id uuid not null references public.cuts(id) on delete cascade,
  workspace_id uuid not null,
  client_id text not null,
  version integer not null check (version between 1 and 1000),
  path text not null check (length(path) <= 400),
  size bigint not null default 0 check (size between 0 and 60000000),
  seconds numeric(7, 2) check (seconds between 0 and 36000),
  what_changed text not null default '' check (length(what_changed) <= 500),
  uploaded_by text not null default '' check (length(uploaded_by) <= 120),
  created_at timestamptz not null default now(),
  unique (cut_id, version),
  check (starts_with(path, workspace_id::text || '/' || client_id || '/' || cut_id::text || '/'))
);

create table public.cut_notes (
  id uuid primary key default gen_random_uuid(),
  cut_id uuid not null references public.cuts(id) on delete cascade,
  workspace_id uuid not null,
  client_id text not null,
  version integer not null,
  -- The moment in the video the note is about; null for a note on the whole cut.
  at_seconds numeric(7, 2) check (at_seconds between 0 and 36000),
  kind text not null default 'comment' check (kind in ('comment', 'approve', 'changes')),
  from_client boolean not null default false,
  author_name text not null default '' check (length(author_name) <= 120),
  body text not null default '' check (length(body) <= 2000),
  done boolean not null default false,
  created_at timestamptz not null default now(),
  check (kind = 'comment' or from_client),
  check (kind = 'approve' or length(trim(body)) > 0)
);

create index cut_notes_cut on public.cut_notes(cut_id, created_at);

alter table public.cuts enable row level security;
alter table public.cut_versions enable row level security;
alter table public.cut_notes enable row level security;
revoke all on public.cuts, public.cut_versions, public.cut_notes from public, anon, authenticated;

-- ---------- helpers ----------

-- Founders, sales and editors with access to the client make and upload cuts. Returns the member's name.
create function public.cut_team_check(p_workspace_id uuid, p_client_id text)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  if coalesce(public.member_role(p_workspace_id), '') not in ('founder', 'sales', 'editor')
     or not public.has_client_access(p_workspace_id, p_client_id) then raise exception 'forbidden'; end if;
  return coalesce(public.my_member_name(p_workspace_id), 'Gecko');
end
$$;

-- p_team: the team's view (drafts, every note). p_paid: whether the client's balance is in, which unlocks finals.
create function public.cut_to_json(c public.cuts, p_team boolean, p_paid boolean)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select jsonb_build_object(
    'id', c.id, 'title', c.title, 'position', c.position, 'status', c.status, 'version', c.version,
    'approvedVersion', c.approved_version, 'approvedAt', c.approved_at, 'approvedBy', c.approved_by,
    'authorName', c.author_name, 'createdAt', c.created_at, 'updatedAt', c.updated_at,
    'delivered', c.final_link is not null, 'deliveredAt', c.delivered_at,
    'finalLink', case when p_team or p_paid then c.final_link end,
    'finalNote', case when p_team or p_paid then c.final_note else '' end,
    'versions', coalesce((
      select jsonb_agg(jsonb_build_object(
        'version', v.version, 'path', v.path, 'size', v.size, 'seconds', v.seconds,
        'whatChanged', v.what_changed, 'uploadedBy', v.uploaded_by, 'createdAt', v.created_at
      ) order by v.version)
      from public.cut_versions v where v.cut_id = c.id
    ), '[]'::jsonb),
    'notes', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', n.id, 'version', n.version, 'at', n.at_seconds, 'kind', n.kind, 'fromClient', n.from_client,
        'authorName', n.author_name, 'body', n.body, 'done', n.done, 'createdAt', n.created_at
      ) order by n.created_at)
      from public.cut_notes n where n.cut_id = c.id
    ), '[]'::jsonb)
  )
$$;

create function public.cuts_page(p_workspace_id uuid, p_client_id text, p_team boolean)
returns jsonb
language sql
stable
set search_path = ''
as $$
  with paid as (
    select coalesce((select p.balance_status = 'paid' from public.client_portals p
                     where p.workspace_id = p_workspace_id and p.client_id = p_client_id), false) as yes
  )
  select jsonb_build_object(
    'balancePaid', (select yes from paid),
    'cuts', coalesce((
      select jsonb_agg(public.cut_to_json(c, p_team, (select yes from paid)) order by c.position, c.created_at)
      from public.cuts c
      where c.workspace_id = p_workspace_id and c.client_id = p_client_id and (p_team or c.status <> 'draft')
    ), '[]'::jsonb)
  )
$$;

-- ---------- the team ----------

create function public.get_cuts(p_workspace_id uuid, p_client_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform public.cut_team_check(p_workspace_id, p_client_id);
  return public.cuts_page(p_workspace_id, p_client_id, true);
end
$$;

-- New cut (p_id null) or a new title.
create function public.save_cut(p_workspace_id uuid, p_client_id text, p_id uuid, p_title text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  who text := public.cut_team_check(p_workspace_id, p_client_id);
  new_id uuid;
begin
  begin
    if p_id is null then
      if (select count(*) from public.cuts c where c.workspace_id = p_workspace_id and c.client_id = p_client_id) >= 300 then
        raise exception 'too_many_cuts';
      end if;
      insert into public.cuts(workspace_id, client_id, title, position, author_name)
      values (p_workspace_id, p_client_id, trim(coalesce(p_title, '')),
        coalesce((select max(c.position) + 1 from public.cuts c
                  where c.workspace_id = p_workspace_id and c.client_id = p_client_id), 0), who)
      returning id into new_id;
      return new_id;
    end if;
    update public.cuts set title = trim(coalesce(p_title, '')), updated_at = now()
    where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id;
    if not found then raise exception 'cut_not_found'; end if;
  exception when check_violation then
    raise exception 'invalid_cut';
  end;
  return p_id;
end
$$;

-- Record a preview the team just uploaded. A new version of a cut the client has seen goes back to them:
-- the old approval doesn't cover it.
create function public.add_cut_version(
  p_workspace_id uuid, p_client_id text, p_id uuid, p_path text, p_size bigint, p_seconds numeric, p_what_changed text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  who text := public.cut_team_check(p_workspace_id, p_client_id);
  c public.cuts%rowtype;
begin
  select * into c from public.cuts
  where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id for update;
  if not found then raise exception 'cut_not_found'; end if;
  if c.final_link is not null then raise exception 'cut_delivered'; end if;
  begin
    insert into public.cut_versions(cut_id, workspace_id, client_id, version, path, size, seconds, what_changed, uploaded_by)
    values (c.id, p_workspace_id, p_client_id, c.version + 1, coalesce(p_path, ''), coalesce(p_size, 0), p_seconds,
      trim(coalesce(p_what_changed, '')), who);
  exception when check_violation then
    raise exception 'invalid_cut';
  end;
  update public.cuts set version = c.version + 1,
    status = case when c.status = 'draft' then 'draft' else 'review' end,
    approved_version = null, approved_at = null, approved_by = null, updated_at = now()
  where id = c.id returning * into c;
  return public.cut_to_json(c, true, false);
end
$$;

-- Send a draft to the client, or take it back before they've said anything.
create function public.set_cut_status(p_workspace_id uuid, p_client_id text, p_id uuid, p_status text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  c public.cuts%rowtype;
begin
  perform public.cut_team_check(p_workspace_id, p_client_id);
  select * into c from public.cuts
  where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id for update;
  if not found then raise exception 'cut_not_found'; end if;
  if p_status = 'review' and c.status = 'draft' then
    if c.version = 0 then raise exception 'cut_needs_preview'; end if;
  elsif p_status = 'draft' and c.status <> 'draft' then
    if exists (select 1 from public.cut_notes n where n.cut_id = c.id and n.from_client) then
      raise exception 'cut_seen';
    end if;
    if c.status <> 'review' then raise exception 'invalid_cut'; end if;
  else
    raise exception 'invalid_cut';
  end if;
  update public.cuts set status = p_status, updated_at = now() where id = c.id;
end
$$;

-- The final file, once the cut is approved. An empty link takes it off the shelf.
create function public.set_cut_final(p_workspace_id uuid, p_client_id text, p_id uuid, p_link text, p_note text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  c public.cuts%rowtype;
  link text := nullif(trim(coalesce(p_link, '')), '');
begin
  perform public.cut_team_check(p_workspace_id, p_client_id);
  select * into c from public.cuts
  where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id for update;
  if not found then raise exception 'cut_not_found'; end if;
  if c.status <> 'approved' then raise exception 'cut_not_approved'; end if;
  begin
    update public.cuts set final_link = link, final_note = trim(coalesce(p_note, '')),
      delivered_at = case when link is null then null else coalesce(c.delivered_at, now()) end, updated_at = now()
    where id = c.id;
  exception when check_violation then
    raise exception 'invalid_link';
  end;
end
$$;

create function public.team_cut_note(p_workspace_id uuid, p_client_id text, p_id uuid, p_at numeric, p_body text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  who text := public.cut_team_check(p_workspace_id, p_client_id);
  c public.cuts%rowtype;
begin
  select * into c from public.cuts where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id;
  if not found then raise exception 'cut_not_found'; end if;
  begin
    insert into public.cut_notes(cut_id, workspace_id, client_id, version, at_seconds, body, author_name)
    values (c.id, p_workspace_id, p_client_id, greatest(c.version, 1), p_at, trim(coalesce(p_body, '')), who);
  exception when check_violation then
    raise exception 'invalid_note';
  end;
end
$$;

-- The editor ticks off a note once it's handled in the next version.
create function public.set_cut_note_done(p_workspace_id uuid, p_client_id text, p_note uuid, p_done boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform public.cut_team_check(p_workspace_id, p_client_id);
  update public.cut_notes set done = coalesce(p_done, false)
  where id = p_note and workspace_id = p_workspace_id and client_id = p_client_id;
  if not found then raise exception 'invalid_note'; end if;
end
$$;

-- Founders and sales remove a cut. Its preview files are removed by the app first.
create function public.delete_cut(p_workspace_id uuid, p_client_id text, p_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if coalesce(public.member_role(p_workspace_id), '') not in ('founder', 'sales')
     or not public.has_client_access(p_workspace_id, p_client_id) then raise exception 'forbidden'; end if;
  delete from public.cuts where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id;
  if not found then raise exception 'cut_not_found'; end if;
end
$$;

-- ---------- the client ----------

create function public.get_my_cuts(p_workspace_id uuid, p_client_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  if (public.my_client_account(p_workspace_id, p_client_id)).id is null then raise exception 'forbidden'; end if;
  return public.cuts_page(p_workspace_id, p_client_id, false);
end
$$;

-- A note on a moment (or the whole cut), an approval of the version on screen, or a request for changes.
-- Everyone on the client's side comments; the owner and approvers decide.
create function public.client_cut_note(
  p_workspace_id uuid, p_client_id text, p_id uuid, p_kind text, p_version integer, p_at numeric, p_body text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  acc public.client_accounts;
  c public.cuts%rowtype;
  who text;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  acc := public.my_client_account(p_workspace_id, p_client_id);
  if acc.id is null then raise exception 'forbidden'; end if;
  if p_kind not in ('comment', 'approve', 'changes') then raise exception 'invalid_note'; end if;
  if p_kind <> 'comment' and acc.role not in ('owner', 'approver') then raise exception 'approver_only'; end if;
  select * into c from public.cuts
  where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id and status <> 'draft' for update;
  if not found then raise exception 'cut_not_found'; end if;
  if p_kind <> 'comment' and (c.status not in ('review', 'changes') or c.version is distinct from p_version) then
    raise exception 'cut_changed';
  end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('gecko.cutnotes.' || acc.id::text, 0));
  if (select count(*) from public.cut_notes n
      where n.workspace_id = p_workspace_id and n.client_id = p_client_id and n.from_client
        and n.created_at > now() - interval '1 hour') >= 150 then
    raise exception 'feedback_rate_limited';
  end if;
  who := left(coalesce(nullif(trim(acc.display_name), ''), acc.email), 120);
  begin
    insert into public.cut_notes(cut_id, workspace_id, client_id, version, at_seconds, kind, from_client, author_name, body)
    values (c.id, p_workspace_id, p_client_id, coalesce(p_version, c.version),
      case when p_kind = 'comment' then p_at end, p_kind, true, who, trim(coalesce(p_body, '')));
  exception when check_violation then
    raise exception 'invalid_note';
  end;
  if p_kind = 'approve' then
    update public.cuts set status = 'approved', approved_version = c.version, approved_at = now(), approved_by = who,
      updated_at = now() where id = c.id;
  elsif p_kind = 'changes' then
    update public.cuts set status = 'changes', updated_at = now() where id = c.id;
  end if;
end
$$;

-- ---------- preview files ----------
-- Paths are <workspace>/<client>/<cut>/<file>. The team reads and writes them; the client reads them once the
-- cut has been sent (never a draft).

create function public.cut_file_access(p_name text, p_write boolean)
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  parts text[] := string_to_array(p_name, '/');
  ws uuid;
  cut uuid;
begin
  if array_length(parts, 1) <> 4 or parts[1] !~ '^[0-9a-f-]{36}$' or parts[3] !~ '^[0-9a-f-]{36}$' then
    return false;
  end if;
  ws := parts[1]::uuid;
  cut := parts[3]::uuid;
  if not exists (select 1 from public.cuts c where c.id = cut and c.workspace_id = ws and c.client_id = parts[2]) then
    return false;
  end if;
  if coalesce(public.member_role(ws), '') in ('founder', 'sales', 'editor') and public.has_client_access(ws, parts[2]) then
    return true;
  end if;
  return not p_write
    and (public.my_client_account(ws, parts[2])).id is not null
    and exists (select 1 from public.cuts c where c.id = cut and c.status <> 'draft');
end
$$;

revoke all on function public.cut_team_check(uuid, text), public.cut_to_json(public.cuts, boolean, boolean),
  public.cuts_page(uuid, text, boolean), public.get_cuts(uuid, text), public.save_cut(uuid, text, uuid, text),
  public.add_cut_version(uuid, text, uuid, text, bigint, numeric, text), public.set_cut_status(uuid, text, uuid, text),
  public.set_cut_final(uuid, text, uuid, text, text), public.team_cut_note(uuid, text, uuid, numeric, text),
  public.set_cut_note_done(uuid, text, uuid, boolean), public.delete_cut(uuid, text, uuid),
  public.get_my_cuts(uuid, text), public.client_cut_note(uuid, text, uuid, text, integer, numeric, text),
  public.cut_file_access(text, boolean)
  from public, anon;
revoke all on function public.cut_to_json(public.cuts, boolean, boolean), public.cuts_page(uuid, text, boolean)
  from authenticated;
grant execute on function public.get_cuts(uuid, text), public.save_cut(uuid, text, uuid, text),
  public.add_cut_version(uuid, text, uuid, text, bigint, numeric, text), public.set_cut_status(uuid, text, uuid, text),
  public.set_cut_final(uuid, text, uuid, text, text), public.team_cut_note(uuid, text, uuid, numeric, text),
  public.set_cut_note_done(uuid, text, uuid, boolean), public.delete_cut(uuid, text, uuid),
  public.get_my_cuts(uuid, text), public.client_cut_note(uuid, text, uuid, text, integer, numeric, text),
  public.cut_file_access(text, boolean)
  to authenticated;

do $$
begin
  if exists (select 1 from information_schema.tables where table_schema = 'storage' and table_name = 'buckets') then
    insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
    values ('previews', 'previews', false, 52428800, array['video/mp4', 'video/quicktime', 'video/webm'])
    on conflict (id) do nothing;
    execute $p$create policy previews_read on storage.objects for select to authenticated
      using (bucket_id = 'previews' and public.cut_file_access(name, false))$p$;
    execute $p$create policy previews_insert on storage.objects for insert to authenticated
      with check (bucket_id = 'previews' and public.cut_file_access(name, true))$p$;
    execute $p$create policy previews_delete on storage.objects for delete to authenticated
      using (bucket_id = 'previews' and public.cut_file_access(name, true))$p$;
  end if;
end
$$;

-- ==== 202611090001_invoices.sql ====
-- Portal v2, phase E: invoices.
-- Invoices are built from what's already in the app: the plan price on the client's overview, the 50/50 split,
-- and the talent, location and props costs Gecko paid upfront (phase B). Nobody retypes them.
-- A draft is team only. Sending gives it its number (GK-2026-001, in order through the year) and shows it in the
-- client's Money page; it can't be edited after that, only cancelled. Gecko records payments by hand: there is no
-- online payment. Paying the deposit or the balance invoice updates the overview, and a paid balance unlocks the
-- final files (phase D).
-- Tax and stamp lines come from Gecko's invoice settings. Nothing can be sent until the founder records that the
-- accountant has checked those lines, and changing them asks for that check again.
-- Money stays with the founder and sales on Gecko's side, and with the owner and finance on the client's side.

-- ---------- tables ----------

create function public.invoice_taxes_ok(p jsonb)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select jsonb_typeof(p) = 'array' and jsonb_array_length(p) <= 5 and not exists (
    select 1 from jsonb_array_elements(p) x
    where jsonb_typeof(x) <> 'object'
       or length(trim(coalesce(x->>'label', ''))) not between 1 and 80
       or coalesce(x->>'kind', '') not in ('rate', 'fixed')
       or jsonb_typeof(x->'value') is distinct from 'number'
       or (x->>'value')::numeric < 0
       or (x->>'kind' = 'rate' and (x->>'value')::numeric > 100)
       or (x->>'kind' = 'fixed' and (x->>'value')::numeric > 100000)
  )
$$;

create function public.invoice_lines_ok(p jsonb)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select jsonb_typeof(p) = 'array' and jsonb_array_length(p) <= 40 and not exists (
    select 1 from jsonb_array_elements(p) x
    where jsonb_typeof(x) <> 'object'
       or length(trim(coalesce(x->>'label', ''))) not between 1 and 200
       or length(coalesce(x->>'detail', '')) > 300
       or jsonb_typeof(x->'qty') is distinct from 'number'
       or (x->>'qty')::numeric <= 0 or (x->>'qty')::numeric > 10000
       or jsonb_typeof(x->'unit') is distinct from 'number'
       or abs((x->>'unit')::numeric) > 10000000
       or jsonb_typeof(coalesce(x->'taxed', 'true'::jsonb)) <> 'boolean'
       or (x ? 'optionId' and coalesce(x->>'optionId', '') !~ '^[0-9a-f-]{36}$')
  )
$$;

-- Gecko's own details, printed on every invoice. One row per workspace.
create table public.invoice_settings (
  workspace_id uuid primary key references public.workspaces(id) on delete cascade,
  legal_name text not null default '' check (length(legal_name) <= 160),
  address text not null default '' check (length(address) <= 400),
  tax_id text not null default '' check (length(tax_id) <= 60),
  contact text not null default '' check (length(contact) <= 200),
  -- How to pay: bank and RIB, cash, cheque. Printed at the bottom of the invoice.
  payment text not null default '' check (length(payment) <= 1000),
  due_days integer not null default 7 check (due_days between 0 and 90),
  taxes jsonb not null default '[]' check (public.invoice_taxes_ok(taxes)),
  -- Who confirmed the accountant checked the tax lines above, and when. Cleared whenever the lines change.
  taxes_checked_by text not null default '' check (length(taxes_checked_by) <= 120),
  taxes_checked_at timestamptz,
  updated_at timestamptz not null default now()
);

create table public.invoices (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null,
  client_id text not null,
  kind text not null check (kind in ('deposit', 'balance', 'month', 'extra')),
  status text not null default 'draft' check (status in ('draft', 'sent', 'paid', 'void')),
  number text check (number ~ '^GK-[0-9]{4}-[0-9]{3,}$'),
  lang text not null default 'fr' check (lang in ('fr', 'en')),
  title text not null default '' check (length(title) <= 160),
  issue_date date not null default current_date,
  due_date date not null default current_date,
  bill_to jsonb not null default '{}' check (jsonb_typeof(bill_to) = 'object' and pg_catalog.pg_column_size(bill_to) < 4000),
  -- Gecko's details as they were when the invoice was sent.
  seller jsonb not null default '{}' check (jsonb_typeof(seller) = 'object'),
  lines jsonb not null default '[]' check (public.invoice_lines_ok(lines)),
  taxes jsonb not null default '[]' check (public.invoice_taxes_ok(taxes)),
  note text not null default '' check (length(note) <= 1000),
  subtotal numeric(12, 3) not null default 0,
  tax_total numeric(12, 3) not null default 0,
  total numeric(12, 3) not null default 0 check (total >= 0),
  sent_at timestamptz,
  paid_on date,
  paid_how text not null default '' check (length(paid_how) <= 120),
  voided_at timestamptz,
  void_reason text not null default '' check (length(void_reason) <= 300),
  author_name text not null default '' check (length(author_name) <= 120),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (workspace_id, number),
  foreign key (workspace_id, client_id) references public.clients(workspace_id, id) on delete cascade,
  check ((status = 'draft') = (number is null)),
  check ((status = 'paid') = (paid_on is not null)),
  check ((status = 'void') = (voided_at is not null)),
  check (due_date >= issue_date)
);

create index invoices_client on public.invoices(workspace_id, client_id, created_at);

alter table public.invoice_settings enable row level security;
alter table public.invoices enable row level security;
revoke all on public.invoice_settings, public.invoices from public, anon, authenticated;

-- ---------- helpers ----------

-- Founders and sales with access to the client handle money. Returns the member's name.
create function public.invoice_team_check(p_workspace_id uuid, p_client_id text)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  if coalesce(public.member_role(p_workspace_id), '') not in ('founder', 'sales')
     or not public.has_client_access(p_workspace_id, p_client_id) then raise exception 'forbidden'; end if;
  return coalesce(public.my_member_name(p_workspace_id), 'Gecko');
end
$$;

-- Subtotal, tax and total. Rates apply to the taxed lines; fixed amounts (a stamp) are added once.
create function public.invoice_totals(p_lines jsonb, p_taxes jsonb)
returns table (subtotal numeric, tax_total numeric, total numeric, tax_rows jsonb)
language sql
immutable
set search_path = ''
as $$
  with l as (
    select round((x->>'qty')::numeric * (x->>'unit')::numeric, 3) as amount,
           coalesce((x->>'taxed')::boolean, true) as taxed
    from jsonb_array_elements(coalesce(p_lines, '[]')) x
  ), s as (
    select coalesce(sum(amount), 0) as sub, coalesce(sum(amount) filter (where taxed), 0) as base from l
  ), t as (
    select x->>'label' as label, x->>'kind' as kind, (x->>'value')::numeric as value,
           case when x->>'kind' = 'rate' then round(s.base * (x->>'value')::numeric / 100, 3)
                else round((x->>'value')::numeric, 3) end as amount, n
    from s, jsonb_array_elements(coalesce(p_taxes, '[]')) with ordinality as e(x, n)
  )
  select s.sub, coalesce((select sum(amount) from t), 0), s.sub + coalesce((select sum(amount) from t), 0),
    coalesce((select jsonb_agg(jsonb_build_object('label', label, 'kind', kind, 'value', value, 'amount', amount)
                               order by n) from t), '[]'::jsonb)
  from s
$$;

create function public.invoice_to_json(i public.invoices, p_team boolean)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select jsonb_build_object(
    'id', i.id, 'kind', i.kind, 'status', i.status, 'number', i.number, 'lang', i.lang, 'title', i.title,
    'issueDate', i.issue_date, 'dueDate', i.due_date,
    'overdue', i.status = 'sent' and i.due_date < current_date,
    'billTo', i.bill_to, 'seller', i.seller, 'lines', i.lines,
    'taxes', (select tax_rows from public.invoice_totals(i.lines, i.taxes)),
    'note', i.note, 'subtotal', i.subtotal, 'taxTotal', i.tax_total, 'total', i.total,
    'sentAt', i.sent_at, 'paidOn', i.paid_on, 'paidHow', i.paid_how,
    'voidedAt', i.voided_at, 'voidReason', case when p_team then i.void_reason else '' end,
    'authorName', case when p_team then i.author_name else '' end,
    'createdAt', i.created_at, 'updatedAt', i.updated_at
  )
$$;

create function public.invoice_settings_json(p_workspace_id uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'legalName', coalesce(s.legal_name, ''), 'address', coalesce(s.address, ''), 'taxId', coalesce(s.tax_id, ''),
    'contact', coalesce(s.contact, ''), 'payment', coalesce(s.payment, ''), 'dueDays', coalesce(s.due_days, 7),
    'taxes', coalesce(s.taxes, '[]'::jsonb), 'taxesCheckedBy', coalesce(s.taxes_checked_by, ''),
    'taxesCheckedAt', s.taxes_checked_at
  )
  from (select 1) one
  left join public.invoice_settings s on s.workspace_id = p_workspace_id
$$;

-- Costs Gecko paid for this client that aren't on an invoice yet: approved, booked, shot or paid, bought by Gecko,
-- with a cost, and not on any draft or sent invoice.
create function public.invoice_open_costs(p_workspace_id uuid, p_client_id text, p_except uuid default null)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', o.id, 'kind', o.kind, 'name', o.name, 'role', o.role, 'cost', o.cost, 'status', o.status
  ) order by o.kind, o.created_at), '[]'::jsonb)
  from public.production_options o
  where o.workspace_id = p_workspace_id and o.client_id = p_client_id and o.bought_by = 'gecko' and o.cost > 0
    and o.status in ('approved', 'booked', 'shot', 'paid')
    and not exists (
      select 1 from public.invoices i, jsonb_array_elements(i.lines) x
      where i.workspace_id = p_workspace_id and i.client_id = p_client_id and i.status <> 'void'
        and (p_except is null or i.id <> p_except) and x->>'optionId' = o.id::text
    )
$$;

-- ---------- settings (founder edits, sales reads) ----------

create function public.get_invoice_settings(p_workspace_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  if coalesce(public.member_role(p_workspace_id), '') not in ('founder', 'sales') then raise exception 'forbidden'; end if;
  return public.invoice_settings_json(p_workspace_id);
end
$$;

create function public.save_invoice_settings(p_workspace_id uuid, p jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  old_taxes jsonb;
  new_taxes jsonb := coalesce(p->'taxes', '[]'::jsonb);
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  if public.member_role(p_workspace_id) is distinct from 'founder' then raise exception 'founder_only'; end if;
  if p is null or jsonb_typeof(p) <> 'object' then raise exception 'invalid_invoice_settings'; end if;
  select taxes into old_taxes from public.invoice_settings where workspace_id = p_workspace_id;
  begin
    insert into public.invoice_settings as s
      (workspace_id, legal_name, address, tax_id, contact, payment, due_days, taxes)
    values (p_workspace_id, trim(coalesce(p->>'legalName', '')), trim(coalesce(p->>'address', '')),
      trim(coalesce(p->>'taxId', '')), trim(coalesce(p->>'contact', '')), trim(coalesce(p->>'payment', '')),
      coalesce((p->>'dueDays')::integer, 7), new_taxes)
    on conflict (workspace_id) do update set
      legal_name = excluded.legal_name, address = excluded.address, tax_id = excluded.tax_id,
      contact = excluded.contact, payment = excluded.payment, due_days = excluded.due_days, taxes = excluded.taxes,
      -- New tax lines need the accountant again.
      taxes_checked_by = case when s.taxes = excluded.taxes then s.taxes_checked_by else '' end,
      taxes_checked_at = case when s.taxes = excluded.taxes then s.taxes_checked_at end,
      updated_at = now();
  exception when check_violation or invalid_text_representation then
    raise exception 'invalid_invoice_settings';
  end;
  return public.invoice_settings_json(p_workspace_id);
end
$$;

-- The founder records that the accountant checked the tax lines as they stand. p_checked false takes it back.
create function public.confirm_invoice_taxes(p_workspace_id uuid, p_checked boolean, p_by text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  if public.member_role(p_workspace_id) is distinct from 'founder' then raise exception 'founder_only'; end if;
  if p_checked and length(trim(coalesce(p_by, ''))) not between 1 and 120 then raise exception 'invalid_invoice_settings'; end if;
  insert into public.invoice_settings as s (workspace_id) values (p_workspace_id) on conflict (workspace_id) do nothing;
  update public.invoice_settings set
    taxes_checked_by = case when p_checked then trim(p_by) else '' end,
    taxes_checked_at = case when p_checked then now() end,
    updated_at = now()
  where workspace_id = p_workspace_id;
  return public.invoice_settings_json(p_workspace_id);
end
$$;

-- ---------- the team ----------

create function public.get_invoices(p_workspace_id uuid, p_client_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  portal public.client_portals%rowtype;
begin
  perform public.invoice_team_check(p_workspace_id, p_client_id);
  select * into portal from public.client_portals where workspace_id = p_workspace_id and client_id = p_client_id;
  return jsonb_build_object(
    'settings', public.invoice_settings_json(p_workspace_id),
    'plan', portal.plan, 'price', portal.price, 'campaign', coalesce(portal.campaign, ''),
    'depositStatus', portal.deposit_status, 'balanceStatus', portal.balance_status,
    'openCosts', public.invoice_open_costs(p_workspace_id, p_client_id),
    'invoices', coalesce((
      select jsonb_agg(public.invoice_to_json(i, true) order by i.created_at desc)
      from public.invoices i where i.workspace_id = p_workspace_id and i.client_id = p_client_id
    ), '[]'::jsonb)
  );
end
$$;

-- A new draft, filled from the overview. Deposit: half the plan price. Balance: the other half plus every cost
-- Gecko paid that isn't invoiced yet. Month: the monthly fee plus those costs. Extra: empty, for anything else.
create function public.create_invoice(p_workspace_id uuid, p_client_id text, p_kind text, p_lang text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  who text := public.invoice_team_check(p_workspace_id, p_client_id);
  portal public.client_portals%rowtype;
  settings jsonb := public.invoice_settings_json(p_workspace_id);
  lang text := case when p_lang = 'en' then 'en' else 'fr' end;
  en boolean := p_lang = 'en';
  what text;
  lines jsonb := '[]'::jsonb;
  bill jsonb;
  title text;
  new_id uuid;
  o record;
begin
  if p_kind is null or p_kind not in ('deposit', 'balance', 'month', 'extra') then raise exception 'invalid_invoice'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('gecko.invoices.' || p_client_id, 0));
  if (select count(*) from public.invoices i where i.workspace_id = p_workspace_id and i.client_id = p_client_id) >= 500 then
    raise exception 'too_many_invoices';
  end if;
  if p_kind in ('deposit', 'balance') and exists (
    select 1 from public.invoices i
    where i.workspace_id = p_workspace_id and i.client_id = p_client_id and i.kind = p_kind and i.status <> 'void'
  ) then raise exception 'invoice_exists'; end if;
  select * into portal from public.client_portals where workspace_id = p_workspace_id and client_id = p_client_id;
  if p_kind <> 'extra' and coalesce(portal.price, 0) <= 0 then raise exception 'invoice_needs_price'; end if;

  what := coalesce(nullif(trim(portal.campaign), ''), case portal.plan
    when 'test' then case when en then 'The Test' else 'Le Test' end
    when 'regular' then case when en then 'Regular plan' else 'Formule Regular' end
    when 'pro' then case when en then 'Pro plan' else 'Formule Pro' end
    when 'partner' then 'Creative Partner'
    else case when en then 'Video campaign' else 'Campagne vidéo' end end);

  if p_kind = 'deposit' then
    lines := jsonb_build_array(jsonb_build_object(
      'label', what || case when en then ', deposit (50%)' else ', acompte (50 %)' end,
      'qty', 1, 'unit', round(portal.price / 2, 3), 'taxed', true));
    title := '';
  elsif p_kind = 'balance' then
    lines := jsonb_build_array(jsonb_build_object(
      'label', what || case when en then ', balance (50%)' else ', solde (50 %)' end,
      'qty', 1, 'unit', portal.price - round(portal.price / 2, 3), 'taxed', true));
    title := '';
  elsif p_kind = 'month' then
    title := pg_catalog.to_char(current_date, 'MM/YYYY');
    lines := jsonb_build_array(jsonb_build_object(
      'label', what || ', ' || title, 'qty', 1, 'unit', portal.price, 'taxed', true));
    title := case when en then 'Month ' else 'Mois ' end || title;
  else
    title := '';
  end if;

  if p_kind in ('balance', 'month') then
    for o in
      select * from jsonb_to_recordset(public.invoice_open_costs(p_workspace_id, p_client_id))
        as x(id uuid, kind text, name text, role text, cost numeric, status text)
    loop
      lines := lines || jsonb_build_array(jsonb_build_object(
        'label', case o.kind
          when 'talent' then case when en then 'Talent: ' else 'Talent : ' end
          when 'location' then case when en then 'Location: ' else 'Lieu : ' end
          else case when en then 'Props: ' else 'Accessoires : ' end end || o.name,
        'detail', case when en then 'Paid by Gecko on your behalf' else 'Avancé par Gecko pour votre compte' end,
        'qty', 1, 'unit', o.cost, 'taxed', false, 'optionId', o.id));
    end loop;
  end if;

  -- Bill the same company as last time; the first time, the name from onboarding.
  select i.bill_to into bill from public.invoices i
  where i.workspace_id = p_workspace_id and i.client_id = p_client_id and i.bill_to <> '{}'::jsonb
  order by i.created_at desc limit 1;
  if bill is null then
    select jsonb_build_object(
      'name', left(coalesce(nullif(trim(ob.data->>'company'), ''), nullif(trim(ob.data->>'brand'), ''), c.brand), 160),
      'address', '', 'taxId', '',
      'email', left(coalesce(nullif(trim(ob.data->>'email'), ''), ''), 160))
    into bill
    from public.clients c
    left join public.client_onboarding ob on ob.workspace_id = c.workspace_id and ob.client_id = c.id
    where c.workspace_id = p_workspace_id and c.id = p_client_id;
  end if;

  insert into public.invoices(workspace_id, client_id, kind, lang, title, issue_date, due_date, bill_to, lines, taxes,
    subtotal, tax_total, total, author_name)
  select p_workspace_id, p_client_id, p_kind, lang, title, current_date,
    current_date + (settings->>'dueDays')::integer, coalesce(bill, '{}'::jsonb), lines, settings->'taxes',
    t.subtotal, t.tax_total, greatest(t.total, 0), who
  from public.invoice_totals(lines, settings->'taxes') t
  returning id into new_id;
  return new_id;
end
$$;

-- Change a draft. Sent invoices are fixed: cancel and make a new one instead.
create function public.save_invoice(p_workspace_id uuid, p_client_id text, p_id uuid, p jsonb)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  i public.invoices%rowtype;
  new_lines jsonb := coalesce(p->'lines', '[]'::jsonb);
  bill jsonb := coalesce(p->'billTo', '{}'::jsonb);
  v_taxes jsonb := public.invoice_settings_json(p_workspace_id)->'taxes';
  t record;
begin
  perform public.invoice_team_check(p_workspace_id, p_client_id);
  if p is null or jsonb_typeof(p) <> 'object' then raise exception 'invalid_invoice'; end if;
  select * into i from public.invoices
  where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id for update;
  if not found then raise exception 'invoice_not_found'; end if;
  if i.status <> 'draft' then raise exception 'invoice_locked'; end if;
  if not public.invoice_lines_ok(new_lines) then raise exception 'invalid_invoice'; end if;
  -- A cost goes on one invoice only, and only a cost of this client.
  if exists (
    select 1 from jsonb_array_elements(new_lines) x
    where x ? 'optionId' and (
      not exists (select 1 from public.production_options o
                  where o.id = (x->>'optionId')::uuid and o.workspace_id = p_workspace_id and o.client_id = p_client_id)
      or exists (select 1 from public.invoices j, jsonb_array_elements(j.lines) y
                 where j.workspace_id = p_workspace_id and j.client_id = p_client_id and j.status <> 'void'
                   and j.id <> p_id and y->>'optionId' = x->>'optionId'))
  ) then raise exception 'invoice_cost_taken'; end if;
  if jsonb_typeof(bill) <> 'object' or exists (
    select 1 from jsonb_each(bill) e
    where e.key not in ('name', 'address', 'taxId', 'email') or jsonb_typeof(e.value) <> 'string'
      or length(e.value #>> '{}') > 400
  ) then raise exception 'invalid_invoice'; end if;
  select * into t from public.invoice_totals(new_lines, v_taxes);
  if t.total < 0 then raise exception 'invoice_negative'; end if;
  begin
    update public.invoices set
      lang = case when p->>'lang' = 'en' then 'en' else 'fr' end,
      title = trim(coalesce(p->>'title', '')),
      issue_date = coalesce((p->>'issueDate')::date, issue_date),
      due_date = coalesce((p->>'dueDate')::date, due_date),
      bill_to = bill, lines = new_lines, taxes = v_taxes, note = trim(coalesce(p->>'note', '')),
      subtotal = t.subtotal, tax_total = t.tax_total, total = t.total, updated_at = now()
    where id = p_id;
  exception when check_violation or invalid_datetime_format or datetime_field_overflow then
    raise exception 'invalid_invoice';
  end;
end
$$;

-- Send: number it, freeze Gecko's details and the tax lines, show it to the client, and mark its costs invoiced.
create function public.send_invoice(p_workspace_id uuid, p_client_id text, p_id uuid)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  i public.invoices%rowtype;
  s jsonb := public.invoice_settings_json(p_workspace_id);
  t record;
  n integer;
  num text;
  stamped jsonb;
begin
  perform public.invoice_team_check(p_workspace_id, p_client_id);
  select * into i from public.invoices
  where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id for update;
  if not found then raise exception 'invoice_not_found'; end if;
  if i.status <> 'draft' then raise exception 'invoice_locked'; end if;
  if s->>'taxesCheckedAt' is null then raise exception 'taxes_unchecked'; end if;
  if trim(s->>'legalName') = '' or trim(s->>'payment') = '' then raise exception 'invoice_settings_missing'; end if;
  if length(trim(coalesce(i.bill_to->>'name', ''))) = 0 then raise exception 'invoice_needs_client_name'; end if;
  select * into t from public.invoice_totals(i.lines, s->'taxes');
  if jsonb_array_length(i.lines) = 0 or t.total <= 0 then raise exception 'invoice_empty'; end if;
  if i.issue_date > current_date then raise exception 'invalid_invoice'; end if;

  -- Numbers run in order through the year of the invoice date, with no gaps: one is only taken here.
  insert into public.invoice_sequences(workspace_id, year, next_number)
  values (p_workspace_id, extract(year from i.issue_date)::integer, 2)
  on conflict (workspace_id, year) do update set next_number = public.invoice_sequences.next_number + 1
  returning next_number - 1 into n;
  num := 'GK-' || extract(year from i.issue_date)::integer::text || '-' || lpad(n::text, 3, '0');

  -- Each cost line remembers where its cost stood, so cancelling the invoice puts it back.
  select coalesce(jsonb_agg(case when x ? 'optionId' then x || jsonb_build_object('was',
      (select o.status from public.production_options o where o.id = (x->>'optionId')::uuid)) else x end
    order by pos), '[]'::jsonb)
  into stamped from jsonb_array_elements(i.lines) with ordinality as e(x, pos);

  update public.invoices set status = 'sent', number = num, sent_at = now(), lines = stamped, taxes = s->'taxes',
    subtotal = t.subtotal, tax_total = t.tax_total, total = t.total,
    seller = jsonb_build_object('name', s->>'legalName', 'address', s->>'address', 'taxId', s->>'taxId',
      'contact', s->>'contact', 'payment', s->>'payment'),
    updated_at = now()
  where id = p_id;

  update public.production_options o set status = 'invoiced', updated_at = now()
  where o.workspace_id = p_workspace_id and o.client_id = p_client_id
    and o.id in (select (x->>'optionId')::uuid from jsonb_array_elements(i.lines) x where x ? 'optionId');

  if i.kind = 'balance' then
    update public.client_portals set balance_status = 'due'
    where workspace_id = p_workspace_id and client_id = p_client_id and balance_status = 'later';
  end if;
  return num;
end
$$;

-- Record the money coming in, or take it back if it was marked by mistake. The deposit and the balance invoices
-- keep the overview in step; a paid balance unlocks the final files.
create function public.mark_invoice_paid(
  p_workspace_id uuid, p_client_id text, p_id uuid, p_paid boolean, p_on date, p_how text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  i public.invoices%rowtype;
begin
  perform public.invoice_team_check(p_workspace_id, p_client_id);
  select * into i from public.invoices
  where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id for update;
  if not found then raise exception 'invoice_not_found'; end if;
  if p_paid then
    if i.status <> 'sent' then raise exception 'invoice_not_sent'; end if;
    if p_on is null or p_on > current_date or p_on < i.issue_date - 365 then raise exception 'invalid_payment'; end if;
    begin
      update public.invoices set status = 'paid', paid_on = p_on, paid_how = trim(coalesce(p_how, '')), updated_at = now()
      where id = p_id;
    exception when check_violation then
      raise exception 'invalid_payment';
    end;
  else
    if i.status <> 'paid' then raise exception 'invoice_not_paid'; end if;
    update public.invoices set status = 'sent', paid_on = null, paid_how = '', updated_at = now() where id = p_id;
  end if;
  if i.kind = 'deposit' then
    update public.client_portals set deposit_status = case when p_paid then 'paid' else 'due' end
    where workspace_id = p_workspace_id and client_id = p_client_id;
  elsif i.kind = 'balance' then
    update public.client_portals set balance_status = case when p_paid then 'paid' else 'due' end
    where workspace_id = p_workspace_id and client_id = p_client_id;
  end if;
end
$$;

-- Cancel a sent invoice. Its number stays used and it stays on record, marked cancelled; its costs go back to
-- the open list for the next invoice. A paid invoice has to be marked unpaid first.
create function public.void_invoice(p_workspace_id uuid, p_client_id text, p_id uuid, p_reason text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  i public.invoices%rowtype;
  x jsonb;
begin
  perform public.invoice_team_check(p_workspace_id, p_client_id);
  select * into i from public.invoices
  where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id for update;
  if not found then raise exception 'invoice_not_found'; end if;
  if i.status = 'paid' then raise exception 'invoice_paid'; end if;
  if i.status <> 'sent' then raise exception 'invoice_not_sent'; end if;
  if length(trim(coalesce(p_reason, ''))) not between 1 and 300 then raise exception 'invoice_needs_reason'; end if;
  update public.invoices set status = 'void', voided_at = now(), void_reason = trim(p_reason), updated_at = now()
  where id = p_id;
  for x in select * from jsonb_array_elements(i.lines) loop
    if x ? 'optionId' then
      update public.production_options set status = coalesce(x->>'was', 'paid'), updated_at = now()
      where id = (x->>'optionId')::uuid and workspace_id = p_workspace_id and client_id = p_client_id
        and status = 'invoiced';
    end if;
  end loop;
  if i.kind = 'balance' then
    update public.client_portals set balance_status = 'later'
    where workspace_id = p_workspace_id and client_id = p_client_id and balance_status = 'due';
  end if;
end
$$;

-- Only drafts can be deleted: once a number is given, the invoice stays.
create function public.delete_invoice(p_workspace_id uuid, p_client_id text, p_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform public.invoice_team_check(p_workspace_id, p_client_id);
  delete from public.invoices
  where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id and status = 'draft';
  if not found then
    if exists (select 1 from public.invoices where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id) then
      raise exception 'invoice_locked';
    end if;
    raise exception 'invoice_not_found';
  end if;
end
$$;

-- ---------- the client ----------

-- Owners and finance see every invoice Gecko has sent them. Others get nothing.
create function public.get_my_invoices(p_workspace_id uuid, p_client_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  acc public.client_accounts;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  acc := public.my_client_account(p_workspace_id, p_client_id);
  if acc.id is null then raise exception 'forbidden'; end if;
  if acc.role not in ('owner', 'finance') then raise exception 'money_only'; end if;
  return coalesce((
    select jsonb_agg(public.invoice_to_json(i, false) order by i.issue_date desc, i.number desc)
    from public.invoices i
    where i.workspace_id = p_workspace_id and i.client_id = p_client_id and i.status <> 'draft'
  ), '[]'::jsonb);
end
$$;

revoke all on function public.invoice_taxes_ok(jsonb), public.invoice_lines_ok(jsonb),
  public.invoice_team_check(uuid, text), public.invoice_totals(jsonb, jsonb),
  public.invoice_to_json(public.invoices, boolean), public.invoice_settings_json(uuid),
  public.invoice_open_costs(uuid, text, uuid), public.get_invoice_settings(uuid),
  public.save_invoice_settings(uuid, jsonb), public.confirm_invoice_taxes(uuid, boolean, text),
  public.get_invoices(uuid, text), public.create_invoice(uuid, text, text, text),
  public.save_invoice(uuid, text, uuid, jsonb), public.send_invoice(uuid, text, uuid),
  public.mark_invoice_paid(uuid, text, uuid, boolean, date, text), public.void_invoice(uuid, text, uuid, text),
  public.delete_invoice(uuid, text, uuid), public.get_my_invoices(uuid, text)
  from public, anon;
revoke all on function public.invoice_team_check(uuid, text), public.invoice_to_json(public.invoices, boolean),
  public.invoice_settings_json(uuid), public.invoice_open_costs(uuid, text, uuid)
  from authenticated;
grant execute on function public.get_invoice_settings(uuid), public.save_invoice_settings(uuid, jsonb),
  public.confirm_invoice_taxes(uuid, boolean, text), public.get_invoices(uuid, text),
  public.create_invoice(uuid, text, text, text), public.save_invoice(uuid, text, uuid, jsonb),
  public.send_invoice(uuid, text, uuid), public.mark_invoice_paid(uuid, text, uuid, boolean, date, text),
  public.void_invoice(uuid, text, uuid, text), public.delete_invoice(uuid, text, uuid),
  public.get_my_invoices(uuid, text)
  to authenticated;

-- ==== 202611100001_results_and_library.sql ====
-- Portal v2, phase F: results and the library.
--
-- Results. Gecko doesn't run the ads, so the numbers come from the client (or their media buyer). Each video that
-- goes online is a "post": where it ran, paid or organic, the link and the day it went live. Numbers are read at two
-- checkpoints, 7 and 30 days after going live, so videos compare fairly. The client drops screenshots of their
-- Insights or Ads Manager; Gecko (or the client) types the numbers in. Only the template's metrics are asked for.
-- Once a month Gecko writes a short read: the strongest and weakest video, what we learned, what we test next. On
-- publishing, the tests land in Ideas as Gecko drafts.
--
-- Library. Every clip and still from every shoot, tagged and filterable. The files stay in Google Drive; the
-- portal shows a thumbnail. The client never gets the Drive link (raw footage isn't part of the deal): they pick
-- clips and ask Gecko to make something from them. Clips showing talent carry that talent's usage terms.

-- ---------- results ----------

create table public.posts (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null,
  client_id text not null,
  cut_id uuid references public.cuts(id) on delete set null,
  title text not null check (length(trim(title)) between 1 and 160),
  platform text not null default 'instagram' check (platform in ('instagram', 'tiktok', 'facebook', 'youtube', 'other')),
  paid boolean not null default false,
  link text not null default '' check (length(link) <= 600 and (link = '' or link ~* '^https://\S+$')),
  live_on date not null,
  -- Cinematic: press and features, one link per line.
  press text not null default '' check (length(press) <= 2000),
  from_client boolean not null default false,
  author_name text not null default '' check (length(author_name) <= 120),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  foreign key (workspace_id, client_id) references public.clients(workspace_id, id) on delete cascade
);

create index posts_client on public.posts(workspace_id, client_id, live_on);

-- Only these numbers are kept. Performance: spend, impressions, 3 s and 15 s views, clicks, purchases, revenue.
-- Cinematic: reach, views, average watch time (s), completion (%), saves, shares, comments, new followers.
create function public.result_metrics_ok(m jsonb)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select jsonb_typeof(m) = 'object'
    and not exists (
      select 1 from jsonb_each(m) e
      where e.key not in ('spend', 'impressions', 'views3s', 'views15s', 'clicks', 'purchases', 'revenue',
                          'reach', 'views', 'avgWatch', 'completion', 'saves', 'shares', 'comments', 'follows')
         or jsonb_typeof(e.value) <> 'number'
         or (e.value::text)::numeric < 0
         or (e.value::text)::numeric > 1000000000000
         or (e.key = 'completion' and (e.value::text)::numeric > 100)
    )
$$;

create table public.post_numbers (
  id uuid primary key default gen_random_uuid(),
  post_id uuid not null references public.posts(id) on delete cascade,
  workspace_id uuid not null,
  client_id text not null,
  day integer not null check (day in (7, 30)),
  metrics jsonb not null default '{}'::jsonb check (public.result_metrics_ok(metrics)),
  -- Screenshots in the private "results" bucket: <workspace>/<client>/<post>/<file>.
  shots text[] not null default '{}' check (cardinality(shots) <= 4),
  note text not null default '' check (length(note) <= 1000),
  entered_by text not null default '' check (length(entered_by) <= 120),
  entered_at timestamptz,
  updated_at timestamptz not null default now(),
  unique (post_id, day)
);

create table public.monthly_reads (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null,
  client_id text not null,
  month date not null check (extract(day from month) = 1),
  best_post uuid references public.posts(id) on delete set null,
  worst_post uuid references public.posts(id) on delete set null,
  best_why text not null default '' check (length(best_why) <= 400),
  worst_why text not null default '' check (length(worst_why) <= 400),
  learned text[] not null default '{}' check (cardinality(learned) <= 3),
  next_tests text[] not null default '{}' check (cardinality(next_tests) <= 5),
  status text not null default 'draft' check (status in ('draft', 'published')),
  published_at timestamptz,
  author_name text not null default '' check (length(author_name) <= 120),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  foreign key (workspace_id, client_id) references public.clients(workspace_id, id) on delete cascade,
  unique (workspace_id, client_id, month),
  check ((status = 'published') = (published_at is not null))
);

-- ---------- library ----------

create table public.library_items (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null,
  client_id text not null,
  kind text not null default 'clip' check (kind in ('clip', 'still')),
  title text not null check (length(trim(title)) between 1 and 160),
  shoot text not null default '' check (length(shoot) <= 120),
  shot_on date,
  tags text[] not null default '{}' check (cardinality(tags) <= 12),
  seconds numeric(7, 2) check (seconds between 0 and 36000),
  -- A thumbnail in the private "library" bucket: <workspace>/<client>/<file>.
  thumb text check (length(thumb) <= 400),
  -- The file in Google Drive. Team only.
  link text not null default '' check (length(link) <= 600 and (link = '' or link ~* '^https://\S+$')),
  talent_id uuid references public.production_options(id) on delete set null,
  author_name text not null default '' check (length(author_name) <= 120),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  foreign key (workspace_id, client_id) references public.clients(workspace_id, id) on delete cascade,
  check (thumb is null or starts_with(thumb, workspace_id::text || '/' || client_id || '/'))
);

create index library_items_client on public.library_items(workspace_id, client_id, shot_on desc, created_at desc);

alter table public.posts enable row level security;
alter table public.post_numbers enable row level security;
alter table public.monthly_reads enable row level security;
alter table public.library_items enable row level security;
revoke all on public.posts, public.post_numbers, public.monthly_reads, public.library_items
  from public, anon, authenticated;

-- ---------- helpers ----------

-- Who is acting on this client's results: the team (anyone with access) or someone on the client's side.
-- p_write: viewers on the client's side read but don't add. Returns {team, who, role}.
create function public.results_actor(p_workspace_id uuid, p_client_id text, p_write boolean)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  acc public.client_accounts;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  if coalesce(public.member_role(p_workspace_id), '') in ('founder', 'sales', 'editor')
     and public.has_client_access(p_workspace_id, p_client_id) then
    return jsonb_build_object('team', true, 'who', coalesce(public.my_member_name(p_workspace_id), 'Gecko'), 'role', '');
  end if;
  acc := public.my_client_account(p_workspace_id, p_client_id);
  if acc.id is null then raise exception 'forbidden'; end if;
  if p_write and acc.role = 'viewer' then raise exception 'viewer_read_only'; end if;
  return jsonb_build_object('team', false, 'who', left(coalesce(nullif(trim(acc.display_name), ''), acc.email), 120),
    'role', acc.role);
end
$$;

-- Ad spend and sales stay with the people who see money.
create function public.post_to_json(p public.posts, p_money boolean)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select jsonb_build_object(
    'id', p.id, 'cutId', p.cut_id, 'title', p.title, 'platform', p.platform, 'paid', p.paid, 'link', p.link,
    'liveOn', p.live_on, 'press', p.press, 'fromClient', p.from_client, 'authorName', p.author_name,
    'createdAt', p.created_at, 'updatedAt', p.updated_at,
    'numbers', coalesce((
      select jsonb_agg(jsonb_build_object(
        'day', n.day,
        'metrics', case when p_money then n.metrics else n.metrics - 'spend' - 'revenue' end,
        'shots', to_jsonb(n.shots), 'note', n.note, 'enteredBy', n.entered_by, 'enteredAt', n.entered_at,
        'updatedAt', n.updated_at
      ) order by n.day)
      from public.post_numbers n where n.post_id = p.id
    ), '[]'::jsonb)
  )
$$;

create function public.monthly_read_to_json(r public.monthly_reads)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select jsonb_build_object(
    'id', r.id, 'month', r.month, 'bestPost', r.best_post, 'worstPost', r.worst_post,
    'bestWhy', r.best_why, 'worstWhy', r.worst_why, 'learned', to_jsonb(r.learned), 'nextTests', to_jsonb(r.next_tests),
    'status', r.status, 'publishedAt', r.published_at, 'authorName', r.author_name, 'updatedAt', r.updated_at
  )
$$;

-- ---------- results: reading ----------

-- The team sees every read (drafts too); the client sees published ones, and spend only if they see money.
create function public.get_results(p_workspace_id uuid, p_client_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  actor jsonb := public.results_actor(p_workspace_id, p_client_id, false);
  team boolean := (actor->>'team')::boolean;
  money boolean := team or actor->>'role' in ('owner', 'finance');
begin
  return jsonb_build_object(
    'team', team,
    'seesMoney', money,
    'canAdd', team or actor->>'role' <> 'viewer',
    'posts', coalesce((
      select jsonb_agg(public.post_to_json(p, money) order by p.live_on desc, p.created_at desc)
      from public.posts p where p.workspace_id = p_workspace_id and p.client_id = p_client_id
    ), '[]'::jsonb),
    'reads', coalesce((
      select jsonb_agg(public.monthly_read_to_json(r) order by r.month desc)
      from public.monthly_reads r
      where r.workspace_id = p_workspace_id and r.client_id = p_client_id and (team or r.status = 'published')
    ), '[]'::jsonb),
    -- Cuts the client approved, to pick from when adding a post.
    'cuts', coalesce((
      select jsonb_agg(jsonb_build_object('id', c.id, 'title', c.title) order by c.position, c.created_at)
      from public.cuts c
      where c.workspace_id = p_workspace_id and c.client_id = p_client_id and c.status = 'approved'
    ), '[]'::jsonb)
  );
end
$$;

-- ---------- results: writing (both sides) ----------

-- A new post (p_id null) or a change to one. The client edits only what their side added.
create function public.save_post(
  p_workspace_id uuid, p_client_id text, p_id uuid, p_cut_id uuid, p_title text, p_platform text, p_paid boolean,
  p_link text, p_live_on date, p_press text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor jsonb := public.results_actor(p_workspace_id, p_client_id, true);
  team boolean := (actor->>'team')::boolean;
  new_id uuid;
begin
  if p_cut_id is not null and not exists (
    select 1 from public.cuts c where c.id = p_cut_id and c.workspace_id = p_workspace_id and c.client_id = p_client_id
  ) then raise exception 'cut_not_found'; end if;
  if p_live_on is null or p_live_on > current_date + 60 or p_live_on < date '2020-01-01' then
    raise exception 'invalid_post';
  end if;
  begin
    if p_id is null then
      if (select count(*) from public.posts p where p.workspace_id = p_workspace_id and p.client_id = p_client_id) >= 500 then
        raise exception 'too_many_posts';
      end if;
      insert into public.posts(workspace_id, client_id, cut_id, title, platform, paid, link, live_on, press, from_client, author_name)
      values (p_workspace_id, p_client_id, p_cut_id, trim(coalesce(p_title, '')), coalesce(p_platform, 'instagram'),
        coalesce(p_paid, false), trim(coalesce(p_link, '')), p_live_on, trim(coalesce(p_press, '')), not team, actor->>'who')
      returning id into new_id;
      return new_id;
    end if;
    update public.posts set cut_id = p_cut_id, title = trim(coalesce(p_title, '')), platform = coalesce(p_platform, 'instagram'),
      paid = coalesce(p_paid, false), link = trim(coalesce(p_link, '')), live_on = p_live_on,
      press = trim(coalesce(p_press, '')), updated_at = now()
    where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id and (team or from_client);
    if not found then raise exception 'post_not_found'; end if;
  exception when check_violation then
    raise exception 'invalid_post';
  end;
  return p_id;
end
$$;

-- The app removes the post's screenshots from storage first, while the post still grants access to them.
create function public.delete_post(p_workspace_id uuid, p_client_id text, p_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor jsonb := public.results_actor(p_workspace_id, p_client_id, true);
begin
  delete from public.posts
  where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id
    and ((actor->>'team')::boolean or from_client);
  if not found then raise exception 'post_not_found'; end if;
end
$$;

-- One checkpoint: the numbers, the screenshots and a note. Either side fills it in. Numbers a viewer of the
-- money can't see (spend, revenue) are kept as they were when someone without money access saves.
create function public.save_post_numbers(
  p_workspace_id uuid, p_client_id text, p_post_id uuid, p_day integer, p_metrics jsonb, p_shots text[], p_note text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor jsonb := public.results_actor(p_workspace_id, p_client_id, true);
  money boolean := (actor->>'team')::boolean or actor->>'role' in ('owner', 'finance');
  p public.posts%rowtype;
  prev public.post_numbers%rowtype;
  m jsonb := coalesce(p_metrics, '{}'::jsonb);
  pics text[] := coalesce(p_shots, '{}');
  changed boolean;
begin
  select * into p from public.posts where id = p_post_id and workspace_id = p_workspace_id and client_id = p_client_id;
  if not found then raise exception 'post_not_found'; end if;
  if p_day not in (7, 30) then raise exception 'invalid_numbers'; end if;
  if exists (select 1 from unnest(pics) s
             where not starts_with(s, p_workspace_id::text || '/' || p_client_id || '/' || p_post_id::text || '/')
                or length(s) > 400) then
    raise exception 'invalid_numbers';
  end if;
  if jsonb_typeof(m) <> 'object' then raise exception 'invalid_numbers'; end if;
  select * into prev from public.post_numbers where post_id = p_post_id and day = p_day for update;
  if not money then
    m := (m - 'spend' - 'revenue')
      || coalesce(jsonb_strip_nulls(jsonb_build_object('spend', prev.metrics->'spend', 'revenue', prev.metrics->'revenue')), '{}');
  end if;
  -- Whoever changes the numbers is who entered them.
  changed := prev.id is null or m is distinct from prev.metrics;
  begin
    insert into public.post_numbers(post_id, workspace_id, client_id, day, metrics, shots, note, entered_by, entered_at)
    values (p_post_id, p_workspace_id, p_client_id, p_day, m, pics, trim(coalesce(p_note, '')),
      case when m <> '{}'::jsonb then actor->>'who' else '' end, case when m <> '{}'::jsonb then now() end)
    on conflict (post_id, day) do update set
      metrics = excluded.metrics, shots = excluded.shots, note = excluded.note,
      entered_by = case when changed and excluded.metrics <> '{}'::jsonb then actor->>'who'
                        when excluded.metrics = '{}'::jsonb then '' else public.post_numbers.entered_by end,
      entered_at = case when changed and excluded.metrics <> '{}'::jsonb then now()
                        when excluded.metrics = '{}'::jsonb then null else public.post_numbers.entered_at end,
      updated_at = now();
  exception when check_violation then
    raise exception 'invalid_numbers';
  end;
end
$$;

-- ---------- monthly read (team writes, client reads) ----------

create function public.save_monthly_read(
  p_workspace_id uuid, p_client_id text, p_month date, p_best uuid, p_best_why text, p_worst uuid, p_worst_why text,
  p_learned text[], p_next text[]
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor jsonb := public.results_actor(p_workspace_id, p_client_id, true);
  m date := date_trunc('month', p_month)::date;
  r public.monthly_reads%rowtype;
  lines text[] := array(select trim(x) from unnest(coalesce(p_learned, '{}')) x where trim(x) <> '');
  tests text[] := array(select trim(x) from unnest(coalesce(p_next, '{}')) x where trim(x) <> '');
begin
  if not (actor->>'team')::boolean then raise exception 'forbidden'; end if;
  if m is null then raise exception 'invalid_read'; end if;
  if exists (select 1 from unnest(lines) x where length(x) > 300)
     or exists (select 1 from unnest(tests) x where length(x) > 160) then
    raise exception 'invalid_read';
  end if;
  if exists (select 1 from unnest(array[p_best, p_worst]) x
             where x is not null and not exists (
               select 1 from public.posts p where p.id = x and p.workspace_id = p_workspace_id and p.client_id = p_client_id)) then
    raise exception 'post_not_found';
  end if;
  select * into r from public.monthly_reads
  where workspace_id = p_workspace_id and client_id = p_client_id and month = m for update;
  if found and r.status = 'published' then raise exception 'read_published'; end if;
  begin
    insert into public.monthly_reads(workspace_id, client_id, month, best_post, best_why, worst_post, worst_why,
      learned, next_tests, author_name)
    values (p_workspace_id, p_client_id, m, p_best, trim(coalesce(p_best_why, '')), p_worst, trim(coalesce(p_worst_why, '')),
      lines, tests, actor->>'who')
    on conflict (workspace_id, client_id, month) do update set
      best_post = excluded.best_post, best_why = excluded.best_why, worst_post = excluded.worst_post,
      worst_why = excluded.worst_why, learned = excluded.learned, next_tests = excluded.next_tests,
      author_name = excluded.author_name, updated_at = now()
    returning * into r;
  exception when check_violation then
    raise exception 'invalid_read';
  end;
  return r.id;
end
$$;

-- Publish: the client sees it, and each test becomes a Gecko draft in Ideas, ready to shape and send.
create function public.publish_monthly_read(p_workspace_id uuid, p_client_id text, p_id uuid)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor jsonb := public.results_actor(p_workspace_id, p_client_id, true);
  r public.monthly_reads%rowtype;
  added integer := 0;
  test text;
  pos integer;
begin
  if not (actor->>'team')::boolean then raise exception 'forbidden'; end if;
  select * into r from public.monthly_reads
  where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id for update;
  if not found then raise exception 'read_not_found'; end if;
  if r.status = 'published' then raise exception 'read_published'; end if;
  if cardinality(r.learned) = 0 then raise exception 'read_empty'; end if;
  select coalesce(max(c.position) + 1, 0) into pos from public.concepts c
  where c.workspace_id = p_workspace_id and c.client_id = p_client_id;
  foreach test in array r.next_tests loop
    insert into public.concepts(workspace_id, client_id, title, body, position, status, created_by, author_name)
    values (p_workspace_id, p_client_id, left(test, 160),
      'From the read for ' || to_char(r.month, 'FMMonth YYYY') || '.', pos + added, 'draft', (select auth.uid()),
      actor->>'who');
    added := added + 1;
  end loop;
  update public.monthly_reads set status = 'published', published_at = now(), updated_at = now() where id = r.id;
  return added;
end
$$;

create function public.delete_monthly_read(p_workspace_id uuid, p_client_id text, p_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor jsonb := public.results_actor(p_workspace_id, p_client_id, true);
begin
  if not (actor->>'team')::boolean then raise exception 'forbidden'; end if;
  delete from public.monthly_reads
  where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id and status = 'draft';
  if not found then raise exception 'read_not_found'; end if;
end
$$;

-- ---------- library ----------

create function public.library_item_to_json(i public.library_items, p_team boolean)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select jsonb_build_object(
    'id', i.id, 'kind', i.kind, 'title', i.title, 'shoot', i.shoot, 'shotOn', i.shot_on, 'tags', to_jsonb(i.tags),
    'seconds', i.seconds, 'thumb', i.thumb, 'link', case when p_team then i.link else '' end,
    'talentId', i.talent_id,
    'talent', (select jsonb_build_object('name', o.name, 'usageTerms', o.usage_terms)
               from public.production_options o where o.id = i.talent_id),
    'createdAt', i.created_at
  )
$$;

create function public.get_library(p_workspace_id uuid, p_client_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  actor jsonb := public.results_actor(p_workspace_id, p_client_id, false);
  team boolean := (actor->>'team')::boolean;
begin
  return jsonb_build_object(
    'team', team,
    'items', coalesce((
      select jsonb_agg(public.library_item_to_json(i, team) order by i.shot_on desc nulls last, i.created_at desc)
      from public.library_items i where i.workspace_id = p_workspace_id and i.client_id = p_client_id
    ), '[]'::jsonb),
    -- Cast the team can link a clip to (team only).
    'talent', case when team then coalesce((
      select jsonb_agg(jsonb_build_object('id', o.id, 'name', o.name) order by o.name)
      from public.production_options o
      where o.workspace_id = p_workspace_id and o.client_id = p_client_id and o.kind = 'talent'
        and o.status in ('approved', 'booked', 'shot', 'paid', 'invoiced')
    ), '[]'::jsonb) else '[]'::jsonb end
  );
end
$$;

create function public.save_library_item(
  p_workspace_id uuid, p_client_id text, p_id uuid, p_kind text, p_title text, p_shoot text, p_shot_on date,
  p_tags text[], p_seconds numeric, p_thumb text, p_link text, p_talent_id uuid
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor jsonb := public.results_actor(p_workspace_id, p_client_id, true);
  v_tags text[] := array(select distinct lower(trim(x)) from unnest(coalesce(p_tags, '{}')) x where trim(x) <> '');
  new_id uuid;
begin
  if not (actor->>'team')::boolean then raise exception 'forbidden'; end if;
  if exists (select 1 from unnest(v_tags) x where length(x) > 30) then raise exception 'invalid_item'; end if;
  if p_talent_id is not null and not exists (
    select 1 from public.production_options o
    where o.id = p_talent_id and o.workspace_id = p_workspace_id and o.client_id = p_client_id and o.kind = 'talent'
  ) then raise exception 'invalid_item'; end if;
  begin
    if p_id is null then
      if (select count(*) from public.library_items i where i.workspace_id = p_workspace_id and i.client_id = p_client_id) >= 2000 then
        raise exception 'too_many_items';
      end if;
      insert into public.library_items(workspace_id, client_id, kind, title, shoot, shot_on, tags, seconds, thumb, link,
        talent_id, author_name)
      values (p_workspace_id, p_client_id, coalesce(p_kind, 'clip'), trim(coalesce(p_title, '')), trim(coalesce(p_shoot, '')),
        p_shot_on, v_tags, p_seconds, nullif(p_thumb, ''), trim(coalesce(p_link, '')), p_talent_id, actor->>'who')
      returning id into new_id;
      return new_id;
    end if;
    update public.library_items set kind = coalesce(p_kind, 'clip'), title = trim(coalesce(p_title, '')),
      shoot = trim(coalesce(p_shoot, '')), shot_on = p_shot_on, tags = v_tags, seconds = p_seconds,
      thumb = nullif(p_thumb, ''), link = trim(coalesce(p_link, '')), talent_id = p_talent_id, updated_at = now()
    where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id;
    if not found then raise exception 'item_not_found'; end if;
  exception when check_violation then
    raise exception 'invalid_item';
  end;
  return p_id;
end
$$;

create function public.delete_library_item(p_workspace_id uuid, p_client_id text, p_id uuid)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor jsonb := public.results_actor(p_workspace_id, p_client_id, true);
  old_thumb text;
begin
  if not (actor->>'team')::boolean then raise exception 'forbidden'; end if;
  delete from public.library_items where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id
  returning thumb into old_thumb;
  if not found then raise exception 'item_not_found'; end if;
  return old_thumb;
end
$$;

-- "Make something from these": the client's pick becomes a request in Notes and links, which the team answers.
create function public.library_request(p_workspace_id uuid, p_client_id text, p_ids uuid[], p_body text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor jsonb := public.results_actor(p_workspace_id, p_client_id, false);
  picked text;
  n integer;
begin
  if (actor->>'team')::boolean then raise exception 'client_only'; end if;
  select count(*), string_agg('- ' || i.title || case when i.shoot <> '' then ' (' || i.shoot || ')' else '' end, E'\n' order by i.title)
  into n, picked
  from public.library_items i
  where i.id = any(coalesce(p_ids, '{}')) and i.workspace_id = p_workspace_id and i.client_id = p_client_id;
  if n = 0 or n > 30 then raise exception 'invalid_item'; end if;
  return public.client_add_shared(p_workspace_id, p_client_id, 'request',
    left('From the library: ' || n || case when n = 1 then ' clip' else ' clips' end, 160),
    left(coalesce(nullif(trim(p_body), '') || E'\n\n', '') || picked, 4000), '');
end
$$;

-- ---------- files ----------
-- results: <workspace>/<client>/<post>/<file>. The team with access and the client (not viewers, for writing).
-- library: <workspace>/<client>/<file>. The team writes; the client reads.

create function public.results_file_access(p_name text, p_write boolean)
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  parts text[] := string_to_array(p_name, '/');
  ws uuid;
  acc public.client_accounts;
begin
  if array_length(parts, 1) <> 4 or parts[1] !~ '^[0-9a-f-]{36}$' or parts[3] !~ '^[0-9a-f-]{36}$' then
    return false;
  end if;
  ws := parts[1]::uuid;
  if not exists (select 1 from public.posts p where p.id = parts[3]::uuid and p.workspace_id = ws and p.client_id = parts[2]) then
    return false;
  end if;
  if coalesce(public.member_role(ws), '') in ('founder', 'sales', 'editor') and public.has_client_access(ws, parts[2]) then
    return true;
  end if;
  acc := public.my_client_account(ws, parts[2]);
  return acc.id is not null and (not p_write or acc.role <> 'viewer');
end
$$;

create function public.library_file_access(p_name text, p_write boolean)
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  parts text[] := string_to_array(p_name, '/');
  ws uuid;
begin
  if array_length(parts, 1) <> 3 or parts[1] !~ '^[0-9a-f-]{36}$' then return false; end if;
  ws := parts[1]::uuid;
  if coalesce(public.member_role(ws), '') in ('founder', 'sales', 'editor') and public.has_client_access(ws, parts[2]) then
    return true;
  end if;
  return not p_write and (public.my_client_account(ws, parts[2])).id is not null;
end
$$;

revoke all on function public.result_metrics_ok(jsonb), public.results_actor(uuid, text, boolean),
  public.post_to_json(public.posts, boolean), public.monthly_read_to_json(public.monthly_reads),
  public.library_item_to_json(public.library_items, boolean),
  public.get_results(uuid, text), public.save_post(uuid, text, uuid, uuid, text, text, boolean, text, date, text),
  public.delete_post(uuid, text, uuid), public.save_post_numbers(uuid, text, uuid, integer, jsonb, text[], text),
  public.save_monthly_read(uuid, text, date, uuid, text, uuid, text, text[], text[]),
  public.publish_monthly_read(uuid, text, uuid), public.delete_monthly_read(uuid, text, uuid),
  public.get_library(uuid, text),
  public.save_library_item(uuid, text, uuid, text, text, text, date, text[], numeric, text, text, uuid),
  public.delete_library_item(uuid, text, uuid), public.library_request(uuid, text, uuid[], text),
  public.results_file_access(text, boolean), public.library_file_access(text, boolean)
  from public, anon;
revoke all on function public.results_actor(uuid, text, boolean), public.post_to_json(public.posts, boolean),
  public.monthly_read_to_json(public.monthly_reads), public.library_item_to_json(public.library_items, boolean)
  from authenticated;
grant execute on function public.result_metrics_ok(jsonb),
  public.get_results(uuid, text), public.save_post(uuid, text, uuid, uuid, text, text, boolean, text, date, text),
  public.delete_post(uuid, text, uuid), public.save_post_numbers(uuid, text, uuid, integer, jsonb, text[], text),
  public.save_monthly_read(uuid, text, date, uuid, text, uuid, text, text[], text[]),
  public.publish_monthly_read(uuid, text, uuid), public.delete_monthly_read(uuid, text, uuid),
  public.get_library(uuid, text),
  public.save_library_item(uuid, text, uuid, text, text, text, date, text[], numeric, text, text, uuid),
  public.delete_library_item(uuid, text, uuid), public.library_request(uuid, text, uuid[], text),
  public.results_file_access(text, boolean), public.library_file_access(text, boolean)
  to authenticated;

do $$
begin
  if exists (select 1 from information_schema.tables where table_schema = 'storage' and table_name = 'buckets') then
    insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
    values ('results', 'results', false, 5242880, array['image/jpeg', 'image/png', 'image/webp'])
    on conflict (id) do nothing;
    insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
    values ('library', 'library', false, 2097152, array['image/jpeg', 'image/png', 'image/webp'])
    on conflict (id) do nothing;
    execute $p$create policy results_read on storage.objects for select to authenticated
      using (bucket_id = 'results' and public.results_file_access(name, false))$p$;
    execute $p$create policy results_insert on storage.objects for insert to authenticated
      with check (bucket_id = 'results' and public.results_file_access(name, true))$p$;
    execute $p$create policy results_delete on storage.objects for delete to authenticated
      using (bucket_id = 'results' and public.results_file_access(name, true))$p$;
    execute $p$create policy library_read on storage.objects for select to authenticated
      using (bucket_id = 'library' and public.library_file_access(name, false))$p$;
    execute $p$create policy library_insert on storage.objects for insert to authenticated
      with check (bucket_id = 'library' and public.library_file_access(name, true))$p$;
    execute $p$create policy library_delete on storage.objects for delete to authenticated
      using (bucket_id = 'library' and public.library_file_access(name, true))$p$;
  end if;
end
$$;

-- ==== 202611110001_reconcile_video_notes_guard.sql ====
-- Reconciliation after the live-schema snapshot (supabase/DRIFT.md, 3 Nov 2026).
--
-- Production was built by pasting these files into the SQL editor, and 202611010001_videos.sql was left
-- out because videos are switched off live. 202611050001 adds the approver-only guard to video notes only
-- when the video_notes table already exists, so applying the videos file now, after it, would leave video
-- notes without that guard: a viewer or finance login could then approve a video. This adds the guard
-- wherever it is missing. On a database built from every file in order it already exists, and nothing
-- changes.

do $$
begin
  if to_regclass('public.video_notes') is not null and not exists (
    select 1 from pg_catalog.pg_trigger
    where tgrelid = to_regclass('public.video_notes') and tgname = 'video_notes_role_guard' and not tgisinternal
  ) then
    create trigger video_notes_role_guard before insert on public.video_notes
      for each row execute function public.client_decision_guard();
  end if;
end
$$;

-- ==== 202611120001_view_as_client.sql ====
-- View as client (technical specification, A9): the Gecko owner and producers open a client's portal
-- exactly as a chosen client role sees it, read-only, without ever signing in as the client.
--
-- How: team_preview checks the caller is founder or sales with access to that client, makes the rest of
-- its transaction read-only, marks the transaction as a preview of (workspace, client, role), and calls
-- one of the portal's own read functions. Inside that transaction only, my_client_account answers with a
-- stand-in account of the chosen role, so every rule of the portal (what a viewer can't see, prices for
-- owner and finance only, drafts hidden) applies unchanged. The mark is a transaction-local setting that
-- only team_preview sets; nothing a browser sends can set it. Writes are impossible during a preview
-- (read-only transaction), and outside team_preview my_client_account behaves exactly as before.

create or replace function public.my_client_account(p_workspace_id uuid, p_client_id text)
returns public.client_accounts
language sql
stable
security definer
set search_path = ''
as $$
  select a.* from public.client_accounts a
  where a.workspace_id = p_workspace_id and a.client_id = p_client_id
    and a.user_id = (select auth.uid()) and a.accepted_at is not null and a.revoked_at is null
    and coalesce(current_setting('gecko.preview', true), '') = ''
  union all
  select (jsonb_populate_record(null::public.client_accounts, jsonb_build_object(
    'id', '00000000-0000-4000-8000-0000000000aa',
    'workspace_id', p_workspace_id,
    'client_id', p_client_id,
    'email', 'preview@gecko.invalid',
    'display_name', 'Preview',
    'role', split_part(current_setting('gecko.preview', true), '|', 3),
    'accepted_at', now(),
    'invited_by', (select auth.uid()),
    'created_at', now()
  ))).*
  where coalesce(current_setting('gecko.preview', true), '') <> ''
    and current_setting('gecko.preview', true)
      = p_workspace_id::text || '|' || p_client_id || '|' || split_part(current_setting('gecko.preview', true), '|', 3)
  limit 1
$$;

create function public.team_preview(p_workspace_id uuid, p_client_id text, p_role text, p_read text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  result jsonb;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  if coalesce(public.member_role(p_workspace_id), '') not in ('founder', 'sales')
     or not public.has_client_access(p_workspace_id, p_client_id)
     or not exists (select 1 from public.clients c where c.workspace_id = p_workspace_id and c.id = p_client_id) then
    raise exception 'forbidden';
  end if;
  if p_role is null or p_role not in ('owner', 'approver', 'finance', 'viewer') then
    raise exception 'invalid_role';
  end if;
  if p_read is null or p_read not in ('portal', 'team', 'production', 'cuts', 'invoices') then
    raise exception 'invalid_read';
  end if;
  -- Nothing can be written from here to the end of this transaction.
  perform pg_catalog.set_config('transaction_read_only', 'on', true);
  perform pg_catalog.set_config('gecko.preview', p_workspace_id::text || '|' || p_client_id || '|' || p_role, true);
  result := case p_read
    when 'portal' then public.get_my_portal(p_workspace_id, p_client_id)
    when 'team' then public.get_my_team(p_workspace_id, p_client_id)
    when 'production' then public.get_my_production(p_workspace_id, p_client_id)
    when 'cuts' then public.get_my_cuts(p_workspace_id, p_client_id)
    when 'invoices' then public.get_my_invoices(p_workspace_id, p_client_id)
  end;
  perform pg_catalog.set_config('gecko.preview', '', true);
  return result;
end
$$;

revoke all on function public.team_preview(uuid, text, text, text) from public, anon;
grant execute on function public.team_preview(uuid, text, text, text) to authenticated;

-- ==== 202611130001_client_alerts.sql ====
-- Alerts: so Heni hears when something goes wrong for a client, and sees what clients did, without
-- waiting for a client to tell him.
--
-- 1. client_errors: when a screen crashes or a request fails unexpectedly, the browser reports it with
--    report_client_error. Only the error text, the page path and which client: no form contents, no
--    passwords. Nobody reads or writes the table directly; it is reached only through the functions below.
-- 2. get_client_alerts: for the founder and producers, the recent errors plus what clients approved,
--    asked to change or commented on, built from the existing note tables (nothing new is recorded).
-- 3. mark_client_errors_seen: the founder or a producer clears the list once read.
-- The hourly client-health workflow reads only counts from client_errors, never the text.

create table public.client_errors (
  id bigint generated always as identity primary key,
  created_at timestamptz not null default now(),
  user_id uuid references auth.users(id) on delete set null,
  from_client boolean not null default false,
  workspace_id uuid,
  client_id text,
  area text not null check (area in ('crash', 'request', 'unexpected')),
  message text not null check (length(message) <= 500),
  path text not null default '' check (length(path) <= 300),
  seen_at timestamptz
);
create index client_errors_recent on public.client_errors(workspace_id, created_at desc);
create index client_errors_by_user on public.client_errors(user_id, created_at desc);
alter table public.client_errors enable row level security;
revoke all on public.client_errors from anon, authenticated;

-- Never fails: a broken error report must not cause a second error. Capped at 30 reports per person per
-- hour, so a crash loop can't fill the table. The client is kept only if the caller belongs to it.
create function public.report_client_error(
  p_workspace_id uuid, p_client_id text, p_area text, p_message text, p_path text
)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  uid uuid := (select auth.uid());
  is_client boolean := false;
  ws uuid := null;
  cl text := null;
begin
  if uid is null or coalesce(trim(p_message), '') = '' then return; end if;
  if (select count(*) from public.client_errors e
      where e.user_id = uid and e.created_at > now() - interval '1 hour') >= 30 then
    return;
  end if;

  if p_workspace_id is not null and p_client_id is not null then
    if exists (select 1 from public.client_accounts a
               where a.workspace_id = p_workspace_id and a.client_id = p_client_id and a.user_id = uid
                 and a.accepted_at is not null and a.revoked_at is null) then
      ws := p_workspace_id; cl := p_client_id; is_client := true;
    elsif public.has_client_access(p_workspace_id, p_client_id) then
      ws := p_workspace_id; cl := p_client_id;
    end if;
  elsif p_workspace_id is not null and public.is_workspace_member(p_workspace_id) then
    ws := p_workspace_id;
  end if;

  -- A client whose page didn't say which brand: file it under their brand, so the team still sees it.
  if ws is null and not exists (select 1 from public.workspace_members m where m.user_id = uid and m.active) then
    select a.workspace_id, a.client_id into ws, cl
    from public.client_accounts a
    where a.user_id = uid and a.accepted_at is not null and a.revoked_at is null
    order by a.accepted_at desc
    limit 1;
    is_client := ws is not null;
  end if;

  insert into public.client_errors (user_id, from_client, workspace_id, client_id, area, message, path)
  values (uid, is_client, ws, cl,
          case when p_area in ('crash', 'request', 'unexpected') then p_area else 'unexpected' end,
          left(trim(p_message), 500), left(coalesce(p_path, ''), 300));
exception when others then
  return;
end
$$;

create function public.get_client_alerts(p_workspace_id uuid, p_days integer default 7)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  since timestamptz := now() - make_interval(days => least(greatest(coalesce(p_days, 7), 1), 60));
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  if coalesce(public.member_role(p_workspace_id), '') not in ('founder', 'sales') then
    raise exception 'forbidden';
  end if;

  return jsonb_build_object(
    'errors', coalesce((
      select jsonb_agg(row_to_json(x) order by x.at desc) from (
        select e.id, e.created_at as at, e.client_id, c.brand, e.from_client, e.area, e.message, e.path,
               e.seen_at is not null as seen
        from public.client_errors e
        left join public.clients c on c.workspace_id = e.workspace_id and c.id = e.client_id
        where e.workspace_id = p_workspace_id and e.created_at > since
        order by e.created_at desc
        limit 200
      ) x), '[]'::jsonb),
    'activity', coalesce((
      select jsonb_agg(row_to_json(y) order by y.at desc) from (
        select * from (
          select n.created_at as at, n.client_id, c.brand, 'concept' as part, n.kind, k.title,
                 n.author_name as author, left(n.body, 240) as body
          from public.concept_notes n
          join public.concepts k on k.id = n.concept_id
          join public.clients c on c.workspace_id = n.workspace_id and c.id = n.client_id
          where n.workspace_id = p_workspace_id and n.from_client and n.created_at > since
          union all
          select n.created_at, n.client_id, c.brand, 'script', n.kind, s.title, n.author_name, left(n.body, 240)
          from public.script_notes n
          join public.scripts s on s.id = n.script_id
          join public.clients c on c.workspace_id = n.workspace_id and c.id = n.client_id
          where n.workspace_id = p_workspace_id and n.from_client and n.created_at > since
          union all
          select n.created_at, n.client_id, c.brand, 'cut', n.kind, k.title, n.author_name, left(n.body, 240)
          from public.cut_notes n
          join public.cuts k on k.id = n.cut_id
          join public.clients c on c.workspace_id = n.workspace_id and c.id = n.client_id
          where n.workspace_id = p_workspace_id and n.from_client and n.created_at > since
          union all
          select n.created_at, n.client_id, c.brand, 'production', n.kind, o.name, n.author_name, left(n.body, 240)
          from public.production_notes n
          join public.production_options o on o.id = n.option_id
          join public.clients c on c.workspace_id = n.workspace_id and c.id = n.client_id
          where n.workspace_id = p_workspace_id and n.from_client and n.created_at > since
        ) a
        order by a.at desc
        limit 200
      ) y), '[]'::jsonb)
  );
end
$$;

create function public.mark_client_errors_seen(p_workspace_id uuid)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  if coalesce(public.member_role(p_workspace_id), '') not in ('founder', 'sales') then
    raise exception 'forbidden';
  end if;
  update public.client_errors set seen_at = now()
  where workspace_id = p_workspace_id and seen_at is null;
end
$$;

revoke all on function public.report_client_error(uuid, text, text, text, text) from public, anon;
revoke all on function public.get_client_alerts(uuid, integer) from public, anon;
revoke all on function public.mark_client_errors_seen(uuid) from public, anon;
grant execute on function public.report_client_error(uuid, text, text, text, text) to authenticated;
grant execute on function public.get_client_alerts(uuid, integer) to authenticated;
grant execute on function public.mark_client_errors_seen(uuid) to authenticated;

-- ==== 202611140001_website_intake.sql ====
-- Website intake: the public site (gecko-site) saves every brief and contact form as a lead in the Pipeline,
-- and counts visits and brief steps, so nothing a visitor sends lives only in WhatsApp.
--
-- Both functions are open to anonymous visitors, so they take only what they need and are capped:
--   submit_website_lead  a new lead (stage prospect, channel Website) in Gecko's workspace. A hidden "website"
--                        field that only bots fill is dropped. At most 20 a minute and 200 a day across the site,
--                        and the same phone or email within 10 minutes updates nothing new.
--   count_site_event     adds one to today's count for a known kind of event. No visitor data is kept: only
--                        the day, the kind, the language and the count. Capped at 50,000 per kind per day.
-- get_site_stats returns the counts and website leads to the founder and producers (Alerts screen).

create table public.site_events (
  day date not null default current_date,
  kind text not null check (kind in ('view', 'brief_start', 'brief_done', 'contact_done', 'wa_click')),
  lang text not null default '' check (lang in ('', 'en', 'fr')),
  count integer not null default 0 check (count >= 0),
  primary key (day, kind, lang)
);
alter table public.site_events enable row level security;
revoke all on public.site_events from anon, authenticated;

-- The workspace the website belongs to: the first one created (Gecko's own).
create function public.website_workspace()
returns uuid
language sql
stable
security definer
set search_path = ''
as $$
  select w.id from public.workspaces w order by w.created_at, w.id limit 1
$$;
revoke all on function public.website_workspace() from public, anon, authenticated;

create function public.count_site_event(p_kind text, p_lang text)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_lang text := case when p_lang in ('en', 'fr') then p_lang else '' end;
begin
  if p_kind is null or p_kind not in ('view', 'brief_start', 'brief_done', 'contact_done', 'wa_click') then return; end if;
  insert into public.site_events as e (day, kind, lang, count) values (current_date, p_kind, v_lang, 1)
  on conflict (day, kind, lang) do update set count = e.count + 1 where e.count < 50000;
exception when others then
  return;
end
$$;

create function public.submit_website_lead(p_data jsonb)
returns text
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  ws uuid := public.website_workspace();
  d jsonb := coalesce(p_data, '{}'::jsonb);
  v_name text := left(trim(coalesce(d->>'name', '')), 120);
  v_brand text := left(trim(coalesce(nullif(d->>'brand', ''), d->>'name', '')), 160);
  v_email text := left(trim(coalesce(d->>'email', '')), 160);
  v_phone text := left(regexp_replace(coalesce(d->>'phone', ''), '[^0-9+ ]', '', 'g'), 60);
  v_kind text := case when d->>'kind' in ('brief', 'contact', 'lead') then d->>'kind' else 'lead' end;
  v_answers jsonb := case when jsonb_typeof(d->'answers') = 'object' then d->'answers' else '{}'::jsonb end;
  new_id text := 'web-' || replace(gen_random_uuid()::text, '-', '');
begin
  if ws is null or jsonb_typeof(d) <> 'object' then return null; end if;
  if coalesce(d->>'website', '') <> '' then return null; end if; -- the hidden field only bots fill
  if length(d::text) > 8000 then return null; end if;
  if v_brand = '' or (v_email = '' and length(regexp_replace(v_phone, '[^0-9]', '', 'g')) < 8) then
    raise exception 'invalid_lead';
  end if;
  if (select count(*) from public.leads l where l.channel = 'Website' and l.created_at > now() - interval '1 minute') >= 20
     or (select count(*) from public.leads l where l.channel = 'Website' and l.created_at > now() - interval '1 day') >= 200 then
    raise exception 'too_many_leads';
  end if;
  if exists (select 1 from public.leads l
             where l.workspace_id = ws and l.channel = 'Website' and l.created_at > now() - interval '10 minutes'
               and ((v_phone <> '' and l.whatsapp = v_phone) or (v_email <> '' and l.contact = v_email))) then
    return 'duplicate';
  end if;

  insert into public.leads (workspace_id, id, brand, stage, channel, contact, whatsapp, phone, sector, pack,
                            next_step, next_date, extra)
  values (ws, new_id, v_brand, 'prospect', 'Website', nullif(v_email, ''), nullif(v_phone, ''), nullif(v_phone, ''),
          nullif(left(coalesce(v_answers->>'who', ''), 120), ''), nullif(left(coalesce(d->>'plan', ''), 60), ''),
          case v_kind when 'brief' then 'Reply to the website brief' else 'Reply to the website message' end,
          current_date,
          jsonb_build_object('source', 'website', 'form', v_kind, 'person', v_name,
                             'lang', left(coalesce(d->>'lang', ''), 5), 'page', left(coalesce(d->>'page', ''), 200),
                             'message', left(coalesce(d->>'message', ''), 2000), 'answers', v_answers));
  return new_id;
end
$$;

create function public.get_site_stats(p_workspace_id uuid, p_days integer default 7)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  since date := current_date - (least(greatest(coalesce(p_days, 7), 1), 90) - 1);
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  if coalesce(public.member_role(p_workspace_id), '') not in ('founder', 'sales') then raise exception 'forbidden'; end if;
  return jsonb_build_object(
    'totals', coalesce((select jsonb_object_agg(kind, n) from (
      select kind, sum(count)::int as n from public.site_events where day >= since group by kind) t), '{}'::jsonb),
    'leads', case when p_workspace_id = public.website_workspace() then coalesce((
      select jsonb_agg(jsonb_build_object('id', l.id, 'at', l.created_at, 'brand', l.brand,
               'form', l.extra->>'form', 'stage', l.stage) order by l.created_at desc)
      from public.leads l
      where l.workspace_id = p_workspace_id and l.channel = 'Website' and l.created_at::date >= since), '[]'::jsonb)
      else '[]'::jsonb end
  );
end
$$;

revoke all on function public.count_site_event(text, text) from public;
revoke all on function public.submit_website_lead(jsonb) from public;
revoke all on function public.get_site_stats(uuid, integer) from public, anon;
grant execute on function public.count_site_event(text, text) to anon, authenticated;
grant execute on function public.submit_website_lead(jsonb) to anon, authenticated;
grant execute on function public.get_site_stats(uuid, integer) to authenticated;

-- ==== 202611150001_today_and_news.sql ====
-- Today and "new since your last visit".
--
-- 1. get_today: the founder's and producers' home. For every client they can see, what is waiting on the team
--    (change requests, unanswered client comments, client ideas, open requests), what is waiting on the client
--    (ideas, scripts, cuts and options sent for approval, invoices sent and unpaid), the dates coming up (shoots,
--    first drafts 7 days after the shoot, unfinished milestones, invoices due, lead follow-ups), new website
--    leads and the number of unread problems. Built from what is already recorded; nothing new is stored.
-- 2. client_portal_visit: called when a client opens their portal. Remembers when they were last there and
--    returns what Gecko did since the visit before: new ideas, scripts, cuts and options to look at, replies,
--    deliveries and, for owners and finance, invoices. Refreshing within 30 minutes keeps the same "since".

alter table public.client_accounts
  add column last_seen_at timestamptz,
  add column seen_before timestamptz;

create function public.get_today(p_workspace_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_today date := (now() at time zone 'Africa/Tunis')::date;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  if coalesce(public.member_role(p_workspace_id), '') not in ('founder', 'sales') then
    raise exception 'forbidden';
  end if;

  return jsonb_build_object(
    'today', v_today,

    -- Waiting on the team.
    'us', coalesce((
      select jsonb_agg(row_to_json(u) order by u.at) from (
        select * from (
          -- The client asked for changes.
          select k.client_id, c.brand, 'concept' as part, k.id::text as id, k.title, 'changes' as why, k.updated_at as at,
                 (select left(n.body, 200) from public.concept_notes n
                  where n.concept_id = k.id and n.from_client and n.kind = 'changes'
                  order by n.created_at desc limit 1) as body
          from public.concepts k join public.clients c on c.workspace_id = k.workspace_id and c.id = k.client_id
          where k.workspace_id = p_workspace_id and k.status = 'changes'
          union all
          select s.client_id, c.brand, 'script', s.id::text, s.title, 'changes', s.updated_at,
                 (select left(n.body, 200) from public.script_notes n
                  where n.script_id = s.id and n.from_client and n.kind = 'changes'
                  order by n.created_at desc limit 1)
          from public.scripts s join public.clients c on c.workspace_id = s.workspace_id and c.id = s.client_id
          where s.workspace_id = p_workspace_id and s.status = 'changes'
          union all
          select k.client_id, c.brand, 'cut', k.id::text, k.title, 'changes', k.updated_at,
                 (select left(n.body, 200) from public.cut_notes n
                  where n.cut_id = k.id and n.from_client and n.kind = 'changes'
                  order by n.created_at desc limit 1)
          from public.cuts k join public.clients c on c.workspace_id = k.workspace_id and c.id = k.client_id
          where k.workspace_id = p_workspace_id and k.status = 'changes'
          union all
          -- The client's last word on something is a comment nobody on the team has answered.
          select n.client_id, c.brand, 'concept', k.id::text, k.title, 'comment', n.created_at, left(n.body, 200)
          from (select distinct on (concept_id) * from public.concept_notes
                where workspace_id = p_workspace_id order by concept_id, created_at desc) n
          join public.concepts k on k.id = n.concept_id
          join public.clients c on c.workspace_id = n.workspace_id and c.id = n.client_id
          where n.from_client and n.kind = 'comment' and k.status <> 'changes'
          union all
          select n.client_id, c.brand, 'script', s.id::text, s.title, 'comment', n.created_at, left(n.body, 200)
          from (select distinct on (script_id) * from public.script_notes
                where workspace_id = p_workspace_id order by script_id, created_at desc) n
          join public.scripts s on s.id = n.script_id
          join public.clients c on c.workspace_id = n.workspace_id and c.id = n.client_id
          where n.from_client and n.kind = 'comment' and s.status <> 'changes'
          union all
          select n.client_id, c.brand, 'cut', k.id::text, k.title, 'comment', n.created_at, left(n.body, 200)
          from (select distinct on (cut_id) * from public.cut_notes
                where workspace_id = p_workspace_id order by cut_id, created_at desc) n
          join public.cuts k on k.id = n.cut_id
          join public.clients c on c.workspace_id = n.workspace_id and c.id = n.client_id
          where n.from_client and n.kind = 'comment' and k.status <> 'changes'
          union all
          select n.client_id, c.brand, 'production', o.id::text, o.name, 'comment', n.created_at, left(n.body, 200)
          from (select distinct on (option_id) * from public.production_notes
                where workspace_id = p_workspace_id order by option_id, created_at desc) n
          join public.production_options o on o.id = n.option_id
          join public.clients c on c.workspace_id = n.workspace_id and c.id = n.client_id
          where n.from_client and n.kind = 'comment'
          union all
          -- Ideas and options the client suggested, and their open requests.
          select k.client_id, c.brand, 'concept', k.id::text, k.title, 'idea', k.created_at, left(k.body, 200)
          from public.concepts k join public.clients c on c.workspace_id = k.workspace_id and c.id = k.client_id
          where k.workspace_id = p_workspace_id and k.status = 'idea'
          union all
          select o.client_id, c.brand, 'production', o.id::text, o.name, 'suggested', o.created_at, left(o.details, 200)
          from public.production_options o join public.clients c on c.workspace_id = o.workspace_id and c.id = o.client_id
          where o.workspace_id = p_workspace_id and o.from_client and o.status = 'suggested'
          union all
          select i.client_id, c.brand, 'request', i.id::text, coalesce(nullif(i.title, ''), left(i.body, 80)), 'request',
                 i.created_at, left(i.body, 200)
          from public.shared_items i join public.clients c on c.workspace_id = i.workspace_id and c.id = i.client_id
          where i.workspace_id = p_workspace_id and i.kind = 'request' and i.status = 'open'
        ) a
        where public.has_client_access(p_workspace_id, a.client_id)
        order by a.at
        limit 100
      ) u), '[]'::jsonb),

    -- Waiting on the client: sent for approval, and since when.
    'client', coalesce((
      select jsonb_agg(row_to_json(w) order by w.at) from (
        select * from (
          select k.client_id, c.brand, 'concept' as part, k.id::text as id, k.title, k.updated_at as at, null::date as due
          from public.concepts k join public.clients c on c.workspace_id = k.workspace_id and c.id = k.client_id
          where k.workspace_id = p_workspace_id and k.status = 'review'
          union all
          select s.client_id, c.brand, 'script', s.id::text, s.title, s.updated_at, null
          from public.scripts s join public.clients c on c.workspace_id = s.workspace_id and c.id = s.client_id
          where s.workspace_id = p_workspace_id and s.status = 'review'
          union all
          select k.client_id, c.brand, 'cut', k.id::text, k.title,
                 coalesce((select max(v.created_at) from public.cut_versions v where v.cut_id = k.id), k.updated_at), null
          from public.cuts k join public.clients c on c.workspace_id = k.workspace_id and c.id = k.client_id
          where k.workspace_id = p_workspace_id and k.status = 'review'
          union all
          select o.client_id, c.brand, 'production', o.id::text, o.name, o.updated_at, null
          from public.production_options o join public.clients c on c.workspace_id = o.workspace_id and c.id = o.client_id
          where o.workspace_id = p_workspace_id and o.status = 'proposed' and not o.from_client
          union all
          select v.client_id, c.brand, 'invoice', v.id::text, coalesce(v.number, '') || ' · ' || v.total::text || ' TND',
                 coalesce(v.sent_at, v.updated_at), v.due_date
          from public.invoices v join public.clients c on c.workspace_id = v.workspace_id and c.id = v.client_id
          where v.workspace_id = p_workspace_id and v.status = 'sent'
        ) a
        where public.has_client_access(p_workspace_id, a.client_id)
        order by a.at
        limit 100
      ) w), '[]'::jsonb),

    -- Dates: from a week back (what slipped) to a month ahead.
    'dates', coalesce((
      select jsonb_agg(row_to_json(d) order by d.date, d.kind) from (
        select * from (
          select p.client_id, c.brand, 'shoot' as kind,
                 'Shoot' || case when p.shoot_place <> '' then ' · ' || p.shoot_place else '' end as label,
                 p.shoot_date as date
          from public.client_portals p join public.clients c on c.workspace_id = p.workspace_id and c.id = p.client_id
          where p.workspace_id = p_workspace_id and p.shoot_date is not null
          union all
          -- The promise on every offer: first drafts 7 days after the shoot.
          select p.client_id, c.brand, 'drafts', 'First drafts due (7 days after the shoot)', p.shoot_date + 7
          from public.client_portals p join public.clients c on c.workspace_id = p.workspace_id and c.id = p.client_id
          where p.workspace_id = p_workspace_id and p.shoot_date is not null
          union all
          select p.client_id, c.brand, 'milestone', left(m->>'label', 120), (m->>'date')::date
          from public.client_portals p
          join public.clients c on c.workspace_id = p.workspace_id and c.id = p.client_id
          cross join lateral jsonb_array_elements(p.milestones) m
          where p.workspace_id = p_workspace_id and coalesce((m->>'done')::boolean, false) = false
            and m->>'date' is not null
            and lower(m->>'label') not in ('shoot day', 'jour du tournage')
          union all
          select v.client_id, c.brand, 'invoice', 'Invoice ' || coalesce(v.number, '') || ' due', v.due_date
          from public.invoices v join public.clients c on c.workspace_id = v.workspace_id and c.id = v.client_id
          where v.workspace_id = p_workspace_id and v.status = 'sent'
        ) a
        where a.date between v_today - 7 and v_today + 30
          and public.has_client_access(p_workspace_id, a.client_id)
        union all
        select null, l.brand, 'lead', coalesce(nullif(l.next_step, ''), 'Follow up'), l.next_date
        from public.leads l
        where l.workspace_id = p_workspace_id and l.next_date is not null
          and l.next_date between v_today - 30 and v_today + 7
          and l.stage not in ('won', 'lost', 'nurture', 'signed')
        order by 5
        limit 60
      ) d), '[]'::jsonb),

    'leads', coalesce((
      select jsonb_agg(jsonb_build_object('id', l.id, 'at', l.created_at, 'brand', l.brand,
               'form', l.extra->>'form', 'person', l.extra->>'person') order by l.created_at desc)
      from public.leads l
      where l.workspace_id = p_workspace_id and l.channel = 'Website' and l.stage = 'prospect'
        and l.created_at > now() - interval '14 days'), '[]'::jsonb),

    'problems', (select count(*) from public.client_errors e
                 where e.workspace_id = p_workspace_id and e.seen_at is null)
  );
end
$$;

create function public.client_portal_visit(p_workspace_id uuid, p_client_id text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_account public.client_accounts%rowtype;
  v_since timestamptz;
  v_money boolean;
begin
  if v_uid is null then raise exception 'authentication_required'; end if;
  select * into v_account from public.client_accounts a
  where a.workspace_id = p_workspace_id and a.client_id = p_client_id and a.user_id = v_uid
    and a.accepted_at is not null and a.revoked_at is null
  limit 1;
  if not found then raise exception 'forbidden'; end if;

  if v_account.last_seen_at is null or v_account.last_seen_at < now() - interval '30 minutes' then
    update public.client_accounts
    set seen_before = coalesce(last_seen_at, accepted_at), last_seen_at = now()
    where id = v_account.id
    returning seen_before into v_since;
  else
    update public.client_accounts set last_seen_at = now() where id = v_account.id;
    v_since := coalesce(v_account.seen_before, v_account.accepted_at);
  end if;
  v_money := v_account.role in ('owner', 'finance');

  return jsonb_build_object(
    'since', v_since,
    'ideas', (select count(*) from public.concepts k
              where k.workspace_id = p_workspace_id and k.client_id = p_client_id and not k.from_client
                and k.status = 'review' and k.updated_at > v_since),
    'scripts', (select count(*) from public.scripts s
                where s.workspace_id = p_workspace_id and s.client_id = p_client_id
                  and s.status = 'review' and s.updated_at > v_since),
    'cuts', (select count(distinct v.cut_id) from public.cut_versions v
             join public.cuts k on k.id = v.cut_id
             where v.workspace_id = p_workspace_id and v.client_id = p_client_id
               and k.status = 'review' and v.created_at > v_since),
    'options', (select count(*) from public.production_options o
                where o.workspace_id = p_workspace_id and o.client_id = p_client_id and not o.from_client
                  and o.status = 'proposed' and o.updated_at > v_since),
    'replies', (select count(*) from (
                  select created_at from public.concept_notes
                  where workspace_id = p_workspace_id and client_id = p_client_id and not from_client
                  union all
                  select created_at from public.script_notes
                  where workspace_id = p_workspace_id and client_id = p_client_id and not from_client
                  union all
                  select created_at from public.cut_notes
                  where workspace_id = p_workspace_id and client_id = p_client_id and not from_client
                  union all
                  select created_at from public.production_notes
                  where workspace_id = p_workspace_id and client_id = p_client_id and not from_client
                  union all
                  select answered_at from public.shared_items
                  where workspace_id = p_workspace_id and client_id = p_client_id and kind = 'request'
                    and answered_at is not null
                ) r where r.created_at > v_since),
    'delivered', (select count(*) from public.cuts k
                  where k.workspace_id = p_workspace_id and k.client_id = p_client_id and k.delivered_at > v_since),
    'invoices', case when v_money then (select count(*) from public.invoices v
                  where v.workspace_id = p_workspace_id and v.client_id = p_client_id
                    and v.status in ('sent', 'paid') and v.sent_at > v_since) else 0 end
  );
end
$$;

revoke all on function public.get_today(uuid) from public, anon;
revoke all on function public.client_portal_visit(uuid, text) from public, anon;
grant execute on function public.get_today(uuid) to authenticated;
grant execute on function public.client_portal_visit(uuid, text) to authenticated;

-- ==== 202611160001_writing_room.sql ====
-- The writing room: ideas and scripts the way an ad is built, and the founder approving for a client.
--
-- 1. Ideas get a hook line (the first words of the ad) next to their format and reference.
-- 2. Script parts: each scene line may say which part of the ad it is, 'lead' or 'body' (the hook and the CTA have
--    their own fields), so a script reads Hook → Lead → Body 1, 2, 3 → CTA.
-- 3. Script templates: the style is now the template it was written from ('problem-fix', 'before-after', 'founder',
--    'review', 'reasons', 'other'). The old styles stay valid for scripts already written.
-- 4. team_approve_for_client: when the client says yes on a call, the founder approves the idea, the script or the
--    video for them. It is recorded as the client's decision, made by the founder: "Heni for Yasmine · on a call".
--    The client keeps their own Approve button; whoever approves first counts.

-- ---------- 1. ideas: a hook line ----------
alter table public.concepts add column hook text not null default '' check (length(hook) <= 200);

create or replace function public.concepts_guard()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
begin
  if current_user <> 'authenticated' then
    new.updated_at := now();
    return new;
  end if;
  if tg_op = 'INSERT' then
    if new.status not in ('draft', 'review') then raise exception 'client_only'; end if;
    new.from_client := false;
    new.version := 1;
    new.approved_version := null;
    new.approved_at := null;
    new.approved_by := null;
    new.created_by := (select auth.uid());
    new.author_name := coalesce(public.my_member_name(new.workspace_id), '');
    new.created_at := now();
    new.updated_at := now();
    return new;
  end if;
  -- UPDATE: who wrote it, when and which client never change.
  new.id := old.id;
  new.workspace_id := old.workspace_id;
  new.client_id := old.client_id;
  new.from_client := old.from_client;
  new.created_by := old.created_by;
  new.author_name := old.author_name;
  new.created_at := old.created_at;
  -- Approving is the client's (or the founder's, for them, through team_approve_for_client).
  if new.status is distinct from old.status and new.status in ('approved', 'changes', 'idea') then
    raise exception 'client_only';
  end if;
  new.approved_version := old.approved_version;
  new.approved_at := old.approved_at;
  new.approved_by := old.approved_by;
  if (new.title, new.format, new.body, new.refs, new.hook) is distinct from (old.title, old.format, old.body, old.refs, old.hook) then
    new.version := old.version + 1;
    -- A changed idea goes back to the client: an old approval no longer covers it.
    if old.status in ('approved', 'changes') and new.status = old.status then new.status := 'review'; end if;
  else
    new.version := old.version;
  end if;
  if new.status <> 'approved' then
    new.approved_version := null;
    new.approved_at := null;
    new.approved_by := null;
  end if;
  new.updated_at := now();
  return new;
end
$$;

create or replace function public.concept_to_json(c public.concepts)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select jsonb_build_object(
    'id', c.id, 'title', c.title, 'format', c.format, 'hook', c.hook, 'body', c.body, 'refs', c.refs,
    'position', c.position, 'fromClient', c.from_client, 'status', c.status, 'version', c.version,
    'approvedVersion', c.approved_version, 'approvedAt', c.approved_at, 'approvedBy', c.approved_by,
    'authorName', c.author_name, 'createdAt', c.created_at, 'updatedAt', c.updated_at,
    'notes', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', n.id, 'kind', n.kind, 'fromClient', n.from_client, 'authorName', n.author_name,
        'body', n.body, 'version', n.version, 'createdAt', n.created_at
      ) order by n.created_at)
      from public.concept_notes n where n.concept_id = c.id
    ), '[]'::jsonb)
  )
$$;

-- ---------- 2. script parts ----------
create or replace function public.script_lines_ok(p_lines jsonb, p_max integer)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select jsonb_typeof(p_lines) = 'array'
    and jsonb_array_length(p_lines) <= p_max
    and coalesce((
      select bool_and(
        jsonb_typeof(l) = 'object'
        and (select count(*) from jsonb_object_keys(l)) <= 4
        and (select bool_and(k in ('see', 'hear', 'text', 'part')) from jsonb_object_keys(l) as keys(k))
        and (l->'see' is null or (jsonb_typeof(l->'see') = 'string' and length(l->>'see') <= 1000))
        and (l->'hear' is null or (jsonb_typeof(l->'hear') = 'string' and length(l->>'hear') <= 1000))
        and (l->'text' is null or (jsonb_typeof(l->'text') = 'string' and length(l->>'text') <= 300))
        and (l->'part' is null or l->>'part' in ('lead', 'body'))
      )
      from jsonb_array_elements(p_lines) as lines(l)
    ), true)
$$;

-- ---------- 3. script templates ----------
alter table public.scripts drop constraint scripts_style_check;
alter table public.scripts add constraint scripts_style_check check (style in (
  'problem-fix', 'before-after', 'founder', 'review', 'reasons', 'other',
  'talking-head', 'demo', 'skit', 'ugc', 'voiceover'
));
alter table public.scripts alter column style set default 'problem-fix';

-- ---------- 4. the founder approves for the client ----------
create function public.team_approve_for_client(
  p_workspace_id uuid, p_client_id text, p_kind text, p_id uuid, p_version integer, p_hook integer default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_who text;
  v_founder text;
  v_client text;
  v_hooks integer;
  v_concept public.concepts%rowtype;
  v_script public.scripts%rowtype;
  v_cut public.cuts%rowtype;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  if coalesce(public.member_role(p_workspace_id), '') <> 'founder' then raise exception 'founder_only'; end if;
  if p_kind not in ('concept', 'script', 'cut') then raise exception 'invalid_note'; end if;
  v_founder := coalesce(nullif(trim(public.my_member_name(p_workspace_id)), ''), 'Gecko');
  -- The person at the brand who signs off: the owner's name, else the brand.
  select coalesce(
    (select nullif(trim(a.display_name), '') from public.client_accounts a
     where a.workspace_id = p_workspace_id and a.client_id = p_client_id and a.accepted_at is not null
       and a.revoked_at is null
     order by (a.role = 'owner') desc, a.accepted_at limit 1),
    (select c.brand from public.clients c where c.workspace_id = p_workspace_id and c.id = p_client_id))
  into v_client;
  if v_client is null then raise exception 'forbidden'; end if;
  v_who := left(format('%s for %s · on a call', v_founder, v_client), 120);

  if p_kind = 'concept' then
    select * into v_concept from public.concepts
    where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id for update;
    if not found then raise exception 'invalid_note'; end if;
    if v_concept.status not in ('review', 'changes') or v_concept.version is distinct from p_version then
      raise exception 'concept_changed';
    end if;
    insert into public.concept_notes(workspace_id, client_id, concept_id, kind, from_client, author_user, author_name, body, version)
    values (p_workspace_id, p_client_id, v_concept.id, 'approve', true, (select auth.uid()), v_who, '', v_concept.version);
    update public.concepts set status = 'approved', approved_version = v_concept.version, approved_at = now(), approved_by = v_who
    where id = v_concept.id;

  elsif p_kind = 'script' then
    select * into v_script from public.scripts
    where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id for update;
    if not found then raise exception 'invalid_note'; end if;
    -- A script the client wrote is already Gecko's to approve, with the usual button.
    if v_script.written_by = 'client' then raise exception 'gecko_approves'; end if;
    if v_script.status not in ('review', 'changes') or v_script.version is distinct from p_version then
      raise exception 'script_changed';
    end if;
    v_hooks := jsonb_array_length(v_script.hooks);
    if v_hooks > 1 and (p_hook is null or p_hook < 0 or p_hook >= v_hooks) then raise exception 'hook_required'; end if;
    if v_hooks <= 1 then p_hook := case when v_hooks = 1 then 0 else null end; end if;
    insert into public.script_notes(workspace_id, client_id, script_id, kind, hook, from_client, author_user, author_name, body, version)
    values (p_workspace_id, p_client_id, v_script.id, 'approve', p_hook, true, (select auth.uid()), v_who, '', v_script.version);
    update public.scripts set status = 'approved', hook = p_hook, approved_version = v_script.version, approved_at = now(), approved_by = v_who
    where id = v_script.id;

  else
    select * into v_cut from public.cuts
    where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id for update;
    if not found then raise exception 'invalid_note'; end if;
    if v_cut.status not in ('review', 'changes') or v_cut.version is distinct from p_version then
      raise exception 'cut_changed';
    end if;
    insert into public.cut_notes(cut_id, workspace_id, client_id, version, kind, from_client, author_name, body)
    values (v_cut.id, p_workspace_id, p_client_id, v_cut.version, 'approve', true, v_who, '');
    update public.cuts set status = 'approved', approved_version = v_cut.version, approved_at = now(), approved_by = v_who,
      updated_at = now()
    where id = v_cut.id;
  end if;
end
$$;

-- Decisions on the notes tables: the client's owners and approvers, and now the founder approving for them.
create or replace function public.client_decision_guard()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.from_client and new.kind in ('approve', 'changes') and not exists (
    select 1 from public.client_accounts a
    where a.workspace_id = new.workspace_id and a.client_id = new.client_id and a.user_id = new.author_user
      and a.revoked_at is null and a.role in ('owner', 'approver')
  ) and not (
    new.kind = 'approve' and exists (
      select 1 from public.workspace_members m
      where m.workspace_id = new.workspace_id and m.user_id = new.author_user and m.role = 'founder'
    )
  ) then
    raise exception 'approver_only';
  end if;
  return new;
end
$$;

revoke all on function public.team_approve_for_client(uuid, text, text, uuid, integer, integer) from public, anon;
grant execute on function public.team_approve_for_client(uuid, text, text, uuid, integer, integer) to authenticated;

-- ==== 202611170001_client_script_templates.sql ====
-- The client writes scripts the same way the team does: Hook → Lead → Body → CTA, from a template.
-- client_write_script gets an optional template (p_style). Left out, it works as before.

drop function public.client_write_script(uuid, text, uuid, text, integer, text, jsonb, jsonb, text, jsonb);

create function public.client_write_script(
  p_workspace_id uuid, p_client_id text, p_id uuid, p_title text, p_seconds integer, p_goal text,
  p_hooks jsonb, p_beats jsonb, p_cta text, p_treatment jsonb, p_style text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  acc public.client_accounts;
  s public.scripts%rowtype;
  who text;
  next_content jsonb;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  acc := public.my_client_account(p_workspace_id, p_client_id);
  if acc.id is null then raise exception 'forbidden'; end if;
  if acc.role not in ('owner', 'approver') then raise exception 'writer_only'; end if;
  who := left(coalesce(nullif(trim(acc.display_name), ''), acc.email), 120);
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('gecko.write.' || acc.id::text, 0));
  begin
    if p_id is null then
      if (select count(*) from public.scripts x
          where x.workspace_id = p_workspace_id and x.client_id = p_client_id and x.written_by = 'client'
            and x.created_at > now() - interval '1 hour') >= 20 then
        raise exception 'feedback_rate_limited';
      end if;
      insert into public.scripts(workspace_id, client_id, title, style, seconds, goal, hooks, beats, cta, treatment,
        position, status, written_by, created_by, author_name)
      values (p_workspace_id, p_client_id, trim(coalesce(p_title, '')), coalesce(p_style, 'other'), coalesce(p_seconds, 30),
        trim(coalesce(p_goal, '')), coalesce(p_hooks, '[]'), coalesce(p_beats, '[]'), trim(coalesce(p_cta, '')),
        coalesce(p_treatment, '{}'),
        coalesce((select max(x.position) + 1 from public.scripts x
                  where x.workspace_id = p_workspace_id and x.client_id = p_client_id), 0),
        'review', 'client', (select auth.uid()), who)
      returning * into s;
      return public.script_to_json(s);
    end if;
    select * into s from public.scripts
    where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id for update;
    if not found or s.written_by <> 'client' or s.status not in ('review', 'changes') then
      raise exception 'script_locked';
    end if;
    next_content := jsonb_build_object(
      'title', trim(coalesce(p_title, '')), 'style', coalesce(p_style, s.style), 'seconds', coalesce(p_seconds, 30),
      'goal', trim(coalesce(p_goal, '')), 'hooks', coalesce(p_hooks, '[]'), 'beats', coalesce(p_beats, '[]'),
      'cta', trim(coalesce(p_cta, '')), 'treatment', coalesce(p_treatment, '{}'));
    if next_content is distinct from public.script_content(s) then
      update public.scripts set title = next_content->>'title', style = next_content->>'style', seconds = (next_content->>'seconds')::integer,
        goal = next_content->>'goal', hooks = next_content->'hooks', beats = next_content->'beats',
        cta = next_content->>'cta', treatment = next_content->'treatment',
        version = s.version + 1, status = 'review', author_name = who
      where id = s.id returning * into s;
    end if;
  exception when check_violation then
    raise exception 'invalid_script';
  end;
  return public.script_to_json(s);
end
$$;

revoke all on function public.client_write_script(uuid, text, uuid, text, integer, text, jsonb, jsonb, text, jsonb, text)
  from public, anon;
grant execute on function public.client_write_script(uuid, text, uuid, text, integer, text, jsonb, jsonb, text, jsonb, text)
  to authenticated;

-- ==== 202611180001_more_script_templates.sql ====
-- More script templates: proven short-form ad formats on top of the first five.
-- New: us-vs-them, offer, comment-reply, bts, pov, storytime, unboxing. 'demo' and 'skit' come back as templates.
alter table public.scripts drop constraint scripts_style_check;
alter table public.scripts add constraint scripts_style_check check (style in (
  'problem-fix', 'before-after', 'us-vs-them', 'demo', 'offer',
  'review', 'founder', 'reasons', 'comment-reply', 'bts',
  'pov', 'skit', 'storytime', 'unboxing', 'other',
  'talking-head', 'ugc', 'voiceover'
));

-- ==== 202611190001_script_shoot_plan.sql ====
-- The shoot plan of a script: which approved talent plays it, on which set, with which props.
-- Team only. It picks from the client's production options; changing it is logistics, not a new version
-- of the words, so the script keeps its status and approval.
create function public.shoot_plan_ok(p jsonb)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select jsonb_typeof(p) = 'object'
    and (select bool_and(k in ('talent', 'set', 'props', 'extraProps')) from jsonb_object_keys(p) as keys(k)) is not false
    and (p->'talent' is null or (jsonb_typeof(p->'talent') = 'array' and jsonb_array_length(p->'talent') <= 12
         and not exists (select 1 from jsonb_array_elements(p->'talent') e where jsonb_typeof(e) <> 'string')))
    and (p->'set' is null or jsonb_typeof(p->'set') in ('string', 'null'))
    and (p->'props' is null or (jsonb_typeof(p->'props') = 'array' and jsonb_array_length(p->'props') <= 30
         and not exists (select 1 from jsonb_array_elements(p->'props') e where jsonb_typeof(e) <> 'string')))
    and (p->'extraProps' is null or (jsonb_typeof(p->'extraProps') = 'string' and length(p->>'extraProps') <= 1000))
$$;

alter table public.scripts add column shoot jsonb not null default '{}'::jsonb check (public.shoot_plan_ok(shoot));

-- ==== 202611200001_client_edits_scripts.sql ====
-- The client can edit the scripts Gecko sent them, not only comment on them.
-- While a script is with the client (review or changes), an owner or approver can rewrite it. The edit is a new
-- version, stays with the client so they can approve it, and leaves a note in the history that reaches the team.

create or replace function public.client_write_script(
  p_workspace_id uuid, p_client_id text, p_id uuid, p_title text, p_seconds integer, p_goal text,
  p_hooks jsonb, p_beats jsonb, p_cta text, p_treatment jsonb, p_style text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  acc public.client_accounts;
  s public.scripts%rowtype;
  who text;
  next_content jsonb;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  acc := public.my_client_account(p_workspace_id, p_client_id);
  if acc.id is null then raise exception 'forbidden'; end if;
  if acc.role not in ('owner', 'approver') then raise exception 'writer_only'; end if;
  who := left(coalesce(nullif(trim(acc.display_name), ''), acc.email), 120);
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('gecko.write.' || acc.id::text, 0));
  begin
    if p_id is null then
      if (select count(*) from public.scripts x
          where x.workspace_id = p_workspace_id and x.client_id = p_client_id and x.written_by = 'client'
            and x.created_at > now() - interval '1 hour') >= 20 then
        raise exception 'feedback_rate_limited';
      end if;
      insert into public.scripts(workspace_id, client_id, title, style, seconds, goal, hooks, beats, cta, treatment,
        position, status, written_by, created_by, author_name)
      values (p_workspace_id, p_client_id, trim(coalesce(p_title, '')), coalesce(p_style, 'other'), coalesce(p_seconds, 30),
        trim(coalesce(p_goal, '')), coalesce(p_hooks, '[]'), coalesce(p_beats, '[]'), trim(coalesce(p_cta, '')),
        coalesce(p_treatment, '{}'),
        coalesce((select max(x.position) + 1 from public.scripts x
                  where x.workspace_id = p_workspace_id and x.client_id = p_client_id), 0),
        'review', 'client', (select auth.uid()), who)
      returning * into s;
      return public.script_to_json(s);
    end if;
    select * into s from public.scripts
    where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id for update;
    -- The client edits their own scripts and the ones Gecko sent them, while they are with the client.
    if not found or s.status not in ('review', 'changes') then
      raise exception 'script_locked';
    end if;
    next_content := jsonb_build_object(
      'title', trim(coalesce(p_title, '')), 'style', coalesce(p_style, s.style), 'seconds', coalesce(p_seconds, 30),
      'goal', trim(coalesce(p_goal, '')), 'hooks', coalesce(p_hooks, '[]'), 'beats', coalesce(p_beats, '[]'),
      'cta', trim(coalesce(p_cta, '')), 'treatment', coalesce(p_treatment, '{}'));
    if next_content is distinct from public.script_content(s) then
      update public.scripts set title = next_content->>'title', style = next_content->>'style', seconds = (next_content->>'seconds')::integer,
        goal = next_content->>'goal', hooks = next_content->'hooks', beats = next_content->'beats',
        cta = next_content->>'cta', treatment = next_content->'treatment',
        version = s.version + 1, status = 'review',
        author_name = case when s.written_by = 'client' then who else s.author_name end
      where id = s.id returning * into s;
      -- On a script Gecko wrote, the edit shows in the history and reaches the team.
      if s.written_by <> 'client' then
        insert into public.script_notes(workspace_id, client_id, script_id, kind, from_client, author_user, author_name, body, version)
        values (p_workspace_id, p_client_id, s.id, 'comment', true, (select auth.uid()), who,
          format('Edited the script (version %s).', s.version), s.version);
      end if;
    end if;
  exception when check_violation then
    raise exception 'invalid_script';
  end;
  return public.script_to_json(s);
end
$$;

-- ==== 202611210001_shoot_days.sql ====
-- Shoot Day (Gecko World V1, phase 1): one live page per shoot day that everyone on the project opens.
-- The plan of the day (call time, place, people, the reels to shoot in order), a one-tap status per reel,
-- notes for the edit, the lines read on set, and a running log.
--
-- Who does what (shoot_actor):
--   founder and producers with access to the client  plan the day, and everything below
--   editors and production with access              tick reels, write reel notes, log, start and wrap the day
--   the client's owner and approvers                tick reels, write reel notes, log
--   the client's finance and viewers                read and log
-- The client sees the whole page except Gecko's private notes and crew phone numbers, and the lines of a
-- script only once it has been sent to them.
--
-- Nothing is ever deleted here: a removed day, reel or person gets removed_at and can be brought back.
-- Nobody touches these tables directly: everyone goes through the functions below.

-- ---------- tables ----------

create table public.shoot_days (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null,
  client_id text not null,
  day date not null,
  title text not null default '' check (length(title) <= 80),
  call_time time,
  wrap_time time,
  place text not null default '' check (length(place) <= 160),
  address text not null default '' check (length(address) <= 300),
  map_link text not null default '' check (length(map_link) <= 1000 and (map_link = '' or map_link ~* '^https?://\S+$')),
  -- The brief of the day for everyone: set design, what to bring, parking.
  notes text not null default '' check (length(notes) <= 4000),
  -- Team only: rates, contacts, anything the client should not read.
  private_notes text not null default '' check (length(private_notes) <= 2000),
  state text not null default 'planned' check (state in ('planned', 'live', 'wrapped')),
  removed_at timestamptz,
  removed_by text not null default '' check (length(removed_by) <= 120),
  created_by uuid references auth.users(id) on delete set null,
  author_name text not null default '' check (length(author_name) <= 120),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  foreign key (workspace_id, client_id) references public.clients(workspace_id, id) on delete cascade
);

create index shoot_days_client on public.shoot_days(workspace_id, client_id, day);
create index shoot_days_workspace_day on public.shoot_days(workspace_id, day);

-- The line keys a script uses for its notes: hook-0..hook-2, beat-0..beat-99, cta.
create function public.shoot_line_keys_ok(p text[])
returns boolean
language sql
immutable
set search_path = ''
as $$
  select cardinality(p) <= 120
    and not exists (select 1 from unnest(p) k where k is null or k !~ '^(hook-[0-2]|beat-[0-9]{1,2}|cta)$')
$$;

-- Lines said differently on set: { "<line key>": "the words as said" }.
create function public.shoot_line_changes_ok(p jsonb)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select jsonb_typeof(p) = 'object'
    and (select count(*) from jsonb_object_keys(p)) <= 60
    and not exists (
      select 1 from jsonb_each(p) e
      where e.key !~ '^(hook-[0-2]|beat-[0-9]{1,2}|cta)$' or jsonb_typeof(e.value) <> 'string'
        or length(e.value #>> '{}') > 600
    )
$$;

create table public.shoot_day_reels (
  id uuid primary key default gen_random_uuid(),
  day_id uuid not null references public.shoot_days(id) on delete cascade,
  workspace_id uuid not null,
  client_id text not null,
  script_id uuid not null references public.scripts(id) on delete cascade,
  position integer not null default 0 check (position between 0 and 100000),
  -- A time or a set, as people say it on the day: "10:30", "kitchen".
  slot text not null default '' check (length(slot) <= 40),
  status text not null default 'todo' check (status in ('todo', 'shooting', 'done', 'pickup')),
  -- For the edit: best take, what changed from the script, which hooks were shot.
  note text not null default '' check (length(note) <= 2000),
  lines_done text[] not null default '{}' check (public.shoot_line_keys_ok(lines_done)),
  line_changes jsonb not null default '{}'::jsonb check (public.shoot_line_changes_ok(line_changes)),
  removed_at timestamptz,
  updated_by_name text not null default '' check (length(updated_by_name) <= 120),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (day_id, script_id),
  foreign key (workspace_id, client_id) references public.clients(workspace_id, id) on delete cascade
);

create index shoot_day_reels_day on public.shoot_day_reels(day_id, position);
create index shoot_day_reels_script on public.shoot_day_reels(script_id);

create table public.shoot_day_people (
  id uuid primary key default gen_random_uuid(),
  day_id uuid not null references public.shoot_days(id) on delete cascade,
  workspace_id uuid not null,
  client_id text not null,
  name text not null check (length(trim(name)) between 1 and 120),
  role text not null default '' check (length(role) <= 80),
  side text not null default 'crew' check (side in ('gecko', 'crew', 'talent', 'client')),
  call_time time,
  -- Team only.
  phone text not null default '' check (length(phone) <= 40),
  position integer not null default 0 check (position between 0 and 100000),
  removed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  foreign key (workspace_id, client_id) references public.clients(workspace_id, id) on delete cascade
);

create index shoot_day_people_day on public.shoot_day_people(day_id, position);

-- The running log of the day, never edited or deleted.
create table public.shoot_day_log (
  id uuid primary key default gen_random_uuid(),
  day_id uuid not null references public.shoot_days(id) on delete cascade,
  workspace_id uuid not null,
  client_id text not null,
  body text not null check (length(trim(body)) between 1 and 1000),
  from_client boolean not null default false,
  author_user uuid references auth.users(id) on delete set null,
  author_name text not null default '' check (length(author_name) <= 120),
  created_at timestamptz not null default now()
);

create index shoot_day_log_day on public.shoot_day_log(day_id, created_at);

alter table public.shoot_days enable row level security;
alter table public.shoot_day_reels enable row level security;
alter table public.shoot_day_people enable row level security;
alter table public.shoot_day_log enable row level security;
revoke all on public.shoot_days, public.shoot_day_reels, public.shoot_day_people, public.shoot_day_log
  from public, anon, authenticated;

-- ---------- who is asking ----------

-- p_need: 'read', 'log', 'tick' or 'plan'. Raises when the caller may not do it.
-- During View as client the team is never "the team": the preview's stand-in client account answers.
create function public.shoot_actor(p_workspace_id uuid, p_client_id text, p_need text)
returns jsonb
language plpgsql
stable
set search_path = ''
as $$
declare
  acc public.client_accounts;
  r text := coalesce(public.member_role(p_workspace_id), '');
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  if coalesce(current_setting('gecko.preview', true), '') = '' and r <> ''
     and public.has_client_access(p_workspace_id, p_client_id) then
    if p_need = 'plan' and r not in ('founder', 'sales') then raise exception 'forbidden'; end if;
    return jsonb_build_object('team', true, 'who', coalesce(public.my_member_name(p_workspace_id), 'Gecko'),
      'role', r, 'plan', r in ('founder', 'sales'), 'tick', true);
  end if;
  acc := public.my_client_account(p_workspace_id, p_client_id);
  if acc.id is null or p_need = 'plan' then raise exception 'forbidden'; end if;
  if p_need = 'tick' and acc.role not in ('owner', 'approver') then raise exception 'shoot_tick_not_allowed'; end if;
  return jsonb_build_object('team', false,
    'who', left(coalesce(nullif(trim(acc.display_name), ''), acc.email), 120),
    'role', acc.role, 'plan', false, 'tick', acc.role in ('owner', 'approver'));
end
$$;

-- ---------- reading ----------

create function public.shoot_reel_to_json(r public.shoot_day_reels, s public.scripts, p_team boolean)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select jsonb_build_object(
    'id', r.id, 'scriptId', s.id, 'title', s.title, 'style', s.style, 'seconds', s.seconds,
    'scriptStatus', s.status, 'position', r.position, 'slot', r.slot, 'status', r.status, 'note', r.note,
    'linesDone', to_jsonb(r.lines_done), 'lineChanges', r.line_changes,
    'updatedBy', r.updated_by_name, 'updatedAt', r.updated_at,
    -- The client reads the lines once the script has been sent to them.
    'shared', p_team or s.status in ('review', 'changes', 'approved'),
    'hooks', case when p_team or s.status in ('review', 'changes', 'approved') then s.hooks else '[]'::jsonb end,
    'beats', case when p_team or s.status in ('review', 'changes', 'approved') then s.beats else '[]'::jsonb end,
    'cta', case when p_team or s.status in ('review', 'changes', 'approved') then s.cta else '' end,
    'hook', s.hook,
    'talent', coalesce(s.shoot->'talent', '[]'::jsonb),
    'set', s.shoot->'set',
    'props', coalesce(s.shoot->'props', '[]'::jsonb),
    'extraProps', case when p_team then coalesce(s.shoot->>'extraProps', '') else '' end
  )
$$;

create function public.shoot_day_to_json(d public.shoot_days, p_team boolean)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select jsonb_build_object(
    'id', d.id, 'day', d.day, 'title', d.title,
    'callTime', to_char(d.call_time, 'HH24:MI'), 'wrapTime', to_char(d.wrap_time, 'HH24:MI'),
    'place', d.place, 'address', d.address, 'mapLink', d.map_link, 'notes', d.notes, 'state', d.state,
    'privateNotes', case when p_team then d.private_notes else null end,
    'authorName', d.author_name, 'createdAt', d.created_at, 'updatedAt', d.updated_at,
    'reels', coalesce((
      select jsonb_agg(public.shoot_reel_to_json(r, s, p_team) order by r.position, r.created_at)
      from public.shoot_day_reels r join public.scripts s on s.id = r.script_id
      where r.day_id = d.id and r.removed_at is null
    ), '[]'::jsonb),
    'people', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', p.id, 'name', p.name, 'role', p.role, 'side', p.side,
        'callTime', to_char(p.call_time, 'HH24:MI'),
        'phone', case when p_team then p.phone else null end
      ) order by p.position, p.created_at)
      from public.shoot_day_people p where p.day_id = d.id and p.removed_at is null
    ), '[]'::jsonb),
    'log', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', l.id, 'body', l.body, 'fromClient', l.from_client, 'authorName', l.author_name,
        'createdAt', l.created_at
      ) order by l.created_at desc)
      from (
        select * from public.shoot_day_log x where x.day_id = d.id order by x.created_at desc limit 100
      ) l
    ), '[]'::jsonb)
  )
$$;

-- Every shoot day of a client, for the team and the client alike.
create function public.get_shoot_days(p_workspace_id uuid, p_client_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  actor jsonb := public.shoot_actor(p_workspace_id, p_client_id, 'read');
  team boolean := (actor->>'team')::boolean;
  can_plan boolean := (actor->>'plan')::boolean;
begin
  return jsonb_build_object(
    'team', team,
    'canPlan', can_plan,
    'canTick', (actor->>'tick')::boolean,
    'days', coalesce((
      select jsonb_agg(public.shoot_day_to_json(d, team) order by d.day, d.call_time nulls last, d.created_at)
      from public.shoot_days d
      where d.workspace_id = p_workspace_id and d.client_id = p_client_id and d.removed_at is null
    ), '[]'::jsonb),
    -- The scripts to put on a day, for the people who plan it.
    'scripts', case when can_plan then coalesce((
      select jsonb_agg(jsonb_build_object('id', s.id, 'title', s.title, 'status', s.status, 'style', s.style)
        order by s.position, s.created_at)
      from public.scripts s where s.workspace_id = p_workspace_id and s.client_id = p_client_id
    ), '[]'::jsonb) else '[]'::jsonb end
  );
end
$$;

-- The team's shoots across every client they can open, from two days ago on.
create function public.get_team_shoots(p_workspace_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  if public.member_role(p_workspace_id) is null then raise exception 'forbidden'; end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', d.id, 'clientId', d.client_id, 'brand', c.brand, 'day', d.day, 'title', d.title,
      'callTime', to_char(d.call_time, 'HH24:MI'), 'place', d.place, 'state', d.state,
      'reels', (select count(*) from public.shoot_day_reels r where r.day_id = d.id and r.removed_at is null),
      'done', (select count(*) from public.shoot_day_reels r
               where r.day_id = d.id and r.removed_at is null and r.status = 'done')
    ) order by d.day, d.call_time nulls last, d.created_at)
    from public.shoot_days d
    join public.clients c on c.workspace_id = d.workspace_id and c.id = d.client_id
    where d.workspace_id = p_workspace_id and d.removed_at is null and d.day >= current_date - 2
      and public.has_client_access(p_workspace_id, d.client_id)
  ), '[]'::jsonb);
end
$$;

-- ---------- planning the day (founder and producers) ----------

create function public.save_shoot_day(p_workspace_id uuid, p_client_id text, p_day jsonb)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor jsonb := public.shoot_actor(p_workspace_id, p_client_id, 'plan');
  who text := actor->>'who';
  v_id uuid;
begin
  if p_day is null or jsonb_typeof(p_day) <> 'object' then raise exception 'invalid_shoot_day'; end if;
  begin
    if p_day->>'id' is null then
      insert into public.shoot_days(workspace_id, client_id, day, title, call_time, wrap_time, place, address,
        map_link, notes, private_notes, created_by, author_name)
      values (p_workspace_id, p_client_id, (p_day->>'day')::date, trim(coalesce(p_day->>'title', '')),
        nullif(trim(coalesce(p_day->>'callTime', '')), '')::time,
        nullif(trim(coalesce(p_day->>'wrapTime', '')), '')::time,
        trim(coalesce(p_day->>'place', '')), trim(coalesce(p_day->>'address', '')),
        trim(coalesce(p_day->>'mapLink', '')), trim(coalesce(p_day->>'notes', '')),
        trim(coalesce(p_day->>'privateNotes', '')), (select auth.uid()), who)
      returning id into v_id;
    else
      update public.shoot_days set
        day = (p_day->>'day')::date, title = trim(coalesce(p_day->>'title', '')),
        call_time = nullif(trim(coalesce(p_day->>'callTime', '')), '')::time,
        wrap_time = nullif(trim(coalesce(p_day->>'wrapTime', '')), '')::time,
        place = trim(coalesce(p_day->>'place', '')), address = trim(coalesce(p_day->>'address', '')),
        map_link = trim(coalesce(p_day->>'mapLink', '')), notes = trim(coalesce(p_day->>'notes', '')),
        private_notes = trim(coalesce(p_day->>'privateNotes', '')), updated_at = now()
      where id = (p_day->>'id')::uuid and workspace_id = p_workspace_id and client_id = p_client_id
        and removed_at is null
      returning id into v_id;
      if v_id is null then raise exception 'shoot_day_not_found'; end if;
    end if;
  exception when check_violation or not_null_violation or invalid_text_representation
    or invalid_datetime_format or datetime_field_overflow then
    raise exception 'invalid_shoot_day';
  end;
  return v_id;
end
$$;

-- Removing a day keeps it, with everything on it, so it can be brought back.
create function public.remove_shoot_day(p_workspace_id uuid, p_client_id text, p_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor jsonb := public.shoot_actor(p_workspace_id, p_client_id, 'plan');
begin
  update public.shoot_days set removed_at = now(), removed_by = actor->>'who', updated_at = now()
  where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id and removed_at is null;
  if not found then raise exception 'shoot_day_not_found'; end if;
end
$$;

create function public.restore_shoot_day(p_workspace_id uuid, p_client_id text, p_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform public.shoot_actor(p_workspace_id, p_client_id, 'plan');
  update public.shoot_days set removed_at = null, removed_by = '', updated_at = now()
  where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id and removed_at is not null;
  if not found then raise exception 'shoot_day_not_found'; end if;
end
$$;

-- The reels of the day, in shooting order. A reel already shot can't be taken off the day.
create function public.set_shoot_reels(p_workspace_id uuid, p_client_id text, p_day_id uuid, p_script_ids uuid[])
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor jsonb := public.shoot_actor(p_workspace_id, p_client_id, 'plan');
  ids uuid[] := coalesce(p_script_ids, '{}');
begin
  if not exists (select 1 from public.shoot_days d where d.id = p_day_id and d.workspace_id = p_workspace_id
                 and d.client_id = p_client_id and d.removed_at is null) then
    raise exception 'shoot_day_not_found';
  end if;
  if cardinality(ids) > 60 or cardinality(ids) <> (select count(distinct x) from unnest(ids) x) then
    raise exception 'invalid_reels';
  end if;
  if exists (select 1 from unnest(ids) x where not exists (
      select 1 from public.scripts s where s.id = x and s.workspace_id = p_workspace_id and s.client_id = p_client_id)) then
    raise exception 'script_not_found';
  end if;
  if exists (select 1 from public.shoot_day_reels r where r.day_id = p_day_id and r.removed_at is null
             and r.status = 'done' and not (r.script_id = any(ids))) then
    raise exception 'reel_shot';
  end if;
  update public.shoot_day_reels set removed_at = now(), updated_by_name = actor->>'who', updated_at = now()
  where day_id = p_day_id and removed_at is null and not (script_id = any(ids));
  insert into public.shoot_day_reels(day_id, workspace_id, client_id, script_id, position, updated_by_name)
  select p_day_id, p_workspace_id, p_client_id, x.id, x.n::integer, actor->>'who'
  from unnest(ids) with ordinality as x(id, n)
  on conflict (day_id, script_id) do update set
    position = excluded.position, removed_at = null, updated_at = now();
end
$$;

create function public.save_shoot_person(p_workspace_id uuid, p_client_id text, p_day_id uuid, p_person jsonb)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_id uuid;
begin
  perform public.shoot_actor(p_workspace_id, p_client_id, 'plan');
  if p_person is null or jsonb_typeof(p_person) <> 'object' then raise exception 'invalid_person'; end if;
  if not exists (select 1 from public.shoot_days d where d.id = p_day_id and d.workspace_id = p_workspace_id
                 and d.client_id = p_client_id and d.removed_at is null) then
    raise exception 'shoot_day_not_found';
  end if;
  begin
    if p_person->>'id' is null then
      insert into public.shoot_day_people(day_id, workspace_id, client_id, name, role, side, call_time, phone, position)
      values (p_day_id, p_workspace_id, p_client_id, trim(coalesce(p_person->>'name', '')),
        trim(coalesce(p_person->>'role', '')), coalesce(p_person->>'side', 'crew'),
        nullif(trim(coalesce(p_person->>'callTime', '')), '')::time, trim(coalesce(p_person->>'phone', '')),
        coalesce((select max(p.position) + 1 from public.shoot_day_people p where p.day_id = p_day_id), 0))
      returning id into v_id;
    else
      update public.shoot_day_people set
        name = trim(coalesce(p_person->>'name', '')), role = trim(coalesce(p_person->>'role', '')),
        side = coalesce(p_person->>'side', side),
        call_time = nullif(trim(coalesce(p_person->>'callTime', '')), '')::time,
        phone = trim(coalesce(p_person->>'phone', '')), updated_at = now()
      where id = (p_person->>'id')::uuid and day_id = p_day_id and removed_at is null
      returning id into v_id;
      if v_id is null then raise exception 'person_not_found'; end if;
    end if;
  exception when check_violation or not_null_violation or invalid_text_representation
    or invalid_datetime_format or datetime_field_overflow then
    raise exception 'invalid_person';
  end;
  return v_id;
end
$$;

create function public.remove_shoot_person(p_workspace_id uuid, p_client_id text, p_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform public.shoot_actor(p_workspace_id, p_client_id, 'plan');
  update public.shoot_day_people set removed_at = now(), updated_at = now()
  where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id and removed_at is null;
  if not found then raise exception 'person_not_found'; end if;
end
$$;

-- ---------- on the day (whoever may tick) ----------

-- Change any of: status, note, slot, linesDone, lineChanges. Keys left out stay as they are.
create function public.update_shoot_reel(p_workspace_id uuid, p_client_id text, p_id uuid, p_changes jsonb)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor jsonb := public.shoot_actor(p_workspace_id, p_client_id, 'tick');
begin
  if p_changes is null or jsonb_typeof(p_changes) <> 'object'
     or (p_changes ? 'linesDone' and jsonb_typeof(p_changes->'linesDone') <> 'array') then
    raise exception 'invalid_reel';
  end if;
  begin
    update public.shoot_day_reels r set
      status = coalesce(p_changes->>'status', r.status),
      note = case when p_changes ? 'note' then trim(coalesce(p_changes->>'note', '')) else r.note end,
      slot = case when p_changes ? 'slot' then trim(coalesce(p_changes->>'slot', '')) else r.slot end,
      lines_done = case when p_changes ? 'linesDone'
        then array(select distinct x from jsonb_array_elements_text(p_changes->'linesDone') x order by x)
        else r.lines_done end,
      line_changes = case when p_changes ? 'lineChanges' then p_changes->'lineChanges' else r.line_changes end,
      updated_by_name = actor->>'who', updated_at = now()
    where r.id = p_id and r.workspace_id = p_workspace_id and r.client_id = p_client_id and r.removed_at is null
      and exists (select 1 from public.shoot_days d where d.id = r.day_id and d.removed_at is null);
    if not found then raise exception 'reel_not_found'; end if;
  exception when check_violation or not_null_violation or invalid_text_representation
    or invalid_parameter_value then
    raise exception 'invalid_reel';
  end;
end
$$;

-- The real order of the day, as it changes on set.
create function public.order_shoot_reels(p_workspace_id uuid, p_client_id text, p_day_id uuid, p_reel_ids uuid[])
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform public.shoot_actor(p_workspace_id, p_client_id, 'tick');
  if cardinality(coalesce(p_reel_ids, '{}')) > 60 then raise exception 'invalid_reels'; end if;
  update public.shoot_day_reels r set position = x.n::integer, updated_at = now()
  from unnest(p_reel_ids) with ordinality as x(id, n)
  where r.id = x.id and r.day_id = p_day_id and r.workspace_id = p_workspace_id and r.client_id = p_client_id
    and r.removed_at is null;
end
$$;

-- Planned, live or wrapped.
create function public.set_shoot_day_state(p_workspace_id uuid, p_client_id text, p_id uuid, p_state text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor jsonb := public.shoot_actor(p_workspace_id, p_client_id, 'tick');
begin
  if not (actor->>'team')::boolean then raise exception 'forbidden'; end if;
  if p_state is null or p_state not in ('planned', 'live', 'wrapped') then raise exception 'invalid_shoot_day'; end if;
  update public.shoot_days set state = p_state, updated_at = now()
  where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id and removed_at is null;
  if not found then raise exception 'shoot_day_not_found'; end if;
end
$$;

create function public.add_shoot_log(p_workspace_id uuid, p_client_id text, p_day_id uuid, p_body text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor jsonb := public.shoot_actor(p_workspace_id, p_client_id, 'log');
  is_team boolean := (actor->>'team')::boolean;
begin
  if length(trim(coalesce(p_body, ''))) = 0 or length(p_body) > 1000 then raise exception 'invalid_note'; end if;
  if not exists (select 1 from public.shoot_days d where d.id = p_day_id and d.workspace_id = p_workspace_id
                 and d.client_id = p_client_id and d.removed_at is null) then
    raise exception 'shoot_day_not_found';
  end if;
  if not is_team then
    perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('gecko.shootlog.' || (select auth.uid())::text, 0));
    if (select count(*) from public.shoot_day_log l
        where l.workspace_id = p_workspace_id and l.client_id = p_client_id and l.author_user = (select auth.uid())
          and l.created_at > now() - interval '1 hour') >= 60 then
      raise exception 'feedback_rate_limited';
    end if;
  end if;
  insert into public.shoot_day_log(day_id, workspace_id, client_id, body, from_client, author_user, author_name)
  values (p_day_id, p_workspace_id, p_client_id, trim(p_body), not is_team, (select auth.uid()), actor->>'who');
end
$$;

-- ---------- View as client reads shoot days too ----------

create or replace function public.team_preview(p_workspace_id uuid, p_client_id text, p_role text, p_read text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  result jsonb;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  if coalesce(public.member_role(p_workspace_id), '') not in ('founder', 'sales')
     or not public.has_client_access(p_workspace_id, p_client_id)
     or not exists (select 1 from public.clients c where c.workspace_id = p_workspace_id and c.id = p_client_id) then
    raise exception 'forbidden';
  end if;
  if p_role is null or p_role not in ('owner', 'approver', 'finance', 'viewer') then
    raise exception 'invalid_role';
  end if;
  if p_read is null or p_read not in ('portal', 'team', 'production', 'cuts', 'invoices', 'shoot') then
    raise exception 'invalid_read';
  end if;
  -- Nothing can be written from here to the end of this transaction.
  perform pg_catalog.set_config('transaction_read_only', 'on', true);
  perform pg_catalog.set_config('gecko.preview', p_workspace_id::text || '|' || p_client_id || '|' || p_role, true);
  result := case p_read
    when 'portal' then public.get_my_portal(p_workspace_id, p_client_id)
    when 'team' then public.get_my_team(p_workspace_id, p_client_id)
    when 'production' then public.get_my_production(p_workspace_id, p_client_id)
    when 'cuts' then public.get_my_cuts(p_workspace_id, p_client_id)
    when 'invoices' then public.get_my_invoices(p_workspace_id, p_client_id)
    when 'shoot' then public.get_shoot_days(p_workspace_id, p_client_id)
  end;
  perform pg_catalog.set_config('gecko.preview', '', true);
  return result;
end
$$;

-- ---------- grants ----------

-- Helpers are only ever called from inside the functions above.
revoke all on function public.shoot_line_keys_ok(text[]), public.shoot_line_changes_ok(jsonb),
  public.shoot_actor(uuid, text, text), public.shoot_reel_to_json(public.shoot_day_reels, public.scripts, boolean),
  public.shoot_day_to_json(public.shoot_days, boolean)
  from public, anon, authenticated;

revoke all on function public.get_shoot_days(uuid, text), public.get_team_shoots(uuid),
  public.save_shoot_day(uuid, text, jsonb), public.remove_shoot_day(uuid, text, uuid),
  public.restore_shoot_day(uuid, text, uuid), public.set_shoot_reels(uuid, text, uuid, uuid[]),
  public.save_shoot_person(uuid, text, uuid, jsonb), public.remove_shoot_person(uuid, text, uuid),
  public.update_shoot_reel(uuid, text, uuid, jsonb), public.order_shoot_reels(uuid, text, uuid, uuid[]),
  public.set_shoot_day_state(uuid, text, uuid, text), public.add_shoot_log(uuid, text, uuid, text)
  from public, anon;
grant execute on function public.get_shoot_days(uuid, text), public.get_team_shoots(uuid),
  public.save_shoot_day(uuid, text, jsonb), public.remove_shoot_day(uuid, text, uuid),
  public.restore_shoot_day(uuid, text, uuid), public.set_shoot_reels(uuid, text, uuid, uuid[]),
  public.save_shoot_person(uuid, text, uuid, jsonb), public.remove_shoot_person(uuid, text, uuid),
  public.update_shoot_reel(uuid, text, uuid, jsonb), public.order_shoot_reels(uuid, text, uuid, uuid[]),
  public.set_shoot_day_state(uuid, text, uuid, text), public.add_shoot_log(uuid, text, uuid, text)
  to authenticated;

-- ==== 202611220001_projects.sql ====
-- Projects under clients (Gecko World V1, phase 2a).
-- A client holds the brand and the relationship; a project holds its own ideas, scripts, shoot days, reels
-- and invoices. Every client gets one project now, holding everything they have today, so nobody sees a
-- difference until a second project exists.
--
-- The projects table comes from the first app: its rows keep their free-form data (costs, payouts) untouched
-- and are marked archived, since nothing in the current app reads them.
--
-- New rows with no project go to the client's current project (the newest active one), so every screen that
-- doesn't know about projects yet keeps working.

-- ---------- projects get real columns ----------

alter table public.projects
  add column name text not null default '' check (length(name) <= 120),
  add column kind text not null default 'performance' check (kind in ('performance', 'cinematic')),
  add column status text not null default 'active' check (status in ('active', 'done', 'archived')),
  add column position integer not null default 0 check (position between 0 and 100000),
  add column created_by uuid references auth.users(id) on delete set null;

-- The first app's projects: keep them, named from their data, out of the way.
update public.projects
set name = left(trim(coalesce(nullif(data->>'name', ''), nullif(data->>'title', ''), 'Earlier project')), 120),
    status = 'archived';

-- One project per client, holding everything the client has today.
insert into public.projects (workspace_id, id, client_id, data, name, kind, status, position)
select c.workspace_id, left('p_' || c.id, 64), c.id, '{}'::jsonb,
  left(coalesce(nullif(trim(cp.campaign), ''), c.brand || ': first project'), 120),
  coalesce(cp.template, 'performance'),
  'active', 1
from public.clients c
left join public.client_portals cp on cp.workspace_id = c.workspace_id and cp.client_id = c.id
on conflict (workspace_id, id) do update set status = 'active', name = excluded.name, kind = excluded.kind;

-- ---------- the work belongs to a project ----------

alter table public.concepts add column project_id text;
alter table public.scripts add column project_id text;
alter table public.shoot_days add column project_id text;
alter table public.cuts add column project_id text;
alter table public.invoices add column project_id text;

alter table public.concepts add constraint concepts_project_fk
  foreign key (workspace_id, project_id) references public.projects(workspace_id, id);
alter table public.scripts add constraint scripts_project_fk
  foreign key (workspace_id, project_id) references public.projects(workspace_id, id);
alter table public.shoot_days add constraint shoot_days_project_fk
  foreign key (workspace_id, project_id) references public.projects(workspace_id, id);
alter table public.cuts add constraint cuts_project_fk
  foreign key (workspace_id, project_id) references public.projects(workspace_id, id);
alter table public.invoices add constraint invoices_project_fk
  foreign key (workspace_id, project_id) references public.projects(workspace_id, id);

create index concepts_project on public.concepts(workspace_id, project_id);
create index scripts_project on public.scripts(workspace_id, project_id);
create index shoot_days_project on public.shoot_days(workspace_id, project_id);
create index cuts_project on public.cuts(workspace_id, project_id);
create index invoices_project on public.invoices(workspace_id, project_id);

-- Fill the existing rows. Their own triggers are paused for this one update: the guards are for people,
-- and nothing should look edited ("new since your last visit" reads updated_at).
alter table public.concepts disable trigger user;
alter table public.scripts disable trigger user;
alter table public.shoot_days disable trigger user;
alter table public.cuts disable trigger user;
alter table public.invoices disable trigger user;

update public.concepts t set project_id = left('p_' || t.client_id, 64) where t.project_id is null;
update public.scripts t set project_id = left('p_' || t.client_id, 64) where t.project_id is null;
update public.shoot_days t set project_id = left('p_' || t.client_id, 64) where t.project_id is null;
update public.cuts t set project_id = left('p_' || t.client_id, 64) where t.project_id is null;
update public.invoices t set project_id = left('p_' || t.client_id, 64) where t.project_id is null;

alter table public.concepts enable trigger user;
alter table public.scripts enable trigger user;
alter table public.shoot_days enable trigger user;
alter table public.cuts enable trigger user;
alter table public.invoices enable trigger user;

-- New rows land in a project of the same client: the one given, or the client's current project.
create function public.fill_project_id()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.project_id is null then
    select p.id into new.project_id from public.projects p
    where p.workspace_id = new.workspace_id and p.client_id = new.client_id and p.status = 'active'
    order by p.position desc, p.created_at desc
    limit 1;
  elsif not exists (select 1 from public.projects p where p.workspace_id = new.workspace_id
                    and p.id = new.project_id and p.client_id = new.client_id) then
    raise exception 'project_not_found';
  end if;
  return new;
end
$$;

revoke all on function public.fill_project_id() from public, anon, authenticated;

create trigger concepts_project before insert or update of project_id on public.concepts
  for each row execute function public.fill_project_id();
create trigger scripts_project before insert or update of project_id on public.scripts
  for each row execute function public.fill_project_id();
create trigger shoot_days_project before insert or update of project_id on public.shoot_days
  for each row execute function public.fill_project_id();
create trigger cuts_project before insert or update of project_id on public.cuts
  for each row execute function public.fill_project_id();
create trigger invoices_project before insert or update of project_id on public.invoices
  for each row execute function public.fill_project_id();

-- ---------- reading and saving projects ----------

-- The projects of a client, for the team with access and for the client's own people.
create function public.get_projects(p_workspace_id uuid, p_client_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  team boolean;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  team := coalesce(current_setting('gecko.preview', true), '') = ''
    and public.member_role(p_workspace_id) is not null
    and public.has_client_access(p_workspace_id, p_client_id);
  if not team and (public.my_client_account(p_workspace_id, p_client_id)).id is null then
    raise exception 'forbidden';
  end if;
  return jsonb_build_object(
    'canManage', team and public.member_role(p_workspace_id) in ('founder', 'sales'),
    'projects', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', p.id, 'name', p.name, 'kind', p.kind, 'status', p.status, 'position', p.position,
        'createdAt', p.created_at,
        'ideas', (select count(*) from public.concepts x where x.workspace_id = p.workspace_id and x.project_id = p.id),
        'scripts', (select count(*) from public.scripts x where x.workspace_id = p.workspace_id and x.project_id = p.id),
        'approved', (select count(*) from public.scripts x where x.workspace_id = p.workspace_id
                     and x.project_id = p.id and x.approved_version is not null),
        'shootDays', (select count(*) from public.shoot_days x where x.workspace_id = p.workspace_id
                      and x.project_id = p.id and x.removed_at is null),
        'nextShoot', (select min(x.day) from public.shoot_days x where x.workspace_id = p.workspace_id
                      and x.project_id = p.id and x.removed_at is null and x.day >= current_date),
        'reels', (select count(*) from public.cuts x where x.workspace_id = p.workspace_id and x.project_id = p.id)
      ) order by (p.status = 'archived'), p.position desc, p.created_at desc)
      from public.projects p
      where p.workspace_id = p_workspace_id and p.client_id = p_client_id
        and (team or p.status <> 'archived')
    ), '[]'::jsonb)
  );
end
$$;

-- Founder and producers start, rename and close projects. A new project becomes the client's current one.
create function public.save_project(p_workspace_id uuid, p_client_id text, p_project jsonb)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_id text;
  v_name text := left(trim(coalesce(p_project->>'name', '')), 120);
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  if coalesce(public.member_role(p_workspace_id), '') not in ('founder', 'sales')
     or not public.has_client_access(p_workspace_id, p_client_id) then
    raise exception 'forbidden';
  end if;
  if p_project is null or jsonb_typeof(p_project) <> 'object' or length(v_name) = 0 then
    raise exception 'invalid_project';
  end if;
  begin
    if p_project->>'id' is null then
      v_id := 'p' || left(replace(gen_random_uuid()::text, '-', ''), 15);
      insert into public.projects (workspace_id, id, client_id, data, name, kind, status, position, created_by)
      values (p_workspace_id, v_id, p_client_id, '{}'::jsonb, v_name,
        coalesce(p_project->>'kind', 'performance'), 'active',
        coalesce((select max(p.position) + 1 from public.projects p
                  where p.workspace_id = p_workspace_id and p.client_id = p_client_id), 1),
        (select auth.uid()));
    else
      update public.projects set
        name = v_name,
        kind = coalesce(p_project->>'kind', kind),
        status = coalesce(p_project->>'status', status),
        updated_at = now()
      where workspace_id = p_workspace_id and client_id = p_client_id and id = p_project->>'id'
      returning id into v_id;
      if v_id is null then raise exception 'project_not_found'; end if;
    end if;
  exception when check_violation then
    raise exception 'invalid_project';
  end;
  return v_id;
end
$$;

revoke all on function public.get_projects(uuid, text), public.save_project(uuid, text, jsonb) from public, anon;
grant execute on function public.get_projects(uuid, text), public.save_project(uuid, text, jsonb) to authenticated;

-- ==== 202611230001_projects_filter.sql ====
-- Projects under clients, part 2 (Gecko World V1, phase 2b): every idea, script and shoot day says which
-- project it belongs to, so each screen can show one project at a time; a shoot day can be planned in a
-- chosen project; and a script written from an idea lands in that idea's project.

-- ---------- the client's ideas and scripts carry their project ----------

create or replace function public.concept_to_json(c public.concepts)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select jsonb_build_object(
    'id', c.id, 'title', c.title, 'format', c.format, 'hook', c.hook, 'body', c.body, 'refs', c.refs,
    'position', c.position, 'fromClient', c.from_client, 'status', c.status, 'version', c.version,
    'approvedVersion', c.approved_version, 'approvedAt', c.approved_at, 'approvedBy', c.approved_by,
    'authorName', c.author_name, 'createdAt', c.created_at, 'updatedAt', c.updated_at,
    'projectId', c.project_id,
    'notes', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', n.id, 'kind', n.kind, 'fromClient', n.from_client, 'authorName', n.author_name,
        'body', n.body, 'version', n.version, 'createdAt', n.created_at
      ) order by n.created_at)
      from public.concept_notes n where n.concept_id = c.id
    ), '[]'::jsonb)
  )
$$;

create or replace function public.script_to_json(s public.scripts)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select public.script_content(s) || jsonb_build_object(
    'id', s.id, 'conceptId', s.concept_id, 'position', s.position, 'status', s.status, 'version', s.version,
    'hook', s.hook, 'approvedVersion', s.approved_version, 'approvedAt', s.approved_at, 'approvedBy', s.approved_by,
    'authorName', s.author_name, 'createdAt', s.created_at, 'updatedAt', s.updated_at,
    'writtenBy', s.written_by, 'mine', s.created_by = (select auth.uid()),
    'projectId', s.project_id,
    'previous', (
      select v.content from public.script_versions v
      where v.script_id = s.id and v.version < s.version
      order by v.version desc limit 1
    ),
    'notes', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', n.id, 'kind', n.kind, 'line', n.line, 'hook', n.hook, 'fromClient', n.from_client,
        'authorName', n.author_name, 'body', n.body, 'version', n.version, 'createdAt', n.created_at
      ) order by n.created_at)
      from public.script_notes n where n.script_id = s.id
    ), '[]'::jsonb)
  )
$$;

-- ---------- a script follows its idea ----------

create or replace function public.fill_project_id()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  from_idea uuid;
begin
  if new.project_id is null and tg_table_name = 'scripts' then
    from_idea := (to_jsonb(new)->>'concept_id')::uuid;
    if from_idea is not null then
      select c.project_id into new.project_id from public.concepts c
      where c.id = from_idea and c.workspace_id = new.workspace_id and c.client_id = new.client_id;
    end if;
  end if;
  if new.project_id is null then
    select p.id into new.project_id from public.projects p
    where p.workspace_id = new.workspace_id and p.client_id = new.client_id and p.status = 'active'
    order by p.position desc, p.created_at desc
    limit 1;
  elsif not exists (select 1 from public.projects p where p.workspace_id = new.workspace_id
                    and p.id = new.project_id and p.client_id = new.client_id) then
    raise exception 'project_not_found';
  end if;
  return new;
end
$$;

-- ---------- shoot days carry their project ----------

create or replace function public.shoot_day_to_json(d public.shoot_days, p_team boolean)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select jsonb_build_object(
    'id', d.id, 'day', d.day, 'title', d.title, 'projectId', d.project_id,
    'callTime', to_char(d.call_time, 'HH24:MI'), 'wrapTime', to_char(d.wrap_time, 'HH24:MI'),
    'place', d.place, 'address', d.address, 'mapLink', d.map_link, 'notes', d.notes, 'state', d.state,
    'privateNotes', case when p_team then d.private_notes else null end,
    'authorName', d.author_name, 'createdAt', d.created_at, 'updatedAt', d.updated_at,
    'reels', coalesce((
      select jsonb_agg(public.shoot_reel_to_json(r, s, p_team) order by r.position, r.created_at)
      from public.shoot_day_reels r join public.scripts s on s.id = r.script_id
      where r.day_id = d.id and r.removed_at is null
    ), '[]'::jsonb),
    'people', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', p.id, 'name', p.name, 'role', p.role, 'side', p.side,
        'callTime', to_char(p.call_time, 'HH24:MI'),
        'phone', case when p_team then p.phone else null end
      ) order by p.position, p.created_at)
      from public.shoot_day_people p where p.day_id = d.id and p.removed_at is null
    ), '[]'::jsonb),
    'log', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', l.id, 'body', l.body, 'fromClient', l.from_client, 'authorName', l.author_name,
        'createdAt', l.created_at
      ) order by l.created_at desc)
      from (
        select * from public.shoot_day_log x where x.day_id = d.id order by x.created_at desc limit 100
      ) l
    ), '[]'::jsonb)
  )
$$;

-- A new shoot day can name its project; an edit leaves the project as it is.
create or replace function public.save_shoot_day(p_workspace_id uuid, p_client_id text, p_day jsonb)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor jsonb := public.shoot_actor(p_workspace_id, p_client_id, 'plan');
  who text := actor->>'who';
  v_id uuid;
begin
  if p_day is null or jsonb_typeof(p_day) <> 'object' then raise exception 'invalid_shoot_day'; end if;
  begin
    if p_day->>'id' is null then
      insert into public.shoot_days(workspace_id, client_id, project_id, day, title, call_time, wrap_time, place,
        address, map_link, notes, private_notes, created_by, author_name)
      values (p_workspace_id, p_client_id, nullif(p_day->>'projectId', ''), (p_day->>'day')::date,
        trim(coalesce(p_day->>'title', '')),
        nullif(trim(coalesce(p_day->>'callTime', '')), '')::time,
        nullif(trim(coalesce(p_day->>'wrapTime', '')), '')::time,
        trim(coalesce(p_day->>'place', '')), trim(coalesce(p_day->>'address', '')),
        trim(coalesce(p_day->>'mapLink', '')), trim(coalesce(p_day->>'notes', '')),
        trim(coalesce(p_day->>'privateNotes', '')), (select auth.uid()), who)
      returning id into v_id;
    else
      update public.shoot_days set
        day = (p_day->>'day')::date, title = trim(coalesce(p_day->>'title', '')),
        call_time = nullif(trim(coalesce(p_day->>'callTime', '')), '')::time,
        wrap_time = nullif(trim(coalesce(p_day->>'wrapTime', '')), '')::time,
        place = trim(coalesce(p_day->>'place', '')), address = trim(coalesce(p_day->>'address', '')),
        map_link = trim(coalesce(p_day->>'mapLink', '')), notes = trim(coalesce(p_day->>'notes', '')),
        private_notes = trim(coalesce(p_day->>'privateNotes', '')), updated_at = now()
      where id = (p_day->>'id')::uuid and workspace_id = p_workspace_id and client_id = p_client_id
        and removed_at is null
      returning id into v_id;
      if v_id is null then raise exception 'shoot_day_not_found'; end if;
    end if;
  exception when check_violation or not_null_violation or invalid_text_representation
    or invalid_datetime_format or datetime_field_overflow then
    raise exception 'invalid_shoot_day';
  end;
  return v_id;
end
$$;

-- ==== 202611240001_trash.sql ====
-- The trash (Gecko World V1, phase 2): every delete, by anyone on either side, is kept and can be put back.
-- A trigger copies each row just before it is deleted, together with the rows deleted with it (an idea's
-- notes, a script's versions…), all under one batch. Restoring a batch puts the rows back in the order they
-- left, and re-links what the delete unlinked (the scripts of an idea, the posts of a reel).
--
-- Who restores: the founder and producers, anything; anyone, their own deletes of the last hour (Undo).
-- Emptying the trash is a separate, labelled step: nothing here destroys anything.

create table public.trash (
  id bigserial primary key,
  batch bigint not null,
  workspace_id uuid not null,
  client_id text,
  tbl text not null,
  row_id text not null default '',
  label text not null default '',
  data jsonb not null,
  -- Rows that pointed at this one and were unlinked by the delete: [{"tbl","col","ids"}].
  links jsonb not null default '[]'::jsonb,
  -- The row the person deleted (the others went with it).
  top boolean not null default false,
  deleted_by uuid,
  deleted_by_name text not null default '',
  deleted_at timestamptz not null default now(),
  restored_at timestamptz,
  restored_by_name text not null default ''
);

create index trash_workspace on public.trash(workspace_id, deleted_at desc);
create index trash_batch on public.trash(batch);
alter table public.trash enable row level security;
revoke all on public.trash from public, anon, authenticated;
revoke all on sequence public.trash_id_seq from public, anon, authenticated;

create function public.to_trash()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  d jsonb := to_jsonb(old);
  ws uuid := (d->>'workspace_id')::uuid;
  -- One batch per delete: the transaction and the moment its statement started (rows deleted with it share both).
  -- 52 bits, so the number stays exact in a browser.
  b bigint := ('x' || left(md5(pg_catalog.txid_current()::text || pg_catalog.statement_timestamp()::text), 13))::bit(52)::bigint;
  v_links jsonb := '[]'::jsonb;
  who text;
begin
  if ws is null then return old; end if;
  if tg_table_name = 'concepts' then
    select coalesce(jsonb_agg(x), '[]'::jsonb) into v_links from (
      select jsonb_build_object('tbl', 'scripts', 'col', 'concept_id', 'ids', jsonb_agg(s.id)) x
      from public.scripts s where s.concept_id = (d->>'id')::uuid having count(*) > 0
    ) l;
  elsif tg_table_name = 'cuts' then
    select coalesce(jsonb_agg(x), '[]'::jsonb) into v_links from (
      select jsonb_build_object('tbl', 'posts', 'col', 'cut_id', 'ids', jsonb_agg(p.id)) x
      from public.posts p where p.cut_id = (d->>'id')::uuid having count(*) > 0
    ) l;
  end if;
  who := coalesce(
    public.my_member_name(ws),
    (select nullif(trim(a.display_name), '') from public.client_accounts a
     where a.workspace_id = ws and a.user_id = (select auth.uid()) and a.revoked_at is null limit 1),
    '');
  insert into public.trash(batch, workspace_id, client_id, tbl, row_id, label, data, links, top,
    deleted_by, deleted_by_name)
  values (b, ws, d->>'client_id', tg_table_name, coalesce(d->>'id', ''),
    left(coalesce(nullif(d->>'title', ''), nullif(d->>'brand', ''), nullif(d->>'name', ''),
      nullif(d->>'number', ''), nullif(d->>'body', ''), tg_table_name), 160),
    d, v_links, not exists (select 1 from public.trash t where t.batch = b),
    (select auth.uid()), left(who, 120));
  return old;
end
$$;

revoke all on function public.to_trash() from public, anon, authenticated;

do $$
declare
  t text;
begin
  foreach t in array array['concepts', 'concept_notes', 'scripts', 'script_notes', 'script_versions',
    'shoot_day_reels', 'shared_items', 'board_items', 'invoices', 'production_options', 'production_notes',
    'monthly_reads', 'library_items', 'posts', 'post_numbers', 'cuts', 'cut_notes', 'cut_versions',
    'whiteboards', 'leads']
  loop
    execute format('create trigger %I before delete on public.%I for each row execute function public.to_trash()',
      t || '_to_trash', t);
  end loop;
end
$$;

-- ---------- reading the trash ----------

-- The founder and producers: everything deleted in the workspace in the last 30 days, newest first.
create function public.get_trash(p_workspace_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  if coalesce(public.member_role(p_workspace_id), '') not in ('founder', 'sales') then raise exception 'forbidden'; end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'batch', t.batch, 'kind', t.tbl, 'label', t.label, 'clientId', t.client_id,
      'brand', (select c.brand from public.clients c where c.workspace_id = t.workspace_id and c.id = t.client_id),
      'deletedBy', t.deleted_by_name, 'deletedAt', t.deleted_at,
      'withIt', (select count(*) - 1 from public.trash x where x.batch = t.batch),
      'restoredAt', t.restored_at, 'restoredBy', t.restored_by_name
    ) order by t.deleted_at desc)
    from public.trash t
    where t.workspace_id = p_workspace_id and t.top and t.deleted_at > now() - interval '30 days'
      and (t.client_id is null or public.has_client_access(t.workspace_id, t.client_id))
  ), '[]'::jsonb);
end
$$;

-- What the signed-in person just deleted, for the Undo button.
create function public.get_my_last_delete(p_workspace_id uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object('batch', t.batch, 'kind', t.tbl, 'label', t.label, 'deletedAt', t.deleted_at)
  from public.trash t
  where t.workspace_id = p_workspace_id and t.top and t.deleted_by = (select auth.uid())
    and t.restored_at is null and t.deleted_at > now() - interval '2 minutes'
  order by t.id desc
  limit 1
$$;

-- ---------- putting it back ----------

create function public.restore_trash(p_workspace_id uuid, p_batch bigint)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  r public.trash;
  l jsonb;
  done integer := 0;
  skipped integer := 0;
  who text;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  if not exists (select 1 from public.trash t where t.batch = p_batch and t.workspace_id = p_workspace_id
                 and t.restored_at is null) then
    raise exception 'trash_not_found';
  end if;
  -- Founder and producers restore anything they can see; anyone restores their own delete of the last hour.
  if not (
    (coalesce(public.member_role(p_workspace_id), '') in ('founder', 'sales')
      and not exists (select 1 from public.trash t where t.batch = p_batch and t.client_id is not null
                      and not public.has_client_access(p_workspace_id, t.client_id)))
    or not exists (select 1 from public.trash t where t.batch = p_batch
                   and (t.deleted_by is distinct from (select auth.uid()) or t.deleted_at < now() - interval '1 hour'))
  ) then
    raise exception 'forbidden';
  end if;
  who := coalesce(
    public.my_member_name(p_workspace_id),
    (select nullif(trim(a.display_name), '') from public.client_accounts a
     where a.workspace_id = p_workspace_id and a.user_id = (select auth.uid()) and a.revoked_at is null limit 1),
    '');
  for r in select * from public.trash t where t.batch = p_batch and t.workspace_id = p_workspace_id
           and t.restored_at is null order by t.id loop
    begin
      execute format('insert into public.%I select * from jsonb_populate_record(null::public.%I, $1) on conflict do nothing',
        r.tbl, r.tbl) using r.data;
      for l in select * from jsonb_array_elements(r.links) loop
        execute format('update public.%I set %I = $1 where id = any($2) and %I is null',
          l->>'tbl', l->>'col', l->>'col')
          using (r.data->>'id')::uuid, array(select jsonb_array_elements_text(l->'ids'))::uuid[];
      end loop;
      done := done + 1;
    exception when others then
      -- The item itself must come back; a note or version that can't (its author lost access) is skipped.
      if r.top then raise exception 'restore_failed'; end if;
      skipped := skipped + 1;
    end;
  end loop;
  update public.trash set restored_at = now(), restored_by_name = left(who, 120)
  where batch = p_batch and workspace_id = p_workspace_id and restored_at is null;
  return jsonb_build_object('restored', done, 'skipped', skipped);
end
$$;

revoke all on function public.get_trash(uuid), public.get_my_last_delete(uuid), public.restore_trash(uuid, bigint)
  from public, anon;
grant execute on function public.get_trash(uuid), public.get_my_last_delete(uuid), public.restore_trash(uuid, bigint)
  to authenticated;

-- ==== 202611250001_trash_empty.sql ====
-- Emptying the trash (contract step: needs the "contract-step" label). Items deleted more than 7 days ago are
-- destroyed for good. This runs whenever the founder or a producer opens the Trash page, so it needs no
-- scheduled job. The founder can also empty the trash early.

create or replace function public.get_trash(p_workspace_id uuid)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  if coalesce(public.member_role(p_workspace_id), '') not in ('founder', 'sales') then raise exception 'forbidden'; end if;
  delete from public.trash t
  where t.workspace_id = p_workspace_id and t.deleted_at < now() - interval '7 days';
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'batch', t.batch, 'kind', t.tbl, 'label', t.label, 'clientId', t.client_id,
      'brand', (select c.brand from public.clients c where c.workspace_id = t.workspace_id and c.id = t.client_id),
      'deletedBy', t.deleted_by_name, 'deletedAt', t.deleted_at,
      'withIt', (select count(*) - 1 from public.trash x where x.batch = t.batch),
      'restoredAt', t.restored_at, 'restoredBy', t.restored_by_name
    ) order by t.deleted_at desc)
    from public.trash t
    where t.workspace_id = p_workspace_id and t.top
      and (t.client_id is null or public.has_client_access(t.workspace_id, t.client_id))
  ), '[]'::jsonb);
end
$$;

-- The founder empties the trash now: everything in it is destroyed for good.
create function public.empty_trash(p_workspace_id uuid)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  n integer;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  if coalesce(public.member_role(p_workspace_id), '') <> 'founder' then raise exception 'forbidden'; end if;
  delete from public.trash t where t.workspace_id = p_workspace_id and t.top and t.restored_at is null;
  get diagnostics n = row_count;
  delete from public.trash t where t.workspace_id = p_workspace_id;
  return n;
end
$$;

revoke all on function public.empty_trash(uuid) from public, anon;
grant execute on function public.empty_trash(uuid) to authenticated;

-- ==== 202611260001_roles_and_day_links.sql ====
-- Team roles and day links (Gecko World V1, phases 2c and 1).
--
-- 1. Every team member gets a title: main editor, project manager, DOP… on top of one of the four levels the
--    rules already know (founder, producer = 'sales', editor, production = 'assistant'). The title is what
--    people read; the level is what the database checks.
-- 2. Day links: a private link to one shoot day for crew without an account (a freelance DOP, an assistant
--    for the day). They read the day, use the line reader and tick reels; nothing else, and only until two
--    days after the shoot.

-- ---------- 1. titles ----------

alter table public.workspace_members add column title text not null default '' check (length(title) <= 60);
alter table public.workspace_invites add column title text not null default '' check (length(title) <= 60);

-- A member who joins through an invite takes the invite's title.
create function public.member_title_from_invite()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if coalesce(new.title, '') = '' then
    new.title := coalesce((select i.title from public.workspace_invites i
                           where i.workspace_id = new.workspace_id and i.email = lower(new.email)), '');
  end if;
  return new;
end
$$;

revoke all on function public.member_title_from_invite() from public, anon, authenticated;
create trigger workspace_members_title before insert on public.workspace_members
  for each row execute function public.member_title_from_invite();

-- The founder invites with a title.
create function public.invite_workspace_member(p_workspace_id uuid, p_email text, p_role text, p_title text)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  raw_token text := public.invite_workspace_member(p_workspace_id, p_email, p_role);
begin
  if length(coalesce(p_title, '')) > 60 then raise exception 'invalid_invite'; end if;
  update public.workspace_invites set title = trim(coalesce(p_title, ''))
  where workspace_id = p_workspace_id and email = lower(trim(p_email));
  return raw_token;
end
$$;

-- The founder changes someone's title or level. The founder's own row never changes here.
create function public.set_member_role(p_workspace_id uuid, p_member_id text, p_role text, p_title text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  if public.member_role(p_workspace_id) is distinct from 'founder' then raise exception 'forbidden'; end if;
  if p_role is null or p_role not in ('sales', 'editor', 'assistant') or length(coalesce(p_title, '')) > 60 then
    raise exception 'invalid_role';
  end if;
  update public.workspace_members set role = p_role, title = trim(coalesce(p_title, ''))
  where workspace_id = p_workspace_id and member_id = p_member_id and role <> 'founder' and active;
  if not found then raise exception 'member_not_found'; end if;
end
$$;

-- The team list with titles, for everyone on the team.
create function public.get_members(p_workspace_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  if not public.is_workspace_member(p_workspace_id) then raise exception 'forbidden'; end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', m.member_id, 'name', m.display_name, 'role', m.role, 'title', m.title,
      'userId', case when m.user_id = (select auth.uid()) then m.user_id::text else null end
    ) order by m.display_name)
    from public.workspace_members m
    where m.workspace_id = p_workspace_id and m.active
  ), '[]'::jsonb);
end
$$;

revoke all on function public.invite_workspace_member(uuid, text, text, text),
  public.set_member_role(uuid, text, text, text), public.get_members(uuid) from public, anon;
grant execute on function public.invite_workspace_member(uuid, text, text, text),
  public.set_member_role(uuid, text, text, text), public.get_members(uuid) to authenticated;

-- ---------- 2. day links ----------

create table public.shoot_day_links (
  id uuid primary key default gen_random_uuid(),
  day_id uuid not null references public.shoot_days(id) on delete cascade,
  workspace_id uuid not null,
  client_id text not null,
  -- Who the link is for, shown on their ticks: "Ali, DOP".
  label text not null check (length(trim(label)) between 1 and 80),
  token_hash bytea not null unique check (octet_length(token_hash) = 32),
  expires_at timestamptz not null,
  revoked_at timestamptz,
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  foreign key (workspace_id, client_id) references public.clients(workspace_id, id) on delete cascade
);

create index shoot_day_links_day on public.shoot_day_links(day_id);
alter table public.shoot_day_links enable row level security;
revoke all on public.shoot_day_links from public, anon, authenticated;

-- A link for one person, valid until the end of the second day after the shoot. Founder and producers.
create function public.create_shoot_link(p_workspace_id uuid, p_client_id text, p_day_id uuid, p_label text)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  raw_token text;
  v_day date;
begin
  perform public.shoot_actor(p_workspace_id, p_client_id, 'plan');
  select d.day into v_day from public.shoot_days d
  where d.id = p_day_id and d.workspace_id = p_workspace_id and d.client_id = p_client_id and d.removed_at is null;
  if v_day is null then raise exception 'shoot_day_not_found'; end if;
  if length(trim(coalesce(p_label, ''))) not between 1 and 80 then raise exception 'invalid_link'; end if;
  raw_token := encode(extensions.gen_random_bytes(32), 'hex');
  insert into public.shoot_day_links(day_id, workspace_id, client_id, label, token_hash, expires_at, created_by)
  values (p_day_id, p_workspace_id, p_client_id, trim(p_label),
    extensions.digest(convert_to(raw_token, 'UTF8'), 'sha256'),
    -- Midnight in Tunis after the second day following the shoot.
    ((v_day + 3)::timestamp at time zone 'Africa/Tunis'), (select auth.uid()));
  return raw_token;
end
$$;

create function public.get_shoot_links(p_workspace_id uuid, p_client_id text, p_day_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform public.shoot_actor(p_workspace_id, p_client_id, 'plan');
  return coalesce((
    select jsonb_agg(jsonb_build_object('id', l.id, 'label', l.label, 'expiresAt', l.expires_at,
      'createdAt', l.created_at) order by l.created_at)
    from public.shoot_day_links l
    where l.day_id = p_day_id and l.workspace_id = p_workspace_id and l.client_id = p_client_id
      and l.revoked_at is null and l.expires_at > now()
  ), '[]'::jsonb);
end
$$;

create function public.revoke_shoot_link(p_workspace_id uuid, p_client_id text, p_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform public.shoot_actor(p_workspace_id, p_client_id, 'plan');
  update public.shoot_day_links set revoked_at = now()
  where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id and revoked_at is null;
  if not found then raise exception 'link_not_found'; end if;
end
$$;

-- The link behind a token, while it is valid.
create function public.shoot_link_for(p_token text)
returns public.shoot_day_links
language sql
stable
set search_path = ''
as $$
  select l.* from public.shoot_day_links l
  join public.shoot_days d on d.id = l.day_id and d.removed_at is null
  where p_token ~ '^[0-9a-f]{64}$'
    and l.token_hash = extensions.digest(convert_to(p_token, 'UTF8'), 'sha256')
    and l.revoked_at is null and l.expires_at > now()
$$;

revoke all on function public.shoot_link_for(text) from public, anon, authenticated;

-- What the crew sees through the link: the day with the client's rules (no private notes, no phone numbers,
-- no money), plus the lines of every script on it, since they shoot them.
create function public.get_shoot_day_by_link(p_token text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  l public.shoot_day_links := public.shoot_link_for(p_token);
  d public.shoot_days;
begin
  if l.id is null then raise exception 'link_expired'; end if;
  select * into d from public.shoot_days where id = l.day_id;
  return jsonb_build_object(
    'brand', (select c.brand from public.clients c where c.workspace_id = l.workspace_id and c.id = l.client_id),
    'who', l.label,
    'expiresAt', l.expires_at,
    'day', public.shoot_day_to_json(d, false) || jsonb_build_object('reels', coalesce((
      select jsonb_agg(public.shoot_reel_to_json(r, s, true) - 'extraProps' order by r.position, r.created_at)
      from public.shoot_day_reels r join public.scripts s on s.id = r.script_id
      where r.day_id = d.id and r.removed_at is null
    ), '[]'::jsonb))
  );
end
$$;

-- The crew ticks reels, writes notes for the edit, marks lines read: the same changes as update_shoot_reel.
create function public.update_shoot_reel_by_link(p_token text, p_id uuid, p_changes jsonb)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  l public.shoot_day_links := public.shoot_link_for(p_token);
begin
  if l.id is null then raise exception 'link_expired'; end if;
  if p_changes is null or jsonb_typeof(p_changes) <> 'object'
     or (p_changes ? 'linesDone' and jsonb_typeof(p_changes->'linesDone') <> 'array') then
    raise exception 'invalid_reel';
  end if;
  begin
    update public.shoot_day_reels r set
      status = coalesce(p_changes->>'status', r.status),
      note = case when p_changes ? 'note' then trim(coalesce(p_changes->>'note', '')) else r.note end,
      lines_done = case when p_changes ? 'linesDone'
        then array(select distinct x from jsonb_array_elements_text(p_changes->'linesDone') x order by x)
        else r.lines_done end,
      line_changes = case when p_changes ? 'lineChanges' then p_changes->'lineChanges' else r.line_changes end,
      updated_by_name = left(l.label, 120), updated_at = now()
    where r.id = p_id and r.day_id = l.day_id and r.removed_at is null;
    if not found then raise exception 'reel_not_found'; end if;
  exception when check_violation or not_null_violation or invalid_text_representation
    or invalid_parameter_value then
    raise exception 'invalid_reel';
  end;
end
$$;

revoke all on function public.create_shoot_link(uuid, text, uuid, text), public.get_shoot_links(uuid, text, uuid),
  public.revoke_shoot_link(uuid, text, uuid) from public, anon;
grant execute on function public.create_shoot_link(uuid, text, uuid, text), public.get_shoot_links(uuid, text, uuid),
  public.revoke_shoot_link(uuid, text, uuid) to authenticated;
-- The two link functions are the only ones open without an account; both check the token first.
revoke all on function public.get_shoot_day_by_link(text), public.update_shoot_reel_by_link(text, uuid, jsonb)
  from public;
grant execute on function public.get_shoot_day_by_link(text), public.update_shoot_reel_by_link(text, uuid, jsonb)
  to anon, authenticated;

-- ==== 202611270001_more_formats.sql ====
-- Writing Room, part 1: ten more short-form formats on top of the eighteen styles already allowed.
-- New: street-interview, tutorial, trend, myth-fact, day-in-life, product-only, reaction, brand-film, teaser, portrait.
alter table public.scripts drop constraint scripts_style_check;
alter table public.scripts add constraint scripts_style_check check (style in (
  'problem-fix', 'before-after', 'us-vs-them', 'demo', 'offer',
  'review', 'founder', 'reasons', 'comment-reply', 'bts',
  'pov', 'skit', 'storytime', 'unboxing', 'other',
  'talking-head', 'ugc', 'voiceover',
  'street-interview', 'tutorial', 'trend', 'myth-fact', 'day-in-life',
  'product-only', 'reaction', 'brand-film', 'teaser', 'portrait'
));

-- ==== 202611280001_tasks_presence.sql ====
-- Tasks and presence (Gecko World V1, phase 5).
--
-- Tasks: one list both sides share. Anyone adds a to-do for Gecko or for the client, with an owner and a
-- due date; either side ticks it. Gecko can keep a task private (the client never sees it), and the team
-- can keep tasks that belong to no client. A deleted task goes to the trash like everything else.
--   team with access to the client   read, add, edit, tick, remove anything on that client
--   any team member                  tasks with no client
--   client owner, approver, finance  read the shared tasks, add, tick, edit and remove the ones they added
--   client viewer                    read
--
-- Presence: who else has the same page open. Each open page pings every 20 seconds; one row per person,
-- overwritten each time, so the table never grows past the number of people.
--
-- Nobody touches these tables directly: everyone goes through the functions below.

-- ---------- tables ----------

create table public.tasks (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.workspaces(id) on delete cascade,
  client_id text,
  project_id text,
  title text not null check (length(trim(title)) between 1 and 200),
  notes text not null default '' check (length(notes) <= 2000),
  -- Whose job it is: Gecko or the client.
  side text not null default 'gecko' check (side in ('gecko', 'client')),
  assignee_name text not null default '' check (length(assignee_name) <= 120),
  due date,
  -- Team only: the client never sees it.
  private boolean not null default false,
  -- Where in the app it's about, as a path: /scripts#script-…
  link text not null default '' check (length(link) <= 300 and (link = '' or link ~ '^/[^\s]*$')),
  done_at timestamptz,
  done_by_name text not null default '' check (length(done_by_name) <= 120),
  from_client boolean not null default false,
  created_by uuid references auth.users(id) on delete set null,
  author_name text not null default '' check (length(author_name) <= 120),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  foreign key (workspace_id, client_id) references public.clients(workspace_id, id) on delete cascade,
  check (client_id is not null or (not from_client and side = 'gecko'))
);

create index tasks_client on public.tasks(workspace_id, client_id, done_at);
create index tasks_open on public.tasks(workspace_id, due) where done_at is null;

create trigger tasks_project before insert or update of project_id on public.tasks
  for each row execute function public.fill_project_id();
create trigger tasks_to_trash before delete on public.tasks
  for each row execute function public.to_trash();

create table public.presence (
  workspace_id uuid not null references public.workspaces(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  client_id text not null default '' check (length(client_id) <= 128),
  path text not null default '' check (length(path) <= 300),
  name text not null default '' check (length(name) <= 120),
  team boolean not null,
  seen_at timestamptz not null default now(),
  primary key (workspace_id, user_id)
);

alter table public.tasks enable row level security;
alter table public.presence enable row level security;
revoke all on public.tasks, public.presence from public, anon, authenticated;

-- ---------- who is asking ----------

-- p_need: 'read' or 'write'. Raises when the caller may not do it. A null client means a team-only task.
create function public.task_actor(p_workspace_id uuid, p_client_id text, p_need text)
returns jsonb
language plpgsql
stable
set search_path = ''
as $$
declare
  acc public.client_accounts;
  r text := coalesce(public.member_role(p_workspace_id), '');
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  if coalesce(current_setting('gecko.preview', true), '') = '' and r <> ''
     and (p_client_id is null or public.has_client_access(p_workspace_id, p_client_id)) then
    return jsonb_build_object('team', true, 'who', coalesce(public.my_member_name(p_workspace_id), 'Gecko'));
  end if;
  if p_client_id is null then raise exception 'forbidden'; end if;
  acc := public.my_client_account(p_workspace_id, p_client_id);
  if acc.id is null then raise exception 'forbidden'; end if;
  if p_need = 'write' and acc.role not in ('owner', 'approver', 'finance') then
    raise exception 'task_not_allowed';
  end if;
  return jsonb_build_object('team', false,
    'who', left(coalesce(nullif(trim(acc.display_name), ''), acc.email), 120));
end
$$;

-- ---------- reading ----------

create function public.task_to_json(t public.tasks, p_brand text default null)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select jsonb_build_object(
    'id', t.id, 'clientId', t.client_id, 'brand', p_brand, 'projectId', t.project_id, 'title', t.title,
    'notes', t.notes, 'side', t.side, 'assignee', t.assignee_name, 'due', t.due, 'private', t.private,
    'link', t.link, 'doneAt', t.done_at, 'doneBy', t.done_by_name, 'fromClient', t.from_client,
    'mine', t.created_by = (select auth.uid()), 'author', t.author_name,
    'createdAt', t.created_at, 'updatedAt', t.updated_at)
$$;

-- One client's tasks, for the team with access and for the client's own people (shared ones only).
-- Open first by due date, then the ones done in the last 14 days.
create function public.get_tasks(p_workspace_id uuid, p_client_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  team boolean := (public.task_actor(p_workspace_id, p_client_id, 'read')->>'team')::boolean;
begin
  return coalesce((
    select jsonb_agg(public.task_to_json(t) order by t.done_at is not null, t.due nulls last, t.created_at)
    from public.tasks t
    where t.workspace_id = p_workspace_id and t.client_id = p_client_id
      and (team or not t.private)
      and (t.done_at is null or t.done_at > now() - interval '14 days')
  ), '[]'::jsonb);
end
$$;

-- Every open task the team member can see, across clients, plus the team's own (no client).
create function public.get_team_tasks(p_workspace_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  if public.member_role(p_workspace_id) is null then raise exception 'forbidden'; end if;
  return coalesce((
    select jsonb_agg(public.task_to_json(t, c.brand) order by t.done_at is not null, t.due nulls last, t.created_at)
    from public.tasks t
    left join public.clients c on c.workspace_id = t.workspace_id and c.id = t.client_id
    where t.workspace_id = p_workspace_id
      and (t.client_id is null or public.has_client_access(p_workspace_id, t.client_id))
      and (t.done_at is null or t.done_at > now() - interval '2 days')
  ), '[]'::jsonb);
end
$$;

-- ---------- writing ----------

-- Adds a task (no id) or changes one. The client can't make a task private, and edits only what they added.
create function public.save_task(p_workspace_id uuid, p_client_id text, p_task jsonb)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  me jsonb := public.task_actor(p_workspace_id, p_client_id, 'write');
  team boolean := (me->>'team')::boolean;
  v_id uuid;
  v_due date;
begin
  if p_task is null or jsonb_typeof(p_task) <> 'object' then raise exception 'invalid_task'; end if;
  begin
    v_due := nullif(p_task->>'due', '')::date;
  exception when others then
    raise exception 'invalid_task';
  end;
  begin
    if p_task->>'id' is null then
      insert into public.tasks (workspace_id, client_id, project_id, title, notes, side, assignee_name, due,
        private, link, from_client, created_by, author_name)
      values (p_workspace_id, p_client_id, nullif(p_task->>'projectId', ''),
        trim(coalesce(p_task->>'title', '')), coalesce(p_task->>'notes', ''),
        coalesce(p_task->>'side', case when team then 'gecko' else 'client' end),
        left(trim(coalesce(p_task->>'assignee', '')), 120), v_due,
        team and coalesce((p_task->>'private')::boolean, false),
        coalesce(p_task->>'link', ''), not team, (select auth.uid()), me->>'who')
      returning id into v_id;
    else
      update public.tasks set
        title = trim(coalesce(p_task->>'title', title)),
        notes = coalesce(p_task->>'notes', notes),
        side = coalesce(p_task->>'side', side),
        assignee_name = left(trim(coalesce(p_task->>'assignee', assignee_name)), 120),
        due = case when p_task ? 'due' then v_due else due end,
        private = case when team then coalesce((p_task->>'private')::boolean, private) else private end,
        link = coalesce(p_task->>'link', link),
        updated_at = now()
      where workspace_id = p_workspace_id and client_id is not distinct from p_client_id
        and id = (p_task->>'id')::uuid
        and (team or (created_by = (select auth.uid()) and not private))
      returning id into v_id;
      if v_id is null then raise exception 'task_not_found'; end if;
    end if;
  exception when check_violation or invalid_text_representation then
    raise exception 'invalid_task';
  end;
  return v_id;
end
$$;

-- Ticks a task done, or opens it again. Either side, on anything it can see.
create function public.set_task_done(p_workspace_id uuid, p_client_id text, p_id uuid, p_done boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  me jsonb := public.task_actor(p_workspace_id, p_client_id, 'write');
begin
  update public.tasks set
    done_at = case when p_done then coalesce(done_at, now()) end,
    done_by_name = case when p_done then me->>'who' else '' end,
    updated_at = now()
  where workspace_id = p_workspace_id and client_id is not distinct from p_client_id and id = p_id
    and ((me->>'team')::boolean or not private);
  if not found then raise exception 'task_not_found'; end if;
end
$$;

-- Removes a task (it goes to the trash). The team removes any; the client only what they added.
create function public.remove_task(p_workspace_id uuid, p_client_id text, p_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  me jsonb := public.task_actor(p_workspace_id, p_client_id, 'write');
begin
  delete from public.tasks
  where workspace_id = p_workspace_id and client_id is not distinct from p_client_id and id = p_id
    and ((me->>'team')::boolean or (created_by = (select auth.uid()) and not private));
  if not found then raise exception 'task_not_found'; end if;
end
$$;

-- ---------- presence ----------

-- "I'm on this page": records the caller and returns the others seen on the same page of the same client
-- in the last 45 seconds. In View as client nothing is written and nobody is returned.
create function public.ping_presence(p_workspace_id uuid, p_client_id text, p_path text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  me jsonb;
  v_path text := left(coalesce(p_path, ''), 300);
  v_client text := coalesce(p_client_id, '');
begin
  if coalesce(current_setting('gecko.preview', true), '') <> ''
     or current_setting('transaction_read_only', true) = 'on' then
    return '[]'::jsonb;
  end if;
  me := public.task_actor(p_workspace_id, nullif(v_client, ''), 'read');
  insert into public.presence (workspace_id, user_id, client_id, path, name, team, seen_at)
  values (p_workspace_id, (select auth.uid()), v_client, v_path, left(me->>'who', 120), (me->>'team')::boolean, now())
  on conflict (workspace_id, user_id) do update set
    client_id = excluded.client_id, path = excluded.path, name = excluded.name, team = excluded.team,
    seen_at = excluded.seen_at;
  return coalesce((
    select jsonb_agg(jsonb_build_object('name', p.name, 'team', p.team) order by p.name)
    from public.presence p
    where p.workspace_id = p_workspace_id and p.client_id = v_client and p.path = v_path
      and p.user_id <> (select auth.uid()) and p.seen_at > now() - interval '45 seconds'
      -- The client only ever sees people working on their own space.
      and ((me->>'team')::boolean or p.client_id <> '')
  ), '[]'::jsonb);
end
$$;

-- ---------- View as client reads tasks too ----------

create or replace function public.team_preview(p_workspace_id uuid, p_client_id text, p_role text, p_read text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  result jsonb;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  if coalesce(public.member_role(p_workspace_id), '') not in ('founder', 'sales')
     or not public.has_client_access(p_workspace_id, p_client_id)
     or not exists (select 1 from public.clients c where c.workspace_id = p_workspace_id and c.id = p_client_id) then
    raise exception 'forbidden';
  end if;
  if p_role is null or p_role not in ('owner', 'approver', 'finance', 'viewer') then
    raise exception 'invalid_role';
  end if;
  if p_read is null or p_read not in ('portal', 'team', 'production', 'cuts', 'invoices', 'shoot', 'tasks') then
    raise exception 'invalid_read';
  end if;
  -- Nothing can be written from here to the end of this transaction.
  perform pg_catalog.set_config('transaction_read_only', 'on', true);
  perform pg_catalog.set_config('gecko.preview', p_workspace_id::text || '|' || p_client_id || '|' || p_role, true);
  result := case p_read
    when 'portal' then public.get_my_portal(p_workspace_id, p_client_id)
    when 'team' then public.get_my_team(p_workspace_id, p_client_id)
    when 'production' then public.get_my_production(p_workspace_id, p_client_id)
    when 'cuts' then public.get_my_cuts(p_workspace_id, p_client_id)
    when 'invoices' then public.get_my_invoices(p_workspace_id, p_client_id)
    when 'shoot' then public.get_shoot_days(p_workspace_id, p_client_id)
    when 'tasks' then public.get_tasks(p_workspace_id, p_client_id)
  end;
  perform pg_catalog.set_config('gecko.preview', '', true);
  return result;
end
$$;

-- ---------- grants ----------

revoke all on function public.task_actor(uuid, text, text), public.task_to_json(public.tasks, text)
  from public, anon, authenticated;
revoke all on function public.get_tasks(uuid, text), public.get_team_tasks(uuid),
  public.save_task(uuid, text, jsonb), public.set_task_done(uuid, text, uuid, boolean),
  public.remove_task(uuid, text, uuid), public.ping_presence(uuid, text, text)
  from public, anon;
grant execute on function public.get_tasks(uuid, text), public.get_team_tasks(uuid),
  public.save_task(uuid, text, jsonb), public.set_task_done(uuid, text, uuid, boolean),
  public.remove_task(uuid, text, uuid), public.ping_presence(uuid, text, text)
  to authenticated;

-- ==== 202611290001_results_hooks.sql ====
-- Numbers back to hooks (Gecko World V1, phase 8).
--
-- A post that went live can say which script it came from and which of its hooks it opened with. Then
-- the results tell the writers which hooks worked for this client, and the script editor offers them
-- first. Both sides can set it on the posts they may edit (the team on all, the client on what they added).
-- Additive only: two columns on posts, and the results read gains the scripts to pick from.

alter table public.posts add column script_id uuid references public.scripts(id) on delete set null;
alter table public.posts add column hook_index integer check (hook_index between 0 and 2);
alter table public.posts add constraint posts_hook_needs_script check (hook_index is null or script_id is not null);

create or replace function public.post_to_json(p public.posts, p_money boolean)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select jsonb_build_object(
    'id', p.id, 'cutId', p.cut_id, 'title', p.title, 'platform', p.platform, 'paid', p.paid, 'link', p.link,
    'liveOn', p.live_on, 'press', p.press, 'fromClient', p.from_client, 'authorName', p.author_name,
    'scriptId', p.script_id, 'hookIndex', p.hook_index,
    'createdAt', p.created_at, 'updatedAt', p.updated_at,
    'numbers', coalesce((
      select jsonb_agg(jsonb_build_object(
        'day', n.day,
        'metrics', case when p_money then n.metrics else n.metrics - 'spend' - 'revenue' end,
        'shots', to_jsonb(n.shots), 'note', n.note, 'enteredBy', n.entered_by, 'enteredAt', n.entered_at,
        'updatedAt', n.updated_at
      ) order by n.day)
      from public.post_numbers n where n.post_id = p.id
    ), '[]'::jsonb)
  )
$$;

create or replace function public.get_results(p_workspace_id uuid, p_client_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  actor jsonb := public.results_actor(p_workspace_id, p_client_id, false);
  team boolean := (actor->>'team')::boolean;
  money boolean := team or actor->>'role' in ('owner', 'finance');
begin
  return jsonb_build_object(
    'team', team,
    'seesMoney', money,
    'canAdd', team or actor->>'role' <> 'viewer',
    'posts', coalesce((
      select jsonb_agg(public.post_to_json(p, money) order by p.live_on desc, p.created_at desc)
      from public.posts p where p.workspace_id = p_workspace_id and p.client_id = p_client_id
    ), '[]'::jsonb),
    'reads', coalesce((
      select jsonb_agg(public.monthly_read_to_json(r) order by r.month desc)
      from public.monthly_reads r
      where r.workspace_id = p_workspace_id and r.client_id = p_client_id and (team or r.status = 'published')
    ), '[]'::jsonb),
    -- Cuts the client approved, to pick from when adding a post.
    'cuts', coalesce((
      select jsonb_agg(jsonb_build_object('id', c.id, 'title', c.title) order by c.position, c.created_at)
      from public.cuts c
      where c.workspace_id = p_workspace_id and c.client_id = p_client_id and c.status = 'approved'
    ), '[]'::jsonb),
    -- Scripts a post can come from, with their hooks. The client never sees the team's drafts.
    'scripts', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', s.id, 'title', s.title, 'style', s.style, 'hook', s.hook,
        'hooks', coalesce((
          select jsonb_agg(coalesce(nullif(trim(h->>'hear'), ''), nullif(trim(h->>'text'), ''), trim(coalesce(h->>'see', ''))) order by i)
          from jsonb_array_elements(s.hooks) with ordinality as x(h, i)
        ), '[]'::jsonb)
      ) order by s.updated_at desc)
      from public.scripts s
      where s.workspace_id = p_workspace_id and s.client_id = p_client_id
        and (team or s.status <> 'draft' or s.written_by = 'client')
    ), '[]'::jsonb)
  );
end
$$;

-- Which script and hook a post opened with. Null script clears both.
create function public.set_post_script(
  p_workspace_id uuid, p_client_id text, p_post_id uuid, p_script_id uuid, p_hook integer
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor jsonb := public.results_actor(p_workspace_id, p_client_id, true);
  team boolean := (actor->>'team')::boolean;
  n integer;
begin
  if p_script_id is not null then
    select jsonb_array_length(s.hooks) into n from public.scripts s
    where s.id = p_script_id and s.workspace_id = p_workspace_id and s.client_id = p_client_id
      and (team or s.status <> 'draft' or s.written_by = 'client');
    if n is null then raise exception 'script_not_found'; end if;
    if p_hook is not null and (p_hook < 0 or p_hook >= n) then raise exception 'invalid_post'; end if;
  end if;
  update public.posts set
    script_id = p_script_id,
    hook_index = case when p_script_id is null then null else p_hook end,
    updated_at = now()
  where id = p_post_id and workspace_id = p_workspace_id and client_id = p_client_id and (team or from_client);
  if not found then raise exception 'post_not_found'; end if;
end
$$;

revoke all on function public.set_post_script(uuid, text, uuid, uuid, integer) from public, anon;
grant execute on function public.set_post_script(uuid, text, uuid, uuid, integer) to authenticated;

-- ==== 202611300001_proposals_history.sql ====
-- Proposals and history (Gecko World V1, phases 6 and 5).
--
-- Proposals: from a lead, the team writes a proposal (the plan, the price, what's included, the timeline)
-- and sends a link. The brand opens it without an account, and accepts it with their name; the lead moves
-- to Accepted and its log says so. Links are long random tokens, kept only as a hash (like crew day links),
-- and stop working after their date. Only the founder and sales see and write proposals.
--
-- History: one feed per client of who did what (ideas and scripts added and approved, cuts approved and
-- delivered, posts that went live, tasks done, monthly reads published, things removed). Read from the
-- tables that already exist, so nothing new is stored. The client sees their side of it: no team drafts,
-- no private tasks, no trash.

-- ---------- proposals ----------

create table public.proposals (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null,
  lead_id text not null,
  -- What the brand reads: {lang, intro, goals[], plan, price, reels, included[], timeline[], terms}.
  content jsonb not null default '{}'::jsonb
    check (jsonb_typeof(content) = 'object' and length(content::text) <= 20000),
  token_hash bytea unique check (octet_length(token_hash) = 32),
  expires_at timestamptz,
  sent_at timestamptz,
  viewed_at timestamptz,
  views integer not null default 0 check (views >= 0),
  accepted_at timestamptz,
  accepted_name text check (length(accepted_name) <= 120),
  created_by uuid references auth.users(id) on delete set null,
  author_name text not null default '' check (length(author_name) <= 120),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  foreign key (workspace_id, lead_id) references public.leads(workspace_id, id) on delete cascade,
  check ((accepted_at is null) = (accepted_name is null))
);

create index proposals_lead on public.proposals(workspace_id, lead_id, created_at desc);

create trigger proposals_to_trash before delete on public.proposals
  for each row execute function public.to_trash();

alter table public.proposals enable row level security;
revoke all on public.proposals from public, anon, authenticated;

create function public.proposal_seller(p_workspace_id uuid)
returns text
language plpgsql
stable
set search_path = ''
as $$
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  if coalesce(public.member_role(p_workspace_id), '') not in ('founder', 'sales') then
    raise exception 'forbidden';
  end if;
  return coalesce(public.my_member_name(p_workspace_id), 'Gecko');
end
$$;

create function public.proposal_to_json(p public.proposals)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select jsonb_build_object(
    'id', p.id, 'leadId', p.lead_id, 'content', p.content, 'hasLink', p.token_hash is not null,
    'expiresAt', p.expires_at, 'sentAt', p.sent_at, 'viewedAt', p.viewed_at, 'views', p.views,
    'acceptedAt', p.accepted_at, 'acceptedName', p.accepted_name, 'author', p.author_name,
    'createdAt', p.created_at, 'updatedAt', p.updated_at)
$$;

create function public.get_lead_proposals(p_workspace_id uuid, p_lead_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform public.proposal_seller(p_workspace_id);
  return coalesce((
    select jsonb_agg(public.proposal_to_json(p) order by p.created_at desc)
    from public.proposals p where p.workspace_id = p_workspace_id and p.lead_id = p_lead_id
  ), '[]'::jsonb);
end
$$;

-- A new proposal (no id) or changes to one. An accepted proposal no longer changes.
create function public.save_proposal(p_workspace_id uuid, p_lead_id text, p_id uuid, p_content jsonb)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  who text := public.proposal_seller(p_workspace_id);
  v_id uuid;
begin
  if not exists (select 1 from public.leads l where l.workspace_id = p_workspace_id and l.id = p_lead_id) then
    raise exception 'lead_not_found';
  end if;
  begin
    if p_id is null then
      insert into public.proposals(workspace_id, lead_id, content, created_by, author_name)
      values (p_workspace_id, p_lead_id, coalesce(p_content, '{}'::jsonb), (select auth.uid()), who)
      returning id into v_id;
    else
      update public.proposals set content = coalesce(p_content, '{}'::jsonb), updated_at = now()
      where id = p_id and workspace_id = p_workspace_id and lead_id = p_lead_id and accepted_at is null
      returning id into v_id;
      if v_id is null then raise exception 'proposal_not_found'; end if;
    end if;
  exception when check_violation then
    raise exception 'invalid_proposal';
  end;
  return v_id;
end
$$;

-- A new link for the brand (an old one stops working). Returns the token once; only its hash is kept.
-- The lead moves to Proposal sent if it was earlier in the pipeline.
create function public.create_proposal_link(p_workspace_id uuid, p_id uuid, p_days integer default 30)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  who text := public.proposal_seller(p_workspace_id);
  raw_token text := encode(extensions.gen_random_bytes(32), 'hex');
  p public.proposals;
begin
  if p_days is null or p_days not between 1 and 90 then raise exception 'invalid_proposal'; end if;
  update public.proposals set
    token_hash = extensions.digest(convert_to(raw_token, 'UTF8'), 'sha256'),
    expires_at = now() + make_interval(days => p_days),
    sent_at = coalesce(sent_at, now()),
    updated_at = now()
  where id = p_id and workspace_id = p_workspace_id and accepted_at is null
  returning * into p;
  if p.id is null then raise exception 'proposal_not_found'; end if;
  update public.leads set
    stage = 'proposal_sent',
    log = log || jsonb_build_array(jsonb_build_object('at', now(), 'who', who, 'moment', 'proposal', 'channel', 'link', 'text', 'Proposal sent')),
    updated_at = now()
  where workspace_id = p_workspace_id and id = p.lead_id
    and stage in ('prospect', 'contacted', 'conversation', 'meeting_booked', 'qualified', 'nurture');
  return raw_token;
end
$$;

-- Removes a proposal (into the trash).
create function public.remove_proposal(p_workspace_id uuid, p_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform public.proposal_seller(p_workspace_id);
  delete from public.proposals where id = p_id and workspace_id = p_workspace_id;
  if not found then raise exception 'proposal_not_found'; end if;
end
$$;

-- The proposal a link opens, if the link is still good.
create function public.proposal_for(p_token text)
returns public.proposals
language sql
stable
set search_path = ''
as $$
  select p.* from public.proposals p
  where length(coalesce(p_token, '')) = 64
    and p.token_hash = extensions.digest(convert_to(p_token, 'UTF8'), 'sha256')
    and p.expires_at > now()
$$;

-- For the brand, without an account. Counts the visit.
create function public.get_proposal_by_link(p_token text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  p public.proposals := public.proposal_for(p_token);
begin
  if p.id is null then raise exception 'link_expired'; end if;
  if current_setting('transaction_read_only', true) <> 'on' and p.accepted_at is null then
    update public.proposals set views = views + 1, viewed_at = coalesce(viewed_at, now()) where id = p.id;
  end if;
  return jsonb_build_object(
    'brand', (select l.brand from public.leads l where l.workspace_id = p.workspace_id and l.id = p.lead_id),
    'from', p.author_name,
    'content', p.content,
    'expiresAt', p.expires_at,
    'acceptedAt', p.accepted_at,
    'acceptedName', p.accepted_name);
end
$$;

-- The brand says yes. The lead moves to Accepted and its log says who accepted.
create function public.accept_proposal_by_link(p_token text, p_name text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  p public.proposals := public.proposal_for(p_token);
  v_name text := left(trim(coalesce(p_name, '')), 120);
begin
  if p.id is null then raise exception 'link_expired'; end if;
  if length(v_name) < 2 then raise exception 'name_required'; end if;
  if p.accepted_at is not null then return; end if;
  update public.proposals set accepted_at = now(), accepted_name = v_name, updated_at = now() where id = p.id;
  update public.leads set
    stage = case when stage in ('signed', 'won') then stage else 'accepted' end,
    log = log || jsonb_build_array(jsonb_build_object('at', now(), 'who', v_name, 'text', 'Accepted the proposal')),
    updated_at = now()
  where workspace_id = p.workspace_id and id = p.lead_id;
end
$$;

-- ---------- history ----------

create function public.get_client_history(p_workspace_id uuid, p_client_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  team boolean := (public.task_actor(p_workspace_id, p_client_id, 'read')->>'team')::boolean;
  since timestamptz := now() - interval '120 days';
begin
  return coalesce((
    select jsonb_agg(to_jsonb(h) order by h.at desc)
    from (
      select * from (
        select c.created_at as at, c.author_name as who, c.from_client as client, 'idea_added' as kind,
               c.title, '/concepts#idea-' || c.id as link
        from public.concepts c
        where c.workspace_id = p_workspace_id and c.client_id = p_client_id and c.created_at > since
          and (team or c.status <> 'draft' or c.from_client)
        union all
        select c.approved_at, c.approved_by, null, 'idea_approved', c.title, '/concepts#idea-' || c.id
        from public.concepts c
        where c.workspace_id = p_workspace_id and c.client_id = p_client_id and c.approved_at > since
        union all
        select s.created_at, s.author_name, s.written_by = 'client', 'script_added', s.title, '/scripts#script-' || s.id
        from public.scripts s
        where s.workspace_id = p_workspace_id and s.client_id = p_client_id and s.created_at > since
          and (team or s.status <> 'draft' or s.written_by = 'client')
        union all
        select s.approved_at, s.approved_by, null, 'script_approved', s.title, '/scripts#script-' || s.id
        from public.scripts s
        where s.workspace_id = p_workspace_id and s.client_id = p_client_id and s.approved_at > since
        union all
        select c.approved_at, c.approved_by, null, 'cut_approved', c.title, '/cuts'
        from public.cuts c
        where c.workspace_id = p_workspace_id and c.client_id = p_client_id and c.approved_at > since
        union all
        select c.delivered_at, 'Gecko', false, 'cut_delivered', c.title, '/cuts'
        from public.cuts c
        where c.workspace_id = p_workspace_id and c.client_id = p_client_id and c.delivered_at > since
        union all
        select p.created_at, p.author_name, p.from_client, 'post_live', p.title, '/results/' || p.id
        from public.posts p
        where p.workspace_id = p_workspace_id and p.client_id = p_client_id and p.created_at > since
        union all
        select t.done_at, t.done_by_name, null, 'task_done', t.title, '/tasks'
        from public.tasks t
        where t.workspace_id = p_workspace_id and t.client_id = p_client_id and t.done_at > since
          and (team or not t.private)
        union all
        select r.published_at, r.author_name, false, 'read_published', to_char(r.month, 'YYYY-MM'), '/results'
        from public.monthly_reads r
        where r.workspace_id = p_workspace_id and r.client_id = p_client_id and r.published_at > since
        union all
        select x.deleted_at, x.deleted_by_name, null, 'removed', x.label, '/trash'
        from public.trash x
        where team and x.workspace_id = p_workspace_id and x.client_id = p_client_id and x.top
          and x.deleted_at > since
      ) all_events
      where at is not null
      order by at desc
      limit 150
    ) h
  ), '[]'::jsonb);
end
$$;

-- ---------- View as client reads the history too ----------

create or replace function public.team_preview(p_workspace_id uuid, p_client_id text, p_role text, p_read text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  result jsonb;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  if coalesce(public.member_role(p_workspace_id), '') not in ('founder', 'sales')
     or not public.has_client_access(p_workspace_id, p_client_id)
     or not exists (select 1 from public.clients c where c.workspace_id = p_workspace_id and c.id = p_client_id) then
    raise exception 'forbidden';
  end if;
  if p_role is null or p_role not in ('owner', 'approver', 'finance', 'viewer') then
    raise exception 'invalid_role';
  end if;
  if p_read is null or p_read not in ('portal', 'team', 'production', 'cuts', 'invoices', 'shoot', 'tasks', 'history') then
    raise exception 'invalid_read';
  end if;
  -- Nothing can be written from here to the end of this transaction.
  perform pg_catalog.set_config('transaction_read_only', 'on', true);
  perform pg_catalog.set_config('gecko.preview', p_workspace_id::text || '|' || p_client_id || '|' || p_role, true);
  result := case p_read
    when 'portal' then public.get_my_portal(p_workspace_id, p_client_id)
    when 'team' then public.get_my_team(p_workspace_id, p_client_id)
    when 'production' then public.get_my_production(p_workspace_id, p_client_id)
    when 'cuts' then public.get_my_cuts(p_workspace_id, p_client_id)
    when 'invoices' then public.get_my_invoices(p_workspace_id, p_client_id)
    when 'shoot' then public.get_shoot_days(p_workspace_id, p_client_id)
    when 'tasks' then public.get_tasks(p_workspace_id, p_client_id)
    when 'history' then public.get_client_history(p_workspace_id, p_client_id)
  end;
  perform pg_catalog.set_config('gecko.preview', '', true);
  return result;
end
$$;

-- ---------- grants ----------

revoke all on function public.proposal_seller(uuid), public.proposal_to_json(public.proposals),
  public.proposal_for(text) from public, anon, authenticated;
revoke all on function public.get_lead_proposals(uuid, text), public.save_proposal(uuid, text, uuid, jsonb),
  public.create_proposal_link(uuid, uuid, integer), public.remove_proposal(uuid, uuid),
  public.get_client_history(uuid, text) from public, anon;
grant execute on function public.get_lead_proposals(uuid, text), public.save_proposal(uuid, text, uuid, jsonb),
  public.create_proposal_link(uuid, uuid, integer), public.remove_proposal(uuid, uuid),
  public.get_client_history(uuid, text) to authenticated;
revoke all on function public.get_proposal_by_link(text), public.accept_proposal_by_link(text, text) from public;
grant execute on function public.get_proposal_by_link(text), public.accept_proposal_by_link(text, text)
  to anon, authenticated;

-- ==== 202612010001_cta_and_script_idea.sql ====
-- Writing fixes (10 Nov 2026).
--
-- 1. The call to action can say what we see and what's on screen, not only what we hear. It's stored in
--    the same `cta` text: plain words as before, or a small JSON object {"see", "hear", "text"} when there's
--    more than words. Room for it: 1,500 characters instead of 300. Every existing call to action stays as is.
-- 2. The client can start their script from an approved idea, like the team: client_set_script_idea links
--    a script they can edit to one of their ideas (or unlinks it).

do $$
declare
  c text;
begin
  for c in
    select conname from pg_constraint
    where conrelid = 'public.scripts'::regclass and contype = 'c' and pg_get_constraintdef(oid) like '%length(cta)%'
  loop
    execute format('alter table public.scripts drop constraint %I', c);
  end loop;
end
$$;
alter table public.scripts add constraint scripts_cta_length check (length(cta) <= 1500);

create function public.client_set_script_idea(
  p_workspace_id uuid, p_client_id text, p_script_id uuid, p_concept_id uuid
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  acc public.client_accounts;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  acc := public.my_client_account(p_workspace_id, p_client_id);
  if acc.id is null then raise exception 'forbidden'; end if;
  if acc.role not in ('owner', 'approver') then raise exception 'writer_only'; end if;
  if p_concept_id is not null and not exists (
    select 1 from public.concepts c
    where c.id = p_concept_id and c.workspace_id = p_workspace_id and c.client_id = p_client_id
      and c.status = 'approved'
  ) then
    raise exception 'concept_not_found';
  end if;
  update public.scripts set concept_id = p_concept_id
  where id = p_script_id and workspace_id = p_workspace_id and client_id = p_client_id
    and (written_by = 'client' or status in ('review', 'changes'));
  if not found then raise exception 'script_locked'; end if;
end
$$;

revoke all on function public.client_set_script_idea(uuid, text, uuid, uuid) from public, anon;
grant execute on function public.client_set_script_idea(uuid, text, uuid, uuid) to authenticated;

-- ==== 202612020001_client_idea_details.sql ====
-- The client's own ideas get the same parts as the team's: a hook line and a format (reel, carousel,
-- static, other). Set on an idea the client added, while it's still theirs (status idea).

create function public.client_set_idea_details(
  p_workspace_id uuid, p_client_id text, p_id uuid, p_hook text, p_format text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  acc public.client_accounts;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  acc := public.my_client_account(p_workspace_id, p_client_id);
  if acc.id is null then raise exception 'forbidden'; end if;
  if coalesce(length(p_hook), 0) > 200 or coalesce(p_format, 'reel') not in ('reel', 'carousel', 'static', 'other') then
    raise exception 'invalid_idea';
  end if;
  update public.concepts set hook = trim(coalesce(p_hook, '')), format = coalesce(p_format, format)
  where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id
    and from_client and status = 'idea' and created_by = (select auth.uid());
  if not found then raise exception 'invalid_idea'; end if;
end
$$;

revoke all on function public.client_set_idea_details(uuid, text, uuid, text, text) from public, anon;
grant execute on function public.client_set_idea_details(uuid, text, uuid, text, text) to authenticated;

-- ==== 202612030001_remove_client.sql ====
-- Deleting a client. The founder can take a client off the books: the client disappears from every team
-- page, its portal closes for the client's own accounts, and nobody on the team can open its ideas, scripts,
-- videos or invoices any more. Nothing is destroyed: the rows stay where they are and the client is listed on
-- the Trash page under "Deleted clients", where one click brings everything back exactly as it was.
-- (Destroying a client for good is a separate decision, so it isn't offered here.)

alter table public.clients
  add column removed_at timestamptz,
  add column removed_by_name text not null default '';

create function public.client_removed(p_workspace_id uuid, p_client_id text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.clients c
    where c.workspace_id = p_workspace_id and c.id = p_client_id and c.removed_at is not null
  )
$$;

-- Every team read of a client goes through this check (the clients table itself, ideas, scripts, videos,
-- invoices, the portal pages), so a deleted client is closed to every role in one place.
create or replace function public.has_client_access(p_workspace_id uuid, p_client_id text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select not exists (
    select 1 from public.clients rc
    where rc.workspace_id = p_workspace_id and rc.id = p_client_id and rc.removed_at is not null
  ) and case
    when public.member_role(p_workspace_id) in ('founder', 'sales') then true
    when public.member_role(p_workspace_id) in ('editor', 'assistant') then
      exists (
        select 1 from public.client_assignments ca
        join public.workspace_members wm
          on wm.workspace_id = ca.workspace_id and wm.member_id = ca.member_id
        where ca.workspace_id = p_workspace_id
          and ca.client_id = p_client_id
          and wm.user_id = (select auth.uid())
          and wm.active
      ) or exists (
        select 1 from public.project_assignments pa
        join public.projects p
          on p.workspace_id = pa.workspace_id and p.id = pa.project_id
        join public.workspace_members wm
          on wm.workspace_id = pa.workspace_id and wm.member_id = pa.member_id
        where pa.workspace_id = p_workspace_id and p.client_id = p_client_id
          and wm.user_id = (select auth.uid()) and wm.active
      )
    else false
  end
$$;

-- The client's own people lose their portal too, and so does the team's "view as client" preview.
create or replace function public.my_client_account(p_workspace_id uuid, p_client_id text)
returns public.client_accounts
language sql
stable
security definer
set search_path = ''
as $$
  select a.* from public.client_accounts a
  where not public.client_removed(p_workspace_id, p_client_id)
    and a.workspace_id = p_workspace_id and a.client_id = p_client_id
    and a.user_id = (select auth.uid()) and a.accepted_at is not null and a.revoked_at is null
    and coalesce(current_setting('gecko.preview', true), '') = ''
  union all
  select (jsonb_populate_record(null::public.client_accounts, jsonb_build_object(
    'id', '00000000-0000-4000-8000-0000000000aa',
    'workspace_id', p_workspace_id,
    'client_id', p_client_id,
    'email', 'preview@gecko.invalid',
    'display_name', 'Preview',
    'role', split_part(current_setting('gecko.preview', true), '|', 3),
    'accepted_at', now(),
    'invited_by', (select auth.uid()),
    'created_at', now()
  ))).*
  where not public.client_removed(p_workspace_id, p_client_id)
    and coalesce(current_setting('gecko.preview', true), '') <> ''
    and current_setting('gecko.preview', true)
      = p_workspace_id::text || '|' || p_client_id || '|' || split_part(current_setting('gecko.preview', true), '|', 3)
  limit 1
$$;

create or replace function public.get_my_client_portals()
returns table (workspace_id uuid, client_id text, brand text)
language sql
stable
security definer
set search_path = ''
as $$
  select a.workspace_id, a.client_id, c.brand
  from public.client_accounts a
  join public.clients c on c.workspace_id = a.workspace_id and c.id = a.client_id
  where a.user_id = (select auth.uid()) and a.accepted_at is not null and a.revoked_at is null
    and c.removed_at is null
  order by c.brand
$$;

-- Founder only. Asks for the brand name back, so a client can't be deleted by a stray click.
create function public.remove_client(p_workspace_id uuid, p_client_id text, p_confirm_brand text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  c public.clients;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  if coalesce(public.member_role(p_workspace_id), '') <> 'founder' then raise exception 'forbidden'; end if;
  select * into c from public.clients
  where workspace_id = p_workspace_id and id = p_client_id and removed_at is null
  for update;
  if c.id is null then raise exception 'client_not_found'; end if;
  if lower(trim(coalesce(p_confirm_brand, ''))) <> lower(trim(c.brand)) then
    raise exception 'brand_mismatch';
  end if;
  update public.clients
  set removed_at = now(), removed_by_name = coalesce(public.my_member_name(p_workspace_id), ''),
      updated_at = now()
  where workspace_id = p_workspace_id and id = p_client_id;
end
$$;

create function public.restore_client(p_workspace_id uuid, p_client_id text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  if coalesce(public.member_role(p_workspace_id), '') <> 'founder' then raise exception 'forbidden'; end if;
  update public.clients set removed_at = null, removed_by_name = '', updated_at = now()
  where workspace_id = p_workspace_id and id = p_client_id and removed_at is not null;
  if not found then raise exception 'client_not_found'; end if;
end
$$;

create function public.get_removed_clients(p_workspace_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  if coalesce(public.member_role(p_workspace_id), '') <> 'founder' then return '[]'::jsonb; end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', c.id, 'brand', c.brand, 'removedAt', c.removed_at, 'removedBy', c.removed_by_name
    ) order by c.removed_at desc)
    from public.clients c
    where c.workspace_id = p_workspace_id and c.removed_at is not null
  ), '[]'::jsonb);
end
$$;

revoke all on function public.client_removed(uuid, text),
  public.remove_client(uuid, text, text), public.restore_client(uuid, text),
  public.get_removed_clients(uuid) from public, anon;
grant execute on function public.client_removed(uuid, text),
  public.remove_client(uuid, text, text), public.restore_client(uuid, text),
  public.get_removed_clients(uuid) to authenticated;

-- ==== 202612040001_studio_roster.sql ====
-- The studio's own lists of talent and locations (Heni, 21 Nov 2026: "talents view, location view"). One list per
-- workspace, kept by the team, never seen by clients: who we work with, how to reach them, what they cost, what they
-- look like. From a card the team proposes the person or place to a client, which copies it into that client's
-- production options (where the client approves it against their budget, as before).
-- Additive only. Deletes go to the trash like everything else; "hidden" takes an entry out of the lists without
-- deleting it.

create table public.studio_roster (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.workspaces(id) on delete cascade,
  kind text not null check (kind in ('talent', 'location')),
  name text not null check (length(trim(name)) between 1 and 120),
  -- Talent: actor, model, creator, voice, extra. Location: studio, home, shop, outdoor, office.
  role text not null default '' check (length(role) <= 80),
  city text not null default '' check (length(city) <= 80),
  phone text not null default '' check (length(phone) <= 60),
  instagram text not null default '' check (length(instagram) <= 160),
  link text not null default '' check (length(link) <= 1000 and (link = '' or link ~* '^https?://\S+$')),
  photo_url text not null default '' check (length(photo_url) <= 1000 and (photo_url = '' or photo_url ~* '^https?://\S+$')),
  rate numeric(10, 2) check (rate is null or (rate >= 0 and rate <= 10000000)),
  rate_note text not null default '' check (length(rate_note) <= 160),
  tags text[] not null default '{}' check (cardinality(tags) <= 12),
  notes text not null default '' check (length(notes) <= 4000),
  rating smallint check (rating is null or rating between 1 and 5),
  hidden boolean not null default false,
  created_by uuid references auth.users(id) on delete set null,
  author_name text not null default '' check (length(author_name) <= 120),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index studio_roster_workspace_kind on public.studio_roster(workspace_id, kind);

create trigger studio_roster_touch before update on public.studio_roster
  for each row execute function public.touch_updated_at();

create trigger studio_roster_to_trash before delete on public.studio_roster
  for each row execute function public.to_trash();

alter table public.studio_roster enable row level security;
revoke all on public.studio_roster from public, anon, authenticated;
grant select, insert, update, delete on public.studio_roster to authenticated;

-- Everyone on the team reads and adds; the founder and producers delete. Clients never see it.
create policy studio_roster_read on public.studio_roster for select to authenticated
  using (public.member_role(workspace_id) is not null);
create policy studio_roster_insert on public.studio_roster for insert to authenticated
  with check (public.member_role(workspace_id) is not null);
create policy studio_roster_update on public.studio_roster for update to authenticated
  using (public.member_role(workspace_id) is not null)
  with check (public.member_role(workspace_id) is not null);
create policy studio_roster_delete on public.studio_roster for delete to authenticated
  using (coalesce(public.member_role(workspace_id), '') in ('founder', 'sales'));

-- ==== 202612050001_talent_approval_and_sets.sql ====
-- Talent needs two yeses, and each campaign has its own set list (Heni, 23 Nov 2026: "make the talents to be
-- approved from heni and the brand owner", "a talent or more for the script or the idea", "add sets to the
-- campaign, so each video has the option to choose a set from the set list. The list is not location, it's a set
-- list").
--
-- 1. Talent: the founder approves it on Gecko's side (new columns), and on the client's side only the brand
--    owner may approve it (before: any approver). A talent is ready to shoot once both said yes.
-- 2. project_sets: the sets of one campaign (project), in order. Team only. Each script (one video) picks one of
--    them in its shoot plan. Older scripts that picked an approved location keep it.
-- 3. Ideas (concepts) can name the talent they're written for, like scripts already do.
-- 4. Shoot days show names for talent and set instead of ids.
-- Additive only.

-- ---------- 1. talent: the founder's yes ----------

alter table public.production_options
  add column studio_approved_by text check (length(studio_approved_by) <= 120),
  add column studio_approved_at timestamptz;

-- The founder says yes (or takes it back) for Gecko. Talent only.
create function public.set_talent_studio_approval(p_workspace_id uuid, p_client_id text, p_id uuid, p_ok boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  who text;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  if public.member_role(p_workspace_id) is distinct from 'founder' then raise exception 'founder_only'; end if;
  select left(coalesce(nullif(trim(m.display_name), ''), m.email, 'Gecko'), 120) into who
  from public.workspace_members m
  where m.workspace_id = p_workspace_id and m.user_id = (select auth.uid());
  update public.production_options
  set studio_approved_by = case when p_ok then coalesce(who, 'Gecko') else null end,
      studio_approved_at = case when p_ok then now() else null end,
      updated_at = now()
  where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id and kind = 'talent';
  if not found then raise exception 'option_not_found'; end if;
end
$$;

-- Both yeses for one client's talent, for the team and for the client's own people.
create function public.get_talent_approvals(p_workspace_id uuid, p_client_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  if not ((public.member_role(p_workspace_id) is not null and public.has_client_access(p_workspace_id, p_client_id))
          or (public.my_client_account(p_workspace_id, p_client_id)).id is not null) then
    raise exception 'forbidden';
  end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', o.id,
      'studioBy', o.studio_approved_by,
      'studioAt', o.studio_approved_at,
      'brandBy', case when o.status in ('approved', 'booked', 'shot', 'paid', 'invoiced') then o.decided_by end,
      'brandAt', case when o.status in ('approved', 'booked', 'shot', 'paid', 'invoiced') then o.decided_at end
    ))
    from public.production_options o
    where o.workspace_id = p_workspace_id and o.client_id = p_client_id and o.kind = 'talent'
  ), '[]'::jsonb);
end
$$;

revoke all on function public.set_talent_studio_approval(uuid, text, uuid, boolean) from public, anon;
revoke all on function public.get_talent_approvals(uuid, text) from public, anon;
grant execute on function public.set_talent_studio_approval(uuid, text, uuid, boolean) to authenticated;
grant execute on function public.get_talent_approvals(uuid, text) to authenticated;

-- ---------- 1b. the client's side: only the brand owner approves talent ----------

create or replace function public.client_decide_option(
  p_workspace_id uuid, p_client_id text, p_id uuid, p_decision text, p_body text, p_over boolean default false
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  acc public.client_accounts;
  o public.production_options%rowtype;
  v_cap numeric;
  v_over boolean := false;
  who text;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  acc := public.my_client_account(p_workspace_id, p_client_id);
  if acc.id is null then raise exception 'forbidden'; end if;
  if acc.role = 'viewer' then raise exception 'spend_approver_only'; end if;
  if p_decision not in ('approve', 'pass') or length(coalesce(p_body, '')) > 2000 then raise exception 'invalid_note'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('gecko.budget.' || p_client_id, 0));
  select * into o from public.production_options
  where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id for update;
  if not found then raise exception 'option_not_found'; end if;
  who := left(coalesce(nullif(trim(acc.display_name), ''), acc.email), 120);
  if p_decision = 'approve' then
    if o.status not in ('proposed', 'passed') then raise exception 'not_waiting'; end if;
    select b.cap into v_cap from public.production_budgets b
    where b.workspace_id = p_workspace_id and b.client_id = p_client_id;
    v_over := o.bought_by = 'gecko' and v_cap is not null
      and public.production_committed(p_workspace_id, p_client_id, o.id) + o.cost > v_cap;
    if v_over and not coalesce(p_over, false) then raise exception 'over_budget'; end if;
    if v_over and acc.role not in ('owner', 'finance') then raise exception 'over_budget_owner'; end if;
    -- Who plays in the brand's ads is the brand owner's call (checked after the budget rules, which apply to all).
    if o.kind = 'talent' and acc.role <> 'owner' then raise exception 'talent_owner_only'; end if;
    update public.production_options set status = 'approved', over_budget = v_over, decided_by = who,
      decided_at = now(), updated_at = now() where id = o.id;
  else
    if o.status not in ('proposed', 'approved') then raise exception 'not_waiting'; end if;
    update public.production_options set status = 'passed', over_budget = false, decided_by = who,
      decided_at = now(), updated_at = now() where id = o.id;
  end if;
  insert into public.production_notes(option_id, workspace_id, client_id, kind, body, cost, from_client, author_user, author_name)
  values (o.id, p_workspace_id, p_client_id, p_decision, trim(coalesce(p_body, '')), o.cost, true, (select auth.uid()), who);
  return public.get_my_production(p_workspace_id, p_client_id);
end
$$;

-- ---------- 2. the set list of a campaign ----------

create table public.project_sets (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.workspaces(id) on delete cascade,
  client_id text not null,
  project_id text,
  name text not null check (length(trim(name)) between 1 and 120),
  notes text not null default '' check (length(notes) <= 1000),
  position integer not null default 0 check (position between 0 and 100000),
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index project_sets_client on public.project_sets(workspace_id, client_id, project_id, position);

create trigger project_sets_touch before update on public.project_sets
  for each row execute function public.touch_updated_at();

alter table public.project_sets enable row level security;
revoke all on public.project_sets from public, anon, authenticated;
grant select, insert, update, delete on public.project_sets to authenticated;

-- The same people who write scripts keep the set list; everyone on the client's team reads it.
create policy project_sets_read on public.project_sets for select to authenticated
  using (public.member_role(workspace_id) is not null and public.has_client_access(workspace_id, client_id));
create policy project_sets_insert on public.project_sets for insert to authenticated
  with check (public.member_role(workspace_id) in ('founder', 'sales', 'editor') and public.has_client_access(workspace_id, client_id));
create policy project_sets_update on public.project_sets for update to authenticated
  using (public.member_role(workspace_id) in ('founder', 'sales', 'editor') and public.has_client_access(workspace_id, client_id))
  with check (public.member_role(workspace_id) in ('founder', 'sales', 'editor') and public.has_client_access(workspace_id, client_id));
create policy project_sets_delete on public.project_sets for delete to authenticated
  using (public.member_role(workspace_id) in ('founder', 'sales', 'editor') and public.has_client_access(workspace_id, client_id));

-- ---------- 3. ideas name their talent ----------

alter table public.concepts
  add column talent text[] not null default '{}' check (cardinality(talent) <= 12);

-- ---------- 4. shoot days show names, not ids ----------

create or replace function public.shoot_reel_to_json(r public.shoot_day_reels, s public.scripts, p_team boolean)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select jsonb_build_object(
    'id', r.id, 'scriptId', s.id, 'title', s.title, 'style', s.style, 'seconds', s.seconds,
    'scriptStatus', s.status, 'position', r.position, 'slot', r.slot, 'status', r.status, 'note', r.note,
    'linesDone', to_jsonb(r.lines_done), 'lineChanges', r.line_changes,
    'updatedBy', r.updated_by_name, 'updatedAt', r.updated_at,
    -- The client reads the lines once the script has been sent to them.
    'shared', p_team or s.status in ('review', 'changes', 'approved'),
    'hooks', case when p_team or s.status in ('review', 'changes', 'approved') then s.hooks else '[]'::jsonb end,
    'beats', case when p_team or s.status in ('review', 'changes', 'approved') then s.beats else '[]'::jsonb end,
    'cta', case when p_team or s.status in ('review', 'changes', 'approved') then s.cta else '' end,
    'hook', s.hook,
    'talent', coalesce((
      select jsonb_agg(coalesce(o.name, t.v) order by t.n)
      from jsonb_array_elements_text(coalesce(s.shoot->'talent', '[]'::jsonb)) with ordinality as t(v, n)
      left join public.production_options o on o.id::text = t.v and o.workspace_id = s.workspace_id
    ), '[]'::jsonb),
    'set', (
      select coalesce(ps.name, o.name, s.shoot->>'set')
      from (select s.shoot->>'set' as v) x
      left join public.project_sets ps on ps.id::text = x.v and ps.workspace_id = s.workspace_id
      left join public.production_options o on o.id::text = x.v and o.workspace_id = s.workspace_id
      where x.v is not null and x.v <> ''
    ),
    'props', coalesce((
      select jsonb_agg(coalesce(o.name, t.v) order by t.n)
      from jsonb_array_elements_text(coalesce(s.shoot->'props', '[]'::jsonb)) with ordinality as t(v, n)
      left join public.production_options o on o.id::text = t.v and o.workspace_id = s.workspace_id
    ), '[]'::jsonb),
    'extraProps', case when p_team then coalesce(s.shoot->>'extraProps', '') else '' end
  )
$$;

-- ==== 202612060001_gecko_approval_final.sql ====
-- Gecko's yes is final (Heni, 23 Nov 2026): "if I approve something it's approved, it doesn't wait for the client
-- approval, just notify them."
--
-- 1. production_options.decided_by_studio: the option was approved by Gecko, not by the client.
-- 2. set_studio_approval: the founder approves any production option (talent, location, prop). A waiting option
--    becomes approved at once, budget or not (over_budget still records it). Taking it back returns an option
--    Gecko approved to "proposed"; an option the client approved stays approved.
--    set_talent_studio_approval and get_talent_approvals (23 Nov) stay as they were, for the app that is live
--    while this runs; the new app uses set_studio_approval and get_option_approvals.
-- 3. get_option_approvals: every kind, plus "gecko" when Gecko made the call (the client is told, not asked).
-- 4. client_decide_option: the client can't pass on what Gecko approved (they can still comment).
-- 5. client_portal_visit: "confirmed", the options Gecko approved since the client's last visit, shown in
--    "New since your last visit". Gecko's approval note doesn't also count as a reply.

alter table public.production_options
  add column decided_by_studio boolean not null default false;

-- An option that goes back to "proposed" (its price changed, or Gecko took the yes back) loses Gecko's yes too.
create function public.production_option_clear_studio()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.status = 'proposed' and old.status is distinct from 'proposed' then
    new.decided_by_studio := false;
    new.studio_approved_by := null;
    new.studio_approved_at := null;
  end if;
  return new;
end
$$;
revoke all on function public.production_option_clear_studio() from public, anon, authenticated;
create trigger production_option_clear_studio before update of status on public.production_options
  for each row execute function public.production_option_clear_studio();

-- ---------- 2. Gecko approves ----------

create function public.set_studio_approval(p_workspace_id uuid, p_client_id text, p_id uuid, p_ok boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  who text;
  o public.production_options%rowtype;
  v_cap numeric;
  v_over boolean := false;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  if public.member_role(p_workspace_id) is distinct from 'founder' then raise exception 'founder_only'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('gecko.budget.' || p_client_id, 0));
  select * into o from public.production_options
  where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id for update;
  if not found then raise exception 'option_not_found'; end if;
  select left(coalesce(nullif(trim(m.display_name), ''), m.email, 'Gecko'), 120) into who
  from public.workspace_members m
  where m.workspace_id = p_workspace_id and m.user_id = (select auth.uid());
  who := coalesce(who, 'Gecko');

  if p_ok then
    if o.status in ('proposed', 'passed') then
      select b.cap into v_cap from public.production_budgets b
      where b.workspace_id = p_workspace_id and b.client_id = p_client_id;
      v_over := o.bought_by = 'gecko' and v_cap is not null
        and public.production_committed(p_workspace_id, p_client_id, o.id) + o.cost > v_cap;
      update public.production_options
      set status = 'approved', over_budget = v_over, decided_by = who, decided_at = now(), decided_by_studio = true,
          studio_approved_by = who, studio_approved_at = now(), updated_at = now()
      where id = o.id;
      insert into public.production_notes(option_id, workspace_id, client_id, kind, body, cost, from_client, author_user, author_name)
      values (o.id, p_workspace_id, p_client_id, 'approve', 'Approved by Gecko.', o.cost, false, (select auth.uid()), who);
    else
      update public.production_options
      set studio_approved_by = who, studio_approved_at = now(), updated_at = now()
      where id = o.id;
    end if;
  else
    update public.production_options
    set studio_approved_by = null, studio_approved_at = null,
        status = case when decided_by_studio and status = 'approved' then 'proposed' else status end,
        decided_by = case when decided_by_studio and status = 'approved' then '' else decided_by end,
        decided_at = case when decided_by_studio and status = 'approved' then null else decided_at end,
        over_budget = case when decided_by_studio and status = 'approved' then false else over_budget end,
        decided_by_studio = case when decided_by_studio and status = 'approved' then false else decided_by_studio end,
        updated_at = now()
    where id = o.id;
  end if;
end
$$;
revoke all on function public.set_studio_approval(uuid, text, uuid, boolean) from public, anon;
grant execute on function public.set_studio_approval(uuid, text, uuid, boolean) to authenticated;


-- ---------- 3. who said yes, for every option ----------

create function public.get_option_approvals(p_workspace_id uuid, p_client_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  if not ((public.member_role(p_workspace_id) is not null and public.has_client_access(p_workspace_id, p_client_id))
          or (public.my_client_account(p_workspace_id, p_client_id)).id is not null) then
    raise exception 'forbidden';
  end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', o.id,
      'kind', o.kind,
      'gecko', o.decided_by_studio,
      'studioBy', o.studio_approved_by,
      'studioAt', o.studio_approved_at,
      'brandBy', case when not o.decided_by_studio and o.status in ('approved', 'booked', 'shot', 'paid', 'invoiced')
                      then o.decided_by end,
      'brandAt', case when not o.decided_by_studio and o.status in ('approved', 'booked', 'shot', 'paid', 'invoiced')
                      then o.decided_at end
    ))
    from public.production_options o
    where o.workspace_id = p_workspace_id and o.client_id = p_client_id
  ), '[]'::jsonb);
end
$$;
revoke all on function public.get_option_approvals(uuid, text) from public, anon;
grant execute on function public.get_option_approvals(uuid, text) to authenticated;

-- ---------- 4. the client's side ----------

create or replace function public.client_decide_option(
  p_workspace_id uuid, p_client_id text, p_id uuid, p_decision text, p_body text, p_over boolean default false
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  acc public.client_accounts;
  o public.production_options%rowtype;
  v_cap numeric;
  v_over boolean := false;
  who text;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  acc := public.my_client_account(p_workspace_id, p_client_id);
  if acc.id is null then raise exception 'forbidden'; end if;
  if acc.role = 'viewer' then raise exception 'spend_approver_only'; end if;
  if p_decision not in ('approve', 'pass') or length(coalesce(p_body, '')) > 2000 then raise exception 'invalid_note'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('gecko.budget.' || p_client_id, 0));
  select * into o from public.production_options
  where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id for update;
  if not found then raise exception 'option_not_found'; end if;
  who := left(coalesce(nullif(trim(acc.display_name), ''), acc.email), 120);
  if p_decision = 'approve' then
    if o.status not in ('proposed', 'passed') then raise exception 'not_waiting'; end if;
    select b.cap into v_cap from public.production_budgets b
    where b.workspace_id = p_workspace_id and b.client_id = p_client_id;
    v_over := o.bought_by = 'gecko' and v_cap is not null
      and public.production_committed(p_workspace_id, p_client_id, o.id) + o.cost > v_cap;
    if v_over and not coalesce(p_over, false) then raise exception 'over_budget'; end if;
    if v_over and acc.role not in ('owner', 'finance') then raise exception 'over_budget_owner'; end if;
    -- Who plays in the brand's ads is the brand owner's call (checked after the budget rules, which apply to all).
    if o.kind = 'talent' and acc.role <> 'owner' then raise exception 'talent_owner_only'; end if;
    update public.production_options set status = 'approved', over_budget = v_over, decided_by = who,
      decided_at = now(), decided_by_studio = false, updated_at = now() where id = o.id;
  else
    if o.status not in ('proposed', 'approved') then raise exception 'not_waiting'; end if;
    -- Gecko's yes is final: the client can comment on it, not undo it.
    if o.decided_by_studio and o.status = 'approved' then raise exception 'gecko_decided'; end if;
    update public.production_options set status = 'passed', over_budget = false, decided_by = who,
      decided_at = now(), updated_at = now() where id = o.id;
  end if;
  insert into public.production_notes(option_id, workspace_id, client_id, kind, body, cost, from_client, author_user, author_name)
  values (o.id, p_workspace_id, p_client_id, p_decision, trim(coalesce(p_body, '')), o.cost, true, (select auth.uid()), who);
  return public.get_my_production(p_workspace_id, p_client_id);
end
$$;

-- ---------- 5. tell the client ----------

create or replace function public.client_portal_visit(p_workspace_id uuid, p_client_id text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_account public.client_accounts%rowtype;
  v_since timestamptz;
  v_money boolean;
begin
  if v_uid is null then raise exception 'authentication_required'; end if;
  select * into v_account from public.client_accounts a
  where a.workspace_id = p_workspace_id and a.client_id = p_client_id and a.user_id = v_uid
    and a.accepted_at is not null and a.revoked_at is null
  limit 1;
  if not found then raise exception 'forbidden'; end if;

  if v_account.last_seen_at is null or v_account.last_seen_at < now() - interval '30 minutes' then
    update public.client_accounts
    set seen_before = coalesce(last_seen_at, accepted_at), last_seen_at = now()
    where id = v_account.id
    returning seen_before into v_since;
  else
    update public.client_accounts set last_seen_at = now() where id = v_account.id;
    v_since := coalesce(v_account.seen_before, v_account.accepted_at);
  end if;
  v_money := v_account.role in ('owner', 'finance');

  return jsonb_build_object(
    'since', v_since,
    'ideas', (select count(*) from public.concepts k
              where k.workspace_id = p_workspace_id and k.client_id = p_client_id and not k.from_client
                and k.status = 'review' and k.updated_at > v_since),
    'scripts', (select count(*) from public.scripts s
                where s.workspace_id = p_workspace_id and s.client_id = p_client_id
                  and s.status = 'review' and s.updated_at > v_since),
    'cuts', (select count(distinct v.cut_id) from public.cut_versions v
             join public.cuts k on k.id = v.cut_id
             where v.workspace_id = p_workspace_id and v.client_id = p_client_id
               and k.status = 'review' and v.created_at > v_since),
    'options', (select count(*) from public.production_options o
                where o.workspace_id = p_workspace_id and o.client_id = p_client_id and not o.from_client
                  and o.status = 'proposed' and o.updated_at > v_since),
    'confirmed', (select count(*) from public.production_options o
                  where o.workspace_id = p_workspace_id and o.client_id = p_client_id
                    and o.decided_by_studio and o.status <> 'passed' and o.decided_at > v_since),
    'replies', (select count(*) from (
                  select created_at from public.concept_notes
                  where workspace_id = p_workspace_id and client_id = p_client_id and not from_client
                  union all
                  select created_at from public.script_notes
                  where workspace_id = p_workspace_id and client_id = p_client_id and not from_client
                  union all
                  select created_at from public.cut_notes
                  where workspace_id = p_workspace_id and client_id = p_client_id and not from_client
                  union all
                  select created_at from public.production_notes
                  where workspace_id = p_workspace_id and client_id = p_client_id and not from_client
                    and kind <> 'approve'
                  union all
                  select answered_at from public.shared_items
                  where workspace_id = p_workspace_id and client_id = p_client_id and kind = 'request'
                    and answered_at is not null
                ) r where r.created_at > v_since),
    'delivered', (select count(*) from public.cuts k
                  where k.workspace_id = p_workspace_id and k.client_id = p_client_id and k.delivered_at > v_since),
    'invoices', case when v_money then (select count(*) from public.invoices v
                  where v.workspace_id = p_workspace_id and v.client_id = p_client_id
                    and v.status in ('sent', 'paid') and v.sent_at > v_since) else 0 end
  );
end
$$;

-- ==== 202612070001_studio_goals.sql ====
-- Monthly goals for the CEO cockpit (Heni, 23 Nov 2026: "tools for the CEO").
-- One row per month: how much cash to bring in, how many deals to sign and how many reels to deliver. The founder
-- sets them; the founder and producers read them (the cockpit and Home show progress). Nothing else changes.

create table public.studio_goals (
  workspace_id uuid not null references public.workspaces(id) on delete cascade,
  month date not null check (extract(day from month) = 1),
  revenue numeric(12, 3) check (revenue is null or revenue >= 0),
  deals integer check (deals is null or deals between 0 and 1000),
  reels integer check (reels is null or reels between 0 and 10000),
  note text not null default '' check (length(note) <= 500),
  updated_at timestamptz not null default now(),
  primary key (workspace_id, month)
);

alter table public.studio_goals enable row level security;
revoke all on public.studio_goals from anon, authenticated;
grant select, insert, update, delete on public.studio_goals to authenticated;

create policy studio_goals_read on public.studio_goals for select to authenticated
  using (public.member_role(workspace_id) in ('founder', 'sales'));
create policy studio_goals_insert on public.studio_goals for insert to authenticated
  with check (public.member_role(workspace_id) = 'founder');
create policy studio_goals_update on public.studio_goals for update to authenticated
  using (public.member_role(workspace_id) = 'founder')
  with check (public.member_role(workspace_id) = 'founder');
create policy studio_goals_delete on public.studio_goals for delete to authenticated
  using (public.member_role(workspace_id) = 'founder');

create trigger studio_goals_touch before update on public.studio_goals
  for each row execute function public.touch_updated_at();

-- ==== 202612080001_studio_events.sql ====
-- The studio calendar's own entries (Heni, 24 Nov 2026: "add tasks or shoot or project or anything").
-- Meetings, events and notes on a day, optionally about a client. Any team member reads and adds; the author,
-- the founder and producers change or remove. Tasks, shoots and projects keep their own tables.

create table public.studio_events (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.workspaces(id) on delete cascade,
  day date not null,
  at_time text not null default '' check (at_time ~ '^([01][0-9]|2[0-3]):[0-5][0-9]$' or at_time = ''),
  kind text not null default 'event' check (kind in ('meeting', 'event', 'note')),
  title text not null check (length(trim(title)) between 1 and 160),
  notes text not null default '' check (length(notes) <= 2000),
  link text not null default '' check (length(link) <= 500),
  client_id text,
  created_by uuid default auth.uid(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index studio_events_day on public.studio_events(workspace_id, day);

alter table public.studio_events enable row level security;
revoke all on public.studio_events from anon, authenticated;
grant select, insert, update, delete on public.studio_events to authenticated;

create policy studio_events_read on public.studio_events for select to authenticated
  using (public.is_workspace_member(workspace_id));
create policy studio_events_insert on public.studio_events for insert to authenticated
  with check (public.is_workspace_member(workspace_id) and created_by = (select auth.uid()));
create policy studio_events_update on public.studio_events for update to authenticated
  using (created_by = (select auth.uid()) or public.member_role(workspace_id) in ('founder', 'sales'))
  with check (public.is_workspace_member(workspace_id));
create policy studio_events_delete on public.studio_events for delete to authenticated
  using (created_by = (select auth.uid()) or public.member_role(workspace_id) in ('founder', 'sales'));

create trigger studio_events_touch before update on public.studio_events
  for each row execute function public.touch_updated_at();

-- ==== 202612090001_production_costs.sql ====
-- Costs and fees next to talent, locations and props (Heni, 24 Nov 2026): transport, gear rental, permits,
-- catering, a studio's fee… Each one is shared with the client in the production tab, approved like the rest
-- and counted in the budget. It is a fourth kind of production option, so every rule (approval, budget,
-- booking, balance invoice) applies unchanged.

alter table public.production_options drop constraint production_options_kind_check;
alter table public.production_options
  add constraint production_options_kind_check check (kind in ('talent', 'location', 'prop', 'cost'));

-- ==== 202612100001_banks.sql ====
-- Gecko's banks (Heni, 24 Nov 2026): next to talent and locations, a bank of UGC creators and a bank of gear
-- rental studios, each studio with the gear it rents and the rates. Same table, same rules (team only, the founder
-- and producers delete, trash on delete). Additive: two more kinds and a gear list.

alter table public.studio_roster drop constraint studio_roster_kind_check;
alter table public.studio_roster
  add constraint studio_roster_kind_check check (kind in ('talent', 'location', 'creator', 'studio'));

alter table public.studio_roster
  add column email text not null default '' check (length(email) <= 200),
  add column gear jsonb not null default '[]'::jsonb
    check (jsonb_typeof(gear) = 'array' and jsonb_array_length(gear) <= 100);

-- ==== 202612110001_studio_pages.sql ====
-- Pages and documents (Heni, 24 Nov 2026: "a new page with functions like Notion, but clearer" and "a document
-- builder with Gecko branding: briefs, proposals, messages, lists"). One table: a page is a title, an icon and a
-- list of blocks (text, headings, to-dos, lists, quotes, callouts, dividers). A page made from a template keeps
-- the template's name, so documents print with the right Gecko layout. Optionally about a client.
-- Team only: everyone reads and writes, the founder and producers delete (to the trash).

create table public.studio_pages (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.workspaces(id) on delete cascade,
  title text not null default '' check (length(title) <= 200),
  icon text not null default '' check (length(icon) <= 16),
  kind text not null default 'page' check (kind in ('page', 'doc')),
  template text not null default '' check (length(template) <= 40),
  blocks jsonb not null default '[]'::jsonb
    check (jsonb_typeof(blocks) = 'array' and jsonb_array_length(blocks) <= 2000 and pg_column_size(blocks) <= 1000000),
  client_id text,
  pinned boolean not null default false,
  created_by uuid default auth.uid(),
  author_name text not null default '' check (length(author_name) <= 120),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index studio_pages_recent on public.studio_pages(workspace_id, updated_at desc);

create trigger studio_pages_touch before update on public.studio_pages
  for each row execute function public.touch_updated_at();
create trigger studio_pages_to_trash before delete on public.studio_pages
  for each row execute function public.to_trash();

alter table public.studio_pages enable row level security;
revoke all on public.studio_pages from anon, authenticated;
grant select, insert, update, delete on public.studio_pages to authenticated;

create policy studio_pages_read on public.studio_pages for select to authenticated
  using (public.member_role(workspace_id) is not null);
create policy studio_pages_insert on public.studio_pages for insert to authenticated
  with check (public.member_role(workspace_id) is not null);
create policy studio_pages_update on public.studio_pages for update to authenticated
  using (public.member_role(workspace_id) is not null)
  with check (public.member_role(workspace_id) is not null);
create policy studio_pages_delete on public.studio_pages for delete to authenticated
  using (coalesce(public.member_role(workspace_id), '') in ('founder', 'sales'));

-- ==== 202612120001_gecko_content.sql ====
-- Gecko's own content and ads (Heni, 24 Nov 2026: "plan, pre-produce and produce Gecko content, and run ad
-- campaigns with tracking"). Posts move through a board (idea → posted); ad campaigns keep budget, spend and
-- results, entered by hand from Meta/TikTok, so cost per lead is always one glance away.
-- Team reads; the founder and producers write and delete (to the trash).

create table public.gecko_posts (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.workspaces(id) on delete cascade,
  title text not null check (length(trim(title)) between 1 and 160),
  platform text not null default 'instagram' check (platform in ('instagram', 'tiktok', 'facebook', 'linkedin', 'youtube')),
  format text not null default '' check (length(format) <= 60),
  status text not null default 'idea' check (status in ('idea', 'script', 'shoot', 'edit', 'scheduled', 'posted')),
  publish_on date,
  hook text not null default '' check (length(hook) <= 300),
  notes text not null default '' check (length(notes) <= 4000),
  link text not null default '' check (length(link) <= 1000),
  views integer check (views is null or views >= 0),
  position integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index gecko_posts_ws on public.gecko_posts(workspace_id, status);

create table public.gecko_ads (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.workspaces(id) on delete cascade,
  name text not null check (length(trim(name)) between 1 and 160),
  platform text not null default 'meta' check (platform in ('meta', 'tiktok', 'google', 'linkedin', 'other')),
  objective text not null default 'leads' check (objective in ('awareness', 'traffic', 'leads', 'messages', 'sales')),
  status text not null default 'draft' check (status in ('draft', 'live', 'paused', 'done')),
  starts_on date,
  ends_on date,
  budget numeric(12, 3) check (budget is null or budget >= 0),
  spend numeric(12, 3) not null default 0 check (spend >= 0),
  impressions integer not null default 0 check (impressions >= 0),
  clicks integer not null default 0 check (clicks >= 0),
  leads integer not null default 0 check (leads >= 0),
  notes text not null default '' check (length(notes) <= 4000),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index gecko_ads_ws on public.gecko_ads(workspace_id, status);

create trigger gecko_posts_touch before update on public.gecko_posts
  for each row execute function public.touch_updated_at();
create trigger gecko_ads_touch before update on public.gecko_ads
  for each row execute function public.touch_updated_at();
create trigger gecko_posts_to_trash before delete on public.gecko_posts
  for each row execute function public.to_trash();
create trigger gecko_ads_to_trash before delete on public.gecko_ads
  for each row execute function public.to_trash();

alter table public.gecko_posts enable row level security;
alter table public.gecko_ads enable row level security;
revoke all on public.gecko_posts, public.gecko_ads from anon, authenticated;
grant select, insert, update, delete on public.gecko_posts, public.gecko_ads to authenticated;

create policy gecko_posts_read on public.gecko_posts for select to authenticated
  using (public.member_role(workspace_id) is not null);
create policy gecko_posts_write on public.gecko_posts for insert to authenticated
  with check (public.member_role(workspace_id) in ('founder', 'sales'));
create policy gecko_posts_update on public.gecko_posts for update to authenticated
  using (public.member_role(workspace_id) in ('founder', 'sales'))
  with check (public.member_role(workspace_id) in ('founder', 'sales'));
create policy gecko_posts_delete on public.gecko_posts for delete to authenticated
  using (public.member_role(workspace_id) in ('founder', 'sales'));

create policy gecko_ads_read on public.gecko_ads for select to authenticated
  using (public.member_role(workspace_id) in ('founder', 'sales'));
create policy gecko_ads_write on public.gecko_ads for insert to authenticated
  with check (public.member_role(workspace_id) in ('founder', 'sales'));
create policy gecko_ads_update on public.gecko_ads for update to authenticated
  using (public.member_role(workspace_id) in ('founder', 'sales'))
  with check (public.member_role(workspace_id) in ('founder', 'sales'));
create policy gecko_ads_delete on public.gecko_ads for delete to authenticated
  using (public.member_role(workspace_id) in ('founder', 'sales'));

-- ==== 202612130001_invoice_cost_label.sql ====
-- A production cost (kind 'cost', 24 Nov 2026) shows as "Costs:" on the balance invoice, not "Props:".
-- Same function as 202611090001, only that label changes.

create or replace function public.create_invoice(p_workspace_id uuid, p_client_id text, p_kind text, p_lang text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  who text := public.invoice_team_check(p_workspace_id, p_client_id);
  portal public.client_portals%rowtype;
  settings jsonb := public.invoice_settings_json(p_workspace_id);
  lang text := case when p_lang = 'en' then 'en' else 'fr' end;
  en boolean := p_lang = 'en';
  what text;
  lines jsonb := '[]'::jsonb;
  bill jsonb;
  title text;
  new_id uuid;
  o record;
begin
  if p_kind is null or p_kind not in ('deposit', 'balance', 'month', 'extra') then raise exception 'invalid_invoice'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('gecko.invoices.' || p_client_id, 0));
  if (select count(*) from public.invoices i where i.workspace_id = p_workspace_id and i.client_id = p_client_id) >= 500 then
    raise exception 'too_many_invoices';
  end if;
  if p_kind in ('deposit', 'balance') and exists (
    select 1 from public.invoices i
    where i.workspace_id = p_workspace_id and i.client_id = p_client_id and i.kind = p_kind and i.status <> 'void'
  ) then raise exception 'invoice_exists'; end if;
  select * into portal from public.client_portals where workspace_id = p_workspace_id and client_id = p_client_id;
  if p_kind <> 'extra' and coalesce(portal.price, 0) <= 0 then raise exception 'invoice_needs_price'; end if;

  what := coalesce(nullif(trim(portal.campaign), ''), case portal.plan
    when 'test' then case when en then 'The Test' else 'Le Test' end
    when 'regular' then case when en then 'Regular plan' else 'Formule Regular' end
    when 'pro' then case when en then 'Pro plan' else 'Formule Pro' end
    when 'partner' then 'Creative Partner'
    else case when en then 'Video campaign' else 'Campagne vidéo' end end);

  if p_kind = 'deposit' then
    lines := jsonb_build_array(jsonb_build_object(
      'label', what || case when en then ', deposit (50%)' else ', acompte (50 %)' end,
      'qty', 1, 'unit', round(portal.price / 2, 3), 'taxed', true));
    title := '';
  elsif p_kind = 'balance' then
    lines := jsonb_build_array(jsonb_build_object(
      'label', what || case when en then ', balance (50%)' else ', solde (50 %)' end,
      'qty', 1, 'unit', portal.price - round(portal.price / 2, 3), 'taxed', true));
    title := '';
  elsif p_kind = 'month' then
    title := pg_catalog.to_char(current_date, 'MM/YYYY');
    lines := jsonb_build_array(jsonb_build_object(
      'label', what || ', ' || title, 'qty', 1, 'unit', portal.price, 'taxed', true));
    title := case when en then 'Month ' else 'Mois ' end || title;
  else
    title := '';
  end if;

  if p_kind in ('balance', 'month') then
    for o in
      select * from jsonb_to_recordset(public.invoice_open_costs(p_workspace_id, p_client_id))
        as x(id uuid, kind text, name text, role text, cost numeric, status text)
    loop
      lines := lines || jsonb_build_array(jsonb_build_object(
        'label', case o.kind
          when 'talent' then case when en then 'Talent: ' else 'Talent : ' end
          when 'location' then case when en then 'Location: ' else 'Lieu : ' end
          when 'cost' then case when en then 'Costs: ' else 'Frais : ' end
          else case when en then 'Props: ' else 'Accessoires : ' end end || o.name,
        'detail', case when en then 'Paid by Gecko on your behalf' else 'Avancé par Gecko pour votre compte' end,
        'qty', 1, 'unit', o.cost, 'taxed', false, 'optionId', o.id));
    end loop;
  end if;

  -- Bill the same company as last time; the first time, the name from onboarding.
  select i.bill_to into bill from public.invoices i
  where i.workspace_id = p_workspace_id and i.client_id = p_client_id and i.bill_to <> '{}'::jsonb
  order by i.created_at desc limit 1;
  if bill is null then
    select jsonb_build_object(
      'name', left(coalesce(nullif(trim(ob.data->>'company'), ''), nullif(trim(ob.data->>'brand'), ''), c.brand), 160),
      'address', '', 'taxId', '',
      'email', left(coalesce(nullif(trim(ob.data->>'email'), ''), ''), 160))
    into bill
    from public.clients c
    left join public.client_onboarding ob on ob.workspace_id = c.workspace_id and ob.client_id = c.id
    where c.workspace_id = p_workspace_id and c.id = p_client_id;
  end if;

  insert into public.invoices(workspace_id, client_id, kind, lang, title, issue_date, due_date, bill_to, lines, taxes,
    subtotal, tax_total, total, author_name)
  select p_workspace_id, p_client_id, p_kind, lang, title, current_date,
    current_date + (settings->>'dueDays')::integer, coalesce(bill, '{}'::jsonb), lines, settings->'taxes',
    t.subtotal, t.tax_total, greatest(t.total, 0), who
  from public.invoice_totals(lines, settings->'taxes') t
  returning id into new_id;
  return new_id;
end
$$;

-- ==== 202612140001_page_links.sql ====
-- Share a page or Gecko document by link (Heni, 24 Nov 2026). Same pattern as the crew links for shoot days:
-- the raw token is shown once to the team and only its sha-256 is stored; a link can be revoked; it reads the page
-- as it is now (edits show up), never the team's other data. A link made "to accept" (quotes, proposals) lets the
-- reader accept it once with their name; the page then shows who accepted and when.

create table public.page_links (
  id uuid primary key default gen_random_uuid(),
  page_id uuid not null references public.studio_pages(id) on delete cascade,
  workspace_id uuid not null references public.workspaces(id) on delete cascade,
  token_hash bytea not null unique check (octet_length(token_hash) = 32),
  can_accept boolean not null default false,
  accepted_at timestamptz,
  accepted_name text check (accepted_name is null or length(trim(accepted_name)) between 1 and 120),
  views integer not null default 0,
  last_viewed_at timestamptz,
  revoked_at timestamptz,
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now()
);
create index page_links_page on public.page_links(page_id);

alter table public.page_links enable row level security;
revoke all on public.page_links from public, anon, authenticated;

-- A new link for a page. Any team member who can read the page. Returns the raw token, once.
create function public.create_page_link(p_page_id uuid, p_can_accept boolean default false)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  pg public.studio_pages;
  raw_token text;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  select * into pg from public.studio_pages where id = p_page_id;
  if pg.id is null or public.member_role(pg.workspace_id) is null then raise exception 'page_not_found'; end if;
  raw_token := encode(extensions.gen_random_bytes(32), 'hex');
  insert into public.page_links(page_id, workspace_id, token_hash, can_accept, created_by)
  values (pg.id, pg.workspace_id, extensions.digest(convert_to(raw_token, 'UTF8'), 'sha256'),
    coalesce(p_can_accept, false), (select auth.uid()));
  return raw_token;
end
$$;

-- The page's live links, with views and acceptance, for the team.
create function public.get_page_links(p_page_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  pg public.studio_pages;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  select * into pg from public.studio_pages where id = p_page_id;
  if pg.id is null or public.member_role(pg.workspace_id) is null then raise exception 'page_not_found'; end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', l.id, 'canAccept', l.can_accept, 'acceptedAt', l.accepted_at, 'acceptedName', l.accepted_name,
      'views', l.views, 'lastViewedAt', l.last_viewed_at, 'createdAt', l.created_at) order by l.created_at)
    from public.page_links l where l.page_id = p_page_id and l.revoked_at is null
  ), '[]'::jsonb);
end
$$;

create function public.revoke_page_link(p_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  update public.page_links l set revoked_at = now()
  where l.id = p_id and l.revoked_at is null and public.member_role(l.workspace_id) is not null;
  if not found then raise exception 'link_not_found'; end if;
end
$$;

-- The link behind a token, while it is valid.
create function public.page_link_for(p_token text)
returns public.page_links
language sql
stable
set search_path = ''
as $$
  select l.* from public.page_links l
  where p_token ~ '^[0-9a-f]{64}$'
    and l.token_hash = extensions.digest(convert_to(p_token, 'UTF8'), 'sha256')
    and l.revoked_at is null
$$;
revoke all on function public.page_link_for(text) from public, anon, authenticated;

-- What the reader sees: the page itself (title, kind, template, blocks), the client's name, and acceptance.
-- Counts the view.
create function public.get_page_by_link(p_token text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  l public.page_links := public.page_link_for(p_token);
  pg public.studio_pages;
begin
  if l.id is null then raise exception 'link_expired'; end if;
  select * into pg from public.studio_pages where id = l.page_id;
  update public.page_links set views = views + 1, last_viewed_at = now() where id = l.id;
  return jsonb_build_object(
    'title', pg.title,
    'kind', pg.kind,
    'template', pg.template,
    'blocks', pg.blocks,
    'updatedAt', pg.updated_at,
    'brand', (select c.brand from public.clients c where c.workspace_id = pg.workspace_id and c.id = pg.client_id),
    'canAccept', l.can_accept,
    'acceptedAt', l.accepted_at,
    'acceptedName', l.accepted_name
  );
end
$$;

-- The reader accepts (once), with their name.
create function public.accept_page_by_link(p_token text, p_name text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  l public.page_links := public.page_link_for(p_token);
begin
  if l.id is null then raise exception 'link_expired'; end if;
  if not l.can_accept then raise exception 'not_acceptable'; end if;
  if l.accepted_at is not null then raise exception 'already_accepted'; end if;
  if length(trim(coalesce(p_name, ''))) not between 1 and 120 then raise exception 'name_required'; end if;
  update public.page_links set accepted_at = now(), accepted_name = trim(p_name) where id = l.id;
  return jsonb_build_object('acceptedAt', now(), 'acceptedName', trim(p_name));
end
$$;

revoke all on function public.create_page_link(uuid, boolean), public.get_page_links(uuid),
  public.revoke_page_link(uuid) from public, anon;
grant execute on function public.create_page_link(uuid, boolean), public.get_page_links(uuid),
  public.revoke_page_link(uuid) to authenticated;
-- The only two functions open without an account; both check the token first.
revoke all on function public.get_page_by_link(text), public.accept_page_by_link(text, text) from public;
grant execute on function public.get_page_by_link(text), public.accept_page_by_link(text, text)
  to anon, authenticated;

-- ==== 202612150001_edit_assignments.sql ====
-- The edit board (Heni, 24 Nov 2026): who edits each reel and by when. One row per cut, team only. The cut's own
-- status (draft → review → changes → approved → delivered) stays where it is; this only adds the editor and the due
-- date.

create table public.edit_assignments (
  cut_id uuid primary key references public.cuts(id) on delete cascade,
  workspace_id uuid not null references public.workspaces(id) on delete cascade,
  editor text not null default '' check (length(editor) <= 120),
  due_on date,
  updated_at timestamptz not null default now()
);

create trigger edit_assignments_touch before update on public.edit_assignments
  for each row execute function public.touch_updated_at();

alter table public.edit_assignments enable row level security;
revoke all on public.edit_assignments from anon, authenticated;
grant select, insert, update, delete on public.edit_assignments to authenticated;

create policy edit_assignments_read on public.edit_assignments for select to authenticated
  using (public.member_role(workspace_id) is not null);
create policy edit_assignments_write on public.edit_assignments for insert to authenticated
  with check (public.member_role(workspace_id) is not null
    and exists (select 1 from public.cuts c where c.id = cut_id and c.workspace_id = edit_assignments.workspace_id));
create policy edit_assignments_update on public.edit_assignments for update to authenticated
  using (public.member_role(workspace_id) is not null)
  with check (public.member_role(workspace_id) is not null);
create policy edit_assignments_delete on public.edit_assignments for delete to authenticated
  using (public.member_role(workspace_id) in ('founder', 'sales'));

-- ==== 202612160001_roster_busy.sql ====
-- Talent availability (Heni, 24 Nov 2026): the days a talent, creator or location is not free, so nobody proposes
-- them for a shoot they can't make. Additive: one list of dates per entry.
alter table public.studio_roster
  add column busy_on date[] not null default '{}' check (cardinality(busy_on) <= 366);

-- ==== 202612170001_studio_media.sql ====
-- Studio media (Heni, 24 Nov 2026: "anything that needs a photo: drop it or paste it in the right place"). One bucket
-- for the pictures the team adds outside a client's board: talent, location, creator and gear photos, and images in
-- pages and documents. Files sit under the workspace's folder with a random name. Anyone on the team can add one;
-- reading is public by link (like an Instagram photo pasted today), so the same picture shows in the app, the client
-- portal and a shared document. Images only, 5 MB at most.
create function public.media_upload_ok(p_name text)
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  ws text := split_part(coalesce(p_name, ''), '/', 1);
begin
  if ws !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then return false; end if;
  -- workspace/<random>.<ext>: two parts, a safe file name, an image extension.
  if p_name !~ '^[0-9a-f-]{36}/[A-Za-z0-9_-]{8,64}\.(jpg|jpeg|png|webp|gif)$' then return false; end if;
  return public.is_workspace_member(ws::uuid);
end
$$;

revoke all on function public.media_upload_ok(text) from public, anon;
grant execute on function public.media_upload_ok(text) to authenticated;

do $$
begin
  if exists (select 1 from information_schema.tables where table_schema = 'storage' and table_name = 'buckets') then
    insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
    values ('media', 'media', true, 5242880, array['image/jpeg', 'image/png', 'image/webp', 'image/gif'])
    on conflict (id) do nothing;
    execute $p$create policy media_insert on storage.objects for insert to authenticated
      with check (bucket_id = 'media' and public.media_upload_ok(name))$p$;
    execute $p$create policy media_delete on storage.objects for delete to authenticated
      using (bucket_id = 'media' and public.media_upload_ok(name))$p$;
  end if;
end
$$;

-- ==== 202612180001_finance_os.sql ====
-- Finance OS (Heni, 24 Nov 2026): Gecko's own money, not only client invoices. Every amount in or out, planned or
-- done, with its VAT, who it's with, how it was paid and the photo of the facture. Private to the founder; the
-- founder can let named team members (an accountant, a partner) look, read-only. Receipts sit in a private bucket.

create table public.finance_entries (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.workspaces(id) on delete cascade,
  kind text not null check (kind in ('in', 'out')),
  -- planned: to receive or to pay; done: received or paid.
  status text not null default 'done' check (status in ('planned', 'done')),
  title text not null check (char_length(btrim(title)) between 1 and 200),
  category text not null default 'other' check (category ~ '^[a-z-]{1,40}$'),
  counterparty text not null default '' check (char_length(counterparty) <= 160),
  client_id text check (client_id is null or char_length(client_id) between 1 and 64),
  -- All taxes included (TTC), in dinars with millimes.
  amount numeric(14, 3) not null check (amount >= 0 and amount < 1000000000),
  vat_rate numeric(5, 2) not null default 0 check (vat_rate >= 0 and vat_rate <= 100),
  method text not null default '' check (method in ('', 'cash', 'transfer', 'cheque', 'card', 'd17', 'flouci', 'other')),
  reference text not null default '' check (char_length(reference) <= 80),
  due_on date,
  done_on date,
  note text not null default '' check (char_length(note) <= 2000),
  receipts text[] not null default '{}' check (cardinality(receipts) <= 12),
  created_by uuid default auth.uid(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (status = 'planned' or done_on is not null)
);

create index finance_entries_ws_idx on public.finance_entries (workspace_id, coalesce(done_on, due_on) desc);

create trigger finance_entries_touch before update on public.finance_entries
  for each row execute function public.touch_updated_at();

create table public.finance_settings (
  workspace_id uuid primary key references public.workspaces(id) on delete cascade,
  opening_balance numeric(14, 3) not null default 0,
  opening_on date,
  viewers uuid[] not null default '{}' check (cardinality(viewers) <= 20),
  updated_at timestamptz not null default now()
);

-- 'owner' for the founder, 'viewer' for people the founder let in, null for everyone else.
create function public.finance_role(p_workspace_id uuid)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select case
    when public.member_role(p_workspace_id) = 'founder' then 'owner'
    when public.is_workspace_member(p_workspace_id) and exists (
      select 1 from public.finance_settings s
      where s.workspace_id = p_workspace_id and (select auth.uid()) = any (s.viewers)
    ) then 'viewer'
    else null
  end
$$;

revoke all on function public.finance_role(uuid) from public, anon;
grant execute on function public.finance_role(uuid) to authenticated;

alter table public.finance_entries enable row level security;
alter table public.finance_settings enable row level security;

create policy finance_entries_read on public.finance_entries for select to authenticated
  using (public.finance_role(workspace_id) is not null);
create policy finance_entries_add on public.finance_entries for insert to authenticated
  with check (public.finance_role(workspace_id) = 'owner');
create policy finance_entries_edit on public.finance_entries for update to authenticated
  using (public.finance_role(workspace_id) = 'owner')
  with check (public.finance_role(workspace_id) = 'owner');
create policy finance_entries_remove on public.finance_entries for delete to authenticated
  using (public.finance_role(workspace_id) = 'owner');

create policy finance_settings_read on public.finance_settings for select to authenticated
  using (public.finance_role(workspace_id) is not null);

grant select, insert, update, delete on public.finance_entries to authenticated;
grant select on public.finance_settings to authenticated;

-- The opening balance: what the account held on a given day, so the running balance is real.
create function public.set_finance_opening(p_workspace_id uuid, p_amount numeric, p_on date)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if public.finance_role(p_workspace_id) is distinct from 'owner' then
    raise exception 'not_allowed' using errcode = '42501';
  end if;
  insert into public.finance_settings (workspace_id, opening_balance, opening_on)
  values (p_workspace_id, coalesce(p_amount, 0), p_on)
  on conflict (workspace_id) do update
    set opening_balance = excluded.opening_balance, opening_on = excluded.opening_on, updated_at = now();
end
$$;

-- Let a team member look at Finance (read-only), or take it back. Members are named by their member id.
create function public.set_finance_viewer(p_workspace_id uuid, p_member_id text, p_on boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  uid uuid;
begin
  if public.finance_role(p_workspace_id) is distinct from 'owner' then
    raise exception 'not_allowed' using errcode = '42501';
  end if;
  select wm.user_id into uid from public.workspace_members wm
  where wm.workspace_id = p_workspace_id and wm.member_id = p_member_id and wm.active and wm.user_id is not null;
  if uid is null then
    raise exception 'not_a_member' using errcode = '22023';
  end if;
  insert into public.finance_settings (workspace_id) values (p_workspace_id) on conflict do nothing;
  update public.finance_settings s
    set viewers = case
          when p_on then (select array_agg(distinct v) from unnest(s.viewers || uid) v)
          else array_remove(s.viewers, uid)
        end,
        updated_at = now()
    where s.workspace_id = p_workspace_id;
end
$$;

-- The team, for the founder's "who can look" list.
create function public.get_finance_people(p_workspace_id uuid)
returns table (member_id text, name text, role text, can_view boolean)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if public.finance_role(p_workspace_id) is distinct from 'owner' then
    raise exception 'not_allowed' using errcode = '42501';
  end if;
  return query
    select wm.member_id, wm.display_name, wm.role,
           coalesce(wm.user_id = any (s.viewers), false)
    from public.workspace_members wm
    left join public.finance_settings s on s.workspace_id = wm.workspace_id
    where wm.workspace_id = p_workspace_id and wm.active and wm.role <> 'founder'
    order by wm.display_name;
end
$$;

revoke all on function public.set_finance_opening(uuid, numeric, date) from public, anon;
revoke all on function public.set_finance_viewer(uuid, text, boolean) from public, anon;
revoke all on function public.get_finance_people(uuid) from public, anon;
grant execute on function public.set_finance_opening(uuid, numeric, date) to authenticated;
grant execute on function public.set_finance_viewer(uuid, text, boolean) to authenticated;
grant execute on function public.get_finance_people(uuid) to authenticated;

-- Receipts (factures): a private bucket. Only finance can see them; only the founder adds or removes them.
create function public.receipt_ok(p_name text, p_write boolean)
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  ws text := split_part(coalesce(p_name, ''), '/', 1);
begin
  if p_name !~ '^[0-9a-f-]{36}/[A-Za-z0-9_-]{8,64}\.(jpg|jpeg|png|webp|pdf)$' then return false; end if;
  if p_write then return public.finance_role(ws::uuid) = 'owner'; end if;
  return public.finance_role(ws::uuid) is not null;
end
$$;

revoke all on function public.receipt_ok(text, boolean) from public, anon;
grant execute on function public.receipt_ok(text, boolean) to authenticated;

do $$
begin
  if exists (select 1 from information_schema.tables where table_schema = 'storage' and table_name = 'buckets') then
    insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
    values ('receipts', 'receipts', false, 10485760, array['image/jpeg', 'image/png', 'image/webp', 'application/pdf'])
    on conflict (id) do nothing;
    execute $p$create policy receipts_read on storage.objects for select to authenticated
      using (bucket_id = 'receipts' and public.receipt_ok(name, false))$p$;
    execute $p$create policy receipts_add on storage.objects for insert to authenticated
      with check (bucket_id = 'receipts' and public.receipt_ok(name, true))$p$;
    execute $p$create policy receipts_remove on storage.objects for delete to authenticated
      using (bucket_id = 'receipts' and public.receipt_ok(name, true))$p$;
  end if;
end
$$;

-- ==== 202612190001_client_picks.sql ====
-- The client picks the talent, the set and the props for each idea and each script, with a note (Heni, 24 Nov
-- 2026: "make sure the client always can select which set and which talents and props and notes on each idea or
-- script really, show the talents pics on the option").
--
-- 1. concepts.client_picks and scripts.client_picks: what the client chose, kept apart from the team's own choice
--    (concepts.talent, scripts.shoot) so neither overwrites the other. The team takes the client's picks in one
--    click.
-- 2. client_set_picks: the client saves picks. Every id must be one of this client's own options (talent, props,
--    locations) or sets; viewers read only.
-- 3. get_my_picks: the client reads their picks and the set list of their campaigns (sets were team-read only).
-- Additive only.

alter table public.concepts
  add column client_picks jsonb not null default '{}'::jsonb
    check (jsonb_typeof(client_picks) = 'object' and pg_column_size(client_picks) <= 8192);
alter table public.scripts
  add column client_picks jsonb not null default '{}'::jsonb
    check (jsonb_typeof(client_picks) = 'object' and pg_column_size(client_picks) <= 8192);

create function public.client_set_picks(
  p_workspace_id uuid, p_client_id text, p_kind text, p_id uuid,
  p_talent uuid[], p_set uuid, p_location uuid, p_props uuid[], p_note text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  acc public.client_accounts;
  picks jsonb;
  n integer;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  acc := public.my_client_account(p_workspace_id, p_client_id);
  if acc.id is null then raise exception 'forbidden'; end if;
  if acc.role = 'viewer' then raise exception 'viewer_read_only'; end if;
  if p_kind not in ('concept', 'script') then raise exception 'invalid_picks'; end if;
  if length(coalesce(p_note, '')) > 1000
    or cardinality(coalesce(p_talent, '{}')) > 12
    or cardinality(coalesce(p_props, '{}')) > 24 then
    raise exception 'invalid_picks';
  end if;

  -- Every id belongs to this client.
  select count(*) into n from unnest(coalesce(p_talent, '{}')) t(id)
  where not exists (select 1 from public.production_options o where o.id = t.id and o.workspace_id = p_workspace_id
    and o.client_id = p_client_id and o.kind = 'talent' and o.status <> 'passed');
  if n > 0 then raise exception 'invalid_picks'; end if;
  select count(*) into n from unnest(coalesce(p_props, '{}')) t(id)
  where not exists (select 1 from public.production_options o where o.id = t.id and o.workspace_id = p_workspace_id
    and o.client_id = p_client_id and o.kind = 'prop' and o.status <> 'passed');
  if n > 0 then raise exception 'invalid_picks'; end if;
  if p_location is not null and not exists (select 1 from public.production_options o where o.id = p_location
    and o.workspace_id = p_workspace_id and o.client_id = p_client_id and o.kind = 'location' and o.status <> 'passed') then
    raise exception 'invalid_picks';
  end if;
  if p_set is not null and not exists (select 1 from public.project_sets s where s.id = p_set
    and s.workspace_id = p_workspace_id and s.client_id = p_client_id) then
    raise exception 'invalid_picks';
  end if;

  picks := jsonb_build_object(
    'talent', to_jsonb(coalesce(p_talent, '{}')),
    'set', p_set,
    'location', p_location,
    'props', to_jsonb(coalesce(p_props, '{}')),
    'note', trim(coalesce(p_note, '')),
    'by', left(coalesce(nullif(trim(acc.display_name), ''), acc.email), 120),
    'at', now()
  );
  if p_kind = 'concept' then
    update public.concepts set client_picks = picks
    where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id;
  else
    update public.scripts set client_picks = picks
    where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id;
  end if;
  if not found then raise exception 'picks_target_not_found'; end if;
  return picks;
end
$$;

create function public.get_my_picks(p_workspace_id uuid, p_client_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  acc public.client_accounts;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  acc := public.my_client_account(p_workspace_id, p_client_id);
  if acc.id is null then raise exception 'forbidden'; end if;
  return jsonb_build_object(
    'concepts', coalesce((select jsonb_object_agg(c.id, c.client_picks) from public.concepts c
      where c.workspace_id = p_workspace_id and c.client_id = p_client_id and c.client_picks <> '{}'::jsonb), '{}'::jsonb),
    'scripts', coalesce((select jsonb_object_agg(s.id, s.client_picks) from public.scripts s
      where s.workspace_id = p_workspace_id and s.client_id = p_client_id and s.client_picks <> '{}'::jsonb), '{}'::jsonb),
    'sets', coalesce((select jsonb_agg(jsonb_build_object('id', s.id, 'name', s.name, 'notes', s.notes,
        'projectId', s.project_id) order by s.position, s.created_at)
      from public.project_sets s where s.workspace_id = p_workspace_id and s.client_id = p_client_id), '[]'::jsonb)
  );
end
$$;

revoke all on function public.client_set_picks(uuid, text, text, uuid, uuid[], uuid, uuid, uuid[], text) from public, anon;
revoke all on function public.get_my_picks(uuid, text) from public, anon;
grant execute on function public.client_set_picks(uuid, text, text, uuid, uuid[], uuid, uuid, uuid[], text) to authenticated;
grant execute on function public.get_my_picks(uuid, text) to authenticated;

-- ==== 202612200001_writing_space.sql ====
-- The writing space (Heni, 25 Nov 2026): "the client, when he's writing the script or an idea, always has the option
-- on the side: who is the talent in this video, what set, what props. The same on Gecko's side and the client's."
--
-- 1. A shoot plan can name several sets ("sets": an array). The old single "set" stays readable and is kept as the
--    first set, so older readers (shoot days, links) keep working.
-- 2. Sets get photos (paths in the private production bucket, like talent and location photos).
-- 3. The client reads the campaign's sets with its production page, and reads the shoot plan of its ideas and scripts.
-- 4. Ideas get a shoot plan too (talent, sets, props); the old talent column stays in step with it.
-- 5. The client can set the shoot plan of a script or an idea while it's with them (review or changes), and of
--    its own ideas while they're still ideas. Only ids of this client's talent, props and sets are accepted.
-- Changing a shoot plan is logistics: it never makes a new version and never touches an approval.

-- ---------- 1. a shoot plan with several sets ----------

create or replace function public.shoot_plan_ok(p jsonb)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select jsonb_typeof(p) = 'object'
    and (select bool_and(k in ('talent', 'set', 'sets', 'props', 'extraProps')) from jsonb_object_keys(p) as keys(k)) is not false
    and (p->'talent' is null or (jsonb_typeof(p->'talent') = 'array' and jsonb_array_length(p->'talent') <= 12
         and not exists (select 1 from jsonb_array_elements(p->'talent') e where jsonb_typeof(e) <> 'string')))
    and (p->'set' is null or jsonb_typeof(p->'set') in ('string', 'null'))
    and (p->'sets' is null or (jsonb_typeof(p->'sets') = 'array' and jsonb_array_length(p->'sets') <= 12
         and not exists (select 1 from jsonb_array_elements(p->'sets') e where jsonb_typeof(e) <> 'string')))
    and (p->'props' is null or (jsonb_typeof(p->'props') = 'array' and jsonb_array_length(p->'props') <= 30
         and not exists (select 1 from jsonb_array_elements(p->'props') e where jsonb_typeof(e) <> 'string')))
    and (p->'extraProps' is null or (jsonb_typeof(p->'extraProps') = 'string' and length(p->>'extraProps') <= 1000))
$$;

-- Every set a plan names: the "sets" list, or else the old single "set".
create function public.shoot_plan_sets(p jsonb)
returns text[]
language sql
immutable
set search_path = ''
as $$
  select case
    when jsonb_typeof(p->'sets') = 'array' then array(select jsonb_array_elements_text(p->'sets'))
    when coalesce(p->>'set', '') <> '' then array[p->>'set']
    else '{}'::text[]
  end
$$;

-- A plan the client sends names only this client's own talent, props and sets.
create function public.shoot_plan_ids_ok(p_workspace_id uuid, p_client_id text, p jsonb)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.shoot_plan_ok(p)
    and not exists (
      select 1 from jsonb_array_elements_text(coalesce(p->'talent', '[]'::jsonb) || coalesce(p->'props', '[]'::jsonb)) as t(v)
      where not exists (
        select 1 from public.production_options o
        where o.id::text = t.v and o.workspace_id = p_workspace_id and o.client_id = p_client_id))
    and not exists (
      select 1 from unnest(public.shoot_plan_sets(p)) as t(v)
      where not exists (
        select 1 from public.project_sets s
        where s.id::text = t.v and s.workspace_id = p_workspace_id and s.client_id = p_client_id)
      and not exists (
        select 1 from public.production_options o
        where o.id::text = t.v and o.workspace_id = p_workspace_id and o.client_id = p_client_id))
$$;
revoke all on function public.shoot_plan_ids_ok(uuid, text, jsonb) from public, anon, authenticated;

-- The stored form: the sets list, with "set" kept as its first entry for older readers.
create function public.shoot_plan_tidy(p jsonb)
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select (coalesce(p, '{}'::jsonb) - 'set' - 'sets')
    || jsonb_build_object('sets', to_jsonb(public.shoot_plan_sets(coalesce(p, '{}'::jsonb))))
    || case when cardinality(public.shoot_plan_sets(coalesce(p, '{}'::jsonb))) > 0
         then jsonb_build_object('set', (public.shoot_plan_sets(p))[1]) else '{}'::jsonb end
$$;

-- ---------- 2. sets have photos ----------

alter table public.project_sets
  add column photos text[] not null default '{}' check (cardinality(photos) <= 6);

-- Photos sit in this client's folder of the production bucket.
create function public.project_sets_photos_guard()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if exists (select 1 from unnest(new.photos) p
             where p not like new.workspace_id::text || '/' || new.client_id || '/%' or length(p) > 300) then
    raise exception 'invalid_photo';
  end if;
  return new;
end
$$;

create trigger project_sets_photos before insert or update of photos on public.project_sets
  for each row execute function public.project_sets_photos_guard();

create function public.sets_to_json(p_workspace_id uuid, p_client_id text)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', s.id, 'projectId', s.project_id, 'name', s.name, 'notes', s.notes, 'photos', to_jsonb(s.photos),
    'position', s.position
  ) order by s.position, s.name), '[]'::jsonb)
  from public.project_sets s
  where s.workspace_id = p_workspace_id and s.client_id = p_client_id
$$;
revoke all on function public.sets_to_json(uuid, text) from public, anon, authenticated;

-- ---------- 3. the client reads the sets with its production page ----------

create or replace function public.get_my_production(p_workspace_id uuid, p_client_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  acc public.client_accounts;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  acc := public.my_client_account(p_workspace_id, p_client_id);
  if acc.id is null then raise exception 'forbidden'; end if;
  -- Viewers see who and where, not what it costs.
  return public.production_to_json(p_workspace_id, p_client_id, false, acc.role <> 'viewer')
    || jsonb_build_object('sets', public.sets_to_json(p_workspace_id, p_client_id));
end
$$;

-- ---------- 4. ideas have a shoot plan ----------

alter table public.concepts
  add column shoot jsonb not null default '{}'::jsonb check (public.shoot_plan_ok(shoot));

-- Ideas that already named their talent start with it.
update public.concepts set shoot = jsonb_build_object('talent', to_jsonb(talent)) where cardinality(talent) > 0;

-- The talent column follows the plan, so older readers of it stay right.
create function public.concepts_shoot_sync()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.shoot := coalesce(new.shoot, '{}'::jsonb);
  if tg_op = 'INSERT' and not (new.shoot ? 'talent') then
    -- Written with the talent column only (older app): the plan takes it.
    if cardinality(new.talent) > 0 then
      new.shoot := new.shoot || jsonb_build_object('talent', to_jsonb(new.talent));
    end if;
  elsif tg_op = 'INSERT' or new.shoot is distinct from old.shoot then
    new.talent := coalesce(array(select jsonb_array_elements_text(coalesce(new.shoot->'talent', '[]'::jsonb))), '{}');
  elsif new.talent is distinct from old.talent then
    new.shoot := (coalesce(new.shoot, '{}'::jsonb) - 'talent') || jsonb_build_object('talent', to_jsonb(new.talent));
  end if;
  return new;
end
$$;

create trigger concepts_shoot_sync before insert or update of shoot, talent on public.concepts
  for each row execute function public.concepts_shoot_sync();

-- ---------- the client reads the plans ----------

create or replace function public.concept_to_json(c public.concepts)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select jsonb_build_object(
    'id', c.id, 'title', c.title, 'format', c.format, 'hook', c.hook, 'body', c.body, 'refs', c.refs,
    'position', c.position, 'fromClient', c.from_client, 'status', c.status, 'version', c.version,
    'approvedVersion', c.approved_version, 'approvedAt', c.approved_at, 'approvedBy', c.approved_by,
    'authorName', c.author_name, 'createdAt', c.created_at, 'updatedAt', c.updated_at,
    'projectId', c.project_id, 'talent', to_jsonb(c.talent), 'shoot', c.shoot,
    'notes', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', n.id, 'kind', n.kind, 'fromClient', n.from_client, 'authorName', n.author_name,
        'body', n.body, 'version', n.version, 'createdAt', n.created_at
      ) order by n.created_at)
      from public.concept_notes n where n.concept_id = c.id
    ), '[]'::jsonb)
  )
$$;

create or replace function public.script_to_json(s public.scripts)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select public.script_content(s) || jsonb_build_object(
    'id', s.id, 'conceptId', s.concept_id, 'position', s.position, 'status', s.status, 'version', s.version,
    'hook', s.hook, 'approvedVersion', s.approved_version, 'approvedAt', s.approved_at, 'approvedBy', s.approved_by,
    'authorName', s.author_name, 'createdAt', s.created_at, 'updatedAt', s.updated_at,
    'writtenBy', s.written_by, 'mine', s.created_by = (select auth.uid()),
    'projectId', s.project_id, 'shoot', s.shoot,
    'previous', (
      select v.content from public.script_versions v
      where v.script_id = s.id and v.version < s.version
      order by v.version desc limit 1
    ),
    'notes', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', n.id, 'kind', n.kind, 'line', n.line, 'hook', n.hook, 'fromClient', n.from_client,
        'authorName', n.author_name, 'body', n.body, 'version', n.version, 'createdAt', n.created_at
      ) order by n.created_at)
      from public.script_notes n where n.script_id = s.id
    ), '[]'::jsonb)
  )
$$;

-- ---------- 5. the client sets the plans ----------

-- A script's plan, while the script is with the client (review or changes).
create function public.client_set_script_shoot(p_workspace_id uuid, p_client_id text, p_id uuid, p_shoot jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  acc public.client_accounts;
  s public.scripts%rowtype;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  acc := public.my_client_account(p_workspace_id, p_client_id);
  if acc.id is null then raise exception 'forbidden'; end if;
  if acc.role not in ('owner', 'approver') then raise exception 'writer_only'; end if;
  if p_shoot is null or not public.shoot_plan_ids_ok(p_workspace_id, p_client_id, p_shoot) then
    raise exception 'invalid_shoot_plan';
  end if;
  update public.scripts set shoot = public.shoot_plan_tidy(p_shoot)
  where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id and status in ('review', 'changes')
  returning * into s;
  if not found then raise exception 'script_locked'; end if;
  return public.script_to_json(s);
end
$$;
revoke all on function public.client_set_script_shoot(uuid, text, uuid, jsonb) from public, anon;
grant execute on function public.client_set_script_shoot(uuid, text, uuid, jsonb) to authenticated;

-- The plan of an idea: one the client added, while it's still theirs (status idea), or one Gecko sent them that
-- they're reviewing (review or changes). Owners and approvers only.
create function public.client_set_idea_shoot(p_workspace_id uuid, p_client_id text, p_id uuid, p_shoot jsonb)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  acc public.client_accounts;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  acc := public.my_client_account(p_workspace_id, p_client_id);
  if acc.id is null then raise exception 'forbidden'; end if;
  if acc.role not in ('owner', 'approver') then raise exception 'writer_only'; end if;
  if p_shoot is null or not public.shoot_plan_ids_ok(p_workspace_id, p_client_id, p_shoot) then
    raise exception 'invalid_shoot_plan';
  end if;
  update public.concepts set shoot = public.shoot_plan_tidy(p_shoot)
  where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id
    and ((from_client and status = 'idea' and created_by = (select auth.uid())) or status in ('review', 'changes'));
  if not found then raise exception 'invalid_idea'; end if;
end
$$;
revoke all on function public.client_set_idea_shoot(uuid, text, uuid, jsonb) from public, anon;
grant execute on function public.client_set_idea_shoot(uuid, text, uuid, jsonb) to authenticated;

-- ---------- shoot days name every set ----------

create or replace function public.shoot_reel_to_json(r public.shoot_day_reels, s public.scripts, p_team boolean)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select jsonb_build_object(
    'id', r.id, 'scriptId', s.id, 'title', s.title, 'style', s.style, 'seconds', s.seconds,
    'scriptStatus', s.status, 'position', r.position, 'slot', r.slot, 'status', r.status, 'note', r.note,
    'linesDone', to_jsonb(r.lines_done), 'lineChanges', r.line_changes,
    'updatedBy', r.updated_by_name, 'updatedAt', r.updated_at,
    -- The client reads the lines once the script has been sent to them.
    'shared', p_team or s.status in ('review', 'changes', 'approved'),
    'hooks', case when p_team or s.status in ('review', 'changes', 'approved') then s.hooks else '[]'::jsonb end,
    'beats', case when p_team or s.status in ('review', 'changes', 'approved') then s.beats else '[]'::jsonb end,
    'cta', case when p_team or s.status in ('review', 'changes', 'approved') then s.cta else '' end,
    'hook', s.hook,
    'talent', coalesce((
      select jsonb_agg(coalesce(o.name, t.v) order by t.n)
      from jsonb_array_elements_text(coalesce(s.shoot->'talent', '[]'::jsonb)) with ordinality as t(v, n)
      left join public.production_options o on o.id::text = t.v and o.workspace_id = s.workspace_id
    ), '[]'::jsonb),
    -- One line, every set in the plan's order.
    'set', (
      select string_agg(coalesce(ps.name, o.name, x.v), ' · ' order by x.n)
      from unnest(public.shoot_plan_sets(s.shoot)) with ordinality as x(v, n)
      left join public.project_sets ps on ps.id::text = x.v and ps.workspace_id = s.workspace_id
      left join public.production_options o on o.id::text = x.v and o.workspace_id = s.workspace_id
      where x.v <> ''
    ),
    'props', coalesce((
      select jsonb_agg(coalesce(o.name, t.v) order by t.n)
      from jsonb_array_elements_text(coalesce(s.shoot->'props', '[]'::jsonb)) with ordinality as t(v, n)
      left join public.production_options o on o.id::text = t.v and o.workspace_id = s.workspace_id
    ), '[]'::jsonb),
    'extraProps', case when p_team then coalesce(s.shoot->>'extraProps', '') else '' end
  )
$$;

-- ==== 202612210001_always_editable.sql ====
-- Always editable (Heni, 26 Nov 2026: "can we always always even after gecko or heni or client approves idea or
-- script have the option to edit the scripts and sets and talents at all time?").
--
-- The client (owners and approvers) can now edit, at any stage once it's shared with them:
-- 1. A script's words: Gecko's or their own, in review, changes or approved. Editing an approved script makes a new
--    version and sends it back for one approval (to the client for Gecko's scripts, to Gecko for the client's),
--    with a note in the history so the team sees it. The approved version stays in the version history.
-- 2. An idea's words, hook and format: their own ideas at any stage, and Gecko's ideas in review, changes or
--    approved. Same rule: an approved idea whose words or hook change goes back for one approval, with a note.
-- 3. Talent, sets and props on any shared script or idea, approved ones included. That's logistics: no new
--    version, nothing to re-approve.
-- 4. Which idea a script comes from, on any shared script.
-- Drafts Gecko hasn't shared stay Gecko's. Viewers still read only.
--
-- Expand only: the app that is live today keeps calling the old functions (client_write_script, client_save_idea,
-- client_set_idea_details, client_set_*_shoot, client_set_script_idea) with their old rules, untouched. The new
-- app calls the client_edit_* functions below. The old ones can go in a later contract step.

create function public.client_edit_script(
  p_workspace_id uuid, p_client_id text, p_id uuid, p_title text, p_seconds integer, p_goal text,
  p_hooks jsonb, p_beats jsonb, p_cta text, p_treatment jsonb, p_style text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  acc public.client_accounts;
  s public.scripts%rowtype;
  who text;
  next_content jsonb;
  was_approved boolean;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  acc := public.my_client_account(p_workspace_id, p_client_id);
  if acc.id is null then raise exception 'forbidden'; end if;
  if acc.role not in ('owner', 'approver') then raise exception 'writer_only'; end if;
  who := left(coalesce(nullif(trim(acc.display_name), ''), acc.email), 120);
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('gecko.write.' || acc.id::text, 0));
  begin
    if p_id is null then raise exception 'script_locked'; end if;
    select * into s from public.scripts
    where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id for update;
    -- Any script the client can see: theirs, or Gecko's once shared (review, changes, approved).
    if not found or (s.written_by <> 'client' and s.status not in ('review', 'changes', 'approved')) then
      raise exception 'script_locked';
    end if;
    was_approved := s.status = 'approved';
    next_content := jsonb_build_object(
      'title', trim(coalesce(p_title, '')), 'style', coalesce(p_style, s.style), 'seconds', coalesce(p_seconds, 30),
      'goal', trim(coalesce(p_goal, '')), 'hooks', coalesce(p_hooks, '[]'), 'beats', coalesce(p_beats, '[]'),
      'cta', trim(coalesce(p_cta, '')), 'treatment', coalesce(p_treatment, '{}'));
    if next_content is distinct from public.script_content(s) then
      update public.scripts set title = next_content->>'title', style = next_content->>'style', seconds = (next_content->>'seconds')::integer,
        goal = next_content->>'goal', hooks = next_content->'hooks', beats = next_content->'beats',
        cta = next_content->>'cta', treatment = next_content->'treatment',
        version = s.version + 1, status = 'review',
        approved_version = null, approved_at = null, approved_by = null,
        author_name = case when s.written_by = 'client' then who else s.author_name end
      where id = s.id returning * into s;
      -- The edit shows in the history and reaches the team: always on Gecko's scripts, and on the client's own
      -- when it was already approved.
      if s.written_by <> 'client' or was_approved then
        insert into public.script_notes(workspace_id, client_id, script_id, kind, from_client, author_user, author_name, body, version)
        values (p_workspace_id, p_client_id, s.id, 'comment', true, (select auth.uid()), who,
          case when was_approved
            then format('Edited the approved script (version %s). It needs one more approval.', s.version)
            else format('Edited the script (version %s).', s.version) end,
          s.version);
      end if;
    end if;
  exception when check_violation then
    raise exception 'invalid_script';
  end;
  return public.script_to_json(s);
end
$$;

create function public.client_edit_script_shoot(p_workspace_id uuid, p_client_id text, p_id uuid, p_shoot jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  acc public.client_accounts;
  s public.scripts%rowtype;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  acc := public.my_client_account(p_workspace_id, p_client_id);
  if acc.id is null then raise exception 'forbidden'; end if;
  if acc.role not in ('owner', 'approver') then raise exception 'writer_only'; end if;
  if p_shoot is null or not public.shoot_plan_ids_ok(p_workspace_id, p_client_id, p_shoot) then
    raise exception 'invalid_shoot_plan';
  end if;
  update public.scripts set shoot = public.shoot_plan_tidy(p_shoot)
  where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id
    and (written_by = 'client' or status in ('review', 'changes', 'approved'))
  returning * into s;
  if not found then raise exception 'script_locked'; end if;
  return public.script_to_json(s);
end
$$;

create function public.client_edit_script_idea(
  p_workspace_id uuid, p_client_id text, p_script_id uuid, p_concept_id uuid
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  acc public.client_accounts;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  acc := public.my_client_account(p_workspace_id, p_client_id);
  if acc.id is null then raise exception 'forbidden'; end if;
  if acc.role not in ('owner', 'approver') then raise exception 'writer_only'; end if;
  if p_concept_id is not null and not exists (
    select 1 from public.concepts c
    where c.id = p_concept_id and c.workspace_id = p_workspace_id and c.client_id = p_client_id
      and c.status = 'approved'
  ) then
    raise exception 'concept_not_found';
  end if;
  update public.scripts set concept_id = p_concept_id
  where id = p_script_id and workspace_id = p_workspace_id and client_id = p_client_id
    and (written_by = 'client' or status in ('review', 'changes', 'approved'));
  if not found then raise exception 'script_locked'; end if;
end
$$;

-- An idea the client may edit: their own (any stage), or Gecko's once shared, by an owner or approver.
create function public.client_may_edit_idea(c public.concepts, acc public.client_accounts)
returns boolean
language sql
stable
set search_path = ''
as $$
  select (c.from_client and c.created_by = (select auth.uid()))
      or (acc.role in ('owner', 'approver') and c.status in ('review', 'changes', 'approved'))
$$;
revoke all on function public.client_may_edit_idea(public.concepts, public.client_accounts) from public, anon;

create function public.client_edit_idea(
  p_workspace_id uuid, p_client_id text, p_id uuid, p_title text, p_body text, p_refs text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  acc public.client_accounts;
  c public.concepts%rowtype;
  who text;
  was_approved boolean;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  acc := public.my_client_account(p_workspace_id, p_client_id);
  if acc.id is null then raise exception 'forbidden'; end if;
  if p_title is null or length(trim(p_title)) not between 1 and 160
     or coalesce(length(p_body), 0) > 10000 or coalesce(length(p_refs), 0) > 2000 then
    raise exception 'invalid_idea';
  end if;
  who := left(coalesce(nullif(trim(acc.display_name), ''), acc.email), 120);
  if p_id is null then raise exception 'invalid_idea'; end if;

  select * into c from public.concepts
  where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id for update;
  if not found or not public.client_may_edit_idea(c, acc) then raise exception 'invalid_idea'; end if;
  if (trim(p_title), coalesce(p_body, ''), coalesce(p_refs, '')) is not distinct from (c.title, c.body, c.refs) then
    return public.concept_to_json(c);
  end if;
  was_approved := c.status = 'approved';
  update public.concepts set title = trim(p_title), body = coalesce(p_body, ''), refs = coalesce(p_refs, ''),
    version = version + 1,
    status = case when c.status = 'idea' then 'idea' else 'review' end,
    approved_version = null, approved_at = null, approved_by = null
  where id = c.id
  returning * into c;
  if not c.from_client or was_approved then
    insert into public.concept_notes(workspace_id, client_id, concept_id, kind, from_client, author_user, author_name, body, version)
    values (p_workspace_id, p_client_id, c.id, 'comment', true, (select auth.uid()), who,
      case when was_approved
        then format('Edited the approved idea (version %s). It needs one more approval.', c.version)
        else format('Edited the idea (version %s).', c.version) end,
      c.version);
  end if;
  return public.concept_to_json(c);
end
$$;

create function public.client_edit_idea_details(
  p_workspace_id uuid, p_client_id text, p_id uuid, p_hook text, p_format text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  acc public.client_accounts;
  c public.concepts%rowtype;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  acc := public.my_client_account(p_workspace_id, p_client_id);
  if acc.id is null then raise exception 'forbidden'; end if;
  if coalesce(length(p_hook), 0) > 200 or coalesce(p_format, 'reel') not in ('reel', 'carousel', 'static', 'other') then
    raise exception 'invalid_idea';
  end if;
  select * into c from public.concepts
  where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id for update;
  if not found or not public.client_may_edit_idea(c, acc) then raise exception 'invalid_idea'; end if;
  if (trim(coalesce(p_hook, '')), coalesce(p_format, c.format)) is not distinct from (c.hook, c.format) then return; end if;
  update public.concepts set hook = trim(coalesce(p_hook, '')), format = coalesce(p_format, format)
  where id = c.id;
  -- A new hook on an approved idea is a new version too.
  if c.status = 'approved' then
    update public.concepts set status = 'review', version = version + 1,
      approved_version = null, approved_at = null, approved_by = null
    where id = c.id returning * into c;
    insert into public.concept_notes(workspace_id, client_id, concept_id, kind, from_client, author_user, author_name, body, version)
    values (p_workspace_id, p_client_id, c.id, 'comment', true, (select auth.uid()),
      left(coalesce(nullif(trim(acc.display_name), ''), acc.email), 120),
      format('Changed the hook of the approved idea (version %s). It needs one more approval.', c.version), c.version);
  end if;
end
$$;

create function public.client_edit_idea_shoot(p_workspace_id uuid, p_client_id text, p_id uuid, p_shoot jsonb)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  acc public.client_accounts;
  c public.concepts%rowtype;
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  acc := public.my_client_account(p_workspace_id, p_client_id);
  if acc.id is null then raise exception 'forbidden'; end if;
  if acc.role not in ('owner', 'approver') then raise exception 'writer_only'; end if;
  if p_shoot is null or not public.shoot_plan_ids_ok(p_workspace_id, p_client_id, p_shoot) then
    raise exception 'invalid_shoot_plan';
  end if;
  select * into c from public.concepts
  where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id for update;
  if not found or not public.client_may_edit_idea(c, acc) then raise exception 'invalid_idea'; end if;
  update public.concepts set shoot = public.shoot_plan_tidy(p_shoot) where id = c.id;
end
$$;

revoke all on function public.client_edit_script(uuid, text, uuid, text, integer, text, jsonb, jsonb, text, jsonb, text) from public, anon;
revoke all on function public.client_edit_script_shoot(uuid, text, uuid, jsonb) from public, anon;
revoke all on function public.client_edit_script_idea(uuid, text, uuid, uuid) from public, anon;
revoke all on function public.client_edit_idea(uuid, text, uuid, text, text, text) from public, anon;
revoke all on function public.client_edit_idea_details(uuid, text, uuid, text, text) from public, anon;
revoke all on function public.client_edit_idea_shoot(uuid, text, uuid, jsonb) from public, anon;
grant execute on function public.client_edit_script(uuid, text, uuid, text, integer, text, jsonb, jsonb, text, jsonb, text) to authenticated;
grant execute on function public.client_edit_script_shoot(uuid, text, uuid, jsonb) to authenticated;
grant execute on function public.client_edit_script_idea(uuid, text, uuid, uuid) to authenticated;
grant execute on function public.client_edit_idea(uuid, text, uuid, text, text, text) to authenticated;
grant execute on function public.client_edit_idea_details(uuid, text, uuid, text, text) to authenticated;
grant execute on function public.client_edit_idea_shoot(uuid, text, uuid, jsonb) to authenticated;

-- ==== 202612220001_shoot_day_assistant.sql ====
-- The shoot day as the team's assistant on set (first campaign shoot, 6 Dec 2026).
--
-- On each day:
--   schedule    the plan hour by hour: scenes, breaks, set-ups, moves, each ticked when it's done.
--               Everyone on the day reads it (team, client, crew links); only the team changes it.
--   essentials  what people need to find and live on the set: keys, parking, wifi, food, wardrobe, rules,
--               power, who to call. Everyone reads it; only the team changes it.
--   ledger      the money of the day: what is paid, to whom, how, and whether it's done. Team only: the
--               client and crew links never see it.
-- On each reel:
--   line_shots  the shots picked for each line of the script from the shot library (the app holds the
--               drawings): { "beat-2": ["wide", "ots"] }. Whoever may tick a reel may pick shots.
-- On each script:
--   script_links  documents for a reel: a shot list page, a moodboard, a reference video. Team only.
--
-- Everything here is added; nothing existing is removed or renamed.

-- ---------- checks ----------

create function public.shoot_line_shots_ok(p jsonb)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select jsonb_typeof(p) = 'object'
    and (select count(*) from jsonb_object_keys(p)) <= 120
    and not exists (
      select 1 from jsonb_each(p) e
      where e.key !~ '^(hook-[0-2]|beat-[0-9]{1,2}|cta)$'
        or jsonb_typeof(e.value) <> 'array' or jsonb_array_length(e.value) > 6
        or exists (
          select 1 from jsonb_array_elements(e.value) v
          where jsonb_typeof(v) <> 'string' or (v #>> '{}') !~ '^[a-z0-9-]{1,40}$'
        )
    )
$$;

create function public.shoot_schedule_ok(p jsonb)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select jsonb_typeof(p) = 'array' and jsonb_array_length(p) <= 80
    and not exists (
      select 1 from jsonb_array_elements(p) b
      where jsonb_typeof(b) <> 'object'
        or exists (select 1 from jsonb_object_keys(b) k
                   where k not in ('id', 'time', 'end', 'title', 'kind', 'reelIds', 'note', 'done'))
        or (b ? 'id' and (jsonb_typeof(b->'id') <> 'string' or length(b->>'id') > 40))
        or (b ? 'time' and (jsonb_typeof(b->'time') <> 'string' or (b->>'time') !~ '^([01][0-9]|2[0-3]):[0-5][0-9]$|^$'))
        or (b ? 'end' and (jsonb_typeof(b->'end') <> 'string' or (b->>'end') !~ '^([01][0-9]|2[0-3]):[0-5][0-9]$|^$'))
        or (b ? 'title' and (jsonb_typeof(b->'title') <> 'string' or length(b->>'title') > 120))
        or (b ? 'kind' and (b->>'kind') not in ('scene', 'break', 'setup', 'move', 'other'))
        or (b ? 'note' and (jsonb_typeof(b->'note') <> 'string' or length(b->>'note') > 400))
        or (b ? 'done' and jsonb_typeof(b->'done') <> 'boolean')
        or (b ? 'reelIds' and (jsonb_typeof(b->'reelIds') <> 'array' or jsonb_array_length(b->'reelIds') > 20
            or exists (select 1 from jsonb_array_elements(b->'reelIds') r
                       where jsonb_typeof(r) <> 'string' or length(r #>> '{}') > 40)))
    )
$$;

create function public.shoot_essentials_ok(p jsonb)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select jsonb_typeof(p) = 'object'
    and not exists (
      select 1 from jsonb_each(p) e
      where e.key not in ('keys', 'parking', 'wifi', 'food', 'wardrobe', 'rules', 'power', 'contact')
        or jsonb_typeof(e.value) <> 'string' or length(e.value #>> '{}') > 400
    )
$$;

create function public.shoot_ledger_ok(p jsonb)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select jsonb_typeof(p) = 'array' and jsonb_array_length(p) <= 100
    and not exists (
      select 1 from jsonb_array_elements(p) m
      where jsonb_typeof(m) <> 'object'
        or exists (select 1 from jsonb_object_keys(m) k
                   where k not in ('id', 'label', 'amount', 'to', 'method', 'paid', 'note', 'kind'))
        or (m ? 'id' and (jsonb_typeof(m->'id') <> 'string' or length(m->>'id') > 40))
        or (m ? 'label' and (jsonb_typeof(m->'label') <> 'string' or length(m->>'label') > 120))
        or (m ? 'to' and (jsonb_typeof(m->'to') <> 'string' or length(m->>'to') > 120))
        or (m ? 'note' and (jsonb_typeof(m->'note') <> 'string' or length(m->>'note') > 300))
        or (m ? 'amount' and (jsonb_typeof(m->'amount') <> 'number'
            or (m->>'amount')::numeric < 0 or (m->>'amount')::numeric > 10000000))
        or (m ? 'method' and (m->>'method') not in ('cash', 'transfer', 'card', 'other'))
        or (m ? 'kind' and (m->>'kind') not in ('cost', 'income'))
        or (m ? 'paid' and jsonb_typeof(m->'paid') <> 'boolean')
    )
$$;

-- ---------- columns ----------

alter table public.shoot_day_reels
  add column line_shots jsonb not null default '{}'::jsonb check (public.shoot_line_shots_ok(line_shots));

alter table public.shoot_days
  add column schedule jsonb not null default '[]'::jsonb check (public.shoot_schedule_ok(schedule)),
  add column essentials jsonb not null default '{}'::jsonb check (public.shoot_essentials_ok(essentials)),
  add column ledger jsonb not null default '[]'::jsonb check (public.shoot_ledger_ok(ledger));

-- ---------- documents for a reel ----------

create table public.script_links (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null,
  client_id text not null,
  script_id uuid not null references public.scripts(id) on delete cascade,
  label text not null check (length(trim(label)) between 1 and 120),
  -- A full address, or a page of this app ("/pages/<id>").
  url text not null check (length(url) <= 1000 and (url ~* '^https?://\S+$' or url ~ '^/[A-Za-z0-9/_?=&.#%-]*$')),
  author_name text not null default '' check (length(author_name) <= 120),
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  -- Removed links stay, out of sight, like everything else in Gecko.
  removed_at timestamptz,
  foreign key (workspace_id, client_id) references public.clients(workspace_id, id) on delete cascade
);

create index script_links_script on public.script_links(script_id, created_at);
create index script_links_client on public.script_links(workspace_id, client_id);

alter table public.script_links enable row level security;
revoke all on public.script_links from public, anon, authenticated;

-- The team with access to the client, never during View as client.
create function public.script_links_actor(p_workspace_id uuid, p_client_id text)
returns text
language plpgsql
stable
set search_path = ''
as $$
begin
  if (select auth.uid()) is null then raise exception 'authentication_required'; end if;
  if coalesce(current_setting('gecko.preview', true), '') <> ''
     or coalesce(public.member_role(p_workspace_id), '') = ''
     or not public.has_client_access(p_workspace_id, p_client_id) then
    raise exception 'forbidden';
  end if;
  return coalesce(public.my_member_name(p_workspace_id), 'Gecko');
end
$$;

revoke all on function public.script_links_actor(uuid, text) from public, anon, authenticated;

create function public.get_script_links(p_workspace_id uuid, p_client_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform public.script_links_actor(p_workspace_id, p_client_id);
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', l.id, 'scriptId', l.script_id, 'label', l.label, 'url', l.url,
      'authorName', l.author_name, 'createdAt', l.created_at
    ) order by l.created_at)
    from public.script_links l
    join public.scripts s on s.id = l.script_id
    where l.workspace_id = p_workspace_id and l.client_id = p_client_id and l.removed_at is null
  ), '[]'::jsonb);
end
$$;

create function public.add_script_link(p_workspace_id uuid, p_client_id text, p_script_id uuid, p_label text, p_url text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  who text := public.script_links_actor(p_workspace_id, p_client_id);
  v_id uuid;
begin
  if not exists (select 1 from public.scripts s
                 where s.id = p_script_id and s.workspace_id = p_workspace_id and s.client_id = p_client_id) then
    raise exception 'script_not_found';
  end if;
  if (select count(*) from public.script_links where script_id = p_script_id and removed_at is null) >= 20 then
    raise exception 'too_many_links';
  end if;
  begin
    insert into public.script_links (workspace_id, client_id, script_id, label, url, author_name, created_by)
    values (p_workspace_id, p_client_id, p_script_id, trim(coalesce(p_label, '')), trim(coalesce(p_url, '')),
      left(who, 120), (select auth.uid()))
    returning id into v_id;
  exception when check_violation or not_null_violation then
    raise exception 'invalid_link';
  end;
  return v_id;
end
$$;

create function public.remove_script_link(p_workspace_id uuid, p_client_id text, p_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform public.script_links_actor(p_workspace_id, p_client_id);
  update public.script_links set removed_at = now()
  where id = p_id and workspace_id = p_workspace_id and client_id = p_client_id and removed_at is null;
  if not found then raise exception 'link_not_found'; end if;
end
$$;

revoke all on function public.get_script_links(uuid, text), public.add_script_link(uuid, text, uuid, text, text),
  public.remove_script_link(uuid, text, uuid) from public, anon;
grant execute on function public.get_script_links(uuid, text), public.add_script_link(uuid, text, uuid, text, text),
  public.remove_script_link(uuid, text, uuid) to authenticated;

-- ---------- reading ----------

-- As before (202612200001), plus the shots picked for each line.
create or replace function public.shoot_reel_to_json(r public.shoot_day_reels, s public.scripts, p_team boolean)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select jsonb_build_object(
    'id', r.id, 'scriptId', s.id, 'title', s.title, 'style', s.style, 'seconds', s.seconds,
    'scriptStatus', s.status, 'position', r.position, 'slot', r.slot, 'status', r.status, 'note', r.note,
    'linesDone', to_jsonb(r.lines_done), 'lineChanges', r.line_changes, 'lineShots', r.line_shots,
    'updatedBy', r.updated_by_name, 'updatedAt', r.updated_at,
    -- The client reads the lines once the script has been sent to them.
    'shared', p_team or s.status in ('review', 'changes', 'approved'),
    'hooks', case when p_team or s.status in ('review', 'changes', 'approved') then s.hooks else '[]'::jsonb end,
    'beats', case when p_team or s.status in ('review', 'changes', 'approved') then s.beats else '[]'::jsonb end,
    'cta', case when p_team or s.status in ('review', 'changes', 'approved') then s.cta else '' end,
    'hook', s.hook,
    'talent', coalesce((
      select jsonb_agg(coalesce(o.name, t.v) order by t.n)
      from jsonb_array_elements_text(coalesce(s.shoot->'talent', '[]'::jsonb)) with ordinality as t(v, n)
      left join public.production_options o on o.id::text = t.v and o.workspace_id = s.workspace_id
    ), '[]'::jsonb),
    -- One line, every set in the plan's order.
    'set', (
      select string_agg(coalesce(ps.name, o.name, x.v), ' · ' order by x.n)
      from unnest(public.shoot_plan_sets(s.shoot)) with ordinality as x(v, n)
      left join public.project_sets ps on ps.id::text = x.v and ps.workspace_id = s.workspace_id
      left join public.production_options o on o.id::text = x.v and o.workspace_id = s.workspace_id
      where x.v <> ''
    ),
    'props', coalesce((
      select jsonb_agg(coalesce(o.name, t.v) order by t.n)
      from jsonb_array_elements_text(coalesce(s.shoot->'props', '[]'::jsonb)) with ordinality as t(v, n)
      left join public.production_options o on o.id::text = t.v and o.workspace_id = s.workspace_id
    ), '[]'::jsonb),
    'extraProps', case when p_team then coalesce(s.shoot->>'extraProps', '') else '' end
  )
$$;

-- As before (202611230001), plus the schedule and the essentials for everyone, and the money for the team.
create or replace function public.shoot_day_to_json(d public.shoot_days, p_team boolean)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select jsonb_build_object(
    'id', d.id, 'day', d.day, 'title', d.title, 'projectId', d.project_id,
    'callTime', to_char(d.call_time, 'HH24:MI'), 'wrapTime', to_char(d.wrap_time, 'HH24:MI'),
    'place', d.place, 'address', d.address, 'mapLink', d.map_link, 'notes', d.notes, 'state', d.state,
    'privateNotes', case when p_team then d.private_notes else null end,
    'schedule', d.schedule,
    'essentials', d.essentials,
    'ledger', case when p_team then d.ledger else null end,
    'authorName', d.author_name, 'createdAt', d.created_at, 'updatedAt', d.updated_at,
    'reels', coalesce((
      select jsonb_agg(public.shoot_reel_to_json(r, s, p_team) order by r.position, r.created_at)
      from public.shoot_day_reels r join public.scripts s on s.id = r.script_id
      where r.day_id = d.id and r.removed_at is null
    ), '[]'::jsonb),
    'people', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', p.id, 'name', p.name, 'role', p.role, 'side', p.side,
        'callTime', to_char(p.call_time, 'HH24:MI'),
        'phone', case when p_team then p.phone else null end
      ) order by p.position, p.created_at)
      from public.shoot_day_people p where p.day_id = d.id and p.removed_at is null
    ), '[]'::jsonb),
    'log', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', l.id, 'body', l.body, 'fromClient', l.from_client, 'authorName', l.author_name,
        'createdAt', l.created_at
      ) order by l.created_at desc)
      from (
        select * from public.shoot_day_log x where x.day_id = d.id order by x.created_at desc limit 100
      ) l
    ), '[]'::jsonb)
  )
$$;

-- ---------- on the day ----------

-- As before (202611210001), plus lineShots.
create or replace function public.update_shoot_reel(p_workspace_id uuid, p_client_id text, p_id uuid, p_changes jsonb)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor jsonb := public.shoot_actor(p_workspace_id, p_client_id, 'tick');
begin
  if p_changes is null or jsonb_typeof(p_changes) <> 'object'
     or (p_changes ? 'linesDone' and jsonb_typeof(p_changes->'linesDone') <> 'array') then
    raise exception 'invalid_reel';
  end if;
  begin
    update public.shoot_day_reels r set
      status = coalesce(p_changes->>'status', r.status),
      note = case when p_changes ? 'note' then trim(coalesce(p_changes->>'note', '')) else r.note end,
      slot = case when p_changes ? 'slot' then trim(coalesce(p_changes->>'slot', '')) else r.slot end,
      lines_done = case when p_changes ? 'linesDone'
        then array(select distinct x from jsonb_array_elements_text(p_changes->'linesDone') x order by x)
        else r.lines_done end,
      line_changes = case when p_changes ? 'lineChanges' then p_changes->'lineChanges' else r.line_changes end,
      line_shots = case when p_changes ? 'lineShots' then p_changes->'lineShots' else r.line_shots end,
      updated_by_name = actor->>'who', updated_at = now()
    where r.id = p_id and r.workspace_id = p_workspace_id and r.client_id = p_client_id and r.removed_at is null
      and exists (select 1 from public.shoot_days d where d.id = r.day_id and d.removed_at is null);
    if not found then raise exception 'reel_not_found'; end if;
  exception when check_violation or not_null_violation or invalid_text_representation
    or invalid_parameter_value then
    raise exception 'invalid_reel';
  end;
end
$$;

-- As before (202611260001), plus lineShots.
create or replace function public.update_shoot_reel_by_link(p_token text, p_id uuid, p_changes jsonb)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  l public.shoot_day_links := public.shoot_link_for(p_token);
begin
  if l.id is null then raise exception 'link_expired'; end if;
  if p_changes is null or jsonb_typeof(p_changes) <> 'object'
     or (p_changes ? 'linesDone' and jsonb_typeof(p_changes->'linesDone') <> 'array') then
    raise exception 'invalid_reel';
  end if;
  begin
    update public.shoot_day_reels r set
      status = coalesce(p_changes->>'status', r.status),
      note = case when p_changes ? 'note' then trim(coalesce(p_changes->>'note', '')) else r.note end,
      lines_done = case when p_changes ? 'linesDone'
        then array(select distinct x from jsonb_array_elements_text(p_changes->'linesDone') x order by x)
        else r.lines_done end,
      line_changes = case when p_changes ? 'lineChanges' then p_changes->'lineChanges' else r.line_changes end,
      line_shots = case when p_changes ? 'lineShots' then p_changes->'lineShots' else r.line_shots end,
      updated_by_name = left(l.label, 120), updated_at = now()
    where r.id = p_id and r.day_id = l.day_id and r.removed_at is null;
    if not found then raise exception 'reel_not_found'; end if;
  exception when check_violation or not_null_violation or invalid_text_representation
    or invalid_parameter_value then
    raise exception 'invalid_reel';
  end;
end
$$;

-- The schedule, the essentials and the money of a day. Any key left out stays as it is.
-- The team only (anyone on it who may tick the day): the client and crew links read the first two.
create function public.save_shoot_day_extras(p_workspace_id uuid, p_client_id text, p_day_id uuid, p_extras jsonb)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor jsonb := public.shoot_actor(p_workspace_id, p_client_id, 'tick');
begin
  if not (actor->>'team')::boolean then raise exception 'forbidden'; end if;
  if p_extras is null or jsonb_typeof(p_extras) <> 'object'
     or exists (select 1 from jsonb_object_keys(p_extras) k where k not in ('schedule', 'essentials', 'ledger')) then
    raise exception 'invalid_shoot_day';
  end if;
  begin
    update public.shoot_days d set
      schedule = case when p_extras ? 'schedule' then p_extras->'schedule' else d.schedule end,
      essentials = case when p_extras ? 'essentials' then p_extras->'essentials' else d.essentials end,
      ledger = case when p_extras ? 'ledger' then p_extras->'ledger' else d.ledger end,
      updated_at = now()
    where d.id = p_day_id and d.workspace_id = p_workspace_id and d.client_id = p_client_id and d.removed_at is null;
    if not found then raise exception 'shoot_day_not_found'; end if;
  exception when check_violation or not_null_violation or invalid_text_representation
    or invalid_parameter_value then
    raise exception 'invalid_shoot_day';
  end;
end
$$;

revoke all on function public.save_shoot_day_extras(uuid, text, uuid, jsonb) from public, anon;
grant execute on function public.save_shoot_day_extras(uuid, text, uuid, jsonb) to authenticated;

-- ==== 202612230001_shoot_broll.sql ====
-- B-roll for the shoot day: the shots the edit and the trend videos need beyond the script lines
-- (every product in use, before and after per room, textures, the pack), ticked when they're in the can.
-- Everyone on the day reads the list; the team changes it and ticks it, like the schedule (202612220001).
-- Each item: { id, title, group, shot (an id from the app's shot library, or ""), done, note }.
-- Everything here is added; nothing existing is removed or renamed.

create function public.shoot_broll_ok(p jsonb)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select jsonb_typeof(p) = 'array' and jsonb_array_length(p) <= 200
    and not exists (
      select 1 from jsonb_array_elements(p) b
      where jsonb_typeof(b) <> 'object'
        or exists (select 1 from jsonb_object_keys(b) k
                   where k not in ('id', 'title', 'group', 'shot', 'done', 'note'))
        or (b ? 'id' and (jsonb_typeof(b->'id') <> 'string' or length(b->>'id') > 40))
        or (b ? 'title' and (jsonb_typeof(b->'title') <> 'string' or length(b->>'title') > 160))
        or (b ? 'group' and (jsonb_typeof(b->'group') <> 'string' or length(b->>'group') > 60))
        or (b ? 'shot' and (jsonb_typeof(b->'shot') <> 'string' or (b->>'shot') !~ '^([a-z0-9-]{1,40})?$'))
        or (b ? 'note' and (jsonb_typeof(b->'note') <> 'string' or length(b->>'note') > 300))
        or (b ? 'done' and jsonb_typeof(b->'done') <> 'boolean')
    )
$$;

alter table public.shoot_days
  add column broll jsonb not null default '[]'::jsonb check (public.shoot_broll_ok(broll));

create or replace function public.shoot_day_to_json(d public.shoot_days, p_team boolean)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select jsonb_build_object(
    'id', d.id, 'day', d.day, 'title', d.title, 'projectId', d.project_id,
    'callTime', to_char(d.call_time, 'HH24:MI'), 'wrapTime', to_char(d.wrap_time, 'HH24:MI'),
    'place', d.place, 'address', d.address, 'mapLink', d.map_link, 'notes', d.notes, 'state', d.state,
    'privateNotes', case when p_team then d.private_notes else null end,
    'schedule', d.schedule,
    'essentials', d.essentials,
    'ledger', case when p_team then d.ledger else null end,
    'broll', d.broll,
    'authorName', d.author_name, 'createdAt', d.created_at, 'updatedAt', d.updated_at,
    'reels', coalesce((
      select jsonb_agg(public.shoot_reel_to_json(r, s, p_team) order by r.position, r.created_at)
      from public.shoot_day_reels r join public.scripts s on s.id = r.script_id
      where r.day_id = d.id and r.removed_at is null
    ), '[]'::jsonb),
    'people', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', p.id, 'name', p.name, 'role', p.role, 'side', p.side,
        'callTime', to_char(p.call_time, 'HH24:MI'),
        'phone', case when p_team then p.phone else null end
      ) order by p.position, p.created_at)
      from public.shoot_day_people p where p.day_id = d.id and p.removed_at is null
    ), '[]'::jsonb),
    'log', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', l.id, 'body', l.body, 'fromClient', l.from_client, 'authorName', l.author_name,
        'createdAt', l.created_at
      ) order by l.created_at desc)
      from (
        select * from public.shoot_day_log x where x.day_id = d.id order by x.created_at desc limit 100
      ) l
    ), '[]'::jsonb)
  )
$$;

-- As before (202612220001), plus the b-roll list.
create or replace function public.save_shoot_day_extras(p_workspace_id uuid, p_client_id text, p_day_id uuid, p_extras jsonb)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor jsonb := public.shoot_actor(p_workspace_id, p_client_id, 'tick');
begin
  if not (actor->>'team')::boolean then raise exception 'forbidden'; end if;
  if p_extras is null or jsonb_typeof(p_extras) <> 'object'
     or exists (select 1 from jsonb_object_keys(p_extras) k where k not in ('schedule', 'essentials', 'ledger', 'broll')) then
    raise exception 'invalid_shoot_day';
  end if;
  begin
    update public.shoot_days d set
      schedule = case when p_extras ? 'schedule' then p_extras->'schedule' else d.schedule end,
      essentials = case when p_extras ? 'essentials' then p_extras->'essentials' else d.essentials end,
      ledger = case when p_extras ? 'ledger' then p_extras->'ledger' else d.ledger end,
      broll = case when p_extras ? 'broll' then p_extras->'broll' else d.broll end,
      updated_at = now()
    where d.id = p_day_id and d.workspace_id = p_workspace_id and d.client_id = p_client_id and d.removed_at is null;
    if not found then raise exception 'shoot_day_not_found'; end if;
  exception when check_violation or not_null_violation or invalid_text_representation
    or invalid_parameter_value then
    raise exception 'invalid_shoot_day';
  end;
end
$$;

-- ==== 202612240001_shoot_products.sql ====
-- The products of a shoot day (Heni, 6 Dec 2026): what the brand sends to the set, with a photo, how many
-- pieces there are and how to film each one, plus the combos shot together. The crew sees them in the
-- Products tab and next to each reel. Same rules as the b-roll list: the team edits, everyone reads.
-- And the briefs of the day: one page per role (the producer's day, the DOP's plan) and the campaign overview
-- shown on the Now tab, each made of sections (rules, timed steps to tick, lists, tables, phrases).
--
--   products  [{id, kind: 'product'|'combo', name, detail, count, image, note, items}]
--             image is an https link to a photo; items lists the product ids of a combo.

create function public.shoot_products_ok(p jsonb)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select jsonb_typeof(p) = 'array' and jsonb_array_length(p) <= 80
    and not exists (
      select 1 from jsonb_array_elements(p) x
      where jsonb_typeof(x) <> 'object'
        or exists (select 1 from jsonb_object_keys(x) k
                   where k not in ('id', 'kind', 'name', 'detail', 'count', 'image', 'note', 'items'))
        or (x ? 'id' and (jsonb_typeof(x->'id') <> 'string' or length(x->>'id') > 40))
        or (x ? 'kind' and (x->>'kind') not in ('product', 'combo'))
        or (x ? 'name' and (jsonb_typeof(x->'name') <> 'string' or length(x->>'name') > 80))
        or (x ? 'detail' and (jsonb_typeof(x->'detail') <> 'string' or length(x->>'detail') > 160))
        or (x ? 'note' and (jsonb_typeof(x->'note') <> 'string' or length(x->>'note') > 300))
        or (x ? 'image' and (jsonb_typeof(x->'image') <> 'string' or length(x->>'image') > 500
            or ((x->>'image') <> '' and (x->>'image') !~ '^https://')))
        or (x ? 'count' and (jsonb_typeof(x->'count') <> 'number'
            or (x->>'count')::numeric < 0 or (x->>'count')::numeric > 999))
        or (x ? 'items' and (jsonb_typeof(x->'items') <> 'array' or jsonb_array_length(x->'items') > 30
            or exists (select 1 from jsonb_array_elements(x->'items') i
                       where jsonb_typeof(i) <> 'string' or length(i #>> '{}') > 40)))
    )
$$;

create function public.shoot_briefs_ok(p jsonb)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select jsonb_typeof(p) = 'array' and jsonb_array_length(p) <= 20 and pg_column_size(p) <= 400000
    and not exists (
      select 1 from jsonb_array_elements(p) b
      where jsonb_typeof(b) <> 'object'
        or exists (select 1 from jsonb_object_keys(b) k
                   where k not in ('id', 'kind', 'person', 'title', 'intro', 'photo', 'sections'))
        or (b ? 'id' and (jsonb_typeof(b->'id') <> 'string' or length(b->>'id') > 40))
        or (b ? 'kind' and (b->>'kind') not in ('role', 'overview'))
        or (b ? 'person' and (jsonb_typeof(b->'person') <> 'string' or length(b->>'person') > 80))
        or (b ? 'title' and (jsonb_typeof(b->'title') <> 'string' or length(b->>'title') > 160))
        or (b ? 'intro' and (jsonb_typeof(b->'intro') <> 'string' or length(b->>'intro') > 1000))
        or (b ? 'photo' and (jsonb_typeof(b->'photo') <> 'string' or length(b->>'photo') > 500
            or ((b->>'photo') ~ '^[a-zA-Z][a-zA-Z0-9+.-]*:' and (b->>'photo') !~ '^https://')))
        or (b ? 'sections' and (jsonb_typeof(b->'sections') <> 'array' or jsonb_array_length(b->'sections') > 40
            or exists (
              select 1 from jsonb_array_elements(b->'sections') s
              where jsonb_typeof(s) <> 'object'
                or exists (select 1 from jsonb_object_keys(s) k where k not in ('id', 'title', 'kind', 'note', 'items'))
                or (s ? 'id' and (jsonb_typeof(s->'id') <> 'string' or length(s->>'id') > 40))
                or (s ? 'title' and (jsonb_typeof(s->'title') <> 'string' or length(s->>'title') > 160))
                or (s ? 'kind' and (s->>'kind') not in ('rules', 'steps', 'list', 'table', 'text', 'phrases', 'callout', 'facts'))
                or (s ? 'note' and (jsonb_typeof(s->'note') <> 'string' or length(s->>'note') > 600))
                or (s ? 'items' and (jsonb_typeof(s->'items') <> 'array' or jsonb_array_length(s->'items') > 80
                    or exists (
                      select 1 from jsonb_array_elements(s->'items') i
                      where jsonb_typeof(i) <> 'object'
                        or exists (select 1 from jsonb_object_keys(i) k where k not in ('id', 'label', 'text', 'time', 'done'))
                        or (i ? 'id' and (jsonb_typeof(i->'id') <> 'string' or length(i->>'id') > 40))
                        or (i ? 'label' and (jsonb_typeof(i->'label') <> 'string' or length(i->>'label') > 160))
                        or (i ? 'text' and (jsonb_typeof(i->'text') <> 'string' or length(i->>'text') > 600))
                        or (i ? 'time' and (jsonb_typeof(i->'time') <> 'string' or length(i->>'time') > 20))
                        or (i ? 'done' and jsonb_typeof(i->'done') <> 'boolean')
                    )))
            )))
    )
$$;

alter table public.shoot_days
  add column products jsonb not null default '[]'::jsonb check (public.shoot_products_ok(products)),
  add column briefs jsonb not null default '[]'::jsonb check (public.shoot_briefs_ok(briefs));

-- As before (202612230001), plus the products.
create or replace function public.shoot_day_to_json(d public.shoot_days, p_team boolean)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select jsonb_build_object(
    'id', d.id, 'day', d.day, 'title', d.title, 'projectId', d.project_id,
    'callTime', to_char(d.call_time, 'HH24:MI'), 'wrapTime', to_char(d.wrap_time, 'HH24:MI'),
    'place', d.place, 'address', d.address, 'mapLink', d.map_link, 'notes', d.notes, 'state', d.state,
    'privateNotes', case when p_team then d.private_notes else null end,
    'schedule', d.schedule,
    'essentials', d.essentials,
    'ledger', case when p_team then d.ledger else null end,
    'broll', d.broll,
    'products', d.products,
    'briefs', d.briefs,
    'authorName', d.author_name, 'createdAt', d.created_at, 'updatedAt', d.updated_at,
    'reels', coalesce((
      select jsonb_agg(public.shoot_reel_to_json(r, s, p_team) order by r.position, r.created_at)
      from public.shoot_day_reels r join public.scripts s on s.id = r.script_id
      where r.day_id = d.id and r.removed_at is null
    ), '[]'::jsonb),
    'people', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', p.id, 'name', p.name, 'role', p.role, 'side', p.side,
        'callTime', to_char(p.call_time, 'HH24:MI'),
        'phone', case when p_team then p.phone else null end
      ) order by p.position, p.created_at)
      from public.shoot_day_people p where p.day_id = d.id and p.removed_at is null
    ), '[]'::jsonb),
    'log', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', l.id, 'body', l.body, 'fromClient', l.from_client, 'authorName', l.author_name,
        'createdAt', l.created_at
      ) order by l.created_at desc)
      from (
        select * from public.shoot_day_log x where x.day_id = d.id order by x.created_at desc limit 100
      ) l
    ), '[]'::jsonb)
  )
$$;

-- As before (202612230001), plus the products.
create or replace function public.save_shoot_day_extras(p_workspace_id uuid, p_client_id text, p_day_id uuid, p_extras jsonb)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor jsonb := public.shoot_actor(p_workspace_id, p_client_id, 'tick');
begin
  if not (actor->>'team')::boolean then raise exception 'forbidden'; end if;
  if p_extras is null or jsonb_typeof(p_extras) <> 'object'
     or exists (select 1 from jsonb_object_keys(p_extras) k where k not in ('schedule', 'essentials', 'ledger', 'broll', 'products', 'briefs')) then
    raise exception 'invalid_shoot_day';
  end if;
  begin
    update public.shoot_days d set
      schedule = case when p_extras ? 'schedule' then p_extras->'schedule' else d.schedule end,
      essentials = case when p_extras ? 'essentials' then p_extras->'essentials' else d.essentials end,
      ledger = case when p_extras ? 'ledger' then p_extras->'ledger' else d.ledger end,
      broll = case when p_extras ? 'broll' then p_extras->'broll' else d.broll end,
      products = case when p_extras ? 'products' then p_extras->'products' else d.products end,
      briefs = case when p_extras ? 'briefs' then p_extras->'briefs' else d.briefs end,
      updated_at = now()
    where d.id = p_day_id and d.workspace_id = p_workspace_id and d.client_id = p_client_id and d.removed_at is null;
    if not found then raise exception 'shoot_day_not_found'; end if;
  exception when check_violation or not_null_violation or invalid_text_representation
    or invalid_parameter_value then
    raise exception 'invalid_shoot_day';
  end;
end
$$;

-- ==== 202612250001_shoot_line_directions.sql ====
-- On set, the team can now change what we see on a line as well as what is said (Heni, 6 Dec 2026).
-- A direction change is kept next to the words, under the line's key with ":see" ("beat-2:see"), so the
-- script itself stays as approved and the editor gets both notes.

create or replace function public.shoot_line_changes_ok(p jsonb)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select jsonb_typeof(p) = 'object'
    and (select count(*) from jsonb_object_keys(p)) <= 120
    and not exists (
      select 1 from jsonb_each(p) e
      where e.key !~ '^(hook-[0-2]|beat-[0-9]{1,2}|cta)(:see)?$' or jsonb_typeof(e.value) <> 'string'
        or length(e.value #>> '{}') > 600
    )
$$;

-- ==== 202612260001_next_rules.sql ====
-- The new Gecko app, part 1 of 2: the rules.
-- A new schema, g, beside everything the live app uses. It only adds. Nothing in public changes.
-- The same rules are written a second time in supabase/tests/next/test_rules.py, and the two must agree on every press.

-- GECKO, the rules of the new system, second version. 22 December 2026.
-- Written as a specification that runs, and applied as it is.
--
-- 1. A reel is one row from idea to result. Its idea and its script are lines on the same page.
-- 2. A line has its own id. Notes, changes, shots and history hang on that id, never on a line number.
-- 3. Typing (g.write) never moves a reel. Only a press (g.act) does, and it leaves one line in the log.
-- 4. The other side sees what was given to them, exactly as it was given, and nothing else.
-- 5. It is always exactly one side's move. Nobody types whose: it follows from the row.
-- 6. A month is a box of reels with its own price, payments and gates.
-- 7. The same press, or the same typing, sent twice changes nothing the second time.

create schema g;

-- ---------- who ----------
create table g.people (
  id uuid primary key default gen_random_uuid(), user_id uuid unique,
  name text not null check (length(trim(name)) between 1 and 120),
  side text not null check (side in ('gecko', 'client')),
  role text check (role in ('founder', 'producer', 'editor')),
  check ((side = 'gecko') = (role is not null))
);
create table g.brands (id uuid primary key default gen_random_uuid(), name text not null check (length(trim(name)) between 1 and 160));
-- A client's chair at a brand: may they decide, may they see money. An editor's chair gives them the brand to cut.
create table g.seats (person_id uuid not null references g.people(id), brand_id uuid not null references g.brands(id),
  decides boolean not null default true, money boolean not null default true, primary key (person_id, brand_id));

-- ---------- the month, its money, its gates ----------
create table g.months (
  id uuid primary key default gen_random_uuid(), brand_id uuid not null references g.brands(id), name text not null,
  price numeric(12, 3) not null default 0 check (price >= 0),
  hooks int not null default 2 check (hooks between 1 and 3),    -- how many hooks of each reel get filmed
  rounds int not null default 1 check (rounds between 0 and 9),
  writer text not null default 'gecko' check (writer in ('gecko', 'client'))  -- some clients write their own scripts
);
create table g.money (
  id uuid primary key default gen_random_uuid(), month_id uuid not null references g.months(id),
  dir text not null check (dir in ('in', 'out')), label text not null, amount numeric(12, 3) not null check (amount >= 0),
  opens text check (opens in ('shoot', 'files')),   -- what this payment opens, for this month only
  paid_on date, opened_anyway text, check (opens is null or dir = 'in')
);
create function g.gate_open(p_month uuid, p_gate text) returns boolean language sql stable set search_path = '' as $$
  select not exists (select 1 from g.money m where m.month_id = p_month and m.opens = p_gate and m.paid_on is null and m.opened_anyway is null)
$$;

-- ---------- the reel ----------
create table g.road (kind text, pos int, step text, primary key (kind, pos), unique (kind, step));
insert into g.road values
  ('reel', 1, 'idea'), ('reel', 2, 'script'), ('reel', 3, 'shoot'), ('reel', 4, 'edit'), ('reel', 5, 'ready'), ('reel', 6, 'live'),
  ('carousel', 1, 'idea'), ('carousel', 2, 'script'), ('carousel', 3, 'edit'), ('carousel', 4, 'ready'), ('carousel', 5, 'live'),
  ('photos', 1, 'idea'), ('photos', 2, 'shoot'), ('photos', 3, 'edit'), ('photos', 4, 'ready'), ('photos', 5, 'live');
create table g.reels (
  id uuid primary key, month_id uuid not null references g.months(id), brand_id uuid not null references g.brands(id),
  kind text not null default 'reel' check (kind in ('reel', 'carousel', 'photos')),
  pos text collate "C" not null default 'm',                -- its place in the month
  format text, seconds int check (seconds between 1 and 600), job text, code text,  -- the format it started from (or none), its length, what it's for, its WhatsApp word
  step text not null default 'idea', stand text not null default 'making' check (stand in ('making', 'sent', 'change')),
  maker text not null default 'gecko' check (maker in ('gecko', 'client')),
  on_table int,                                             -- the version the other side is reading, or has answered
  scope text check (scope in ('idea', 'all')),              -- only the idea, or the idea with its script
  if_done boolean not null default false,                   -- they said "yes, with my changes"
  ok jsonb not null default '{}',                           -- the version each yes covers
  rounds_used int not null default 0,
  editor_id uuid references g.people(id), with_id uuid references g.people(id),  -- inside Gecko: whose hands it's in
  gone boolean not null default false, since timestamptz not null default now(),
  foreign key (kind, step) references g.road(kind, step)
);
-- The page. Plain text, one row a line. What surrounds the words sits beside them, never inside: the beat, the shot
-- (size, lens, camera, light, seconds, nice to have, a still), who, where, what to bring. That part is Gecko's alone. Changing it is never a change of words.
create table g.lines (
  id uuid primary key, reel_id uuid not null references g.reels(id),
  kind text not null check (kind in ('title', 'idea', 'hook', 'see', 'say', 'sound', 'screen', 'slide', 'caption', 'note')),
  text text not null default '' check (length(text) <= 20000), about jsonb not null default '{}' check (jsonb_typeof(about) = 'object' and length(about::text) <= 6000),
  pos text collate "C" not null default 'm', gone boolean not null default false,
  rev int not null default 1, text_rev int not null default 1,  -- text_rev: when the words last changed
  by_id uuid not null references g.people(id), at timestamptz not null default clock_timestamp()
);
create unique index on g.lines (reel_id) where kind = 'title';
create index on g.lines (reel_id, pos);
-- Words that were replaced. clash: two people changed the same line at once, and this is the other one's, waiting to be looked at.
create table g.line_log (n bigint generated always as identity primary key, line_id uuid not null references g.lines(id), text text not null,
  by_id uuid not null references g.people(id), at timestamptz not null, clash boolean not null default false, looked boolean not null default false);
create index on g.line_log (line_id, n);
create table g.writes (id uuid primary key, person_id uuid not null references g.people(id), at timestamptz not null default clock_timestamp());

-- What was given to the other side. words: the page. cut: a video. final: the files.
create table g.versions (
  reel_id uuid not null references g.reels(id), what text not null check (what in ('words', 'cut', 'final')), v int not null,
  scope text, content jsonb not null, side text not null, by_id uuid not null references g.people(id), at timestamptz not null default clock_timestamp(),
  given boolean not null default false,   -- the other side may open it. Taking it back makes this false again
  kept_yes boolean not null default false,-- changed after a yes, and somebody at Gecko kept that yes. The client sees it
  primary key (reel_id, what, v)
);
-- One thing asked: other words for a line, or a note on a line, on a second of a cut, or on the whole.
create table g.items (
  id uuid primary key, reel_id uuid not null references g.reels(id), what text not null, v int not null,
  line_id uuid, spot numeric, kind text not null check (kind in ('words', 'note')), text text not null check (length(trim(text)) > 0),
  by_id uuid not null references g.people(id), at timestamptz not null default clock_timestamp(),
  state text not null default 'open' check (state in ('open', 'taken', 'left', 'withdrawn')), reply text
);
create index on g.items (reel_id, what, v);

create function g.turn(r g.reels) returns text language sql immutable set search_path = '' as $$
  select case when r.gone or r.step = 'live' then 'nobody'
              when r.stand = 'sent' then case r.maker when 'gecko' then 'client' else 'gecko' end else r.maker end
$$;
create function g.what(p_step text) returns text language sql immutable set search_path = '' as $$
  select case when p_step in ('idea', 'script') then 'words' when p_step = 'edit' then 'cut' when p_step = 'ready' then 'final' end
$$;
-- Who holds the pen: the side that writes, until there's a yes. Then Gecko.
create function g.pen(r g.reels) returns text language sql immutable set search_path = '' as $$
  select case when r.step in ('idea', 'script') then r.maker else 'gecko' end
$$;
create function g.has_step(p_kind text, p_step text) returns boolean language sql stable set search_path = '' as $$
  select exists (select 1 from g.road where kind = p_kind and step = p_step)
$$;

-- The page as the other side would get it now: never our notes, never an empty line.
create function g.page(p_reel uuid, p_scope text) returns jsonb language sql stable set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', l.id, 'kind', l.kind, 'text', l.text) order by l.kind <> 'title', l.pos, l.id), '[]')
  from g.lines l where l.reel_id = p_reel and not l.gone and l.kind <> 'note' and trim(l.text) <> ''
    and (p_scope = 'all' or l.kind in ('title', 'idea', 'hook'))
$$;
-- A fingerprint of a page. The device sends the one it is looking at, so nobody ever sends words they didn't see.
create function g.mark(p jsonb) returns text language sql immutable set search_path = '' as $$
  select md5(coalesce(string_agg((e->>'kind') || ':' || (e->>'text'), E'\n' order by o), '')) from jsonb_array_elements(p) with ordinality q(e, o)
$$;
-- How many lines differ between two pages, by line id, leaving out the ones somebody asked about. Moving counts once.
create function g.differs(a jsonb, b jsonb, p_asked uuid[]) returns int language sql immutable set search_path = '' as $$
  with x as (select (e->>'id')::uuid id, e->>'kind' k, e->>'text' t, o from jsonb_array_elements(a) with ordinality q(e, o)),
       y as (select (e->>'id')::uuid id, e->>'kind' k, e->>'text' t, o from jsonb_array_elements(b) with ordinality q(e, o))
  select ((select count(*) from x full join y using (id) where (x.t is null or y.t is null or x.t <> y.t or x.k <> y.k) and not (id = any (p_asked)))
    + case when (select array_agg(id order by o) from x where id in (select id from y)) is distinct from
                (select array_agg(id order by o) from y where id in (select id from x)) then 1 else 0 end)::int
$$;

-- ---------- the log ----------
create table g.events (
  id uuid primary key, n bigint generated always as identity, at timestamptz not null default clock_timestamp(),
  person_id uuid not null references g.people(id), brand_id uuid not null, month_id uuid, reel_id uuid,
  what text not null, data jsonb not null default '{}', was jsonb, now jsonb, undone boolean not null default false
);
create index on g.events (reel_id, n);

-- ---------- the rules, as a table a person can read ----------
-- who: maker (the side that made it), other (the side it was made for), boss (founder or producer), team (an editor too), founder, client, anyone.
-- goes: same, next, a named step, scope (idea or script, by what is being sent), words (back to the last step that has words).
create table g.rules (what text, step text, stand text, who text not null, needs text[] not null default '{}', goes text not null, then_stand text not null, then_maker text not null,
  primary key (what, step, stand));
insert into g.rules (what, step, stand, who, needs, goes, then_stand, then_maker)
select r.what, s.step, t.stand, r.who, r.needs::text[], r.goes, coalesce(r.then_stand, t.stand), r.then_maker from (values
  ('send',      '{idea,script}',            '{making,change,sent}', 'maker',   '{page,new_or_reply}',      'scope', 'sent',   'same'),
  ('send',      '{edit}',                   '{making,change,sent}', 'maker',   '{files,new_or_reply}',     'same',  'sent',   'same'),
  ('take_back', '{idea,script,edit}',       '{sent}',               'maker',   '{}',                       'same',  'making', 'same'),
  ('yes',       '{idea,script,edit}',       '{sent}',               'other',   '{saw_latest,picks}',       'next',  'making', 'default'),
  ('answer',    '{idea,script,edit}',       '{sent}',               'other',   '{saw_latest,items}',       'same',  'change', 'same'),
  ('handle',    '{idea,script,edit}',       '{change}',             'team',    '{item}',                   'same',  'change', 'same'),
  ('close',     '{idea,script}',            '{change}',             'maker',   '{all_in,page}',            'next',  'making', 'default'),
  ('close',     '{edit}',                   '{change}',             'maker',   '{all_in,files}',           'next',  'making', 'default'),
  ('noted_yes', '{idea,script,edit}',       '{sent}',               'founder', '{their_turn,words,picks}', 'next',  'making', 'default'),
  ('fix',       '{shoot,edit,ready}',       '{making,change,sent}', 'boss',    '{page,new}',               'same',  null,     'same'),
  ('ask_again', '{shoot,edit}',             '{making}',             'boss',    '{before_film,page,new_or_reply}', 'scope', 'sent', 'gecko'),
  ('reopen',    '{shoot,edit}',             '{making}',             'client',  '{before_film,items}',      'words', 'change', 'gecko'),
  ('filmed',    '{shoot}',                  '{making}',             'boss',    '{shoot_open}',             'next',  'making', 'gecko'),
  ('refilm',    '{edit}',                   '{making,change}',      'boss',    '{has_shoot}',              'shoot', 'making', 'gecko'),
  ('deliver',   '{ready}',                  '{making}',             'boss',    '{files}',                  'same',  'sent',   'gecko'),
  ('posted',    '{ready}',                  '{sent}',               'anyone',  '{files_open}',             'next',  'making', 'gecko'),
  ('hand',      '{idea,script,shoot,edit,ready}', '{making,change}', 'team',   '{our_turn,person}',        'same',  null,     'same')
) as r(what, steps, stands, who, needs, goes, then_stand, then_maker)
cross join lateral unnest(r.steps::text[]) as s(step) cross join lateral unnest(r.stands::text[]) as t(stand);

-- ---------- who sees what ----------
create function g.me() returns g.people language sql stable security definer set search_path = '' as $$ select p from g.people p where p.user_id = auth.uid() $$;
create function g.sees(p g.people, p_brand uuid) returns boolean language sql stable security definer set search_path = '' as $$
  select coalesce(p.role in ('founder', 'producer'), false) or exists (select 1 from g.seats s where s.person_id = p.id and s.brand_id = p_brand)
$$;
create function g.decides(p g.people, p_brand uuid) returns boolean language sql stable security definer set search_path = '' as $$
  select coalesce(p.role in ('founder', 'producer'), false) or (p.side = 'client' and exists (select 1 from g.seats s where s.person_id = p.id and s.brand_id = p_brand and s.decides))
$$;
create function g.core(r g.reels) returns jsonb language sql stable set search_path = '' as $$
  select jsonb_build_object('step', r.step, 'stand', r.stand, 'maker', r.maker, 'table', r.on_table, 'scope', r.scope, 'if_done', r.if_done, 'ok', r.ok,
    'rounds', r.rounds_used, 'gone', r.gone, 'with', r.with_id, 'turn', g.turn(r))
$$;

-- ---------- typing ----------
-- p_ops: [{line, reel, base, text?, kind?, pos?, about?, gone?}, or {reel, month, kind, pos, format, seconds, job, code} for a new reel or what surrounds it].
-- about is merged key by key, so one person can set the light while another sets the lens. A key sent as null goes away.
-- base is the revision the device had when the person started on that line. Two people, two lines: both land.
-- Two people, the same line: the last to arrive stays on the page, the other one is kept under it. Nothing typed is ever lost.
create function g.write(p_id uuid, p_ops jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare me g.people := g.me(); o jsonb; r g.reels; l g.lines; m g.months; base int; txt text; revs jsonb := '{}'; clashes int := 0; br uuid;
begin
  if me.id is null then raise exception 'sign_in'; end if;
  if p_id is null or jsonb_typeof(p_ops) is distinct from 'array' or jsonb_array_length(p_ops) not between 1 and 500 then raise exception 'bad_call'; end if;
  insert into g.writes (id, person_id) values (p_id, me.id) on conflict do nothing;
  if not found then
    if (select person_id from g.writes where id = p_id) <> me.id then raise exception 'bad_call'; end if;
    return jsonb_build_object('again', true);
  end if;
  -- One writer at a time per brand (it takes about a millisecond), then the reels it touches: nobody can wait for each other in a circle.
  select coalesce((select x.brand_id from g.reels x where x.id = (p_ops->0->>'reel')::uuid), (select x.brand_id from g.months x where x.id = (p_ops->0->>'month')::uuid)) into br;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(coalesce(br::text, ''), 1));
  perform 1 from g.reels x where x.id in (select (e->>'reel')::uuid from jsonb_array_elements(p_ops) e union select y.reel_id from g.lines y where y.id in (select (e->>'line')::uuid from jsonb_array_elements(p_ops) e)) order by x.id for update;
  for o in select e from jsonb_array_elements(p_ops) e loop
    select * into r from g.reels where id = (o->>'reel')::uuid;
    if o->>'line' is null then
      if r.id is null then
        select * into m from g.months where id = (o->>'month')::uuid;
        if m.id is null or not g.sees(me, m.brand_id) then raise exception 'not_found'; end if;
        if not g.decides(me, m.brand_id) then raise exception 'not_you'; end if;
        insert into g.reels (id, month_id, brand_id, kind, pos, maker, format, seconds, job, code) values ((o->>'reel')::uuid, m.id, m.brand_id, coalesce(o->>'kind', 'reel'), coalesce(o->>'pos', 'm'), me.side,
          o->>'format', (o->>'seconds')::int, o->>'job', o->>'code') on conflict do nothing;
      else
        if not g.sees(me, r.brand_id) then raise exception 'not_found'; end if;
        if not g.decides(me, r.brand_id) or me.side <> 'gecko' then raise exception 'not_you'; end if;
        update g.reels set pos = coalesce(o->>'pos', pos), format = case when o ? 'format' then o->>'format' else format end, seconds = case when o ? 'seconds' then (o->>'seconds')::int else seconds end,
          job = case when o ? 'job' then o->>'job' else job end, code = case when o ? 'code' then o->>'code' else code end where id = r.id;
      end if;
      continue;
    end if;
    select * into l from g.lines where id = (o->>'line')::uuid;
    -- Somebody moved this line to another reel while I was typing on it: my words follow the line.
    if l.id is not null and l.reel_id <> (o->>'reel')::uuid and (o->>'moves')::boolean is not true then select * into r from g.reels where id = l.reel_id; end if;
    if r.id is null or r.brand_id is distinct from br or not g.sees(me, r.brand_id) then raise exception 'not_found'; end if;
    if not g.decides(me, r.brand_id) or me.side <> g.pen(r) then raise exception 'not_you'; end if;
    if o ? 'about' and (me.side <> 'gecko' or jsonb_typeof(o->'about') <> 'object') then raise exception 'not_you'; end if;
    base := coalesce((o->>'base')::int, 0); txt := o->>'text';
    if l.id is null then
      insert into g.lines (id, reel_id, kind, text, about, pos, by_id) values ((o->>'line')::uuid, r.id, coalesce(o->>'kind', 'say'), coalesce(txt, ''),
        jsonb_strip_nulls(coalesce(o->'about', '{}')), coalesce(o->>'pos', 'm'), me.id);
      revs := revs || jsonb_build_object(o->>'line', 1); continue;
    end if;
    -- A line can move to another reel, if the same hands may write on both.
    if l.reel_id <> r.id then
      if not exists (select 1 from g.reels x where x.id = l.reel_id and x.brand_id = r.brand_id and g.pen(x) = me.side) or l.kind = 'title' then raise exception 'not_found'; end if;
    end if;
    if txt is not null and txt <> l.text then
      if l.text_rev > base and l.by_id <> me.id then
        insert into g.line_log (line_id, text, by_id, at, clash) values (l.id, l.text, l.by_id, l.at, true); clashes := clashes + 1;
      elsif trim(l.text) <> '' then
        -- One person's own typing, minute after minute, is one entry. Everything else is kept.
        if l.by_id <> me.id or l.at < clock_timestamp() - interval '2 minutes' or l.text_rev > base then
          insert into g.line_log (line_id, text, by_id, at) values (l.id, l.text, l.by_id, l.at);
        end if;
      end if;
      update g.lines set text = txt, text_rev = rev + 1, by_id = me.id, at = clock_timestamp(), gone = false where id = l.id;
    end if;
    update g.lines set kind = case when kind = 'title' then kind else coalesce(nullif(o->>'kind', 'title'), kind) end, pos = coalesce(o->>'pos', pos), reel_id = r.id,
      about = case when o ? 'about' then jsonb_strip_nulls(about || (o->'about')) else about end,
      -- Somebody wrote on it since: writing wins over deleting.
      gone = case when kind = 'title' then false when (o->>'gone')::boolean and text_rev <= base then true when (o->>'gone')::boolean is false then false else gone end, rev = rev + 1
    where id = l.id;
    -- What this device may now say it has seen. Changing a lens is not reading the words: if somebody else's words came in between, it stays where it was.
    revs := revs || jsonb_build_object(l.id, case when txt is not null or l.text_rev <= base then (select x.rev from g.lines x where x.id = l.id) else base end);
  end loop;
  return jsonb_build_object('clashes', clashes, 'lines', revs);
end
$$;

-- ---------- the one door for presses ----------
create function g.put(p_reel uuid, p_what text, p_scope text, p_content jsonb, me g.people, p_kept boolean) returns int language plpgsql set search_path = '' as $$
declare x g.versions;
begin
  select * into x from g.versions where reel_id = p_reel and what = p_what order by v desc limit 1;
  if x.v is not null and x.content = p_content and x.scope is not distinct from p_scope and not x.given then
    update g.versions set given = true, kept_yes = p_kept, by_id = me.id, at = clock_timestamp() where reel_id = p_reel and what = p_what and v = x.v; return x.v;
  end if;
  insert into g.versions (reel_id, what, v, scope, content, side, by_id, given, kept_yes) values (p_reel, p_what, coalesce(x.v, 0) + 1, p_scope, p_content, me.side, me.id, true, p_kept);
  return coalesce(x.v, 0) + 1;
end
$$;
create function g.act(p_id uuid, p_what text, p_on uuid, p_seen text default null, p_data jsonb default '{}') returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  me g.people := g.me(); r g.reels; e g.events; k g.rules; m g.months; last g.events; c g.money; tv g.versions; it g.items; ln g.lines;
  was jsonb; touch jsonb := '{}'; may boolean; target text; need text; pg jsonb; sc text; w text; v2 int; asked uuid[]; hooks uuid[]; picks uuid[]; closing boolean := false; kept boolean; it2 jsonb;
begin
  if me.id is null then raise exception 'sign_in'; end if;
  if p_id is null or p_what is null then raise exception 'bad_call'; end if;
  -- The same press twice (a double tap, a lost connection that tries again) is answered, not repeated.
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_id::text, 0));
  select * into e from g.events where id = p_id;
  if found then if e.person_id <> me.id then raise exception 'bad_call'; end if; return e.now; end if;

  if p_what in ('paid', 'unpaid', 'open_anyway') then
    select * into c from g.money where id = p_on for update;
    if not found or me.side <> 'gecko' or me.role = 'editor' then raise exception 'not_found'; end if;
    if p_what = 'open_anyway' and me.role <> 'founder' then raise exception 'not_you'; end if;
    if p_what = 'open_anyway' and length(trim(coalesce(p_data->>'text', ''))) = 0 then raise exception 'needs_words'; end if;
    if (p_what = 'paid') = (c.paid_on is not null) and p_what <> 'open_anyway' then raise exception 'not_now'; end if;
    update g.money set paid_on = case p_what when 'paid' then current_date when 'unpaid' then null else paid_on end,
      opened_anyway = case p_what when 'open_anyway' then p_data->>'text' else opened_anyway end where id = c.id;
    insert into g.events (id, person_id, brand_id, month_id, what, data, was, now)
    select p_id, me.id, mo.brand_id, mo.id, p_what, p_data || jsonb_build_object('money', c.id), jsonb_build_object('paid', c.paid_on is not null, 'opened_anyway', c.opened_anyway),
      jsonb_build_object('shoot', g.gate_open(mo.id, 'shoot'), 'files', g.gate_open(mo.id, 'files')) from g.months mo where mo.id = c.month_id;
    return (select x.now from g.events x where x.id = p_id);
  end if;

  select * into r from g.reels where id = p_on for update;
  -- "Not yours" and "doesn't exist" get the same answer.
  if not found or not g.sees(me, r.brand_id) then raise exception 'not_found'; end if;
  select * into m from g.months where id = r.month_id;
  was := g.core(r); may := g.decides(me, r.brand_id); w := g.what(r.step);

  if p_what in ('drop', 'restore') then
    if me.role is distinct from 'founder' and me.role is distinct from 'producer' then raise exception 'not_you'; end if;
    if r.gone = (p_what = 'drop') then raise exception 'not_now'; end if;
    r.gone := p_what = 'drop';
  elsif p_what = 'undo' then
    -- Only your own last press, within ten minutes, and only if nobody pressed anything since.
    select * into last from g.events x where x.reel_id = r.id and not x.undone order by x.n desc limit 1;
    if last.id is null or last.person_id <> me.id or last.what = 'undo' or last.at < clock_timestamp() - interval '10 minutes' then raise exception 'nothing_to_undo'; end if;
    update g.events set undone = true where id = last.id;
    r.step := last.was->>'step'; r.stand := last.was->>'stand'; r.maker := last.was->>'maker'; r.on_table := (last.was->>'table')::int; r.scope := last.was->>'scope';
    r.if_done := (last.was->>'if_done')::boolean; r.ok := last.was->'ok'; r.rounds_used := (last.was->>'rounds')::int; r.gone := (last.was->>'gone')::boolean; r.with_id := (last.was->>'with')::uuid;
    for it2 in select x from jsonb_array_elements(coalesce(last.was->'touch'->'given', '[]')) x loop
      update g.versions set given = (it2->>'was')::boolean where reel_id = r.id and what = it2->>'what' and v = (it2->>'v')::int; end loop;
    update g.items set state = 'withdrawn' where id in (select (x#>>'{}')::uuid from jsonb_array_elements(coalesce(last.was->'touch'->'new_items', '[]')) x);
    if last.was->'touch' ? 'item' then update g.items set state = last.was->'touch'->'item'->>'state' where id = (last.was->'touch'->'item'->>'id')::uuid; end if;
    if last.was->'touch' ? 'line' then  -- her words that were taken: put mine back, unless somebody has written on the line since
      update g.lines set text = last.was->'touch'->'line'->>'text', gone = (last.was->'touch'->'line'->>'gone')::boolean, rev = rev + 1, text_rev = rev + 1, by_id = me.id, at = clock_timestamp()
      where id = (last.was->'touch'->'line'->>'id')::uuid and text_rev = (last.was->'touch'->'line'->>'rev')::int;
    end if;
  else
    if r.gone then raise exception 'not_now'; end if;
    select * into k from g.rules where what = p_what and step = r.step and stand = r.stand;
    if not found then raise exception 'not_now'; end if;
    -- An editor cuts, marks notes as done and hands over. Nothing reaches a client except through the founder or the producer.
    -- Anything unknown counts as no.
    if not coalesce((case k.who when 'team' then (me.side = r.maker and may) or (me.role = 'editor' and r.step = 'edit' and me.id in (r.editor_id, r.with_id))
                      when 'maker' then may and me.side = r.maker when 'other' then may and me.side <> r.maker
                      when 'boss' then may and me.side = 'gecko' when 'client' then may and me.side = 'client'
                      when 'founder' then coalesce(me.role = 'founder', false) else may end), false) then raise exception 'not_you'; end if;
    if p_what = 'hand' and me.side <> 'gecko' then raise exception 'not_you'; end if;

    if r.on_table is not null then select * into tv from g.versions where reel_id = r.id and what = w and v = r.on_table; end if;
    foreach need in array k.needs loop
      if need = 'page' then
        sc := case when p_what in ('close') then r.scope when p_what = 'fix' then case when g.has_step(r.kind, 'script') then 'all' else 'idea' end else coalesce(p_data->>'scope', 'idea') end;
        if sc not in ('idea', 'all') then raise exception 'bad_call'; end if;
        pg := g.page(r.id, sc);
        if not exists (select 1 from jsonb_array_elements(pg) x where x->>'kind' = 'title') or jsonb_array_length(pg) < 2
          or (sc = 'all' and (not g.has_step(r.kind, 'script') or not exists (select 1 from jsonb_array_elements(pg) x where x->>'kind' in ('see', 'say', 'screen', 'slide')))) then raise exception 'needs_content'; end if;
        if p_seen is distinct from g.mark(pg) then raise exception 'changed_since'; end if;
      elsif need = 'files' then
        if coalesce(p_data->'content', 'null') in ('null', '{}', '""') then raise exception 'needs_content'; end if; pg := p_data->'content'; sc := null;
      elsif need = 'new_or_reply' then
        if length(trim(coalesce(p_data->>'text', ''))) = 0 and exists (select 1 from (select y.* from g.versions y where y.reel_id = r.id and y.what = case when p_what = 'ask_again' then 'words' else w end
          and y.scope is not distinct from sc and y.given order by y.v desc limit 1) z where z.content = pg) then raise exception 'nothing_new'; end if;
      elsif need = 'new' then
        if (select y.content = pg from g.versions y where y.reel_id = r.id and y.what = 'words' and y.v = coalesce(r.ok->>'script', r.ok->>'idea')::int) then raise exception 'nothing_new'; end if;
      elsif need = 'saw_latest' then if p_seen is distinct from r.on_table::text then raise exception 'changed_since'; end if;
      elsif need = 'picks' then
        if r.step = 'script' and r.kind = 'reel' then
          hooks := array(select (x->>'id')::uuid from jsonb_array_elements(tv.content) x where x->>'kind' = 'hook');
          picks := array(select distinct (x#>>'{}')::uuid from jsonb_array_elements(coalesce(p_data->'picks', '[]')) x);
          if cardinality(hooks) > m.hooks and (cardinality(picks) <> m.hooks or not picks <@ hooks) then raise exception 'needs_picks'; end if;
          if cardinality(hooks) <= m.hooks then picks := hooks; end if;
        end if;
      elsif need = 'items' then
        if jsonb_typeof(p_data->'items') is distinct from 'array' or jsonb_array_length(p_data->'items') not between 1 and 200 then raise exception 'needs_items'; end if;
        if p_what = 'reopen' then select * into tv from g.versions y where y.reel_id = r.id and y.what = 'words' and y.v = coalesce(r.ok->>'script', r.ok->>'idea')::int; end if;
        for it2 in select x from jsonb_array_elements(p_data->'items') x loop
          if coalesce(it2->>'kind', '') not in ('words', 'note') or length(trim(coalesce(it2->>'text', ''))) = 0 then raise exception 'needs_items'; end if;
          if tv.what = 'words' and it2->>'line' is not null and not exists (select 1 from jsonb_array_elements(tv.content) y where y->>'id' = it2->>'line') then raise exception 'needs_items'; end if;
          if it2->>'kind' = 'words' and (tv.what <> 'words' or it2->>'line' is null) then raise exception 'needs_items'; end if;
        end loop;
      elsif need = 'item' then
        select * into it from g.items where id = (p_data->>'item')::uuid and reel_id = r.id and what = w and v = r.on_table and state <> 'withdrawn';
        if it.id is null or coalesce(p_data->>'how', '') not in ('taken', 'left', 'open') then raise exception 'not_found'; end if;
        if it.state = p_data->>'how' then raise exception 'not_now'; end if;
      elsif need = 'all_in' then
        if not r.if_done or exists (select 1 from g.items x where x.reel_id = r.id and x.what = w and x.v = r.on_table and x.state in ('open', 'left')) then raise exception 'not_now'; end if;
      elsif need = 'words' then if length(trim(coalesce(p_data->>'text', ''))) = 0 then raise exception 'needs_words'; end if;
      elsif need = 'their_turn' then if g.turn(r) <> 'client' then raise exception 'not_now'; end if;
      elsif need = 'our_turn' then if g.turn(r) <> 'gecko' then raise exception 'not_now'; end if;
      elsif need = 'before_film' then if r.step = 'edit' and (g.has_step(r.kind, 'shoot') or exists (select 1 from g.versions y where y.reel_id = r.id and y.what = 'cut' and y.given)) then raise exception 'not_now'; end if;
      elsif need = 'has_shoot' then if not g.has_step(r.kind, 'shoot') then raise exception 'not_now'; end if;
      elsif need = 'person' then if not exists (select 1 from g.people p where p.id = (p_data->>'to')::uuid and p.side = 'gecko' and g.sees(p, r.brand_id)) then raise exception 'not_found'; end if;
      elsif need = 'shoot_open' then if not g.gate_open(r.month_id, 'shoot') then raise exception 'deposit_first'; end if;
      elsif need = 'files_open' then if not g.gate_open(r.month_id, 'files') then raise exception 'balance_first'; end if;
      end if;
    end loop;

    -- What it writes down.
    if p_what in ('send', 'ask_again', 'close', 'fix', 'deliver') then
      w := case when p_what in ('ask_again', 'fix') then 'words' else w end;
      -- Something else changed besides what they asked for: it can still go, but it is marked, and they see it.
      kept := p_what = 'fix';
      if p_what = 'close' and w = 'words' then
        asked := array(select x.line_id from g.items x where x.reel_id = r.id and x.what = 'words' and x.v = r.on_table and x.state = 'taken');
        kept := not exists (select 1 from unnest(asked) x where x is null) and g.differs(tv.content, pg, asked) > 0;
      end if;
      v2 := g.put(r.id, w, sc, pg, me, kept);
      touch := jsonb_build_object('given', jsonb_build_array(jsonb_build_object('what', w, 'v', v2, 'was', false)));
      if p_what in ('send', 'ask_again', 'deliver') then r.on_table := v2; r.scope := sc; r.if_done := false; end if;
      if p_what = 'fix' then r.ok := r.ok || jsonb_build_object(case when r.ok ? 'script' then 'script' else 'idea' end, v2); end if;
      if p_what = 'close' then r.on_table := v2; closing := true; end if;
    elsif p_what = 'take_back' then
      update g.versions set given = false where reel_id = r.id and what = w and v = r.on_table; touch := jsonb_build_object('given', jsonb_build_array(jsonb_build_object('what', w, 'v', r.on_table, 'was', true)));
      r.on_table := null; r.scope := null;
    elsif p_what in ('answer', 'reopen') then
      if p_what = 'reopen' then r.on_table := tv.v; r.scope := tv.scope; w := 'words'; r.ok := r.ok - 'script' - 'hooks' - case when tv.scope = 'idea' then 'idea' else '' end; end if;
      if p_what = 'answer' and r.step = 'edit' then r.rounds_used := r.rounds_used + 1; end if;
      r.if_done := coalesce((p_data->>'if_done')::boolean, false);
      with x as (insert into g.items (id, reel_id, what, v, line_id, spot, kind, text, by_id) select coalesce((y->>'id')::uuid, gen_random_uuid()), r.id, w, r.on_table, (y->>'line')::uuid, (y->>'spot')::numeric, y->>'kind', y->>'text', me.id
        from jsonb_array_elements(p_data->'items') y returning id) select jsonb_build_object('new_items', jsonb_agg(id)) into touch from x;
    elsif p_what = 'handle' then
      touch := jsonb_build_object('item', jsonb_build_object('id', it.id, 'state', it.state));
      update g.items set state = p_data->>'how', reply = coalesce(p_data->>'text', reply) where id = it.id;
      if it.kind = 'words' and p_data->>'how' = 'taken' then
        select * into ln from g.lines where id = it.line_id;
        if ln.text <> it.text or ln.gone then
          if trim(ln.text) <> '' and ln.text <> it.text then insert into g.line_log (line_id, text, by_id, at) values (ln.id, ln.text, ln.by_id, ln.at); end if;
          update g.lines set text = it.text, gone = false, rev = rev + 1, text_rev = rev + 1, by_id = me.id, at = clock_timestamp() where id = ln.id;
          touch := touch || jsonb_build_object('line', jsonb_build_object('id', ln.id, 'text', ln.text, 'gone', ln.gone, 'rev', ln.rev + 1));
        end if;
      end if;
      -- They said yes if it's done. It's done, and nothing else changed: agreed, with nobody pressing twice.
      if w = 'words' and me.side = r.maker and may and r.if_done and not exists (select 1 from g.items x where x.reel_id = r.id and x.what = 'words' and x.v = r.on_table and x.state in ('open', 'left')) then
        pg := g.page(r.id, r.scope); asked := array(select x.line_id from g.items x where x.reel_id = r.id and x.what = 'words' and x.v = r.on_table and x.state = 'taken');
        if (exists (select 1 from unnest(asked) x where x is null) or g.differs(tv.content, pg, asked) = 0) and exists (select 1 from jsonb_array_elements(pg) x where x->>'kind' = 'title') and jsonb_array_length(pg) > 1
          and (r.scope = 'idea' or exists (select 1 from jsonb_array_elements(pg) x where x->>'kind' in ('see', 'say', 'screen', 'slide'))) then
          v2 := g.put(r.id, 'words', r.scope, pg, me, false); touch := touch || jsonb_build_object('given', jsonb_build_array(jsonb_build_object('what', 'words', 'v', v2, 'was', false)));
          r.on_table := v2; closing := true;
        end if;
      end if;
    elsif p_what = 'hand' then r.with_id := (p_data->>'to')::uuid;
    end if;

    if p_what in ('yes', 'noted_yes') or closing then
      r.ok := r.ok || jsonb_build_object(r.step, r.on_table) || case when r.step = 'script' then jsonb_build_object('idea', r.on_table) else '{}' end || case when picks is not null then jsonb_build_object('hooks', to_jsonb(picks)) else '{}' end;
      if closing and r.step = 'script' and r.kind = 'reel' then r.ok := r.ok || jsonb_build_object('hooks', coalesce(p_data->'picks', (select coalesce(jsonb_agg(x->'id'), '[]') from jsonb_array_elements(pg) x where x->>'kind' = 'hook'))); end if;
    end if;

    -- Where it goes.
    target := case when closing or k.goes = 'next' then (select b.step from g.road a join g.road b on b.kind = a.kind and b.pos = a.pos + 1 where a.kind = r.kind and a.step = r.step)
      when k.goes = 'same' then r.step when k.goes = 'scope' then case sc when 'all' then 'script' else 'idea' end when k.goes = 'words' then case when g.has_step(r.kind, 'script') then 'script' else 'idea' end else k.goes end;
    if p_what in ('send', 'ask_again') and w = 'words' then r.ok := r.ok - 'script' - 'hooks' - case when sc = 'idea' then 'idea' else '' end; end if;
    r.stand := case when closing then 'making' else k.then_stand end;
    r.maker := case when closing or k.then_maker = 'default' then case when target = 'script' then m.writer else 'gecko' end when k.then_maker = 'gecko' then 'gecko' else r.maker end;
    if target <> r.step then
      if p_what not in ('send', 'ask_again', 'reopen') then r.on_table := null; r.scope := null; r.if_done := false; end if;
      r.step := target; r.with_id := case when target = 'edit' then r.editor_id end;
    elsif p_what <> 'hand' and r.stand <> 'making' and r.stand <> 'change' then r.with_id := null; end if;
  end if;

  update g.reels set step = r.step, stand = r.stand, maker = r.maker, on_table = r.on_table, scope = r.scope, if_done = r.if_done, ok = r.ok, rounds_used = r.rounds_used, gone = r.gone, with_id = r.with_id,
    since = case when g.turn(r) = was->>'turn' then since else now() end where id = r.id;
  insert into g.events (id, person_id, brand_id, month_id, reel_id, what, data, was, now) values (p_id, me.id, r.brand_id, r.month_id, r.id, p_what, p_data - 'content', was || jsonb_build_object('touch', touch), g.core(r));
  return g.core(r);
end
$$;

-- ---------- reading ----------
-- The live page belongs to whoever holds the pen. The other side only opens what was given.
create function g.read_page(p_reel uuid) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare me g.people := g.me(); r g.reels;
begin
  select * into r from g.reels where id = p_reel;
  if me.id is null or not found or not g.sees(me, r.brand_id) or me.side <> g.pen(r) then raise exception 'not_found'; end if;
  return (select coalesce(jsonb_agg(jsonb_build_object('id', l.id, 'kind', l.kind, 'text', l.text, 'rev', l.rev, 'pos', l.pos, 'about', case when me.side = 'gecko' then l.about else '{}' end,
    'also', (select jsonb_agg(jsonb_build_object('n', x.n, 'text', x.text)) from g.line_log x where x.line_id = l.id and x.clash and not x.looked)) order by l.kind <> 'title', l.pos, l.id), '[]') from g.lines l where l.reel_id = p_reel and not l.gone);
end
$$;
create function g.read_version(p_reel uuid, p_what text, p_v int) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare me g.people := g.me(); r g.reels; x g.versions;
begin
  select * into r from g.reels where id = p_reel;
  if me.id is null or not found or not g.sees(me, r.brand_id) then raise exception 'not_found'; end if;
  select * into x from g.versions where reel_id = p_reel and what = p_what and v = p_v;
  if x.v is null or (x.side <> me.side and not x.given) then raise exception 'not_found'; end if;
  if p_what = 'final' and me.side = 'client' and not g.gate_open(r.month_id, 'files') then raise exception 'balance_first'; end if;
  return x.content;
end
$$;

-- No table is reachable from a browser. Only the functions are.
revoke all on schema g from public; grant usage on schema g to authenticated;
revoke all on all tables in schema g from public, authenticated, anon; revoke all on all functions in schema g from public, authenticated, anon;
grant execute on function g.act(uuid, text, uuid, text, jsonb), g.write(uuid, jsonb), g.read_version(uuid, text, int), g.read_page(uuid) to authenticated;

-- ==== 202612260002_next_foundation.sql ====
-- The new Gecko app, part 2 of 2: the way in, the doors, the live line.
-- Schema g holds the rules (part 1). Here: how the founder starts, how a client gets in with one link, how a month is
-- opened, the log a person can read, the number that tells every open screen something is new, and error reports.
--
-- 1. A browser reaches no table. It reaches the public.next_* functions at the end of this file, and nothing else.
-- 2. Everything that changes something goes through g.press: one id, one line in the log, one undo.
-- 3. A client's link is kept as a fingerprint only, works once, and stops after 14 days.
-- 4. A live message carries a number and nothing else. The screen then asks for what is new, with its own rights.

alter table g.people add column by_link boolean not null default false, add column gone boolean not null default false;
alter table g.brands add column gone boolean not null default false;
alter table g.months add column gone boolean not null default false, add column at timestamptz not null default clock_timestamp();
create index on g.months (brand_id);
create index on g.events (brand_id, n);

-- ---------- the live line ----------
-- One number for each side of a brand. It goes up when there is something new for that side. A client's number never moves
-- because somebody at Gecko is typing.
create table g.pulse (brand_id uuid not null references g.brands(id), side text not null check (side in ('gecko', 'client')),
  n bigint not null default 0, primary key (brand_id, side));
create function g.ping(p_brand uuid, p_sides text[]) returns void language plpgsql security definer set search_path = '' as $$
declare s text; x bigint;
begin
  foreach s in array p_sides loop
    insert into g.pulse as p (brand_id, side, n) values (p_brand, s, 1)
      on conflict (brand_id, side) do update set n = p.n + 1 returning n into x;
    -- Supabase Realtime. A plain PostgreSQL (the tests) may not have it, and a live message that fails never stops a press.
    if to_regprocedure('realtime.send(jsonb, text, text, boolean)') is not null then
      begin
        execute 'select realtime.send($1, $2, $3, true)' using jsonb_build_object('n', x), 'new', 'g:' || p_brand || ':' || s;
      exception when others then raise warning 'live message not sent: %', sqlerrm;
      end;
    end if;
  end loop;
end
$$;
create function g.on_event() returns trigger language plpgsql security definer set search_path = '' as $$
begin perform g.ping(new.brand_id, array['gecko', 'client']); return null; end
$$;
create trigger says_so after insert on g.events for each row execute function g.on_event();

-- May this person listen to that line? Gecko's people to Gecko's side of their brands, a client to the client's side.
create function g.hears(p_topic text) returns boolean language plpgsql stable security definer set search_path = '' as $$
declare me g.people := g.me(); part text[] := string_to_array(p_topic, ':');
begin
  if me.id is null or cardinality(part) is distinct from 3 or part[1] <> 'g' or part[3] <> me.side then return false; end if;
  if part[2] !~ '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$' then return false; end if;
  return g.sees(me, part[2]::uuid);
end
$$;
do $$
begin
  if to_regclass('realtime.messages') is not null then
    execute $p$create policy "next app: people hear their own brands" on realtime.messages for select to authenticated
      using (extension = 'broadcast' and (select g.hears((select realtime.topic()))))$p$;
  end if;
end
$$;

-- ---------- links ----------
create table g.invites (
  id uuid primary key, person_id uuid not null references g.people(id), hash text not null unique check (hash ~ '^[0-9a-f]{64}$'),
  by_id uuid not null references g.people(id), at timestamptz not null default clock_timestamp(),
  until timestamptz not null default clock_timestamp() + interval '14 days',
  opened_at timestamptz, opener text,       -- opener: a fingerprint of the device that opened it, so a lost answer can be asked for again
  gone boolean not null default false
);
create index on g.invites (person_id);

-- What the worker calls, with the server's own key, when somebody presses "Open my month". Claims the link for that device.
create function g.open_link(p_hash text, p_opener text) returns jsonb language plpgsql security definer set search_path = '' as $$
declare i g.invites; p g.people;
begin
  if coalesce(p_opener, '') !~ '^[0-9a-f]{64}$' then raise exception 'bad_call'; end if;
  select * into i from g.invites where hash = p_hash for update;
  if not found then raise exception 'link_unknown'; end if;
  select * into p from g.people where id = i.person_id;
  if i.gone or p.gone then raise exception 'link_replaced'; end if;
  -- The same device may ask again for a quarter of an hour: the first answer can get lost on the way.
  if i.opened_at is not null and (i.opener is distinct from p_opener or i.opened_at < clock_timestamp() - interval '15 minutes') then raise exception 'link_used'; end if;
  if i.opened_at is null and i.until < clock_timestamp() then raise exception 'link_old'; end if;
  update g.invites set opened_at = coalesce(opened_at, clock_timestamp()), opener = p_opener where id = i.id;
  return jsonb_build_object('person', p.id, 'name', p.name, 'user', p.user_id);
end
$$;
-- The worker made the login. Joins it to the person, once, and writes it in the log.
create function g.opened(p_hash text, p_opener text, p_user uuid) returns void language plpgsql security definer set search_path = '' as $$
declare i g.invites; p g.people; b uuid;
begin
  select * into i from g.invites where hash = p_hash and opener = p_opener and opened_at is not null and not gone for update;
  if not found or p_user is null then raise exception 'link_unknown'; end if;
  select * into p from g.people where id = i.person_id for update;
  if not p.by_link or (p.user_id is not null and p.user_id <> p_user) then raise exception 'bad_call'; end if;
  update g.people set user_id = p_user where id = p.id and user_id is null;
  for b in select brand_id from g.seats where person_id = p.id order by brand_id limit 1 loop
    insert into g.events (id, person_id, brand_id, what) values (i.id, p.id, b, 'opened') on conflict (id) do nothing;
  end loop;
end
$$;

-- ---------- the founder's first time ----------
-- Whoever is the founder in the live app is the founder here. Once.
create function g.may_begin() returns boolean language plpgsql stable security definer set search_path = '' as $$
begin
  if auth.uid() is null or to_regclass('public.workspace_members') is null then return false; end if;
  return not exists (select 1 from g.people where role = 'founder')
    and exists (select 1 from public.workspace_members m where m.user_id = auth.uid() and m.role = 'founder');
end
$$;
create function g.begin(p_name text) returns void language plpgsql security definer set search_path = '' as $$
begin
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('g.begin', 2));
  if (select role from g.people where user_id = auth.uid()) = 'founder' then return; end if;  -- pressed twice
  if not g.may_begin() then raise exception 'not_you'; end if;
  if length(trim(coalesce(p_name, ''))) not between 1 and 120 then raise exception 'needs_words'; end if;
  insert into g.people (user_id, name, side, role) values (auth.uid(), trim(p_name), 'gecko', 'founder');
end
$$;

-- ---------- the one door ----------
-- month: opens a month, with its brand if the brand is new. invite: a client's seat and a link. link: a new link for somebody
-- who has a seat, which closes the ones before it. undo: with the id of one of these presses. Everything else is a reel's
-- press, and g.act knows those.
create function g.press(p_id uuid, p_what text, p_on uuid, p_seen text default null, p_data jsonb default '{}') returns jsonb
language plpgsql security definer set search_path = '' as $$
declare me g.people := g.me(); e g.events; old g.events; b g.brands; m g.months; p g.people; d jsonb := coalesce(p_data, '{}'); was jsonb := '{}'; nw jsonb; brand uuid; month uuid; nm text; shut jsonb;
begin
  if me.id is null then raise exception 'sign_in'; end if;
  if p_id is null or p_what is null or p_on is null or jsonb_typeof(d) <> 'object' then raise exception 'bad_call'; end if;
  if p_what = 'undo' then select * into old from g.events where id = p_on and reel_id is null; end if;
  if p_what not in ('month', 'invite', 'link') and old.id is null then return g.act(p_id, p_what, p_on, p_seen, d); end if;

  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_id::text, 0));
  select * into e from g.events where id = p_id;
  if found then if e.person_id <> me.id then raise exception 'bad_call'; end if; return e.now; end if;
  -- What isn't yours and what doesn't exist get the same answer.
  if old.id is not null and not g.sees(me, old.brand_id) then raise exception 'not_found'; end if;
  if coalesce(me.role, '') not in ('founder', 'producer') then raise exception 'not_you'; end if;

  if p_what = 'month' then
    nm := trim(coalesce(d->>'name', '')); brand := (d->>'brand')::uuid;
    if brand is null then raise exception 'bad_call'; end if;
    if length(nm) not between 1 and 80 then raise exception 'needs_words'; end if;
    perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(brand::text, 3));
    select * into b from g.brands where id = brand;
    if b.id is null then
      if length(trim(coalesce(d->>'brand_name', ''))) not between 1 and 160 then raise exception 'needs_words'; end if;
      insert into g.brands (id, name) values (brand, trim(d->>'brand_name')) returning * into b; was := '{"new_brand": true}';
    elsif b.gone then raise exception 'not_found';
    end if;
    if exists (select 1 from g.months x where x.id = p_on) then raise exception 'bad_call'; end if;
    if exists (select 1 from g.months x where x.brand_id = brand and x.name = nm and not x.gone) then raise exception 'month_exists'; end if;
    insert into g.months (id, brand_id, name) values (p_on, brand, nm); month := p_on;
    nw := jsonb_build_object('month', p_on, 'brand', brand); d := jsonb_build_object('name', nm, 'brand_name', b.name);

  elsif p_what in ('invite', 'link') then
    if coalesce(d->>'hash', '') !~ '^[0-9a-f]{64}$' or (d->>'invite')::uuid is null then raise exception 'bad_call'; end if;
    if p_what = 'invite' then
      brand := p_on; nm := trim(coalesce(d->>'name', ''));
      if not exists (select 1 from g.brands x where x.id = brand and not x.gone) then raise exception 'not_found'; end if;
      if (d->>'person')::uuid is null then raise exception 'bad_call'; end if;
      if length(nm) not between 1 and 120 then raise exception 'needs_words'; end if;
      insert into g.people (id, name, side, by_link) values ((d->>'person')::uuid, nm, 'client', true) returning * into p;
      insert into g.seats (person_id, brand_id, decides, money) values (p.id, brand, coalesce((d->>'decides')::boolean, true), coalesce((d->>'money')::boolean, true));
    else
      select * into p from g.people where id = p_on and by_link and not gone for update;
      select s.brand_id into brand from g.seats s where s.person_id = p.id order by s.brand_id limit 1;
      if p.id is null or brand is null then raise exception 'not_found'; end if;
      with x as (update g.invites set gone = true where person_id = p.id and opened_at is null and not gone returning id) select coalesce(jsonb_agg(id), '[]') into shut from x;
      was := jsonb_build_object('shut', shut);
    end if;
    insert into g.invites (id, person_id, hash, by_id) values ((d->>'invite')::uuid, p.id, d->>'hash', me.id);
    nw := jsonb_build_object('person', p.id, 'invite', d->>'invite', 'until', (select x.until from g.invites x where x.id = (d->>'invite')::uuid));
    d := jsonb_build_object('person', p.id, 'name', p.name, 'invite', d->>'invite');  -- never the fingerprint

  else  -- undo: your own press, within ten minutes, if nothing has been built on it
    if old.person_id <> me.id or old.undone or old.what not in ('month', 'invite', 'link') or old.at < clock_timestamp() - interval '10 minutes' then raise exception 'nothing_to_undo'; end if;
    brand := old.brand_id; month := old.month_id;
    if old.what = 'month' then
      if exists (select 1 from g.reels r where r.month_id = month) or exists (select 1 from g.events x where x.n > old.n and not x.undone and x.what <> 'undo' and (x.month_id = month or (old.was ? 'new_brand' and x.brand_id = brand))) then raise exception 'nothing_to_undo'; end if;
      update g.months set gone = true where id = month;
      if old.was ? 'new_brand' then update g.brands set gone = true where id = brand; end if;
    else
      -- Somebody has already opened it: the link did its work, and taking it back would change nothing.
      update g.invites set gone = true where id = (old.data->>'invite')::uuid and opened_at is null and not gone;
      if not found then raise exception 'nothing_to_undo'; end if;
      if old.what = 'invite' then update g.people set gone = true where id = (old.data->>'person')::uuid;
      else update g.invites set gone = false where id in (select (x#>>'{}')::uuid from jsonb_array_elements(coalesce(old.was->'shut', '[]')) x) and opened_at is null; end if;
    end if;
    update g.events set undone = true where id = old.id;
    d := jsonb_build_object('of', old.id, 'what', old.what); nw := jsonb_build_object('undone', old.id);
  end if;

  insert into g.events (id, person_id, brand_id, month_id, what, data, was, now) values (p_id, me.id, brand, month, p_what, d, was, nw);
  return nw;
end
$$;

-- Typing, and then the live line: Gecko's screens always, the client's only when a client typed.
create function g.type(p_id uuid, p_ops jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare got jsonb := g.write(p_id, p_ops); br uuid; me g.people := g.me();
begin
  if not got ? 'again' then
    select r.brand_id into br from g.reels r where r.id = (p_ops->0->>'reel')::uuid;
    if br is not null then perform g.ping(br, case me.side when 'client' then array['gecko', 'client'] else array['gecko'] end); end if;
  end if;
  return got;
end
$$;

-- ---------- reading ----------
-- The reels of a month, as this person may see them. A client sees a reel once something was given to them, by the name it had then.
create function g.reels_for(me g.people, p_month uuid) returns jsonb language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'kind', r.kind, 'since', r.since, 'step', r.step, 'stand', r.stand, 'turn', g.turn(r), 'scope', r.scope,
      'title', coalesce(case when me.side = g.pen(r) then (select l.text from g.lines l where l.reel_id = r.id and l.kind = 'title') else x.title end, ''))
    order by r.pos, r.id), '[]')
  from g.reels r
  left join lateral (select (select e->>'text' from jsonb_array_elements(v.content) e where e->>'kind' = 'title' limit 1) title
    from g.versions v where v.reel_id = r.id and v.what = 'words' and v.given order by v.v desc limit 1) x on true
  where r.month_id = p_month and not r.gone and (me.side = 'gecko' or x.title is not null or g.pen(r) = me.side)
$$;
create function g.pulse_for(me g.people, p_brand uuid) returns bigint language sql stable security definer set search_path = '' as $$
  select coalesce((select n from g.pulse where brand_id = p_brand and side = me.side), 0)
$$;
-- Everything the first screen needs, in one answer.
create function g.home() returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare me g.people := g.me();
begin
  if auth.uid() is null then raise exception 'sign_in'; end if;
  if me.id is null or me.gone then return jsonb_build_object('me', null, 'may_begin', g.may_begin()); end if;
  return jsonb_build_object(
    'me', jsonb_build_object('id', me.id, 'name', me.name, 'side', me.side, 'role', me.role),
    'brands', (select coalesce(jsonb_agg(jsonb_build_object('id', b.id, 'name', b.name, 'n', g.pulse_for(me, b.id)) order by lower(b.name), b.id), '[]') from g.brands b where not b.gone and g.sees(me, b.id)),
    'months', (select coalesce(jsonb_agg(jsonb_build_object('id', m.id, 'brand', m.brand_id, 'name', m.name, 'reels', g.reels_for(me, m.id)) order by m.at desc, m.id), '[]')
      from g.months m join g.brands b on b.id = m.brand_id where not m.gone and not b.gone and g.sees(me, m.brand_id)),
    'problems', case when me.role = 'founder' then (select count(*) from g.problems where at > now() - interval '7 days') end);
end
$$;
create function g.month(p_month uuid) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare me g.people := g.me(); m g.months; b g.brands; boss boolean; mine jsonb;
begin
  if auth.uid() is null then raise exception 'sign_in'; end if;
  select * into m from g.months where id = p_month; select * into b from g.brands where id = m.brand_id;
  if me.id is null or me.gone or m.id is null or m.gone or b.gone or not g.sees(me, m.brand_id) then raise exception 'not_found'; end if;
  boss := coalesce(me.role in ('founder', 'producer'), false); mine := g.reels_for(me, m.id);
  return jsonb_build_object('id', m.id, 'name', m.name, 'brand', jsonb_build_object('id', b.id, 'name', b.name), 'n', g.pulse_for(me, b.id), 'reels', mine,
    -- How many more there are: a client may know that Gecko is writing, never what.
    'more', case when me.side = 'client' then (select count(*) from g.reels r where r.month_id = m.id and not r.gone) - jsonb_array_length(mine) else 0 end,
    'people', case when boss then (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'name', p.name, 'decides', s.decides, 'money', s.money,
        'in', p.user_id is not null, 'link', (select jsonb_build_object('until', i.until) from g.invites i where i.person_id = p.id and not i.gone and i.opened_at is null order by i.at desc limit 1)) order by lower(p.name), p.id), '[]')
      from g.seats s join g.people p on p.id = s.person_id where s.brand_id = b.id and p.side = 'client' and not p.gone) end,
    -- The log, newest first: this month's lines and the brand's own.
    'log', case when me.side = 'gecko' then (select coalesce(jsonb_agg(x.j order by x.n desc), '[]') from (
        select e.n, jsonb_build_object('id', e.id, 'at', e.at, 'what', e.what, 'who', p.name, 'me', p.id = me.id, 'name', e.data->>'name', 'undone', e.undone) j
        from g.events e join g.people p on p.id = e.person_id
        where e.brand_id = b.id and (e.month_id = m.id or e.month_id is null) and e.what <> 'undo' and (boss or e.reel_id is not null) order by e.n desc limit 40) x) end);
end
$$;

-- ---------- when something breaks ----------
-- What broke, on which page, and the presses before it. Never the words on the page.
create table g.problems (id uuid primary key, person_id uuid references g.people(id), at timestamptz not null default clock_timestamp(),
  page text not null, what text not null, presses jsonb not null default '[]', device text);
create index on g.problems (at);
create function g.problem(p_id uuid, p_data jsonb) returns void language plpgsql security definer set search_path = '' as $$
declare me g.people := g.me();
begin
  if me.id is null then raise exception 'sign_in'; end if;
  if p_id is null or jsonb_typeof(p_data) is distinct from 'object' then raise exception 'bad_call'; end if;
  if (select count(*) from g.problems where person_id = me.id and at > now() - interval '1 hour') >= 30 then return; end if;
  insert into g.problems (id, person_id, page, what, presses, device) values (p_id, me.id, left(coalesce(p_data->>'page', ''), 200), left(coalesce(p_data->>'what', ''), 1000),
    case when jsonb_typeof(p_data->'presses') = 'array' and length((p_data->'presses')::text) <= 8000 then p_data->'presses' else '[]' end, left(p_data->>'device', 300)) on conflict (id) do nothing;
end
$$;
create function g.problems_seen() returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare me g.people := g.me();
begin
  if me.role is distinct from 'founder' then raise exception 'not_you'; end if;
  return (select coalesce(jsonb_agg(x.j order by x.at desc), '[]') from (select z.at, jsonb_build_object('id', z.id, 'at', z.at, 'who', p.name, 'page', z.page, 'what', z.what, 'presses', z.presses) j
    from g.problems z left join g.people p on p.id = z.person_id order by z.at desc limit 50) x);
end
$$;

-- Somebody whose seat was taken back is nobody here, whatever their login says.
create or replace function g.me() returns g.people language sql stable security definer set search_path = '' as $$ select p from g.people p where p.user_id = auth.uid() and not p.gone $$;

-- ---------- what a browser can reach ----------
revoke all on all tables in schema g from public, authenticated, anon;
revoke all on all functions in schema g from public, authenticated, anon;
grant usage on schema g to authenticated, service_role;
grant execute on function g.press(uuid, text, uuid, text, jsonb), g.type(uuid, jsonb), g.read_version(uuid, text, int), g.read_page(uuid),
  g.home(), g.month(uuid), g.begin(text), g.hears(text), g.problem(uuid, jsonb), g.problems_seen() to authenticated;
grant execute on function g.open_link(text, text), g.opened(text, text, uuid) to service_role;

-- Supabase's API only shows schema public, so each door has a one-line front there. They add no rights: they run as whoever calls.
create function public.next_press(p_id uuid, p_what text, p_on uuid, p_seen text default null, p_data jsonb default '{}') returns jsonb language sql set search_path = '' as $$ select g.press(p_id, p_what, p_on, p_seen, p_data) $$;
create function public.next_type(p_id uuid, p_ops jsonb) returns jsonb language sql set search_path = '' as $$ select g.type(p_id, p_ops) $$;
create function public.next_page(p_reel uuid) returns jsonb language sql stable set search_path = '' as $$ select g.read_page(p_reel) $$;
create function public.next_version(p_reel uuid, p_what text, p_v int) returns jsonb language sql stable set search_path = '' as $$ select g.read_version(p_reel, p_what, p_v) $$;
create function public.next_home() returns jsonb language sql stable set search_path = '' as $$ select g.home() $$;
create function public.next_month(p_month uuid) returns jsonb language sql stable set search_path = '' as $$ select g.month(p_month) $$;
create function public.next_begin(p_name text) returns void language sql set search_path = '' as $$ select g.begin(p_name) $$;
create function public.next_problem(p_id uuid, p_data jsonb) returns void language sql set search_path = '' as $$ select g.problem(p_id, p_data) $$;
create function public.next_problems() returns jsonb language sql stable set search_path = '' as $$ select g.problems_seen() $$;
create function public.next_open_link(p_hash text, p_opener text) returns jsonb language sql set search_path = '' as $$ select g.open_link(p_hash, p_opener) $$;
create function public.next_opened(p_hash text, p_opener text, p_user uuid) returns void language sql set search_path = '' as $$ select g.opened(p_hash, p_opener, p_user) $$;
revoke all on function public.next_press(uuid, text, uuid, text, jsonb), public.next_type(uuid, jsonb), public.next_page(uuid), public.next_version(uuid, text, int), public.next_home(), public.next_month(uuid),
  public.next_begin(text), public.next_problem(uuid, jsonb), public.next_problems(), public.next_open_link(text, text), public.next_opened(text, text, uuid) from public, anon, authenticated;
grant execute on function public.next_press(uuid, text, uuid, text, jsonb), public.next_type(uuid, jsonb), public.next_page(uuid), public.next_version(uuid, text, int), public.next_home(), public.next_month(uuid),
  public.next_begin(text), public.next_problem(uuid, jsonb), public.next_problems() to authenticated;
grant execute on function public.next_open_link(text, text), public.next_opened(text, text, uuid) to service_role;

-- ==== 202612260003_next_writing.sql ====
-- The new Gecko app, the writing space: what a month's screen needs to write on, send, read and answer.
-- It adds reading only. Every change still goes through g.type and g.press, by the rules of part 1.
--
-- 1. Whoever holds the pen gets the live lines. The other side gets what was given to it, exactly as it was given.
-- 2. What surrounds the words (the shot, who, where) is Gecko's: a client's answer doesn't contain it.

-- One reel, as this person may read it.
create function g.reel_for(me g.people, r g.reels) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare gecko boolean := me.side = 'gecko'; now_v g.versions; ok_v g.versions; out jsonb := '{}';
begin
  if r.on_table is not null and g.what(r.step) = 'words' then select * into now_v from g.versions v where v.reel_id = r.id and v.what = 'words' and v.v = r.on_table; end if;
  select * into ok_v from g.versions v where v.reel_id = r.id and v.what = 'words' and v.v = coalesce(r.ok->>'script', r.ok->>'idea')::int;
  if now_v.side is distinct from me.side and now_v.given is not true then now_v := null; end if;
  if ok_v.side is distinct from me.side and ok_v.given is not true then ok_v := null; end if;
  out := jsonb_build_object('table', r.on_table, 'if_done', r.if_done, 'given', now_v.content, 'agreed', ok_v.content,
    'fixed', (select count(*) from g.versions v where v.reel_id = r.id and v.what = 'words' and v.kept_yes and v.given and v.v <= coalesce(ok_v.v, 0)),
    'items', (select coalesce(jsonb_agg(jsonb_build_object('id', i.id, 'line', i.line_id, 'kind', i.kind, 'text', i.text, 'state', i.state) order by i.at, i.id), '[]')
      from g.items i where i.reel_id = r.id and i.what = g.what(r.step) and i.v = r.on_table and i.state <> 'withdrawn'),
    'lines', case when me.side = g.pen(r) then g.read_page(r.id) end);
  if gecko then
    out := out || jsonb_build_object('pos', r.pos, 'format', r.format, 'seconds', r.seconds, 'job', r.job, 'code', r.code);
  end if;
  return out;
end
$$;

create or replace function g.month(p_month uuid) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare me g.people := g.me(); m g.months; b g.brands; boss boolean; mine jsonb;
begin
  if auth.uid() is null then raise exception 'sign_in'; end if;
  select * into m from g.months where id = p_month; select * into b from g.brands where id = m.brand_id;
  if me.id is null or me.gone or m.id is null or m.gone or b.gone or not g.sees(me, m.brand_id) then raise exception 'not_found'; end if;
  boss := coalesce(me.role in ('founder', 'producer'), false);
  select coalesce(jsonb_agg(x.e || g.reel_for(me, r) order by x.o), '[]') into mine
    from jsonb_array_elements(g.reels_for(me, m.id)) with ordinality x(e, o) join g.reels r on r.id = (x.e->>'id')::uuid;
  return jsonb_build_object('id', m.id, 'name', m.name, 'brand', jsonb_build_object('id', b.id, 'name', b.name), 'n', g.pulse_for(me, b.id), 'reels', mine,
    'hooks', m.hooks, 'may', g.decides(me, m.brand_id),
    -- How many more there are: a client may know that Gecko is writing, never what.
    'more', case when me.side = 'client' then (select count(*) from g.reels r where r.month_id = m.id and not r.gone) - jsonb_array_length(mine) else 0 end,
    'people', case when boss then (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'name', p.name, 'decides', s.decides, 'money', s.money,
        'in', p.user_id is not null, 'link', (select jsonb_build_object('until', i.until) from g.invites i where i.person_id = p.id and not i.gone and i.opened_at is null order by i.at desc limit 1)) order by lower(p.name), p.id), '[]')
      from g.seats s join g.people p on p.id = s.person_id where s.brand_id = b.id and p.side = 'client' and not p.gone) end,
    -- The log, newest first: this month's lines and the brand's own.
    'log', case when me.side = 'gecko' then (select coalesce(jsonb_agg(x.j order by x.n desc), '[]') from (
        select e.n, jsonb_build_object('id', e.id, 'at', e.at, 'what', e.what, 'who', p.name, 'me', p.id = me.id, 'name', e.data->>'name', 'undone', e.undone) j
        from g.events e join g.people p on p.id = e.person_id
        where e.brand_id = b.id and (e.month_id = m.id or e.month_id is null) and e.what <> 'undo' and (boss or e.reel_id is not null) order by e.n desc limit 40) x) end);
end
$$;

-- Everything a reel has been: what was given, and the words that were replaced. Gecko's people only.
create function g.past(p_reel uuid) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare me g.people := g.me(); r g.reels;
begin
  select * into r from g.reels where id = p_reel;
  if me.id is null or r.id is null or me.side <> 'gecko' or not g.sees(me, r.brand_id) or g.pen(r) <> 'gecko' then raise exception 'not_found'; end if;
  return jsonb_build_object(
    'versions', (select coalesce(jsonb_agg(jsonb_build_object('v', v.v, 'at', v.at, 'who', p.name, 'content', v.content, 'given', v.given, 'kept', v.kept_yes) order by v.v desc), '[]')
      from g.versions v join g.people p on p.id = v.by_id where v.reel_id = r.id and v.what = 'words'),
    'lines', (select coalesce(jsonb_agg(x.j order by x.n desc), '[]') from (select k.n, jsonb_build_object('n', k.n, 'line', k.line_id, 'text', k.text, 'at', k.at, 'who', p.name) j
      from g.line_log k join g.lines l on l.id = k.line_id join g.people p on p.id = k.by_id where l.reel_id = r.id order by k.n desc limit 100) x));
end
$$;
-- Two people wrote on one line, and somebody has looked at the words underneath.
create function g.looked(p_n bigint) returns void language plpgsql security definer set search_path = '' as $$
declare me g.people := g.me(); r g.reels;
begin
  select x.* into r from g.line_log k join g.lines l on l.id = k.line_id join g.reels x on x.id = l.reel_id where k.n = p_n;
  if me.id is null or r.id is null or not g.sees(me, r.brand_id) then raise exception 'not_found'; end if;
  if not g.decides(me, r.brand_id) or me.side <> g.pen(r) then raise exception 'not_you'; end if;
  update g.line_log set looked = true where n = p_n;
end
$$;

revoke all on function g.reel_for(g.people, g.reels), g.month(uuid), g.past(uuid), g.looked(bigint) from public, anon, authenticated;
grant execute on function g.month(uuid) to authenticated;
-- The two new doors run as their owner, so nobody signed in can reach g.past or g.looked by themselves. Both ask who is there first.
create function public.next_past(p_reel uuid) returns jsonb language sql stable security definer set search_path = '' as $$ select g.past(p_reel) $$;
create function public.next_looked(p_n bigint) returns void language sql security definer set search_path = '' as $$ select g.looked(p_n) $$;
revoke all on function public.next_past(uuid), public.next_looked(bigint) from public, anon, authenticated;
grant execute on function public.next_past(uuid), public.next_looked(bigint) to authenticated;

-- ==== 202612260004_next_client.sql ====
-- The new Gecko app, the client's month: when it is filmed and what to have ready, and when they said yes to each reel.
--
-- The press g.press learns one more word: shoot (on a month, founder or producer). The one that was there keeps all of its own
-- and does everything else. Only these two names change hands: g.press and g.month are asked first, and ask the ones before.

-- No day: there was one and it was taken away. Nothing here is ever deleted.
create table g.shoots (
  month_id uuid primary key references g.months(id), day date, at time, place text not null default '' check (length(place) <= 200),
  ready jsonb not null default '[]' check (jsonb_typeof(ready) = 'array' and length(ready::text) <= 6000)   -- what the client prepares, one thing a line
);
alter table g.shoots enable row level security;
revoke all on table g.shoots from public, authenticated, anon;

create function g.shoot_of(p_month uuid) returns jsonb language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('day', s.day, 'at', to_char(s.at, 'HH24:MI'), 'place', s.place, 'ready', s.ready) from g.shoots s where s.month_id = p_month and s.day is not null
$$;
create function g.put_shoot(p_month uuid, p_shoot jsonb) returns void language plpgsql security definer set search_path = '' as $$
begin
  if p_shoot->>'day' is null then update g.shoots set day = null where month_id = p_month; return; end if;
  insert into g.shoots as s (month_id, day, at, place, ready) values (p_month, (p_shoot->>'day')::date, nullif(p_shoot->>'at', '')::time, trim(coalesce(p_shoot->>'place', '')),
    (select coalesce(jsonb_agg(trim(x) order by o), '[]') from jsonb_array_elements_text(coalesce(p_shoot->'ready', '[]')) with ordinality y(x, o) where trim(x) <> ''))
  on conflict (month_id) do update set day = excluded.day, at = excluded.at, place = excluded.place, ready = excluded.ready;
end
$$;

alter function g.press(uuid, text, uuid, text, jsonb) rename to press_before;
create function g.press(p_id uuid, p_what text, p_on uuid, p_seen text default null, p_data jsonb default '{}') returns jsonb
language plpgsql security definer set search_path = '' as $$
declare me g.people := g.me(); e g.events; old g.events; m g.months; d jsonb := coalesce(p_data, '{}'); was jsonb; nw jsonb;
begin
  if p_what = 'undo' then select * into old from g.events where id = p_on and what = 'shoot'; end if;
  if p_what is distinct from 'shoot' and old.id is null then return g.press_before(p_id, p_what, p_on, p_seen, p_data); end if;

  if me.id is null then raise exception 'sign_in'; end if;
  if p_id is null or p_on is null or jsonb_typeof(d) <> 'object' then raise exception 'bad_call'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_id::text, 0));
  select * into e from g.events where id = p_id;
  if found then if e.person_id <> me.id then raise exception 'bad_call'; end if; return e.now; end if;
  select * into m from g.months where id = coalesce(old.month_id, p_on) for update;
  if m.id is null or m.gone or not g.sees(me, m.brand_id) then raise exception 'not_found'; end if;
  if coalesce(me.role, '') not in ('founder', 'producer') then raise exception 'not_you'; end if;
  was := jsonb_build_object('shoot', g.shoot_of(m.id));

  if p_what = 'shoot' then
    -- A day that isn't one, an hour that isn't one, a list that isn't one: refused here, in one word, not by the table.
    if d->>'day' is not null and (d->>'day' !~ '^\d{4}-\d{2}-\d{2}$' or coalesce(d->>'at', '') !~ '^(([01]\d|2[0-3]):[0-5]\d)?$' or length(coalesce(d->>'place', '')) > 200
      or coalesce(jsonb_typeof(d->'ready'), 'array') <> 'array' or length(coalesce(d->'ready', '[]')::text) > 5000) then raise exception 'bad_call'; end if;
    begin perform g.put_shoot(m.id, d); exception when datetime_field_overflow then raise exception 'bad_call'; end;
    d := '{}';
  else  -- undo: your own, within ten minutes, if the shoot hasn't been changed since
    if old.person_id <> me.id or old.undone or old.at < clock_timestamp() - interval '10 minutes'
      or exists (select 1 from g.events x where x.month_id = m.id and x.what = 'shoot' and x.n > old.n and not x.undone) then raise exception 'nothing_to_undo'; end if;
    perform g.put_shoot(m.id, old.was->'shoot');
    update g.events set undone = true where id = old.id;
    d := jsonb_build_object('of', old.id, 'what', old.what);
  end if;
  nw := jsonb_build_object('shoot', g.shoot_of(m.id));
  insert into g.events (id, person_id, brand_id, month_id, what, data, was, now) values (p_id, me.id, m.brand_id, m.id, p_what, d, was, nw);
  return nw;
end
$$;

-- When a reel's words were agreed: the last press that gave it a yes, whoever's hand it was in. While its words are being
-- talked about again, an older yes has no day to show.
create function g.agreed_at(p_reel uuid) returns timestamptz language sql stable security definer set search_path = '' as $$
  select max(e.at) from g.events e where e.reel_id = p_reel and not e.undone and e.what in ('yes', 'close', 'handle', 'noted_yes')
    and coalesce(e.was->'ok'->>'script', e.was->'ok'->>'idea') is distinct from coalesce(e.now->'ok'->>'script', e.now->'ok'->>'idea')
$$;
alter function g.month(uuid) rename to month_before;
create function g.month(p_month uuid) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare x jsonb := g.month_before(p_month);  -- asks who is there, and refuses
begin
  return x || jsonb_build_object('shoot', g.shoot_of(p_month), 'reels', (select coalesce(jsonb_agg(r || jsonb_build_object('agreed_at',
      case when r->'agreed' <> 'null' and (r->>'stand' = 'making' or r->>'step' not in ('idea', 'script')) then g.agreed_at((r->>'id')::uuid) end) order by o), '[]') from jsonb_array_elements(x->'reels') with ordinality y(r, o)));
end
$$;

revoke all on function g.shoot_of(uuid), g.put_shoot(uuid, jsonb), g.agreed_at(uuid), g.press(uuid, text, uuid, text, jsonb), g.press_before(uuid, text, uuid, text, jsonb),
  g.month(uuid), g.month_before(uuid) from public, authenticated, anon;
grant execute on function g.press(uuid, text, uuid, text, jsonb), g.month(uuid) to authenticated;

-- ==== 202612260005_next_offers.sql ====
-- The new Gecko app, a proposal as a link: /for/brookie-x7k2m9. The document, their yes, the deposit, and then their month.
--
-- 1. The code at the end of the address is the key: whoever has the address may read. Nobody can guess it from the brand's name.
-- 2. A lead has no login. They reach two doors, and only with the code: read the proposal, and say yes to it.
-- 3. The yes is a person at the brand, and carries the fingerprint of the device it came from. When the deposit has arrived,
--    that device, and no other, opens the month.
-- 4. The deposit makes the month, with its price and its two payments. Nothing is typed twice, and nothing is deleted.

create table g.offers (
  id uuid primary key, brand_id uuid not null references g.brands(id), code text not null unique check (code ~ '^[a-z0-9]+(-[a-z0-9]+)*-[a-z0-9]{6}$' and length(code) <= 80),
  title text not null check (length(title) between 1 and 200), lang text not null default 'fr' check (lang in ('fr', 'en')),
  file text not null check (length(file) <= 200), pages jsonb not null default '[]' check (jsonb_typeof(pages) = 'array' and jsonb_array_length(pages) <= 60),  -- [{w, h}], one picture a page
  price numeric(12, 3) not null default 0 check (price >= 0), deposit numeric(12, 3) not null default 0 check (deposit >= 0),
  pay text not null default '' check (length(pay) <= 2000),   -- how they pay, in Gecko's words. Read only after a yes
  by_id uuid not null references g.people(id), at timestamptz not null default clock_timestamp(),
  opened_at timestamptz, seen_at timestamptz, seen int not null default 0,
  yes_at timestamptz, yes_person uuid references g.people(id), yes_hash text check (yes_hash ~ '^[0-9a-f]{64}$'), contact jsonb,
  paid_at timestamptz, month_id uuid references g.months(id),
  closed boolean not null default false, gone boolean not null default false, check (deposit <= price)
);
create index on g.offers (brand_id);
alter table g.offers enable row level security;
revoke all on table g.offers from public, authenticated, anon;

-- What Gecko sees of its proposals.
create function g.offers_for(me g.people) returns jsonb language sql stable security definer set search_path = '' as $$
  select case when me.role in ('founder', 'producer') then (select coalesce(jsonb_agg(jsonb_build_object('id', o.id, 'brand', o.brand_id, 'name', b.name, 'code', o.code, 'title', o.title, 'lang', o.lang,
      'price', o.price, 'deposit', o.deposit, 'pay', o.pay, 'at', o.at, 'seen', o.seen, 'seen_at', o.seen_at, 'yes_at', o.yes_at, 'contact', o.contact, 'paid_at', o.paid_at, 'month', o.month_id, 'closed', o.closed) order by o.at desc), '[]')
    from g.offers o join g.brands b on b.id = o.brand_id where not o.gone and not b.gone) end
$$;

-- ---------- the lead's two doors ----------
create function g.offer(p_code text, p_hash text) returns jsonb language plpgsql security definer set search_path = '' as $$
declare o g.offers; b g.brands; me g.people := g.me(); mine boolean;
begin
  select * into o from g.offers where code = p_code and not gone;
  select * into b from g.brands where id = o.brand_id;
  if o.id is null or b.gone then raise exception 'not_found'; end if;
  if o.closed and o.yes_at is null then return jsonb_build_object('closed', true, 'name', b.name, 'lang', o.lang); end if;
  mine := o.yes_hash is not null and o.yes_hash is not distinct from p_hash;
  return jsonb_build_object('name', b.name, 'title', o.title, 'lang', o.lang, 'file', o.file, 'pages', o.pages, 'price', o.price, 'deposit', o.deposit,
    'yes', o.yes_at is not null, 'mine', mine, 'who', case when mine then o.contact->>'name' end, 'pay', case when mine then o.pay end, 'paid', o.paid_at is not null, 'gecko', me.side is not distinct from 'gecko');
end
$$;
-- Opened, by somebody who isn't Gecko. Counted once an hour, so a page left open or read twice in a row is one reading.
create function g.offer_seen(p_code text) returns void language plpgsql security definer set search_path = '' as $$
declare o g.offers; me g.people := g.me();
begin
  if me.side is not distinct from 'gecko' then return; end if;
  update g.offers set opened_at = coalesce(opened_at, clock_timestamp()), seen_at = clock_timestamp(), seen = seen + 1
    where code = p_code and not gone and not closed and (seen_at is null or seen_at < clock_timestamp() - interval '1 hour') returning * into o;
  if o.id is not null then perform g.ping(o.brand_id, array['gecko']); end if;
end
$$;
create function g.offer_yes(p_code text, p_id uuid, p_hash text, p_data jsonb) returns void language plpgsql security definer set search_path = '' as $$
declare o g.offers; nm text := trim(coalesce(p_data->>'name', '')); ph text := trim(coalesce(p_data->>'phone', '')); em text := trim(coalesce(p_data->>'email', '')); who uuid;
begin
  if p_id is null or coalesce(p_hash, '') !~ '^[0-9a-f]{64}$' then raise exception 'bad_call'; end if;
  select * into o from g.offers where code = p_code and not gone for update;
  if o.id is null or exists (select 1 from g.brands b where b.id = o.brand_id and b.gone) then raise exception 'not_found'; end if;
  if o.yes_at is not null then if o.yes_hash = p_hash then return; end if; raise exception 'not_now'; end if;  -- the same yes twice, or somebody was faster
  if o.closed then raise exception 'not_now'; end if;
  if length(nm) not between 1 and 120 or length(regexp_replace(ph, '\D', '', 'g')) not between 8 and 15 or length(ph) > 40 or length(em) > 200 or (em <> '' and em !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$') then raise exception 'needs_words'; end if;
  insert into g.people (name, side, by_link) values (nm, 'client', true) returning id into who;
  insert into g.seats (person_id, brand_id, decides, money) values (who, o.brand_id, true, true);
  update g.offers set yes_at = clock_timestamp(), yes_person = who, yes_hash = p_hash, contact = jsonb_build_object('name', nm, 'phone', ph, 'email', em) where id = o.id;
  insert into g.events (id, person_id, brand_id, what, data) values (p_id, who, o.brand_id, 'offer_yes', jsonb_build_object('offer', o.id, 'name', o.title));
end
$$;

-- ---------- Gecko's presses ----------
-- offer: a proposal, with its brand if the brand is new. offer_shut and offer_open: nobody can say yes to it, or they can again.
-- offer_paid: the deposit is here. It opens the month, and the way in for whoever said yes.
alter function g.press(uuid, text, uuid, text, jsonb) rename to press_shoot;
create function g.press(p_id uuid, p_what text, p_on uuid, p_seen text default null, p_data jsonb default '{}') returns jsonb
language plpgsql security definer set search_path = '' as $$
declare me g.people := g.me(); e g.events; old g.events; o g.offers; b g.brands; d jsonb := coalesce(p_data, '{}'); was jsonb := '{}'; nw jsonb; brand uuid; month uuid; invite uuid; nm text; at_once boolean;
begin
  if p_what = 'undo' then select * into old from g.events where id = p_on and what in ('offer', 'offer_paid'); end if;
  if p_what is null or (p_what not in ('offer', 'offer_shut', 'offer_open', 'offer_paid') and old.id is null) then return g.press_shoot(p_id, p_what, p_on, p_seen, p_data); end if;

  if me.id is null then raise exception 'sign_in'; end if;
  if p_id is null or p_on is null or jsonb_typeof(d) <> 'object' then raise exception 'bad_call'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_id::text, 0));
  select * into e from g.events where id = p_id;
  if found then if e.person_id <> me.id then raise exception 'bad_call'; end if; return e.now; end if;
  if coalesce(me.role, '') not in ('founder', 'producer') then raise exception 'not_you'; end if;

  if p_what = 'offer' then
    brand := (d->>'brand')::uuid; nm := trim(coalesce(d->>'title', ''));
    if brand is null or exists (select 1 from g.offers x where x.id = p_on) then raise exception 'bad_call'; end if;
    if length(nm) not between 1 and 200 then raise exception 'needs_words'; end if;
    perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(brand::text, 3));
    select * into b from g.brands where id = brand;
    if b.id is null then
      if length(trim(coalesce(d->>'brand_name', ''))) not between 1 and 160 then raise exception 'needs_words'; end if;
      insert into g.brands (id, name) values (brand, trim(d->>'brand_name')) returning * into b; was := '{"new_brand": true}';
    elsif b.gone then raise exception 'not_found'; end if;
    begin
      insert into g.offers (id, brand_id, code, title, lang, file, pages, price, deposit, pay, by_id) values (p_on, brand, d->>'code', nm, coalesce(d->>'lang', 'fr'), d->>'file', coalesce(d->'pages', '[]'),
        coalesce((d->>'price')::numeric, 0), coalesce((d->>'deposit')::numeric, 0), trim(coalesce(d->>'pay', '')), me.id);
    exception when check_violation or not_null_violation or unique_violation or numeric_value_out_of_range or invalid_text_representation then raise exception 'bad_call'; end;
    nw := jsonb_build_object('offer', p_on, 'brand', brand); d := jsonb_build_object('offer', p_on, 'name', b.name);

  elsif p_what = 'undo' then
    if old.person_id <> me.id or old.undone or old.at < clock_timestamp() - interval '10 minutes' then raise exception 'nothing_to_undo'; end if;
    select * into o from g.offers where id = (old.data->>'offer')::uuid for update; brand := old.brand_id; month := old.month_id;
    if old.what = 'offer' then
      if o.opened_at is not null or o.yes_at is not null then raise exception 'nothing_to_undo'; end if;
      update g.offers set gone = true where id = o.id;
      if old.was ? 'new_brand' and not exists (select 1 from g.months x where x.brand_id = brand) and not exists (select 1 from g.offers x where x.brand_id = brand and not x.gone) then update g.brands set gone = true where id = brand; end if;
    else
      if exists (select 1 from g.reels r where r.month_id = month) or exists (select 1 from g.invites i where i.id = (old.now->>'invite')::uuid and i.opened_at is not null) then raise exception 'nothing_to_undo'; end if;
      update g.months set gone = true where id = month;
      update g.invites set gone = true where id = (old.now->>'invite')::uuid;
      update g.offers set paid_at = null, month_id = null where id = o.id;
    end if;
    update g.events set undone = true where id = old.id;
    d := jsonb_build_object('of', old.id, 'what', old.what); nw := jsonb_build_object('undone', old.id);

  else
    select * into o from g.offers where id = p_on and not gone for update;
    if o.id is null then raise exception 'not_found'; end if;
    brand := o.brand_id;
    if p_what in ('offer_shut', 'offer_open') then
      if o.yes_at is not null then raise exception 'not_now'; end if;
      update g.offers set closed = p_what = 'offer_shut' where id = o.id;
      nw := jsonb_build_object('offer', o.id);
    else
      if o.yes_at is null or o.paid_at is not null then raise exception 'not_now'; end if;
      month := (d->>'month')::uuid; nm := trim(coalesce(d->>'name', ''));
      if month is null or (d->>'invite')::uuid is null or exists (select 1 from g.months x where x.id = month) then raise exception 'bad_call'; end if;
      if length(nm) not between 1 and 80 then raise exception 'needs_words'; end if;
      if exists (select 1 from g.months x where x.brand_id = brand and x.name = nm and not x.gone) then raise exception 'month_exists'; end if;
      insert into g.months (id, brand_id, name, price) values (month, brand, nm, o.price);
      at_once := o.deposit >= o.price;
      if o.price > 0 then
        insert into g.money (month_id, dir, label, amount, opens, paid_on) values (month, 'in', case when at_once then 'full' else 'deposit' end, case when at_once then o.price else o.deposit end, 'shoot', current_date);
        if not at_once then insert into g.money (month_id, dir, label, amount, opens) values (month, 'in', 'balance', o.price - o.deposit, 'files'); end if;
      end if;
      -- The way in was made by the device that said yes. Three months: somebody may pay and open it much later.
      -- Pressed, taken back and pressed again: it is the same way in, open again.
      insert into g.invites (id, person_id, hash, by_id, until) values ((d->>'invite')::uuid, o.yes_person, o.yes_hash, me.id, clock_timestamp() + interval '90 days')
        on conflict (hash) do update set gone = false, until = excluded.until where invites.person_id = excluded.person_id and invites.opened_at is null returning id into invite;
      if invite is null then raise exception 'bad_call'; end if;
      update g.offers set paid_at = clock_timestamp(), month_id = month where id = o.id;
      nw := jsonb_build_object('month', month, 'invite', invite);
    end if;
    select * into b from g.brands where id = brand;
    d := jsonb_build_object('offer', o.id, 'name', b.name);
  end if;
  insert into g.events (id, person_id, brand_id, month_id, what, data, was, now) values (p_id, me.id, brand, month, p_what, d, was, nw);
  return nw;
end
$$;

alter function g.home() rename to home_before;
create function g.home() returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare x jsonb := g.home_before();
begin
  return case when x->'me'->>'role' in ('founder', 'producer') then x || jsonb_build_object('offers', g.offers_for(g.me())) else x end;
end
$$;

revoke all on function g.offers_for(g.people), g.offer(text, text), g.offer_seen(text), g.offer_yes(text, uuid, text, jsonb), g.press(uuid, text, uuid, text, jsonb), g.press_shoot(uuid, text, uuid, text, jsonb),
  g.home(), g.home_before() from public, authenticated, anon;
grant execute on function g.press(uuid, text, uuid, text, jsonb), g.home() to authenticated;

-- ---------- the doors ----------
-- next_* is for people with a login, and nobody else. lead_* is these three, for whoever holds the code of a proposal.
create function public.lead_offer(p_code text, p_hash text default null) returns jsonb language sql stable security definer set search_path = '' as $$ select g.offer(p_code, p_hash) $$;
create function public.lead_seen(p_code text) returns void language sql security definer set search_path = '' as $$ select g.offer_seen(p_code) $$;
create function public.lead_yes(p_code text, p_id uuid, p_hash text, p_data jsonb) returns void language sql security definer set search_path = '' as $$ select g.offer_yes(p_code, p_id, p_hash, p_data) $$;
-- Who may put a file away: the founder and the producer.
create function public.next_may_file() returns boolean language sql stable security definer set search_path = '' as $$ select coalesce((g.me()).role in ('founder', 'producer'), false) $$;
revoke all on function public.lead_offer(text, text), public.lead_seen(text), public.lead_yes(text, uuid, text, jsonb), public.next_may_file() from public, anon, authenticated;
grant execute on function public.lead_offer(text, text), public.lead_seen(text), public.lead_yes(text, uuid, text, jsonb) to anon, authenticated;
grant execute on function public.next_may_file() to authenticated;

-- The documents. A public shelf whose addresses can't be guessed or listed: they are handed out by g.offer, to whoever has the code.
do $do$
begin
  if exists (select 1 from information_schema.tables where table_schema = 'storage' and table_name = 'buckets') then
    insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
      values ('offers', 'offers', true, 26214400, array['application/pdf', 'image/webp', 'image/jpeg', 'image/png']) on conflict (id) do nothing;
    execute $p$create policy offers_insert on storage.objects for insert to authenticated with check (bucket_id = 'offers' and public.next_may_file())$p$;
  end if;
end
$do$;

-- ==== 202612260006_next_cuts.sql ====
-- The new Gecko app, the video: its versions, the notes on its seconds, the yes, the clean files at the end, and the payment that opens them.
--
-- The rules were there from the first day (part 1: send, answer, yes on step edit; deliver on step ready). Here is what a
-- screen needs around them: where a preview is kept, who may watch it, and what each side reads of it.
-- A version of a video is {"file": "<shelf>/<path>", "seconds": 38.2, "changed": "..."}. The clean files are {"link": "https://..."}.

-- A video that was given can be watched by whoever sees its brand. One that wasn't, only by Gecko.
create function g.may_watch(p_file text) returns boolean language plpgsql stable security definer set search_path = '' as $$
declare me g.people := g.me();
begin
  if me.id is null or me.gone then return false; end if;
  return exists (select 1 from g.versions v join g.reels r on r.id = v.reel_id
    where v.what = 'cut' and v.content->>'file' = p_file and not r.gone and g.sees(me, r.brand_id) and (me.side = 'gecko' or v.given));
end
$$;
create index on g.versions ((content->>'file')) where what = 'cut';

-- What a reel's page shows of its video, for this person.
create function g.cut_for(me g.people, r g.reels) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare c g.versions; f g.versions; final jsonb;
begin
  select * into c from g.versions v where v.reel_id = r.id and v.what = 'cut' and (me.side = 'gecko' or v.given) order by v.v desc limit 1;
  if r.step in ('ready', 'live') then
    select * into f from g.versions v where v.reel_id = r.id and v.what = 'final' and v.given order by v.v desc limit 1;
    if f.v is not null then
      -- Before the balance, a client knows the files are there, and not where.
      final := case when me.side = 'gecko' or g.gate_open(r.month_id, 'files') then f.content else '{"locked": true}'::jsonb end;
    end if;
  end if;
  return jsonb_build_object('cut', case when c.v is not null then jsonb_build_object('v', c.v, 'at', c.at, 'given', c.given, 'file', c.content->>'file', 'seconds', c.content->'seconds', 'changed', coalesce(c.content->>'changed', '')) end,
    'final', final,
    'notes', (select coalesce(jsonb_agg(jsonb_build_object('id', i.id, 'v', i.v, 'spot', i.spot, 'text', i.text, 'state', i.state, 'who', p.name, 'mine', p.id = me.id, 'at', i.at) order by i.v desc, i.spot nulls first, i.at, i.id), '[]')
      from g.items i join g.people p on p.id = i.by_id where i.reel_id = r.id and i.what = 'cut' and i.state <> 'withdrawn'));
end
$$;

-- The month's payments, for whoever may see money: the founder, the producer, and a client whose chair says so.
create function g.money_for(me g.people, p_month uuid) returns jsonb language sql stable security definer set search_path = '' as $$
  select case when me.role in ('founder', 'producer') or exists (select 1 from g.seats s join g.months m on m.brand_id = s.brand_id where m.id = p_month and s.person_id = me.id and s.money and me.side = 'client') then
    (select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'label', x.label, 'amount', x.amount, 'paid_on', x.paid_on, 'opens', x.opens) order by x.opens desc nulls last, x.label), '[]') from g.money x where x.month_id = p_month and x.dir = 'in') end
$$;

alter function g.month(uuid) rename to month_shoot;
create function g.month(p_month uuid) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare x jsonb := g.month_shoot(p_month); me g.people := g.me();  -- the first one asks who is there, and refuses
begin
  return x || jsonb_build_object('money', g.money_for(me, p_month), 'reels', (select coalesce(jsonb_agg(e || g.cut_for(me, r) order by o), '[]') from jsonb_array_elements(x->'reels') with ordinality y(e, o) join g.reels r on r.id = (e->>'id')::uuid));
end
$$;

revoke all on function g.may_watch(text), g.cut_for(g.people, g.reels), g.money_for(g.people, uuid), g.month(uuid), g.month_shoot(uuid) from public, authenticated, anon;
grant execute on function g.month(uuid) to authenticated;

create function public.next_may_watch(p_file text) returns boolean language sql stable security definer set search_path = '' as $$ select g.may_watch(p_file) $$;
revoke all on function public.next_may_watch(text) from public, anon, authenticated;
grant execute on function public.next_may_watch(text) to authenticated;

-- The previews. Nothing on this shelf has an address: each time somebody watches, they get one that stops after an hour.
do $do$
begin
  if exists (select 1 from information_schema.tables where table_schema = 'storage' and table_name = 'buckets') then
    insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
      values ('cuts', 'cuts', false, 52428800, array['video/mp4', 'video/quicktime', 'video/webm']) on conflict (id) do nothing;
    execute $p$create policy cuts_insert on storage.objects for insert to authenticated with check (bucket_id = 'cuts' and public.next_may_file())$p$;
    -- 'previews' is the live app's shelf: a video that was brought over stays where it is, and is watched from here too.
    execute $p$create policy cuts_read on storage.objects for select to authenticated using (bucket_id in ('cuts', 'previews') and public.next_may_watch(bucket_id || '/' || name))$p$;
  end if;
end
$do$;

-- ==== 202612260007_next_bring.sql ====
-- The new Gecko app: bringing a campaign over from the live app, whole, with one press.
--
-- 1. It only reads the live app's tables. Nothing in them is changed, and the live app goes on as it was.
-- 2. What the client agreed stays agreed, with its day. What they were reading, they are still reading. What was private stays private.
-- 3. Whatever has no place of its own here (a comment on a line, a goal, who was on set) becomes a private line beside it, so nothing is lost.
-- 4. Only the founder, and only from a studio where they are the founder. The same campaign comes once.

create table g.brought (month_id uuid primary key references g.months(id), workspace_id uuid not null, client_id text not null, project_id text not null, at timestamptz not null default clock_timestamp());
alter table g.brought enable row level security;
revoke all on table g.brought from public, authenticated, anon;

create function g.may_bring(p_workspace uuid) returns boolean language plpgsql stable security definer set search_path = '' as $$
begin
  return coalesce((g.me()).role = 'founder', false) and exists (select 1 from public.workspace_members w where w.workspace_id = p_workspace and w.user_id = auth.uid() and w.role = 'founder');
end
$$;

-- What there is to bring: one row a campaign, with its scripts and its videos by name.
create function g.old() returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  if coalesce((g.me()).role, '') <> 'founder' then raise exception 'not_you'; end if;
  return (select coalesce(jsonb_agg(x.j order by x.brand, x.at desc), '[]') from (
    select c.brand, p.created_at at, jsonb_build_object('workspace', p.workspace_id, 'client', p.client_id, 'project', p.id, 'brand', c.brand, 'name', p.name,
      'ideas', (select count(*) from public.concepts k where k.workspace_id = p.workspace_id and k.project_id = p.id),
      'scripts', (select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'title', s.title) order by s.position, s.created_at), '[]') from public.scripts s where s.workspace_id = p.workspace_id and s.project_id = p.id),
      'videos', (select coalesce(jsonb_agg(jsonb_build_object('id', v.id, 'title', v.title) order by v.position, v.title), '[]') from public.cuts v where v.workspace_id = p.workspace_id and v.project_id = p.id),
      'people', (select count(*) from public.client_accounts a where a.workspace_id = p.workspace_id and a.client_id = p.client_id and a.revoked_at is null),
      'brought', (select b.month_id from g.brought b join g.months m on m.id = b.month_id where b.workspace_id = p.workspace_id and b.project_id = p.id and not m.gone limit 1)) j
    from public.projects p join public.clients c on c.workspace_id = p.workspace_id and c.id = p.client_id
    where g.may_bring(p.workspace_id) and p.status <> 'archived' and c.removed_at is null) x);
end
$$;

-- One line, if there are words on it. Gives back its id.
create function g.bring_line(p_reel uuid, p_kind text, p_text text, p_pos text, me uuid, p_about jsonb default '{}') returns uuid language plpgsql set search_path = '' as $$
declare l uuid := gen_random_uuid();
begin
  if p_kind <> 'title' and trim(coalesce(p_text, '')) = '' then return null; end if;
  insert into g.lines (id, reel_id, kind, text, about, pos, by_id) values (l, p_reel, p_kind, trim(coalesce(p_text, '')), p_about, p_pos, me);
  return l;
end
$$;
-- A line of the live app is up to three things at once: what we see, what we hear, what's on the screen. Here each is a line.
create function g.bring_beat(p_reel uuid, p_kind text, p jsonb, p_pos text, me uuid, p_about jsonb default '{}') returns uuid language plpgsql set search_path = '' as $$
declare see text := trim(coalesce(p->>'see', '')); hear text := trim(coalesce(p->>'hear', '')); shown text := trim(coalesce(p->>'text', '')); main uuid; a uuid; b uuid; c uuid;
begin
  if p_kind = 'hook' then
    -- The hook is its words. Without any, it is its picture.
    main := g.bring_line(p_reel, 'hook', coalesce(nullif(hear, ''), nullif(shown, ''), see), p_pos || 'a', me);
    if hear <> '' or shown <> '' then a := g.bring_line(p_reel, 'see', see, p_pos || 'b', me, p_about); end if;
    if hear <> '' then c := g.bring_line(p_reel, 'screen', shown, p_pos || 'c', me); end if;
    return main;
  end if;
  a := g.bring_line(p_reel, 'see', see, p_pos || 'a', me, p_about); b := g.bring_line(p_reel, 'say', hear, p_pos || 'b', me); c := g.bring_line(p_reel, 'screen', shown, p_pos || 'c', me);
  return coalesce(b, a, c);
end
$$;

create function g.bring(me g.people, p_month uuid, d jsonb) returns void language plpgsql security definer set search_path = '' as $$
declare
  ws uuid := (d->>'workspace')::uuid; cl text := d->>'client'; pr text := d->>'project'; brand uuid; month uuid := p_month; nm text; cta jsonb;
  c record; k record; s record; v record; n record; a record; x jsonb; r uuid; l uuid; who uuid; i int; reel_n int := 0; agreed jsonb; st text; sd text; v1 int; tbl int; picks jsonb; said uuid; note_at text; words text; ln jsonb; kd text; client uuid; done jsonb := '{}'; mine uuid;
begin
  select * into c from public.clients where workspace_id = ws and id = cl; select m.brand_id into brand from g.months m where m.id = month;

  -- ---------- the people ----------
  for a in select * from public.client_accounts y where y.workspace_id = ws and y.client_id = cl and y.revoked_at is null order by y.created_at loop
    nm := left(coalesce(nullif(trim(a.display_name), ''), split_part(a.email, '@', 1)), 120);
    select p.id into who from g.people p join g.seats t on t.person_id = p.id where t.brand_id = brand and p.side = 'client' and not p.gone and lower(p.name) = lower(nm) limit 1;
    if who is null then
      insert into g.people (name, side, by_link) values (nm, 'client', true) returning id into who;
      insert into g.seats (person_id, brand_id, decides, money) values (who, brand, a.role in ('owner', 'approver'), a.role in ('owner', 'finance'));
    end if;
    done := done || jsonb_build_object(lower(nm), who); client := coalesce(client, who);
  end loop;

  -- ---------- the ideas and the scripts ----------
  -- An idea and its script are one reel. An idea without a script is a reel too. In the order of the live app.
  for s in
    select q.* from (
      select 0 as o, y.position, y.created_at, y.id as script, y.concept_id as concept from public.scripts y where y.workspace_id = ws and y.project_id = pr
      union all
      select 1, z.position, z.created_at, null, z.id from public.concepts z where z.workspace_id = ws and z.project_id = pr and not exists (select 1 from public.scripts y where y.concept_id = z.id and y.project_id = pr)
    ) q order by q.o, q.position, q.created_at
  loop
    reel_n := reel_n + 1; r := gen_random_uuid(); agreed := '{}'; tbl := null; sd := null; ln := '{}'; i := 0;
    select * into k from public.concepts z where z.id = s.concept;
    select * into v from public.scripts y where y.id = s.script;
    kd := case when s.script is null then case k.format when 'carousel' then 'carousel' when 'static' then 'photos' else 'reel' end else 'reel' end;
    insert into g.reels (id, month_id, brand_id, kind, pos, seconds) values (r, month, brand, kd, 'm' || lpad(reel_n::text, 3, '0'), v.seconds);
    perform g.bring_line(r, 'title', coalesce(v.title, k.title), 'm', me.id);
    ln := ln || jsonb_build_object('goal', g.bring_line(r, 'idea', coalesce(nullif(trim(k.body), ''), case when s.script is not null then k.title end), 'm00', me.id));
    if s.script is null then perform g.bring_line(r, 'hook', k.hook, 'm01', me.id); end if;
    perform g.bring_line(r, 'note', case when trim(coalesce(k.refs, '')) <> '' then 'References: ' || trim(k.refs) end, 'm00n', me.id);
    if k.from_client then perform g.bring_line(r, 'note', 'An idea from ' || coalesce(nullif(k.author_name, ''), 'the client'), 'm00o', me.id); end if;

    if s.script is not null then
      for x in select e from jsonb_array_elements(v.hooks) with ordinality q(e, o) order by q.o loop
        ln := ln || jsonb_build_object('hook-' || i, g.bring_beat(r, 'hook', x, 'm1' || i, me.id)); i := i + 1; end loop;
      i := 0;
      for x in select e from jsonb_array_elements(v.beats) with ordinality q(e, o) order by q.o loop
        ln := ln || jsonb_build_object('beat-' || i, g.bring_beat(r, 'beat', x, 'm2' || lpad(i::text, 2, '0'), me.id, case when i = 0 or x->>'part' is distinct from v.beats->(i - 1)->>'part' then case x->>'part' when 'lead' then '{"beat": "Lead"}' when 'body' then '{"beat": "Body"}' else '{}' end else '{}' end::jsonb));
        i := i + 1; end loop;
      -- The last words are plain, or a line of their own kept as text.
      begin cta := case when trim(v.cta) like '{%' then trim(v.cta)::jsonb else jsonb_build_object('hear', v.cta) end; exception when others then cta := jsonb_build_object('hear', v.cta); end;
      ln := ln || jsonb_build_object('cta', g.bring_beat(r, 'beat', cta, 'm3', me.id, '{"beat": "End"}'));
      -- What stood around the script: private lines at the end of the page.
      perform g.bring_line(r, 'note', case when trim(v.goal) <> '' then 'Goal: ' || trim(v.goal) end, 'm40', me.id);
      select string_agg(o.name, ', ' order by o.kind desc, o.name) into words from public.production_options o where o.workspace_id = ws and o.client_id = cl
        and o.id::text in (select jsonb_array_elements_text(coalesce(v.shoot->'talent', '[]') || coalesce(v.shoot->'sets', '[]') || coalesce(v.shoot->'props', '[]')) union select v.shoot->>'set');
      words := concat_ws(', ', words, nullif(trim(coalesce(v.shoot->>'extraProps', '')), ''));
      perform g.bring_line(r, 'note', case when words <> '' then 'On set: ' || words end, 'm41', me.id);
      for x in select jsonb_build_object('k', y.key, 't', y.value) from jsonb_each_text(v.treatment) y where trim(y.value) <> '' loop
        perform g.bring_line(r, 'note', initcap(x->>'k') || ': ' || (x->>'t'), 'm42' || left(x->>'k', 2), me.id); end loop;
      for a in select y.* from public.shoot_day_reels y where y.script_id = s.script and y.removed_at is null loop
        perform g.bring_line(r, 'note', case when trim(a.note) <> '' then 'From the shoot: ' || trim(a.note) end, 'm43', me.id);
        for x in select jsonb_build_object('k', y.key, 't', y.value) from jsonb_each_text(a.line_changes) y where trim(y.value) <> '' loop
          select g2.pos into note_at from g.lines g2 where g2.id = (ln->>split_part(x->>'k', ':', 1))::uuid;
          perform g.bring_line(r, 'note', 'Changed on the shoot: ' || (x->>'t'), coalesce(note_at || 'y', 'm44'), me.id); end loop;
      end loop;
    end if;

    -- ---------- where it stands ----------
    st := coalesce(v.status, case k.status when 'idea' then 'draft' else k.status end);
    -- A script the client rewrote waits for Gecko. The words are theirs, on Gecko's page: read it, and send it for a yes.
    mine := null;
    if s.script is not null and v.written_by = 'client' and st = 'review' then
      perform g.bring_line(r, 'note', 'The last words are from ' || coalesce(nullif(v.author_name, ''), 'the client') || ' (version ' || v.version || '). Read them, then send them back for a yes.', 'm00a', me.id);
      st := 'theirs';
    end if;
    if s.script is null then
      if st = 'approved' then
        v1 := g.put(r, 'words', 'idea', g.page(r, 'idea'), me, false); agreed := jsonb_build_object('idea', v1);
        update g.reels set ok = agreed, step = (select b.step from g.road q join g.road b on b.kind = q.kind and b.pos = q.pos + 1 where q.kind = kd and q.step = 'idea') where id = r;
      elsif st in ('review', 'changes') then
        v1 := g.put(r, 'words', 'idea', g.page(r, 'idea'), me, false); update g.reels set stand = 'sent', on_table = v1, scope = 'idea' where id = r; tbl := v1;
      end if;
    else
      if st = 'approved' then
        v1 := g.put(r, 'words', 'all', g.page(r, 'all'), me, false);
        picks := (select coalesce(jsonb_agg(ln->('hook-' || q)), '[]') from generate_series(0, 2) q where ln->>('hook-' || q) is not null and (v.hook is null or v.hook = q));
        agreed := jsonb_build_object('idea', v1, 'script', v1, 'hooks', picks);
        update g.reels set ok = agreed, step = case when exists (select 1 from public.shoot_day_reels y where y.script_id = s.script and y.removed_at is null and y.status = 'done') then 'edit' else 'shoot' end where id = r;
      elsif st in ('review', 'changes', 'theirs') then
        v1 := g.put(r, 'words', 'all', g.page(r, 'all'), me, false);
        update g.reels set step = 'script', stand = case st when 'theirs' then 'making' else 'sent' end, on_table = case when st <> 'theirs' then v1 end, scope = case when st <> 'theirs' then 'all' end where id = r;
        tbl := case when st <> 'theirs' then v1 end;
      elsif k.status = 'approved' then
        v1 := g.put(r, 'words', 'idea', g.page(r, 'idea'), me, false); update g.reels set step = 'script', ok = jsonb_build_object('idea', v1) where id = r;
      end if;
    end if;
    if agreed <> '{}' then
      said := coalesce((done->>lower(coalesce(v.approved_by, k.approved_by, '')))::uuid, me.id);
      insert into g.events (id, at, person_id, brand_id, month_id, reel_id, what, was, now) values (gen_random_uuid(), coalesce(v.approved_at, k.approved_at, clock_timestamp()), said, brand, month, r, 'yes', '{"ok": {}}', jsonb_build_object('ok', agreed));
    end if;

    -- ---------- what was said about it ----------
    -- An answer that Gecko still has to handle is asked again, on its line. Everything else is kept beside the line it was about.
    for n in
      select q.* from (
        select y.kind, y.line, y.from_client, y.author_name, y.body, y.version, y.created_at from public.script_notes y where y.script_id = s.script
        union all select z.kind, 'goal', z.from_client, z.author_name, z.body, z.version, z.created_at from public.concept_notes z where z.concept_id = s.concept) q
      where trim(q.body) <> '' order by q.created_at
    loop
      who := coalesce((done->>lower(n.author_name))::uuid, case when n.from_client then client end, me.id); l := (ln->>coalesce(n.line, ''))::uuid;
      if st = 'changes' and n.from_client and n.version = coalesce(v.version, k.version) and (s.script is null) = (n.line is not distinct from 'goal') then
        insert into g.items (id, reel_id, what, v, line_id, kind, text, by_id, at) values (gen_random_uuid(), r, 'words', tbl, l, 'note', trim(n.body), who, n.created_at); sd := 'change';
      else
        select g2.pos into note_at from g.lines g2 where g2.id = l;
        perform g.bring_line(r, 'note', coalesce(nullif(n.author_name, ''), 'Somebody') || ', ' || to_char(n.created_at, 'DD/MM') || ': ' || trim(n.body), case when note_at is null then 'm45' else note_at || 'z' end, me.id);
      end if;
      note_at := null;
    end loop;
    if sd = 'change' then update g.reels set stand = 'change' where id = r; end if;
    if s.script is not null then done := done || jsonb_build_object(s.script::text, r); end if;
  end loop;

  -- ---------- the videos ----------
  -- A video goes to the script it was made from, if the founder said which. If not, it is a reel by itself, under its own name.
  for v in select * from public.cuts y where y.workspace_id = ws and y.project_id = pr order by y.position, y.title loop
    r := (done->>coalesce(d->'join'->>(v.id::text), ''))::uuid;
    if r is null or exists (select 1 from g.versions g2 where g2.reel_id = r and g2.what = 'cut') then
      r := gen_random_uuid(); reel_n := reel_n + 1;
      insert into g.reels (id, month_id, brand_id, kind, pos) values (r, month, brand, 'reel', 'm' || lpad(reel_n::text, 3, '0'));
      perform g.bring_line(r, 'title', v.title, 'm', me.id);
    end if;
    select g2.ok into agreed from g.reels g2 where g2.id = r;
    if not agreed ? 'script' then v1 := g.put(r, 'words', 'all', g.page(r, 'all'), me, false); agreed := agreed || jsonb_build_object('idea', v1, 'script', v1); end if;
    for x in select to_jsonb(y) from public.cut_versions y where y.cut_id = v.id order by y.version loop
      insert into g.versions (reel_id, what, v, content, side, by_id, at, given) values (r, 'cut', (x->>'version')::int, jsonb_build_object('file', 'previews/' || (x->>'path'), 'seconds', x->'seconds', 'changed', x->>'what_changed'), 'gecko', me.id, (x->>'created_at')::timestamptz,
        v.status <> 'draft' or (x->>'version')::int < v.version);
    end loop;
    for n in select * from public.cut_notes y where y.cut_id = v.id and trim(y.body) <> '' order by y.created_at loop
      insert into g.items (id, reel_id, what, v, spot, kind, text, by_id, at, state) values (gen_random_uuid(), r, 'cut', n.version, n.at_seconds, 'note', trim(n.body), coalesce((done->>lower(n.author_name))::uuid, case when n.from_client then client end, me.id), n.created_at,
        case when n.from_client and not n.done and n.version = v.version and v.status in ('review', 'changes') then 'open' else 'taken' end);
    end loop;
    tbl := case when v.status in ('review', 'changes') then v.version end; st := 'edit'; sd := case v.status when 'review' then 'sent' when 'changes' then 'change' else 'making' end;
    if v.status = 'approved' then
      st := 'ready'; agreed := agreed || jsonb_build_object('edit', v.approved_version);
      insert into g.events (id, at, person_id, brand_id, month_id, reel_id, what, was, now) values (gen_random_uuid(), coalesce(v.approved_at, clock_timestamp()), coalesce((done->>lower(coalesce(v.approved_by, '')))::uuid, me.id), brand, month, r, 'yes', jsonb_build_object('ok', agreed - 'edit'), jsonb_build_object('ok', agreed));
      if v.final_link is not null then
        insert into g.versions (reel_id, what, v, content, side, by_id, at, given) values (r, 'final', 1, jsonb_build_object('link', v.final_link, 'note', v.final_note), 'gecko', me.id, coalesce(v.delivered_at, clock_timestamp()), true); tbl := 1; sd := 'sent';
      end if;
      if exists (select 1 from public.posts y where y.cut_id = v.id) then st := 'live'; tbl := null; sd := 'making'; end if;
    end if;
    update g.reels set step = st, stand = sd, on_table = tbl, scope = null, if_done = false, ok = agreed where id = r;
  end loop;

  -- ---------- the day and the money ----------
  select * into a from public.shoot_days y where y.workspace_id = ws and y.project_id = pr and y.removed_at is null order by y.day desc limit 1;
  if a.id is not null then perform g.put_shoot(month, jsonb_build_object('day', a.day, 'at', to_char(a.call_time, 'HH24:MI'), 'place', a.place)); end if;
  select * into a from public.client_portals y where y.workspace_id = ws and y.client_id = cl;
  -- The price stands on the client, so it comes with their first campaign and not again with the next.
  if a.price > 0 and not exists (select 1 from g.brought b join g.months m on m.id = b.month_id join g.money q on q.month_id = m.id where b.workspace_id = ws and b.client_id = cl and not m.gone) then
    update g.months set price = a.price where id = month;
    insert into g.money (month_id, dir, label, amount, opens, paid_on) values
      (month, 'in', 'deposit', round(a.price / 2, 3), 'shoot', case when a.deposit_status = 'paid' then coalesce((select max(y.paid_on) from public.invoices y where y.workspace_id = ws and y.client_id = cl and y.kind = 'deposit' and y.status = 'paid'), current_date) end),
      (month, 'in', 'balance', a.price - round(a.price / 2, 3), 'files', case when a.balance_status = 'paid' then coalesce((select max(y.paid_on) from public.invoices y where y.workspace_id = ws and y.client_id = cl and y.kind = 'balance' and y.status = 'paid'), current_date) end);
  end if;
  insert into g.brought (month_id, workspace_id, client_id, project_id) values (month, ws, cl, pr);
end
$$;

-- The press: bring, on the month it will be. Undo while nobody has touched it.
alter function g.press(uuid, text, uuid, text, jsonb) rename to press_offer;
create function g.press(p_id uuid, p_what text, p_on uuid, p_seen text default null, p_data jsonb default '{}') returns jsonb
language plpgsql security definer set search_path = '' as $$
declare me g.people := g.me(); e g.events; old g.events; b g.brands; d jsonb := coalesce(p_data, '{}'); was jsonb := '{}'; nw jsonb; nm text; c record;
begin
  if p_what = 'undo' then select * into old from g.events where id = p_on and what = 'bring'; end if;
  if p_what is distinct from 'bring' and old.id is null then return g.press_offer(p_id, p_what, p_on, p_seen, p_data); end if;

  if me.id is null then raise exception 'sign_in'; end if;
  if p_id is null or p_on is null or jsonb_typeof(d) <> 'object' then raise exception 'bad_call'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_id::text, 0));
  select * into e from g.events where id = p_id;
  if found then if e.person_id <> me.id then raise exception 'bad_call'; end if; return e.now; end if;

  if p_what = 'bring' then
    if not g.may_bring((d->>'workspace')::uuid) then raise exception 'not_you'; end if;
    nm := trim(coalesce(d->>'name', ''));
    if length(nm) not between 1 and 80 then raise exception 'needs_words'; end if;
    perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(d->>'client', 4));
    select k.* into c from public.clients k join public.projects p on p.workspace_id = k.workspace_id and p.client_id = k.id
      where p.workspace_id = (d->>'workspace')::uuid and p.client_id = d->>'client' and p.id = d->>'project' and k.removed_at is null;
    if c.id is null then raise exception 'not_found'; end if;
    if exists (select 1 from g.months m where m.id = p_on) then raise exception 'bad_call'; end if;
    if exists (select 1 from g.brought x join g.months m on m.id = x.month_id where x.workspace_id = c.workspace_id and x.project_id = d->>'project' and not m.gone) then raise exception 'month_exists'; end if;
    select * into b from g.brands x where lower(x.name) = lower(trim(c.brand)) and not x.gone limit 1;
    if b.id is null then insert into g.brands (name) values (trim(c.brand)) returning * into b; was := '{"new_brand": true}'; end if;
    if exists (select 1 from g.months m where m.brand_id = b.id and m.name = nm and not m.gone) then raise exception 'month_exists'; end if;
    insert into g.months (id, brand_id, name) values (p_on, b.id, nm);
    perform g.bring(me, p_on, d);
    nw := jsonb_build_object('month', p_on, 'reels', (select count(*) from g.reels r where r.month_id = p_on)); d := jsonb_build_object('name', nm);
    insert into g.events (id, person_id, brand_id, month_id, what, data, was, now) values (p_id, me.id, b.id, p_on, 'bring', d, was, nw);
  else
    if old.person_id <> me.id or old.undone or old.at < clock_timestamp() - interval '10 minutes' or exists (select 1 from g.events x where x.brand_id = old.brand_id and x.n > old.n)
      or exists (select 1 from g.lines y join g.reels r on r.id = y.reel_id where r.month_id = old.month_id and y.rev > 1) then raise exception 'nothing_to_undo'; end if;
    update g.months set gone = true where id = old.month_id;
    if old.was ? 'new_brand' then update g.brands set gone = true where id = old.brand_id; end if;
    update g.events set undone = true where id = old.id;
    nw := jsonb_build_object('undone', old.id);
    insert into g.events (id, person_id, brand_id, month_id, what, data, now) values (p_id, me.id, old.brand_id, old.month_id, 'undo', jsonb_build_object('of', old.id, 'what', 'bring'), nw);
  end if;
  return nw;
end
$$;

revoke all on function g.may_bring(uuid), g.old(), g.bring_line(uuid, text, text, text, uuid, jsonb), g.bring_beat(uuid, text, jsonb, text, uuid, jsonb), g.bring(g.people, uuid, jsonb),
  g.press(uuid, text, uuid, text, jsonb), g.press_offer(uuid, text, uuid, text, jsonb) from public, authenticated, anon;
grant execute on function g.press(uuid, text, uuid, text, jsonb) to authenticated;
create function public.next_old() returns jsonb language sql stable security definer set search_path = '' as $$ select g.old() $$;
revoke all on function public.next_old() from public, anon, authenticated;
grant execute on function public.next_old() to authenticated;

-- ==== 202612260008_next_leads.sql ====
-- The new Gecko app, the way from a name on a list to a client: who we write to, which words are next, what they answered,
-- their proposal, their yes. And the two who work on it beside the founder: the team, and Claude.
--
-- 1. A lead is one row with everything known about it, and the messages written for it, in order. What happened to it is a log.
-- 2. Nothing here sends anything. A person sends, and says so with one press: the next message then knows its day.
-- 3. A proposal made for a lead moves it by itself: sent, yes, deposit.
-- 4. Claude has a key the founder makes and can take back. With it Claude reads and prepares, under its own name in the log.
--    It reaches these leads and the state of the proposals, and nothing else of the studio.

create table g.leads (
  id uuid primary key, name text not null check (length(trim(name)) between 1 and 160), kind text not null default 'brand' check (kind in ('brand', 'partner')),
  niche text not null default '', area text not null default '', phone text not null default '', email text not null default '', ig text not null default '', site text not null default '',
  who text not null default '', why text not null default '', idea text not null default '', offer text not null default '', care text not null default '',   -- care: what to know before writing or calling
  rank text check (rank in ('A', 'B', 'C')), fit int check (fit between 1 and 5),
  stage text not null default 'found' check (stage in ('found', 'ready', 'waiting', 'answered', 'meeting', 'proposal', 'won', 'lost')),
  step int not null default 0 check (step >= 0), due date,
  words jsonb not null default '[]' check (jsonb_typeof(words) = 'array' and length(words::text) <= 60000),  -- the messages: [{fr, tn, en, due, after, attach, note, subject}]
  more jsonb not null default '[]' check (jsonb_typeof(more) = 'array' and length(more::text) <= 120000),     -- other sets of messages for the same lead: [{title, off, words}]
  facts jsonb not null default '[]' check (jsonb_typeof(facts) = 'array' and length(facts::text) <= 20000),   -- [{what, text, link}]
  owner_id uuid references g.people(id), rev int not null default 1, gone boolean not null default false,
  at timestamptz not null default clock_timestamp(), moved_at timestamptz not null default clock_timestamp()
);
create index on g.leads (due) where not gone;
create table g.lead_log (
  id uuid primary key, n bigint generated always as identity, at timestamptz not null default clock_timestamp(), lead_id uuid references g.leads(id),
  person_id uuid not null references g.people(id), claude boolean not null default false, what text not null, text text not null default '' check (length(text) <= 4000), was jsonb, now jsonb, undone boolean not null default false
);
create index on g.lead_log (lead_id, n);
create table g.keys (id uuid primary key, hash text not null unique check (hash ~ '^[0-9a-f]{64}$'), by_id uuid not null references g.people(id), at timestamptz not null default clock_timestamp(), used_at timestamptz, gone boolean not null default false);
alter table g.offers add column lead_id uuid references g.leads(id);
alter table g.leads enable row level security; alter table g.lead_log enable row level security; alter table g.keys enable row level security;
revoke all on table g.leads, g.lead_log, g.keys from public, authenticated, anon;

create function g.today() returns date language sql stable set search_path = '' as $$ select (now() at time zone 'Africa/Tunis')::date $$;
-- Some working days from today. Sunday isn't one.
create function g.in_days(p_days int) returns date language sql stable set search_path = '' as $$
  select max(d) from (select d from (select g.today() + i d from generate_series(1, p_days + 14) i) x where extract(isodow from d) <> 7 order by d limit greatest(p_days, 1)) y
$$;
-- Somebody at a screen of leads hears that something moved.
create function g.ping_leads() returns void language plpgsql security definer set search_path = '' as $$
begin
  if to_regprocedure('realtime.send(jsonb, text, text, boolean)') is not null then
    begin execute 'select realtime.send($1, $2, $3, true)' using jsonb_build_object('n', (extract(epoch from clock_timestamp()) * 1000)::bigint), 'new', 'g:leads:gecko';
    exception when others then raise warning 'live message not sent: %', sqlerrm; end;
  end if;
end
$$;
-- The same function, with one topic more: the live line's policy points at it, so it keeps its place.
create or replace function g.hears(p_topic text) returns boolean language plpgsql stable security definer set search_path = '' as $$
declare me g.people := g.me(); part text[] := string_to_array(p_topic, ':');
begin
  if p_topic = 'g:leads:gecko' then return coalesce(me.role in ('founder', 'producer'), false); end if;
  if me.id is null or cardinality(part) is distinct from 3 or part[1] <> 'g' or part[3] <> me.side then return false; end if;
  if part[2] !~ '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$' then return false; end if;
  return g.sees(me, part[2]::uuid);
end
$$;

-- ---------- reading ----------
create function g.lead_row(l g.leads) returns jsonb language sql stable set search_path = '' as $$
  select jsonb_build_object('id', l.id, 'name', l.name, 'kind', l.kind, 'niche', l.niche, 'area', l.area, 'phone', l.phone, 'email', l.email, 'ig', l.ig, 'offer', l.offer, 'rank', l.rank, 'fit', l.fit,
    'stage', l.stage, 'step', l.step, 'steps', jsonb_array_length(l.words), 'due', l.due, 'owner', l.owner_id, 'moved_at', l.moved_at)
$$;
create function g.lead_all(l g.leads) returns jsonb language sql stable security definer set search_path = '' as $$
  select g.lead_row(l) || jsonb_build_object('site', l.site, 'who', l.who, 'why', l.why, 'idea', l.idea, 'care', l.care, 'words', l.words, 'more', l.more, 'facts', l.facts, 'rev', l.rev,
    'offers', (select coalesce(jsonb_agg(jsonb_build_object('id', o.id, 'code', o.code, 'title', o.title, 'price', o.price, 'seen', o.seen, 'yes_at', o.yes_at, 'paid_at', o.paid_at) order by o.at desc), '[]') from g.offers o where o.lead_id = l.id and not o.gone),
    'log', (select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'at', x.at, 'what', x.what, 'text', x.text, 'who', case when x.claude then 'Claude' else p.name end, 'claude', x.claude, 'undone', x.undone) order by x.n desc), '[]') from g.lead_log x join g.people p on p.id = x.person_id where x.lead_id = l.id))
$$;
create function g.sells(me g.people) returns void language plpgsql stable set search_path = '' as $$
begin if me.id is null then raise exception 'sign_in'; end if; if coalesce(me.role, '') not in ('founder', 'producer') then raise exception 'not_you'; end if; end
$$;
create function g.leads_list() returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare me g.people := g.me();
begin
  perform g.sells(me);
  return jsonb_build_object('today', g.today(), 'leads', (select coalesce(jsonb_agg(g.lead_row(l) order by l.due nulls last, l.rank nulls last, l.fit desc nulls last, lower(l.name)), '[]') from g.leads l where not l.gone),
    'claude', case when me.role = 'founder' then (select jsonb_build_object('id', k.id, 'at', k.at, 'used_at', k.used_at) from g.keys k where not k.gone order by k.at desc limit 1) end);
end
$$;
create function g.lead_read(p_lead uuid) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare l g.leads;
begin
  perform g.sells(g.me()); select * into l from g.leads where id = p_lead and not gone;
  if l.id is null then raise exception 'not_found'; end if;
  return g.lead_all(l);
end
$$;

-- ---------- changing ----------
-- What is known about a lead. A field that isn't named stays as it is. The same name or the same number is the same lead.
create function g.lead_put(p_lead uuid, d jsonb) returns g.leads language plpgsql set search_path = '' as $$
declare l g.leads; nr text := right(regexp_replace(coalesce(d->>'phone', ''), '\D', '', 'g'), 8);
begin
  if jsonb_typeof(d) is distinct from 'object' then raise exception 'bad_call'; end if;
  select * into l from g.leads where id = p_lead for update;
  if l.id is null then
    select * into l from g.leads x where not x.gone and (lower(trim(x.name)) = lower(trim(coalesce(d->>'name', ''))) or (length(nr) = 8 and right(regexp_replace(x.phone, '\D', '', 'g'), 8) = nr)) order by x.at limit 1 for update;
    -- Found by its name in a list: somebody who is being talked to keeps their messages and their day.
    if l.id is not null and (l.step > 0 or l.stage not in ('found', 'ready')) then d := d - 'words' - 'more' - 'step' - 'due'; end if;
  end if;
  begin
    if l.id is null then
      if trim(coalesce(d->>'name', '')) = '' then raise exception 'needs_words'; end if;
      insert into g.leads (id, name) values (p_lead, trim(d->>'name')) returning * into l;
    end if;
    update g.leads x set name = coalesce(nullif(trim(d->>'name'), ''), x.name), kind = coalesce(d->>'kind', x.kind), niche = coalesce(d->>'niche', x.niche), area = coalesce(d->>'area', x.area), phone = coalesce(d->>'phone', x.phone), email = coalesce(d->>'email', x.email),
      ig = coalesce(d->>'ig', x.ig), site = coalesce(d->>'site', x.site), who = coalesce(d->>'who', x.who), why = coalesce(d->>'why', x.why), idea = coalesce(d->>'idea', x.idea), offer = coalesce(d->>'offer', x.offer), care = coalesce(d->>'care', x.care),
      rank = case when d ? 'rank' then nullif(d->>'rank', '') else x.rank end, fit = case when d ? 'fit' then (d->>'fit')::int else x.fit end, due = case when d ? 'due' then nullif(d->>'due', '')::date else x.due end,
      step = coalesce((d->>'step')::int, x.step), words = coalesce(d->'words', x.words), more = coalesce(d->'more', x.more), facts = coalesce(d->'facts', x.facts), owner_id = case when d ? 'owner' then nullif(d->>'owner', '')::uuid else x.owner_id end,
      -- Words make a lead ready. Everything after that is moved by what happens, not by writing about it.
      stage = case when x.stage in ('found', 'ready') then case when d->>'stage' in ('found', 'ready', 'waiting', 'answered', 'meeting', 'lost') then d->>'stage' when jsonb_array_length(coalesce(d->'words', x.words)) > 0 then 'ready' else 'found' end else x.stage end,
      rev = x.rev + 1 where x.id = l.id returning * into l;
  exception when check_violation or invalid_text_representation or datetime_field_overflow or invalid_datetime_format or numeric_value_out_of_range or foreign_key_violation then raise exception 'bad_call'; end;
  return l;
end
$$;
create function g.lead_state(l g.leads) returns jsonb language sql immutable set search_path = '' as $$ select jsonb_build_object('stage', l.stage, 'step', l.step, 'due', l.due, 'gone', l.gone) $$;

-- how: sent (the next message went out), answered, meeting (with its day), back (try again on a day), note, no, again (a no that isn't one any more).
create function g.lead_did(p_id uuid, me g.people, p_claude boolean, p_lead uuid, d jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare l g.leads; was jsonb; how text := coalesce(d->>'how', ''); txt text := left(trim(coalesce(d->>'text', '')), 4000); nxt jsonb; day date;
begin
  select * into l from g.leads where id = p_lead and not gone for update;
  if l.id is null then raise exception 'not_found'; end if;
  if how not in ('sent', 'answered', 'meeting', 'back', 'note', 'no', 'again') then raise exception 'bad_call'; end if;
  begin day := nullif(d->>'due', '')::date; exception when others then raise exception 'bad_call'; end;
  if how = 'note' and txt = '' then raise exception 'needs_words'; end if;
  if l.stage = 'won' and how <> 'note' then raise exception 'not_now'; end if;
  was := g.lead_state(l);
  if how = 'sent' then
    l.step := least(l.step + 1, greatest(jsonb_array_length(l.words), l.step + 1)); nxt := l.words->l.step;
    if l.stage in ('found', 'ready', 'lost') then l.stage := 'waiting'; end if;
    -- The next message keeps the day it was written for, if that leaves them time to answer.
    begin l.due := case when nxt is null then day else greatest(coalesce(day, nullif(nxt->>'due', '')::date, g.in_days(coalesce((nxt->>'after')::int, 3))), g.in_days(2)) end;
    exception when others then l.due := g.in_days(3); end;
  elsif how = 'answered' then l.stage := case when l.stage in ('meeting', 'proposal') then l.stage else 'answered' end; l.due := coalesce(day, g.today());
  elsif how = 'meeting' then l.stage := case when l.stage = 'proposal' then l.stage else 'meeting' end; l.due := day;
  elsif how = 'back' then if day is null then raise exception 'bad_call'; end if; l.due := day; if l.stage = 'lost' then l.stage := 'waiting'; end if;
  elsif how = 'no' then l.stage := 'lost'; l.due := null;
  elsif how = 'again' then if l.stage <> 'lost' then raise exception 'not_now'; end if; l.stage := case when l.step > 0 then 'waiting' when jsonb_array_length(l.words) > 0 then 'ready' else 'found' end; l.due := coalesce(day, g.today());
  end if;
  update g.leads set stage = l.stage, step = l.step, due = l.due, moved_at = case when how = 'note' then moved_at else clock_timestamp() end where id = l.id;
  insert into g.lead_log (id, lead_id, person_id, claude, what, text, was, now) values (p_id, l.id, me.id, p_claude, how, txt, was, g.lead_state(l));
  perform g.ping_leads();
  return g.lead_state(l);
end
$$;
create function g.lead_save(p_id uuid, me g.people, p_claude boolean, p_leads jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare x jsonb; l g.leads; had boolean; new_n int := 0; old_n int := 0; ids jsonb := '[]'; one uuid;
begin
  if jsonb_typeof(p_leads) is distinct from 'array' or jsonb_array_length(p_leads) not between 1 and 400 then raise exception 'bad_call'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('g.leads', 5));
  for x in select e from jsonb_array_elements(p_leads) e loop
    begin one := coalesce((x->>'id')::uuid, gen_random_uuid()); exception when others then raise exception 'bad_call'; end;
    l := g.lead_put(one, x); had := l.rev > 2; ids := ids || to_jsonb(l.id);
    if had then old_n := old_n + 1; else new_n := new_n + 1; end if;
  end loop;
  insert into g.lead_log (id, lead_id, person_id, claude, what, now) values (p_id, case when jsonb_array_length(p_leads) = 1 then l.id end, me.id, p_claude, case when jsonb_array_length(p_leads) = 1 then 'saved' else 'loaded' end, jsonb_build_object('new', new_n, 'known', old_n, 'ids', ids));
  perform g.ping_leads();
  return jsonb_build_object('new', new_n, 'known', old_n, 'ids', ids);
end
$$;

-- A proposal moves its lead by itself.
create function g.on_offer() returns trigger language plpgsql security definer set search_path = '' as $$
declare to_stage text; l g.leads;
begin
  if new.lead_id is null then return null; end if;
  to_stage := case when new.paid_at is not null then 'won' when new.gone and tg_op = 'UPDATE' then 'answered' else 'proposal' end;
  select * into l from g.leads where id = new.lead_id for update;
  if l.id is not null and l.stage <> to_stage then
    update g.leads set stage = to_stage, due = case when to_stage = 'proposal' then g.in_days(3) end, moved_at = clock_timestamp() where id = l.id;
    insert into g.lead_log (id, lead_id, person_id, what, text) values (gen_random_uuid(), l.id, new.by_id, case to_stage when 'won' then 'won' when 'proposal' then 'offered' else 'unoffered' end, new.title);
  elsif tg_op = 'UPDATE' and old.yes_at is null and new.yes_at is not null then
    update g.leads set due = g.today(), moved_at = clock_timestamp() where id = l.id;
    insert into g.lead_log (id, lead_id, person_id, what, text) values (gen_random_uuid(), l.id, new.yes_person, 'agreed', new.title);
  end if;
  perform g.ping_leads(); return null;
end
$$;
create trigger moves_lead after insert or update on g.offers for each row execute function g.on_offer();

-- ---------- the presses ----------
-- lead_save (on the lead: what is known), leads (a whole list), lead_did, lead_drop, key and key_off (Claude's way in), teammate (somebody who works here, and their link).
alter function g.press(uuid, text, uuid, text, jsonb) rename to press_bring;
create function g.press(p_id uuid, p_what text, p_on uuid, p_seen text default null, p_data jsonb default '{}') returns jsonb
language plpgsql security definer set search_path = '' as $$
declare me g.people := g.me(); e g.lead_log; old g.lead_log; l g.leads; d jsonb := coalesce(p_data, '{}'); nw jsonb; pe g.people; b uuid;
begin
  if p_what = 'undo' then select * into old from g.lead_log where id = p_on; end if;
  if p_what is null or (p_what not in ('lead_save', 'leads', 'lead_did', 'lead_drop', 'key', 'key_off', 'teammate', 'teammate_out') and old.id is null) then
    nw := g.press_bring(p_id, p_what, p_on, p_seen, p_data);
    -- A proposal made for a lead carries its name.
    if p_what = 'offer' and d->>'lead' is not null then update g.offers set lead_id = (d->>'lead')::uuid where id = p_on and lead_id is null and exists (select 1 from g.leads x where x.id = (d->>'lead')::uuid); end if;
    return nw;
  end if;
  if me.id is null then raise exception 'sign_in'; end if;
  if p_id is null or p_on is null or jsonb_typeof(d) <> 'object' then raise exception 'bad_call'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_id::text, 0));
  select * into e from g.lead_log where id = p_id;
  if found then if e.person_id <> me.id then raise exception 'bad_call'; end if; return e.now; end if;
  perform g.sells(me);
  if p_what in ('key', 'key_off', 'teammate', 'teammate_out') and me.role <> 'founder' then raise exception 'not_you'; end if;

  if p_what = 'leads' then return g.lead_save(p_id, me, false, d->'leads');
  elsif p_what = 'lead_save' then return g.lead_save(p_id, me, false, jsonb_build_array(d || jsonb_build_object('id', p_on)));
  elsif p_what = 'lead_did' then return g.lead_did(p_id, me, false, p_on, d);
  elsif p_what = 'lead_drop' then
    select * into l from g.leads where id = p_on and not gone for update; if l.id is null then raise exception 'not_found'; end if;
    update g.leads set gone = true where id = l.id; l.gone := true; nw := g.lead_state(l);
    insert into g.lead_log (id, lead_id, person_id, what, was, now) values (p_id, l.id, me.id, 'dropped', nw || '{"gone": false}', nw);
    perform g.ping_leads(); return nw;
  elsif p_what = 'undo' then
    if old.person_id <> me.id or old.undone or old.claude or old.was is null or old.at < clock_timestamp() - interval '10 minutes' or exists (select 1 from g.lead_log x where x.lead_id = old.lead_id and x.n > old.n and x.what <> 'note') then raise exception 'nothing_to_undo'; end if;
    update g.leads set stage = old.was->>'stage', step = (old.was->>'step')::int, due = (old.was->>'due')::date, gone = (old.was->>'gone')::boolean where id = old.lead_id;
    update g.lead_log set undone = true where id = old.id; nw := jsonb_build_object('undone', old.id);
    insert into g.lead_log (id, person_id, what, now) values (p_id, me.id, 'undo', nw); perform g.ping_leads(); return nw;
  elsif p_what in ('key', 'key_off') then
    update g.keys set gone = true where not gone;
    if p_what = 'key' then begin insert into g.keys (id, hash, by_id) values (p_on, d->>'hash', me.id); exception when others then raise exception 'bad_call'; end; end if;
  else
    select * into pe from g.people where id = p_on for update;
    if pe.id is not null and (pe.side <> 'gecko' or pe.role = 'founder') then raise exception 'not_you'; end if;
    if p_what = 'teammate_out' then
      if pe.id is null then raise exception 'not_found'; end if;
      -- Their login has no place here any more. What they did keeps their name.
      update g.people set gone = true, user_id = null where id = pe.id; update g.invites set gone = true where person_id = pe.id;
    else
      if pe.id is null then
        if d->>'role' not in ('producer', 'editor') or length(trim(coalesce(d->>'name', ''))) not between 1 and 120 then raise exception 'needs_words'; end if;
        insert into g.people (id, name, side, role, by_link) values (p_on, trim(d->>'name'), 'gecko', d->>'role', true) returning * into pe;
      elsif pe.gone or not pe.by_link then raise exception 'not_now'; end if;
      for b in select (y#>>'{}')::uuid from jsonb_array_elements(coalesce(d->'brands', '[]')) y loop
        insert into g.seats (person_id, brand_id) select pe.id, x.id from g.brands x where x.id = b on conflict do nothing; end loop;
      update g.invites set gone = true where person_id = pe.id and opened_at is null;
      begin insert into g.invites (id, person_id, hash, by_id) values ((d->>'invite')::uuid, pe.id, d->>'hash', me.id); exception when others then raise exception 'bad_call'; end;
    end if;
  end if;
  nw := jsonb_build_object('on', p_on);
  insert into g.lead_log (id, person_id, what, text, now) values (p_id, me.id, p_what, coalesce(pe.name, ''), nw);
  return nw;
end
$$;

-- Who works here, for the founder.
alter function g.home() rename to home_offers;
create function g.home() returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare x jsonb := g.home_offers();
begin
  if x->'me'->>'role' in ('founder', 'producer') then x := x || jsonb_build_object('due', (select count(*) from g.leads l where not l.gone and l.due <= g.today() and l.stage not in ('won', 'lost'))); end if;
  if x->'me'->>'role' = 'founder' then x := x || jsonb_build_object('team', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'name', p.name, 'role', p.role, 'in', p.user_id is not null,
      'link', (select jsonb_build_object('until', i.until) from g.invites i where i.person_id = p.id and not i.gone and i.opened_at is null order by i.at desc limit 1)) order by p.role <> 'founder', lower(p.name)), '[]') from g.people p where p.side = 'gecko' and not p.gone)); end if;
  return x;
end
$$;

-- ---------- Claude's way in ----------
-- One door, for whoever holds the key. What Claude writes is Claude's in the log. It can't mark a proposal, open a month, read a client's page or make another key.
create function g.claude(p_key text, p_what text, p_args jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare k g.keys; me g.people; a jsonb := coalesce(p_args, '{}'); q text; l g.leads; lim int;
begin
  if length(coalesce(p_key, '')) not between 40 and 100 or jsonb_typeof(a) <> 'object' then raise exception 'not_found'; end if;
  select * into k from g.keys where hash = encode(sha256(convert_to(p_key, 'UTF8')), 'hex') and not gone;
  select * into me from g.people where id = k.by_id and not gone;
  if me.id is null or me.role <> 'founder' then raise exception 'not_found'; end if;
  update g.keys set used_at = clock_timestamp() where id = k.id;
  if p_what = 'today' then
    return jsonb_build_object('today', g.today(),
      'due', (select coalesce(jsonb_agg(g.lead_row(x) || jsonb_build_object('next', x.words->x.step, 'why', x.why, 'care', x.care) order by x.stage not in ('answered', 'meeting', 'proposal'), x.due, x.rank nulls last), '[]') from (select * from g.leads y where not y.gone and y.due <= g.today() and y.stage not in ('won', 'lost') order by y.stage not in ('answered', 'meeting', 'proposal'), y.due, y.rank nulls last limit 40) x),
      'count', (select jsonb_object_agg(s, n) from (select y.stage s, count(*) n from g.leads y where not y.gone group by 1) z),
      'coming', (select coalesce(jsonb_object_agg(d, n), '{}') from (select y.due d, count(*) n from g.leads y where not y.gone and y.due > g.today() and y.due <= g.today() + 14 and y.stage not in ('won', 'lost') group by 1) z),
      'proposals', (select coalesce(jsonb_agg(jsonb_build_object('brand', b.name, 'title', o.title, 'price', o.price, 'sent', o.at::date, 'opened', o.seen, 'last_opened', o.seen_at, 'said_yes', o.yes_at, 'deposit', o.paid_at, 'closed', o.closed) order by o.at desc), '[]') from g.offers o join g.brands b on b.id = o.brand_id where not o.gone));
  elsif p_what = 'find' then
    q := '%' || replace(replace(lower(trim(coalesce(a->>'text', ''))), '%', ''), '_', '') || '%'; lim := least(greatest(coalesce((a->>'limit')::int, 30), 1), 100);
    return jsonb_build_object('leads', (select coalesce(jsonb_agg(g.lead_row(x)), '[]') from (select * from g.leads y where not y.gone and (a->>'stage' is null or y.stage = a->>'stage') and (a->>'niche' is null or lower(y.niche) = lower(a->>'niche')) and (a->>'kind' is null or y.kind = a->>'kind')
      and lower(concat_ws(' ', y.name, y.niche, y.area, y.offer, y.phone, y.ig, y.who, y.why)) like q order by y.rank nulls last, y.fit desc nulls last, lower(y.name) limit lim) x));
  elsif p_what = 'read' then
    select * into l from g.leads where id = (a->>'id')::uuid and not gone; if l.id is null then raise exception 'not_found'; end if;
    return g.lead_all(l);
  elsif p_what = 'save' then
    return g.lead_save(gen_random_uuid(), me, true, (select coalesce(jsonb_agg(x - 'stage' - 'owner' - 'step'), '[]') from jsonb_array_elements(case when jsonb_typeof(a->'leads') = 'array' then a->'leads' else '[]' end) x));
  elsif p_what = 'log' then
    return g.lead_did(gen_random_uuid(), me, true, (a->>'id')::uuid, a);
  end if;
  raise exception 'bad_call';
end
$$;

revoke all on function g.today(), g.in_days(int), g.ping_leads(), g.lead_row(g.leads), g.lead_all(g.leads), g.sells(g.people), g.leads_list(), g.lead_read(uuid), g.lead_put(uuid, jsonb), g.lead_state(g.leads),
  g.lead_did(uuid, g.people, boolean, uuid, jsonb), g.lead_save(uuid, g.people, boolean, jsonb), g.on_offer(), g.press(uuid, text, uuid, text, jsonb), g.press_bring(uuid, text, uuid, text, jsonb), g.home(), g.home_offers(), g.claude(text, text, jsonb) from public, authenticated, anon;
grant execute on function g.press(uuid, text, uuid, text, jsonb), g.home() to authenticated;

create function public.next_leads() returns jsonb language sql stable security definer set search_path = '' as $$ select g.leads_list() $$;
create function public.next_lead(p_lead uuid) returns jsonb language sql stable security definer set search_path = '' as $$ select g.lead_read(p_lead) $$;
create function public.claude_door(p_key text, p_what text, p_args jsonb default '{}') returns jsonb language sql security definer set search_path = '' as $$ select g.claude(p_key, p_what, p_args) $$;
revoke all on function public.next_leads(), public.next_lead(uuid), public.claude_door(text, text, jsonb) from public, anon, authenticated;
grant execute on function public.next_leads(), public.next_lead(uuid) to authenticated;
grant execute on function public.claude_door(text, text, jsonb) to anon, authenticated;

-- ==== 202612260009_next_today.sql ====
-- The new Gecko app, the day: what is waiting, the calendar, a face for everybody at Gecko, and a video that finds its script.
--
-- Shoots stay where they are (on their month) and leads keep their own days. What this adds is everything else that has a
-- date. The press learns date, date_done, date_drop, photo and join; whatever isn't one of these goes to the one before.

alter table g.people add column photo text check (photo is null or (length(photo) <= 60000 and photo ~ '^data:image/(jpeg|png|webp);base64,[A-Za-z0-9+/=]+$'));

create table g.dates (
  id uuid primary key, title text not null check (length(trim(title)) between 1 and 160),
  kind text not null default 'other' check (kind in ('shoot', 'meeting', 'deadline', 'delivery', 'post', 'other')),
  day date not null, at time, brand_id uuid references g.brands(id), place text not null default '' check (length(place) <= 200), note text not null default '' check (length(note) <= 2000),
  done boolean not null default false, gone boolean not null default false, by_id uuid not null references g.people(id), made_at timestamptz not null default clock_timestamp()
);
create index on g.dates (day) where not gone;
create table g.date_log (id uuid primary key, n bigint generated always as identity, at timestamptz not null default clock_timestamp(), date_id uuid references g.dates(id), person_id uuid not null references g.people(id),
  what text not null, was jsonb, now jsonb, undone boolean not null default false);
create index on g.date_log (date_id, n);
alter table g.dates enable row level security; alter table g.date_log enable row level security;
revoke all on table g.dates, g.date_log from public, authenticated, anon;

-- ---------- reading ----------
create function g.date_row(d g.dates) returns jsonb language sql stable set search_path = '' as $$
  select jsonb_build_object('id', d.id, 'title', d.title, 'kind', d.kind, 'day', d.day, 'at', to_char(d.at, 'HH24:MI'), 'brand', d.brand_id, 'place', d.place, 'note', d.note, 'done', d.done)
$$;
-- An editor sees the days of the brands they cut for. A date of no brand, leads and money are for the founder and the producer.
create function g.calendar(p_from date, p_to date) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare me g.people := g.me(); x jsonb;
begin
  if me.id is null then raise exception 'sign_in'; end if;
  if me.side <> 'gecko' then raise exception 'not_you'; end if;
  if p_from is null or p_to is null or p_to < p_from or p_to - p_from > 400 then raise exception 'bad_call'; end if;
  x := jsonb_build_object('today', g.today(),
    'dates', (select coalesce(jsonb_agg(g.date_row(d) order by d.day, d.at nulls first, d.title), '[]') from g.dates d where not d.gone and d.day between p_from and p_to
      and case when d.brand_id is null then me.role in ('founder', 'producer') else g.sees(me, d.brand_id) end),
    'shoots', (select coalesce(jsonb_agg(jsonb_build_object('month', m.id, 'brand', m.brand_id, 'day', s.day, 'at', to_char(s.at, 'HH24:MI'), 'place', s.place) order by s.day, s.at nulls first), '[]')
      from g.shoots s join g.months m on m.id = s.month_id where not m.gone and s.day between p_from and p_to and g.sees(me, m.brand_id)));
  if me.role in ('founder', 'producer') then
    x := x || jsonb_build_object(
      'leads', (select coalesce(jsonb_agg(jsonb_build_object('id', l.id, 'name', l.name, 'day', l.due, 'stage', l.stage) order by l.due, l.stage not in ('answered', 'meeting', 'proposal'), l.rank nulls last, l.name), '[]')
        from g.leads l where not l.gone and l.stage not in ('won', 'lost') and l.due between p_from and p_to),
      'owed', (select coalesce(jsonb_agg(jsonb_build_object('month', m.id, 'brand', m.brand_id, 'name', m.name, 'label', y.label, 'amount', y.amount, 'opens', y.opens) order by y.opens = 'files', m.at, y.label), '[]')
        from g.money y join g.months m on m.id = y.month_id join g.brands b on b.id = m.brand_id where not m.gone and not b.gone and y.dir = 'in' and y.paid_on is null and y.amount > 0));
  end if;
  return x;
end
$$;

alter function g.home() rename to home_leads;
create function g.home() returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare x jsonb := g.home_leads(); me g.people := g.me();
begin
  if me.id is null then return x; end if;
  if me.side = 'client' then
    -- Who they work with, and their face.
    return x || jsonb_build_object('host', (select jsonb_build_object('name', p.name, 'photo', p.photo) from g.people p where p.role = 'founder' and not p.gone limit 1));
  end if;
  x := x || jsonb_build_object('me', (x->'me') || jsonb_build_object('photo', me.photo));
  if x ? 'team' then x := x || jsonb_build_object('team', (select coalesce(jsonb_agg(e || jsonb_build_object('photo', p.photo) order by o), '[]') from jsonb_array_elements(x->'team') with ordinality y(e, o) join g.people p on p.id = (e->>'id')::uuid)); end if;
  return x;
end
$$;

-- ---------- changing ----------
-- A video that stood alone goes to the script it was made from: its versions, what was said on them, where it stands.
create function g.join_video(p_from uuid, p_to uuid) returns jsonb language plpgsql security definer set search_path = '' as $$
declare a g.reels; b g.reels; was jsonb;
begin
  perform 1 from g.reels where id in (p_from, p_to) order by id for update;
  select * into a from g.reels where id = p_from; select * into b from g.reels where id = p_to;
  if a.id is null or b.id is null or a.gone or b.gone or a.id = b.id or a.month_id <> b.month_id then raise exception 'not_found'; end if;
  if b.step <> 'edit' or b.stand <> 'making' or a.step not in ('edit', 'ready', 'live') or b.kind <> a.kind
    or exists (select 1 from g.versions v where v.reel_id = b.id and v.what in ('cut', 'final')) or not exists (select 1 from g.versions v where v.reel_id = a.id and v.what = 'cut')
    -- Only a video by itself: a reel with words of its own keeps them.
    or exists (select 1 from g.lines l where l.reel_id = a.id and not l.gone and l.kind not in ('title', 'note') and trim(l.text) <> '') then raise exception 'not_now'; end if;
  was := jsonb_build_object('from', to_jsonb(a), 'to', to_jsonb(b));
  update g.versions set reel_id = b.id where reel_id = a.id and what in ('cut', 'final');
  update g.items set reel_id = b.id where reel_id = a.id and what in ('cut', 'final');
  update g.reels set step = a.step, stand = a.stand, maker = a.maker, on_table = a.on_table, scope = a.scope, if_done = a.if_done, rounds_used = a.rounds_used, since = a.since,
    ok = b.ok || coalesce((select jsonb_object_agg(k, v) from jsonb_each(a.ok) z(k, v) where k in ('edit', 'ready')), '{}') where id = b.id;
  update g.reels set gone = true where id = a.id;
  return was;
end
$$;
create function g.part_video(was jsonb) returns void language plpgsql security definer set search_path = '' as $$
declare a g.reels := jsonb_populate_record(null::g.reels, was->'from'); b g.reels := jsonb_populate_record(null::g.reels, was->'to');
begin
  update g.versions set reel_id = a.id where reel_id = b.id and what in ('cut', 'final');
  update g.items set reel_id = a.id where reel_id = b.id and what in ('cut', 'final');
  update g.reels set step = b.step, stand = b.stand, maker = b.maker, on_table = b.on_table, scope = b.scope, if_done = b.if_done, rounds_used = b.rounds_used, since = b.since, ok = b.ok where id = b.id;
  update g.reels set gone = false where id = a.id;
end
$$;

alter function g.press(uuid, text, uuid, text, jsonb) rename to press_leads;
create function g.press(p_id uuid, p_what text, p_on uuid, p_seen text default null, p_data jsonb default '{}') returns jsonb
language plpgsql security definer set search_path = '' as $$
declare me g.people := g.me(); d jsonb := coalesce(p_data, '{}'); e g.date_log; old g.date_log; j g.events; x g.dates; pe g.people; r g.reels; was jsonb; nw jsonb;
begin
  if p_what = 'undo' then select * into old from g.date_log where id = p_on; select * into j from g.events where id = p_on and what = 'join'; end if;
  if p_what is null or (p_what not in ('date', 'date_done', 'date_drop', 'photo', 'join') and old.id is null and j.id is null) then return g.press_leads(p_id, p_what, p_on, p_seen, p_data); end if;

  if me.id is null then raise exception 'sign_in'; end if;
  if p_id is null or p_on is null or jsonb_typeof(d) <> 'object' then raise exception 'bad_call'; end if;
  if me.side <> 'gecko' or me.gone then raise exception 'not_you'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_id::text, 0));
  select * into e from g.date_log where id = p_id;
  if found then if e.person_id <> me.id then raise exception 'bad_call'; end if; return e.now; end if;
  if exists (select 1 from g.events y where y.id = p_id) then
    select y.now into nw from g.events y where y.id = p_id and y.person_id = me.id; if not found then raise exception 'bad_call'; end if; return nw; end if;

  if p_what = 'photo' then
    select * into pe from g.people where id = p_on and side = 'gecko' and not gone for update;
    if pe.id is null then raise exception 'not_found'; end if;
    if pe.id <> me.id and me.role <> 'founder' then raise exception 'not_you'; end if;
    begin update g.people set photo = nullif(d->>'photo', '') where id = pe.id; exception when check_violation then raise exception 'bad_call'; end;
    nw := jsonb_build_object('on', pe.id);
    insert into g.date_log (id, person_id, what, now) values (p_id, me.id, 'photo', nw);
    return nw;
  end if;
  if me.role not in ('founder', 'producer') then raise exception 'not_you'; end if;

  if p_what = 'join' or j.id is not null then
    if j.id is null then
      select * into r from g.reels where id = p_on;
      if r.id is null or not g.sees(me, r.brand_id) then raise exception 'not_found'; end if;
      begin was := g.join_video((d->>'video')::uuid, r.id); exception when invalid_text_representation then raise exception 'bad_call'; end;
      nw := jsonb_build_object('on', r.id);
      insert into g.events (id, person_id, brand_id, month_id, reel_id, what, data, was, now) values (p_id, me.id, r.brand_id, r.month_id, r.id, 'join', d, was, nw);
    else
      if j.person_id <> me.id or j.undone or j.at < clock_timestamp() - interval '10 minutes' or exists (select 1 from g.events y where y.n > j.n and y.reel_id in (j.reel_id, (j.data->>'video')::uuid)) then raise exception 'nothing_to_undo'; end if;
      perform g.part_video(j.was);
      update g.events set undone = true where id = j.id; nw := jsonb_build_object('undone', j.id);
      insert into g.events (id, person_id, brand_id, month_id, reel_id, what, data, now) values (p_id, me.id, j.brand_id, j.month_id, j.reel_id, 'undo', jsonb_build_object('of', j.id, 'what', 'join'), nw);
    end if;
    return nw;
  end if;

  select * into x from g.dates where id = coalesce(old.date_id, p_on) for update;
  if x.id is not null then was := to_jsonb(x); end if;
  if p_what = 'date' then
    if trim(coalesce(d->>'title', '')) = '' then raise exception 'needs_words'; end if;
    if x.gone or (nullif(d->>'brand', '') is not null and not exists (select 1 from g.brands b where b.id::text = d->>'brand' and not b.gone)) then raise exception 'not_found'; end if;
    begin
      insert into g.dates as y (id, title, kind, day, at, brand_id, place, note, by_id)
        values (p_on, trim(d->>'title'), coalesce(d->>'kind', 'other'), (d->>'day')::date, nullif(d->>'at', '')::time, nullif(d->>'brand', '')::uuid, trim(coalesce(d->>'place', '')), trim(coalesce(d->>'note', '')), me.id)
        on conflict (id) do update set title = excluded.title, kind = excluded.kind, day = excluded.day, at = excluded.at, brand_id = excluded.brand_id, place = excluded.place, note = excluded.note returning * into x;
    exception when check_violation or not_null_violation or invalid_text_representation or invalid_datetime_format or datetime_field_overflow then raise exception 'bad_call'; end;
  elsif p_what in ('date_done', 'date_drop') then
    if x.id is null or x.gone then raise exception 'not_found'; end if;
    if p_what = 'date_done' then update g.dates set done = coalesce((d->>'done')::boolean, true) where id = x.id returning * into x;
    else update g.dates set gone = true where id = x.id returning * into x; end if;
  else
    if old.date_id is null or old.person_id <> me.id or old.undone or old.at < clock_timestamp() - interval '10 minutes' or exists (select 1 from g.date_log y where y.date_id = old.date_id and y.n > old.n) then raise exception 'nothing_to_undo'; end if;
    if old.was is null then update g.dates set gone = true where id = x.id returning * into x;
    else update g.dates y set (title, kind, day, at, brand_id, place, note, done, gone) = (select z.title, z.kind, z.day, z.at, z.brand_id, z.place, z.note, z.done, z.gone from jsonb_populate_record(null::g.dates, old.was) z) where y.id = x.id returning * into x; end if;
    update g.date_log set undone = true where id = old.id;
  end if;
  nw := g.date_row(x);
  insert into g.date_log (id, date_id, person_id, what, was, now) values (p_id, x.id, me.id, p_what, was, nw);
  perform g.ping_leads();  -- the line the founder and the producer listen to
  return nw;
end
$$;

revoke all on function g.date_row(g.dates), g.calendar(date, date), g.home(), g.home_leads(), g.join_video(uuid, uuid), g.part_video(jsonb), g.press(uuid, text, uuid, text, jsonb), g.press_leads(uuid, text, uuid, text, jsonb) from public, authenticated, anon;
grant execute on function g.press(uuid, text, uuid, text, jsonb), g.home() to authenticated;
create function public.next_calendar(p_from date, p_to date) returns jsonb language sql stable security definer set search_path = '' as $$ select g.calendar(p_from, p_to) $$;
revoke all on function public.next_calendar(date, date) from public, anon, authenticated;
grant execute on function public.next_calendar(date, date) to authenticated;

-- ==== 202612260010_next_post.sql ====
-- The new Gecko app, after the shoot: whose hands each video is in, by when, and a look inside Gecko before a client sees it.
--
-- Where a video stands is still read off its reel (part 1). What this adds is Gecko's alone: the editor, the day, "I'm on it",
-- and the tries: versions shown to the founder or the producer first. A try becomes a version when somebody sends it.
-- The press learns cut_plan, cut_start, cut_try and cut_back; whatever isn't one of these goes to the one before.

alter table g.reels add column cut_due date, add column cut_on timestamptz;
create table g.tries (
  id uuid primary key, reel_id uuid not null references g.reels(id), n int not null, content jsonb not null check (jsonb_typeof(content) = 'object' and length(content::text) <= 4000),
  by_id uuid not null references g.people(id), at timestamptz not null default clock_timestamp(), back text check (length(trim(back)) between 1 and 4000), back_by uuid references g.people(id), back_at timestamptz,
  unique (reel_id, n)
);
create index on g.tries ((content->>'file'));
alter table g.tries enable row level security;
revoke all on table g.tries from public, authenticated, anon;

-- Who works on this video: whoever runs the studio, and an editor of its brand, unless it was given to somebody else.
create function g.cuts_it(me g.people, r g.reels) returns boolean language sql stable security definer set search_path = '' as $$
  select me.side = 'gecko' and not me.gone and not r.gone and (me.role in ('founder', 'producer') or (me.role = 'editor' and g.sees(me, r.brand_id) and coalesce(r.editor_id, me.id) = me.id))
$$;
create or replace function g.may_watch(p_file text) returns boolean language plpgsql stable security definer set search_path = '' as $$
declare me g.people := g.me();
begin
  if me.id is null or me.gone then return false; end if;
  return exists (select 1 from g.versions v join g.reels r on r.id = v.reel_id
    where v.what = 'cut' and v.content->>'file' = p_file and not r.gone and g.sees(me, r.brand_id) and (me.side = 'gecko' or v.given))
    or (me.side = 'gecko' and exists (select 1 from g.tries t join g.reels r on r.id = t.reel_id where t.content->>'file' = p_file and not r.gone and g.sees(me, r.brand_id)));
end
$$;

-- ---------- reading ----------
-- Every video from the shoot to online. What went online stays on the board for a month and a half.
create function g.board() returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare me g.people := g.me();
begin
  if me.id is null then raise exception 'sign_in'; end if;
  if me.side <> 'gecko' then raise exception 'not_you'; end if;
  return jsonb_build_object('today', g.today(),
    'people', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'name', p.name, 'role', p.role, 'photo', p.photo) order by array_position(array['founder', 'producer', 'editor'], p.role), lower(p.name)), '[]') from g.people p where p.side = 'gecko' and not p.gone),
    'reels', (select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'month', r.month_id, 'brand', r.brand_id, 'month_name', m.name, 'kind', r.kind, 'step', r.step, 'stand', r.stand, 'since', r.since,
        'title', coalesce((select l.text from g.lines l where l.reel_id = r.id and l.kind = 'title' limit 1), ''), 'due', r.cut_due, 'editor', r.editor_id, 'started', r.cut_on, 'mine', g.cuts_it(me, r),
        'v', c.v, 'seconds', coalesce(case when t.id is not null and x.sent is null then t.content->'seconds' end, c.content->'seconds'),
        'notes', (select count(*) from g.items i where i.reel_id = r.id and i.what = 'cut' and i.state = 'open'),
        'final', exists (select 1 from g.versions f where f.reel_id = r.id and f.what = 'final' and f.given),
        'try', case when t.id is not null and x.sent is null then jsonb_build_object('id', t.id, 'n', t.n, 'at', t.at, 'by', t.by_id, 'content', t.content, 'back', t.back) end)
        order by r.cut_due nulls last, r.since, r.id), '[]')
      from g.reels r join g.months m on m.id = r.month_id join g.brands b on b.id = r.brand_id
      left join lateral (select v.v, v.content, v.at from g.versions v where v.reel_id = r.id and v.what = 'cut' and v.given order by v.v desc limit 1) c on true
      left join lateral (select y.* from g.tries y where y.reel_id = r.id order by y.n desc limit 1) t on true
      left join lateral (select 1 as sent where c.at > t.at) x on true
      where not r.gone and not m.gone and not b.gone and g.sees(me, r.brand_id) and (r.step in ('edit', 'ready') or (r.step = 'live' and r.since > now() - interval '45 days'))));
end
$$;

alter function g.calendar(date, date) rename to calendar_dates;
create function g.calendar(p_from date, p_to date) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare x jsonb := g.calendar_dates(p_from, p_to); me g.people := g.me();  -- the first one asks who is there, and refuses
begin
  return x || jsonb_build_object('cuts', (select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'month', r.month_id, 'brand', r.brand_id, 'day', r.cut_due, 'mine', r.editor_id is not distinct from me.id,
      'title', coalesce((select l.text from g.lines l where l.reel_id = r.id and l.kind = 'title' limit 1), '')) order by r.cut_due, r.id), '[]')
    from g.reels r join g.months m on m.id = r.month_id where not r.gone and not m.gone and g.sees(me, r.brand_id) and r.step = 'edit' and r.stand <> 'sent' and r.cut_due between p_from and p_to));
end
$$;

-- ---------- changing ----------
alter function g.press(uuid, text, uuid, text, jsonb) rename to press_dates;
create function g.press(p_id uuid, p_what text, p_on uuid, p_seen text default null, p_data jsonb default '{}') returns jsonb
language plpgsql security definer set search_path = '' as $$
declare me g.people := g.me(); d jsonb := coalesce(p_data, '{}'); r g.reels; e g.people; t g.tries; j g.events; was jsonb := '{}'; nw jsonb; seat boolean := false;
begin
  if p_what is null or p_what not in ('cut_plan', 'cut_start', 'cut_try', 'cut_back') then
    if p_what = 'undo' and exists (select 1 from g.events y where y.id = p_on and y.what in ('cut_plan', 'cut_start', 'cut_try', 'cut_back')) then raise exception 'nothing_to_undo'; end if;
    return g.press_dates(p_id, p_what, p_on, p_seen, p_data);
  end if;
  if me.id is null then raise exception 'sign_in'; end if;
  if p_id is null or p_on is null or jsonb_typeof(d) <> 'object' then raise exception 'bad_call'; end if;
  if me.side <> 'gecko' or me.gone then raise exception 'not_you'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_id::text, 0));
  select * into j from g.events where id = p_id;
  if found then if j.person_id <> me.id then raise exception 'bad_call'; end if; return j.now; end if;
  select * into r from g.reels where id = p_on for update;
  if r.id is null or r.gone or not g.sees(me, r.brand_id) then raise exception 'not_found'; end if;

  if p_what = 'cut_plan' then
    if me.role not in ('founder', 'producer') then raise exception 'not_you'; end if;
    if r.step in ('ready', 'live') then raise exception 'not_now'; end if;
    was := jsonb_build_object('editor', r.editor_id, 'due', r.cut_due);
    begin
      if d ? 'editor' then
        r.editor_id := nullif(d->>'editor', '')::uuid;
        if r.editor_id is not null then
          select * into e from g.people where id = r.editor_id and side = 'gecko' and not gone;
          if e.id is null then raise exception 'not_found'; end if;
          -- Somebody who cuts a video has to see its brand.
          if not g.sees(e, r.brand_id) then insert into g.seats (person_id, brand_id) values (e.id, r.brand_id) on conflict do nothing; seat := true; end if;
        end if;
      end if;
      if d ? 'due' then r.cut_due := nullif(d->>'due', '')::date; end if;
    exception when invalid_text_representation or invalid_datetime_format or datetime_field_overflow then raise exception 'bad_call'; end;
    update g.reels set editor_id = r.editor_id, cut_due = r.cut_due, with_id = case when step = 'edit' and stand <> 'sent' then r.editor_id else with_id end where id = r.id;
    nw := jsonb_build_object('on', r.id, 'editor', r.editor_id, 'due', r.cut_due, 'seat', seat);
  else
    if r.step <> 'edit' or r.stand = 'sent' then raise exception 'not_now'; end if;
    if p_what = 'cut_start' then
      if not g.cuts_it(me, r) then raise exception 'not_you'; end if;
      was := jsonb_build_object('started', r.cut_on, 'editor', r.editor_id);
      if coalesce((d->>'on')::boolean, true) then
        -- Whoever starts a video nobody had takes it.
        update g.reels set cut_on = coalesce(cut_on, clock_timestamp()), editor_id = coalesce(editor_id, me.id), with_id = coalesce(with_id, me.id) where id = r.id returning * into r;
      else update g.reels set cut_on = null where id = r.id returning * into r; end if;
      nw := jsonb_build_object('on', r.id, 'started', r.cut_on, 'editor', r.editor_id);
    elsif p_what = 'cut_try' then
      if not g.cuts_it(me, r) then raise exception 'not_you'; end if;
      if coalesce(d->'content'->>'file', '') not like 'cuts/' || r.id || '/%' then raise exception 'needs_files'; end if;
      insert into g.tries (id, reel_id, n, content, by_id) values (p_id, r.id, 1 + coalesce((select max(y.n) from g.tries y where y.reel_id = r.id), 0),
        jsonb_build_object('file', d->'content'->>'file', 'seconds', case when jsonb_typeof(d->'content'->'seconds') = 'number' then d->'content'->'seconds' end, 'changed', left(coalesce(d->'content'->>'changed', ''), 500)), me.id) returning * into t;
      update g.reels set cut_on = coalesce(cut_on, clock_timestamp()), editor_id = coalesce(editor_id, me.id) where id = r.id;
      nw := jsonb_build_object('on', r.id, 'n', t.n);
    else
      if me.role not in ('founder', 'producer') then raise exception 'not_you'; end if;
      if trim(coalesce(d->>'text', '')) = '' then raise exception 'needs_words'; end if;
      select * into t from g.tries y where y.reel_id = r.id order by y.n desc limit 1 for update;
      if t.id is null or t.id::text is distinct from d->>'try' or t.back is not null then raise exception 'not_now'; end if;
      update g.tries set back = left(trim(d->>'text'), 4000), back_by = me.id, back_at = clock_timestamp() where id = t.id;
      nw := jsonb_build_object('on', r.id, 'n', t.n);
    end if;
  end if;
  -- Gecko's alone: the client's side hears nothing, and their log says nothing.
  insert into g.events (id, person_id, brand_id, month_id, reel_id, what, data, was, now) values (p_id, me.id, r.brand_id, r.month_id, r.id, p_what, d, was, nw);
  perform g.ping(r.brand_id, array['gecko']);
  return nw;
end
$$;

-- An editor puts a video on the shelf only for a reel they are cutting.
create function g.may_try(p_name text) returns boolean language plpgsql stable security definer set search_path = '' as $$
declare me g.people := g.me(); r g.reels;
begin
  if me.id is null or p_name !~ '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}/[^/]+$' then return false; end if;
  select * into r from g.reels where id = split_part(p_name, '/', 1)::uuid;
  return r.id is not null and r.step = 'edit' and r.stand <> 'sent' and g.cuts_it(me, r);
end
$$;

revoke all on function g.cuts_it(g.people, g.reels), g.may_watch(text), g.board(), g.calendar(date, date), g.calendar_dates(date, date), g.may_try(text), g.press(uuid, text, uuid, text, jsonb), g.press_dates(uuid, text, uuid, text, jsonb) from public, authenticated, anon;
grant execute on function g.press(uuid, text, uuid, text, jsonb) to authenticated;
create function public.next_board() returns jsonb language sql stable security definer set search_path = '' as $$ select g.board() $$;
create function public.next_may_try(p_name text) returns boolean language sql stable security definer set search_path = '' as $$ select g.may_try(p_name) $$;
revoke all on function public.next_board(), public.next_may_try(text) from public, anon, authenticated;
grant execute on function public.next_board(), public.next_may_try(text) to authenticated;
do $do$
begin
  if exists (select 1 from information_schema.tables where table_schema = 'storage' and table_name = 'buckets') then
    execute $p$create policy cuts_try on storage.objects for insert to authenticated with check (bucket_id = 'cuts' and public.next_may_try(name))$p$;
  end if;
end
$do$;

-- ==== 202612260011_next_form.sql ====
-- The new Gecko app, a proposal that goes on after the yes: the questions about their brand, on the same page.
--
-- 1. Only the device that said yes reads and writes the answers. The code alone, which may have been passed around, shows none of it.
-- 2. Every answer is optional and is kept as it is typed. "Sent" is one press, and tells Gecko once. They may still change an answer after.
-- 3. The founder and the producer read the answers with the proposal, before and after the month opens.

alter table g.offers add column form jsonb not null default '{}' check (jsonb_typeof(form) = 'object'),
  add column form_at timestamptz,       -- the last time an answer changed
  add column form_done timestamptz;     -- when they sent it

-- An answer is a text, or a few picked words.
create function g.fair_form(d jsonb) returns boolean language sql immutable security definer set search_path = '' as $$
  select jsonb_typeof(d) is not distinct from 'object' and length(d::text) <= 60000 and (select count(*) from jsonb_object_keys(d)) <= 60 and not exists (
    select 1 from jsonb_each(case when jsonb_typeof(d) = 'object' then d else '{}' end) x where x.key !~ '^[a-z_]{1,30}$'
      or not case jsonb_typeof(x.value) when 'string' then length(x.value #>> '{}') <= 6000
        when 'array' then jsonb_array_length(x.value) <= 20 and not exists (select 1 from jsonb_array_elements(x.value) y where jsonb_typeof(y) <> 'string' or length(y #>> '{}') > 60) else false end)
$$;

create or replace function g.offers_for(me g.people) returns jsonb language sql stable security definer set search_path = '' as $$
  select case when me.role in ('founder', 'producer') then (select coalesce(jsonb_agg(jsonb_build_object('id', o.id, 'brand', o.brand_id, 'name', b.name, 'code', o.code, 'title', o.title, 'lang', o.lang,
      'price', o.price, 'deposit', o.deposit, 'pay', o.pay, 'at', o.at, 'seen', o.seen, 'seen_at', o.seen_at, 'yes_at', o.yes_at, 'contact', o.contact, 'paid_at', o.paid_at, 'month', o.month_id, 'closed', o.closed,
      'form', o.form, 'form_at', o.form_at, 'form_done', o.form_done) order by o.at desc), '[]')
    from g.offers o join g.brands b on b.id = o.brand_id where not o.gone and not b.gone) end
$$;

-- What they answered so far. The proposal's own door stays exactly as it was: the page that is live today reads it.
create function g.offer_answers(p_code text, p_hash text) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare o g.offers;
begin
  select * into o from g.offers where code = p_code and not gone;
  if o.id is null or o.yes_hash is null or o.yes_hash is distinct from p_hash or exists (select 1 from g.brands b where b.id = o.brand_id and b.gone) then raise exception 'not_found'; end if;
  return jsonb_build_object('form', o.form, 'done', o.form_done is not null);
end
$$;

create function g.offer_form(p_code text, p_hash text, p_data jsonb, p_done boolean) returns void language plpgsql security definer set search_path = '' as $$
declare o g.offers; first boolean;
begin
  if not coalesce(g.fair_form(p_data), false) then raise exception 'bad_call'; end if;
  select * into o from g.offers where code = p_code and not gone for update;
  -- A wrong key hears the same as a wrong address.
  if o.id is null or o.yes_hash is null or o.yes_hash is distinct from p_hash or exists (select 1 from g.brands b where b.id = o.brand_id and b.gone) then raise exception 'not_found'; end if;
  first := coalesce(p_done, false) and o.form_done is null;
  if not first and o.form = p_data then return; end if;
  update g.offers set form = p_data, form_at = case when o.form = p_data then form_at else clock_timestamp() end, form_done = case when first then clock_timestamp() else form_done end where id = o.id;
  if first then insert into g.events (id, person_id, brand_id, what, data) values (gen_random_uuid(), o.yes_person, o.brand_id, 'offer_form', jsonb_build_object('offer', o.id, 'name', o.title)); end if;
end
$$;

revoke all on function g.fair_form(jsonb), g.offers_for(g.people), g.offer_answers(text, text), g.offer_form(text, text, jsonb, boolean) from public, authenticated, anon;

-- ---------- two more doors without a login ----------
-- form_*: they ask for the code of a proposal and for the key of the device that said yes to it.
create function public.form_read(p_code text, p_hash text) returns jsonb language sql stable security definer set search_path = '' as $$ select g.offer_answers(p_code, p_hash) $$;
create function public.form_save(p_code text, p_hash text, p_data jsonb, p_done boolean default false) returns void language sql security definer set search_path = '' as $$ select g.offer_form(p_code, p_hash, p_data, p_done) $$;
revoke all on function public.form_read(text, text), public.form_save(text, text, jsonb, boolean) from public;
grant execute on function public.form_read(text, text), public.form_save(text, text, jsonb, boolean) to anon, authenticated;

-- ==== 202612260012_next_brand_form.sql ====
-- The new Gecko app, the questions for a brand whose month is already open. A brand that said yes on WhatsApp never pressed yes on
-- a proposal, so the questions of 202612260011 could not reach it. Here Gecko asks them inside the month, and the client answers there.
--
-- 1. Nothing is asked by itself: the founder or the producer asks, month by month, and may take the asking back.
-- 2. Every answer is optional and is kept as it is typed. "Sent" is one press, and tells Gecko once. They may still change an answer after.
-- 3. Whoever sees the brand on the client's side reads the answers, whoever decides writes them. An editor sees neither.

create table g.forms (
  month_id uuid primary key references g.months(id), kind text not null default 'brand' check (kind in ('brand', 'kitchen')),
  data jsonb not null default '{}' check (jsonb_typeof(data) = 'object'),
  by_id uuid not null references g.people(id), at timestamptz not null default clock_timestamp(),
  changed_at timestamptz, sent_at timestamptz, gone boolean not null default false
);
alter table g.forms enable row level security;
revoke all on table g.forms from public, authenticated, anon;

create function g.form_row(f g.forms) returns jsonb language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('month', f.month_id, 'kind', f.kind, 'form', f.data, 'form_at', f.changed_at, 'form_done', f.sent_at)
$$;
-- May this person see the questions of that month? An editor cuts, and has no part in them.
create function g.form_of(p_month uuid) returns g.forms language sql stable security definer set search_path = '' as $$
  select f from g.forms f join g.months m on m.id = f.month_id join g.brands b on b.id = m.brand_id, g.me() me
    where f.month_id = p_month and not f.gone and not m.gone and not b.gone and not me.gone and g.sees(me, m.brand_id) and (me.side = 'client' or me.role in ('founder', 'producer'))
$$;

create function g.ask_form(p_month uuid, p_kind text) returns void language plpgsql security definer set search_path = '' as $$
declare me g.people := g.me(); br uuid;
begin
  if me.id is null or me.gone then raise exception 'sign_in'; end if;
  if coalesce(me.role, '') not in ('founder', 'producer') then raise exception 'not_you'; end if;
  if p_kind is not null and p_kind not in ('brand', 'kitchen') then raise exception 'bad_call'; end if;
  select m.brand_id into br from g.months m join g.brands b on b.id = m.brand_id where m.id = p_month and not m.gone and not b.gone;
  if br is null then raise exception 'not_found'; end if;
  if p_kind is null then
    update g.forms set gone = true where month_id = p_month and data = '{}';
    if not found then raise exception 'not_now'; end if;  -- answered already: their words stay
  else
    insert into g.forms as f (month_id, kind, by_id) values (p_month, p_kind, me.id) on conflict (month_id) do update set gone = false, kind = case when f.data = '{}' then excluded.kind else f.kind end;
  end if;
  perform g.ping(br, array['gecko', 'client']);
end
$$;

create function g.read_form(p_month uuid) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare f g.forms := g.form_of(p_month);
begin
  if f.month_id is null then raise exception 'not_found'; end if;
  return g.form_row(f);
end
$$;

create function g.save_form(p_month uuid, p_data jsonb, p_done boolean) returns void language plpgsql security definer set search_path = '' as $$
declare me g.people := g.me(); f g.forms := g.form_of(p_month); br uuid; first boolean;
begin
  if me.id is null then raise exception 'sign_in'; end if;
  if not coalesce(g.fair_form(p_data), false) then raise exception 'bad_call'; end if;
  if f.month_id is null then raise exception 'not_found'; end if;
  select brand_id into br from g.months where id = p_month;
  if me.side <> 'client' or not g.decides(me, br) then raise exception 'not_you'; end if;  -- their words are theirs: Gecko reads them
  select * into f from g.forms where month_id = p_month for update;
  first := coalesce(p_done, false) and f.sent_at is null;
  if not first and f.data = p_data then return; end if;
  update g.forms set data = p_data, changed_at = case when data = p_data then changed_at else clock_timestamp() end, sent_at = case when first then clock_timestamp() else sent_at end where month_id = p_month;
  if first then insert into g.events (id, person_id, brand_id, month_id, what, data) values (gen_random_uuid(), me.id, br, p_month, 'brand_form', '{}'); end if;
end
$$;

-- The first screen says which months have questions, and how far they are.
alter function g.home() rename to home_day;
create function g.home() returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare x jsonb := g.home_day(); me g.people := g.me();
begin
  if me.id is null or me.gone or (me.side = 'gecko' and coalesce(me.role, '') not in ('founder', 'producer')) then return x; end if;
  return x || jsonb_build_object('forms', (select coalesce(jsonb_agg(g.form_row(f) order by f.at desc), '[]') from g.forms f where (g.form_of(f.month_id)).month_id is not null));
end
$$;

revoke all on function g.form_row(g.forms), g.form_of(uuid), g.ask_form(uuid, text), g.read_form(uuid), g.save_form(uuid, jsonb, boolean), g.home(), g.home_day() from public, authenticated, anon;
grant execute on function g.home() to authenticated;

create function public.next_form(p_month uuid) returns jsonb language sql stable security definer set search_path = '' as $$ select g.read_form(p_month) $$;
create function public.next_form_ask(p_month uuid, p_kind text default null) returns void language sql security definer set search_path = '' as $$ select g.ask_form(p_month, p_kind) $$;
create function public.next_form_save(p_month uuid, p_data jsonb, p_done boolean default false) returns void language sql security definer set search_path = '' as $$ select g.save_form(p_month, p_data, p_done) $$;
revoke all on function public.next_form(uuid), public.next_form_ask(uuid, text), public.next_form_save(uuid, jsonb, boolean) from public, anon, authenticated;
grant execute on function public.next_form(uuid), public.next_form_ask(uuid, text), public.next_form_save(uuid, jsonb, boolean) to authenticated;

-- ==== 202612260013_next_shelf.sql ====
-- The new Gecko app, three things around a month: what a month looks at (references and ideas, from both sides), and what is kept about a brand
-- (its strategy, documents, links to what Claude made, files), and an invitation to help with the day of a collaboration.
--
-- 1. A reference is a link, some words, or both, on a month or on one of its reels. What Gecko adds is Gecko's until Gecko shows it.
--    What a client adds is seen by both, belongs to them, and tells Gecko.
-- 2. A paper says who opens it: its author alone, the founder and the producer, or the client too. An editor opens none.
-- 3. The invitation is a wish, never a payment: it opens and closes nothing, and stands apart from the money of a month.
-- 4. Nothing is erased: what is taken away is gone for everybody, and can be put back by whoever took it.

-- ---------- references and ideas ----------
create table g.refs (
  id uuid primary key, month_id uuid not null references g.months(id), reel_id uuid references g.reels(id),
  by_id uuid not null references g.people(id), side text not null check (side in ('gecko', 'client')),
  url text not null default '' check (url = '' or (url ~* '^https?://[^\s]+$' and length(url) <= 2000)), text text not null default '' check (length(text) <= 4000),
  shown boolean not null default false, at timestamptz not null default clock_timestamp(), seen_at timestamptz, gone boolean not null default false,
  check (url <> '' or trim(text) <> '')
);
create index on g.refs (month_id);
alter table g.refs enable row level security;
revoke all on table g.refs from public, authenticated, anon;

-- `p_reels`: the reels this person sees in that month. A client never learns of another one.
create function g.refs_for(me g.people, p_month uuid, p_reels jsonb) returns jsonb language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'reel', r.reel_id, 'side', r.side, 'who', p.name, 'url', r.url, 'text', r.text, 'shown', r.shown, 'at', r.at,
      'fresh', me.side = 'gecko' and r.side = 'client' and r.seen_at is null) order by r.at, r.id), '[]')
  from g.refs r join g.people p on p.id = r.by_id
  where r.month_id = p_month and not r.gone and (r.reel_id is null or exists (select 1 from jsonb_array_elements(p_reels) e where e->>'id' = r.reel_id::text))
    and (me.side = 'gecko' or r.side = 'client' or r.shown)
$$;

create function g.save_ref(p_id uuid, p_month uuid, p_data jsonb) returns void language plpgsql security definer set search_path = '' as $$
declare me g.people := g.me(); br uuid; r g.refs; reel uuid; u text; t text; fresh boolean;
begin
  if me.id is null or me.gone then raise exception 'sign_in'; end if;
  if p_id is null or jsonb_typeof(p_data) is distinct from 'object' then raise exception 'bad_call'; end if;
  select m.brand_id into br from g.months m join g.brands b on b.id = m.brand_id where m.id = p_month and not m.gone and not b.gone;
  if br is null or not g.sees(me, br) then raise exception 'not_found'; end if;
  if (me.side = 'client' and not g.decides(me, br)) or (me.side = 'gecko' and coalesce(me.role, '') not in ('founder', 'producer')) then raise exception 'not_you'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_month::text, 13));
  select * into r from g.refs where id = p_id for update;
  fresh := r.id is null;
  if not fresh and (r.month_id <> p_month or r.side <> me.side) then raise exception 'not_you'; end if;  -- the other side's words are theirs
  u := trim(coalesce(p_data->>'url', r.url, '')); t := trim(coalesce(p_data->>'text', r.text, ''));
  if u = '' and t = '' then raise exception 'needs_words'; end if;
  if length(t) > 4000 or (u <> '' and (u !~* '^https?://[^\s]+$' or length(u) > 2000)) then raise exception 'bad_call'; end if;
  if fresh then
    reel := (p_data->>'reel')::uuid;
    if reel is not null and not exists (select 1 from jsonb_array_elements(g.reels_for(me, p_month)) e where e->>'id' = reel::text) then raise exception 'not_found'; end if;
    if (select count(*) from g.refs x where x.month_id = p_month and x.side = me.side) >= 300 then raise exception 'slow_down'; end if;
    insert into g.refs (id, month_id, reel_id, by_id, side, url, text, shown) values (p_id, p_month, reel, me.id, me.side, u, t, me.side = 'client' or coalesce((p_data->>'shown')::boolean, false));
    if me.side = 'client' then
      insert into g.events (id, person_id, brand_id, month_id, what, data) values (gen_random_uuid(), me.id, br, p_month, 'client_idea', '{}');  -- and this tells every open screen
      return;
    end if;
  else
    update g.refs set url = u, text = t, shown = side = 'client' or coalesce((p_data->>'shown')::boolean, shown), gone = coalesce((p_data->>'gone')::boolean, gone),
      seen_at = case when side = 'client' and (u <> url or t <> text) then null else seen_at end where id = p_id;
  end if;
  perform g.ping(br, array['gecko', 'client']);
end
$$;
-- Gecko read what the client added.
create function g.saw_refs(p_month uuid) returns void language plpgsql security definer set search_path = '' as $$
declare me g.people := g.me(); br uuid;
begin
  if me.id is null or me.gone then raise exception 'sign_in'; end if;
  if coalesce(me.role, '') not in ('founder', 'producer') then raise exception 'not_you'; end if;
  update g.refs set seen_at = clock_timestamp() where month_id = p_month and side = 'client' and seen_at is null;
  if found then select brand_id into br from g.months where id = p_month; perform g.ping(br, array['gecko']); end if;
end
$$;

-- ---------- papers ----------
create table g.papers (
  id uuid primary key, brand_id uuid references g.brands(id), kind text not null check (kind in ('strategy', 'text', 'link', 'file')),
  title text not null check (length(trim(title)) between 1 and 200), body text not null default '' check (length(body) <= 200000),
  url text not null default '' check (url = '' or (url ~* '^https?://[^\s]+$' and length(url) <= 2000)),
  file text not null default '', name text not null default '' check (length(name) <= 300), size bigint not null default 0,
  who text not null default 'gecko' check (who in ('me', 'gecko', 'client')),
  by_id uuid not null references g.people(id), at timestamptz not null default clock_timestamp(), changed_at timestamptz not null default clock_timestamp(), gone boolean not null default false,
  check (kind <> 'strategy' or brand_id is not null), check (kind <> 'link' or url <> ''), check (kind <> 'file' or file <> ''), check (who <> 'client' or brand_id is not null)
);
create index on g.papers (brand_id);
create unique index papers_one_strategy on g.papers (brand_id) where kind = 'strategy' and not gone;
alter table g.papers enable row level security;
revoke all on table g.papers from public, authenticated, anon;

create function g.opens(me g.people, p g.papers) returns boolean language sql stable security definer set search_path = '' as $$
  select coalesce(me.id is not null and not me.gone and not p.gone and case me.side
    when 'client' then p.who = 'client' and g.sees(me, p.brand_id) and exists (select 1 from g.brands b where b.id = p.brand_id and not b.gone)
    else me.role in ('founder', 'producer') and (p.who <> 'me' or p.by_id = me.id) end, false)
$$;
-- A paper in a list: everything but its words. A client isn't told who may open it, nor who wrote it.
create function g.paper_row(me g.people, p g.papers) returns jsonb language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('id', p.id, 'brand', p.brand_id, 'kind', p.kind, 'title', p.title, 'url', p.url, 'file', p.file, 'name', p.name, 'size', p.size, 'changed_at', p.changed_at)
    || case when me.side = 'gecko' then jsonb_build_object('who', p.who, 'mine', p.by_id = me.id, 'by', (select x.name from g.people x where x.id = p.by_id)) else '{}' end
$$;
create function g.papers_for(me g.people, p_brand uuid) returns jsonb language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(g.paper_row(me, p) order by p.kind = 'strategy' desc, p.changed_at desc, p.id), '[]') from g.papers p where (p_brand is null or p.brand_id = p_brand) and g.opens(me, p)
$$;
create function g.archive() returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare me g.people := g.me();
begin
  if me.id is null or me.gone then raise exception 'sign_in'; end if;
  if coalesce(me.role, '') not in ('founder', 'producer') then raise exception 'not_you'; end if;
  return g.papers_for(me, null);
end
$$;
create function g.paper(p_id uuid) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare me g.people := g.me(); p g.papers;
begin
  if me.id is null then raise exception 'sign_in'; end if;
  select * into p from g.papers where id = p_id;
  if p.id is null or not g.opens(me, p) then raise exception 'not_found'; end if;
  return g.paper_row(me, p) || jsonb_build_object('body', p.body);
end
$$;
-- Makes a paper, or changes the parts that are given. `seen`: the last change this person had read, when they change the words.
create function g.save_paper(p_id uuid, p_data jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare me g.people := g.me(); p g.papers; d jsonb := p_data; old uuid;
begin
  if me.id is null or me.gone then raise exception 'sign_in'; end if;
  if coalesce(me.role, '') not in ('founder', 'producer') then raise exception 'not_you'; end if;
  if p_id is null or jsonb_typeof(d) is distinct from 'object' then raise exception 'bad_call'; end if;
  if d ? 'title' and length(trim(coalesce(d->>'title', ''))) not between 1 and 200 then raise exception 'needs_words'; end if;
  if coalesce(d->>'who', 'gecko') not in ('me', 'gecko', 'client') or length(coalesce(d->>'body', '')) > 200000 or (coalesce(d->>'url', '') <> '' and (d->>'url' !~* '^https?://[^\s]+$' or length(d->>'url') > 2000)) then raise exception 'bad_call'; end if;
  if (d->>'brand') is not null and not exists (select 1 from g.brands b where b.id = (d->>'brand')::uuid and not b.gone) then raise exception 'not_found'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('g.papers', 13));
  select * into p from g.papers where id = p_id for update;
  if p.id is null then
    if coalesce(d->>'kind', '') not in ('strategy', 'text', 'link', 'file') or not d ? 'title' then raise exception 'bad_call'; end if;
    if (d->>'kind' = 'strategy' or d->>'who' = 'client') and d->>'brand' is null then raise exception 'bad_call'; end if;
    if d->>'kind' = 'link' and coalesce(d->>'url', '') = '' then raise exception 'needs_words'; end if;
    if d->>'kind' = 'file' and coalesce(d->>'file', '') !~ ('^' || p_id || '/[A-Za-z0-9._-]{1,40}$') then raise exception 'bad_call'; end if;
    if d->>'kind' = 'strategy' and exists (select 1 from g.papers x where x.brand_id = (d->>'brand')::uuid and x.kind = 'strategy' and not x.gone) then raise exception 'changed_since'; end if;
    insert into g.papers (id, brand_id, kind, title, body, url, file, name, size, who, by_id)
      values (p_id, (d->>'brand')::uuid, d->>'kind', trim(d->>'title'), coalesce(d->>'body', ''), coalesce(d->>'url', ''), case when d->>'kind' = 'file' then d->>'file' else '' end,
        left(coalesce(d->>'name', ''), 300), coalesce((d->>'size')::bigint, 0), coalesce(d->>'who', 'gecko'), me.id) returning * into p;
  else
    if p.who = 'me' and p.by_id <> me.id then raise exception 'not_found'; end if;
    if d->>'who' = 'me' and p.by_id <> me.id then raise exception 'not_you'; end if;  -- it would lock its author in and everybody else out
    if d ? 'body' and (d->>'seen')::timestamptz is distinct from p.changed_at then raise exception 'changed_since'; end if;
    old := p.brand_id;
    if d ? 'brand' then p.brand_id := (d->>'brand')::uuid; end if;
    p.who := coalesce(d->>'who', p.who); p.gone := coalesce((d->>'gone')::boolean, p.gone); p.title := coalesce(trim(d->>'title'), p.title); p.body := coalesce(d->>'body', p.body); p.url := coalesce(d->>'url', p.url);
    if (p.kind = 'link' and p.url = '') or (p.brand_id is null and (p.kind = 'strategy' or p.who = 'client')) then raise exception 'bad_call'; end if;
    if p.kind = 'strategy' and not p.gone and exists (select 1 from g.papers x where x.brand_id = p.brand_id and x.kind = 'strategy' and not x.gone and x.id <> p.id) then raise exception 'changed_since'; end if;
    update g.papers set brand_id = p.brand_id, who = p.who, gone = p.gone, title = p.title, body = p.body, url = p.url, changed_at = clock_timestamp() where id = p_id returning * into p;
    if old is not null and old is distinct from p.brand_id then perform g.ping(old, array['gecko', 'client']); end if;
  end if;
  if p.brand_id is not null then perform g.ping(p.brand_id, array['gecko', 'client']); end if;
  return g.paper_row(me, p) || jsonb_build_object('body', p.body);
end
$$;
-- The shelf of the files asks here each time: who may put one there, who may open it.
create function g.may_paper(p_name text, p_put boolean) returns boolean language plpgsql stable security definer set search_path = '' as $$
declare me g.people := g.me();
begin
  if me.id is null or me.gone then return false; end if;
  if p_put then return coalesce(me.role in ('founder', 'producer'), false) and p_name ~ '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}/[A-Za-z0-9._-]{1,40}$'; end if;
  return exists (select 1 from g.papers p where p.file = p_name and p.kind = 'file' and g.opens(me, p));
end
$$;

-- ---------- helping with the day ----------
create table g.helps (
  month_id uuid primary key references g.months(id), amount numeric(12,3) not null check (amount > 0), fr text not null default '' check (length(fr) <= 1000), en text not null default '' check (length(en) <= 1000),
  by_id uuid not null references g.people(id), changed_at timestamptz not null default clock_timestamp(), gone boolean not null default false
);
alter table g.helps enable row level security;
revoke all on table g.helps from public, authenticated, anon;
-- Null takes it back. The client's people all see it: it is there because Gecko put it there. An editor has no part in it.
create function g.save_help(p_month uuid, p_data jsonb) returns void language plpgsql security definer set search_path = '' as $$
declare me g.people := g.me(); br uuid; n numeric;
begin
  if me.id is null or me.gone then raise exception 'sign_in'; end if;
  if coalesce(me.role, '') not in ('founder', 'producer') then raise exception 'not_you'; end if;
  select m.brand_id into br from g.months m join g.brands b on b.id = m.brand_id where m.id = p_month and not m.gone and not b.gone;
  if br is null then raise exception 'not_found'; end if;
  if p_data is null or jsonb_typeof(p_data) = 'null' then
    update g.helps set gone = true, changed_at = clock_timestamp() where month_id = p_month;
  else
    if jsonb_typeof(p_data) <> 'object' or jsonb_typeof(p_data->'amount') is distinct from 'number' then raise exception 'bad_call'; end if;
    n := (p_data->>'amount')::numeric;
    if n <= 0 or n >= 1000000 or length(coalesce(p_data->>'fr', '')) > 1000 or length(coalesce(p_data->>'en', '')) > 1000 then raise exception 'bad_call'; end if;
    insert into g.helps (month_id, amount, fr, en, by_id) values (p_month, n, trim(coalesce(p_data->>'fr', '')), trim(coalesce(p_data->>'en', '')), me.id)
      on conflict (month_id) do update set amount = excluded.amount, fr = excluded.fr, en = excluded.en, by_id = excluded.by_id, changed_at = clock_timestamp(), gone = false;
  end if;
  perform g.ping(br, array['gecko', 'client']);
end
$$;

-- ---------- a month, and the first screen ----------
alter function g.month(uuid) rename to month_money;
create function g.month(p_month uuid) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare x jsonb := g.month_money(p_month); me g.people := g.me();  -- the first one asks who is there, and refuses
begin
  return x || jsonb_build_object('refs', g.refs_for(me, p_month, x->'reels'), 'papers', g.papers_for(me, (x->'brand'->>'id')::uuid),
    'help', case when me.side = 'client' or me.role in ('founder', 'producer') then (select jsonb_build_object('amount', h.amount, 'fr', h.fr, 'en', h.en) from g.helps h where h.month_id = p_month and not h.gone) end);
end
$$;
alter function g.home() rename to home_form;
create function g.home() returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare x jsonb := g.home_form(); me g.people := g.me();
begin
  if me.id is null or me.gone or coalesce(me.role, '') not in ('founder', 'producer') then return x; end if;
  return x || jsonb_build_object('ideas', (select coalesce(jsonb_agg(jsonb_build_object('month', y.month_id, 'n', y.n)), '[]') from (
    select r.month_id, count(*) n from g.refs r join g.months m on m.id = r.month_id join g.brands b on b.id = m.brand_id where r.side = 'client' and r.seen_at is null and not r.gone and not m.gone and not b.gone and g.sees(me, b.id) group by r.month_id) y));
end
$$;

revoke all on function g.refs_for(g.people, uuid, jsonb), g.save_ref(uuid, uuid, jsonb), g.saw_refs(uuid), g.opens(g.people, g.papers), g.paper_row(g.people, g.papers), g.papers_for(g.people, uuid), g.archive(), g.paper(uuid),
  g.save_paper(uuid, jsonb), g.may_paper(text, boolean), g.save_help(uuid, jsonb), g.month(uuid), g.month_money(uuid), g.home(), g.home_form() from public, authenticated, anon;
grant execute on function g.month(uuid), g.home() to authenticated;

create function public.next_ref_save(p_id uuid, p_month uuid, p_data jsonb) returns void language sql security definer set search_path = '' as $$ select g.save_ref(p_id, p_month, p_data) $$;
create function public.next_refs_seen(p_month uuid) returns void language sql security definer set search_path = '' as $$ select g.saw_refs(p_month) $$;
create function public.next_papers() returns jsonb language sql stable security definer set search_path = '' as $$ select g.archive() $$;
create function public.next_paper(p_id uuid) returns jsonb language sql stable security definer set search_path = '' as $$ select g.paper(p_id) $$;
create function public.next_paper_save(p_id uuid, p_data jsonb) returns jsonb language sql security definer set search_path = '' as $$ select g.save_paper(p_id, p_data) $$;
create function public.next_may_paper(p_name text, p_put boolean default false) returns boolean language sql stable security definer set search_path = '' as $$ select g.may_paper(p_name, p_put) $$;
create function public.next_help_save(p_month uuid, p_data jsonb default null) returns void language sql security definer set search_path = '' as $$ select g.save_help(p_month, p_data) $$;
revoke all on function public.next_help_save(uuid, jsonb), public.next_ref_save(uuid, uuid, jsonb), public.next_refs_seen(uuid), public.next_papers(), public.next_paper(uuid), public.next_paper_save(uuid, jsonb), public.next_may_paper(text, boolean) from public, anon, authenticated;
grant execute on function public.next_help_save(uuid, jsonb), public.next_ref_save(uuid, uuid, jsonb), public.next_refs_seen(uuid), public.next_papers(), public.next_paper(uuid), public.next_paper_save(uuid, jsonb), public.next_may_paper(text, boolean) to authenticated;

-- The files. Nothing on this shelf has an address: whoever may open a paper gets one that stops after an hour.
do $do$
begin
  if exists (select 1 from information_schema.tables where table_schema = 'storage' and table_name = 'buckets') then
    insert into storage.buckets (id, name, public, file_size_limit) values ('papers', 'papers', false, 52428800) on conflict (id) do nothing;
    execute $p$create policy papers_insert on storage.objects for insert to authenticated with check (bucket_id = 'papers' and public.next_may_paper(name, true))$p$;
    execute $p$create policy papers_read on storage.objects for select to authenticated using (bucket_id = 'papers' and public.next_may_paper(name, false))$p$;
  end if;
end
$do$;

-- ==== 202612260014_next_look.sql ====
-- The new Gecko app: seeing a month exactly as one of its client's people sees it. Reading only.
-- `g.me()` is the one place that says who is asking. While somebody of Gecko looks, it answers with the person they look as, for that one
-- question and no longer. Nothing outside this file sets the mark, and only the doors that read can be opened behind it.
create or replace function g.me() returns g.people language sql stable security definer set search_path = '' as $$
  select p from g.people p where not p.gone and case when coalesce(current_setting('g.looking', true), '') = '' then p.user_id = auth.uid() else p.id = current_setting('g.looking', true)::uuid end
$$;

create function g.look_as(p_person uuid, p_door text, p_id uuid) returns jsonb language plpgsql security definer set search_path = '' as $$
declare me g.people := g.me(); x jsonb;
begin
  if me.id is null then raise exception 'sign_in'; end if;
  if me.side <> 'gecko' or coalesce(me.role, '') not in ('founder', 'producer') then raise exception 'not_you'; end if;
  if coalesce(p_door, '') not in ('next_home', 'next_month', 'next_form', 'next_paper') then raise exception 'bad_call'; end if;
  if not exists (select 1 from g.people p where p.id = p_person and p.side = 'client' and not p.gone) then raise exception 'not_found'; end if;
  perform pg_catalog.set_config('g.looking', p_person::text, true);
  if p_door = 'next_home' then x := g.home();
  elsif p_door = 'next_month' then x := g.month(p_id);
  elsif p_door = 'next_form' then x := g.read_form(p_id);
  else x := g.paper(p_id); end if;
  perform pg_catalog.set_config('g.looking', '', true);
  return x;
end
$$;
revoke all on function g.look_as(uuid, text, uuid) from public, authenticated, anon;

create function public.next_as(p_person uuid, p_door text, p_id uuid default null) returns jsonb language sql security definer set search_path = '' as $$ select g.look_as(p_person, p_door, p_id) $$;
revoke all on function public.next_as(uuid, text, uuid) from public, anon, authenticated;
grant execute on function public.next_as(uuid, text, uuid) to authenticated;

-- ==== 202612290012_next_files.sql ====
-- The new Gecko app, the files: previews, final files, covers, receipts, photos, stills.
--
-- A file lives on R2 (through our worker, in parts that carry on where they stopped) or, until that bucket exists, on a private
-- shelf here. This table knows each one: whose it is, which parts have landed, and who may open it. The worker and the shelf ask
-- these functions every time, with the login of the person who wants the file. They decide nothing themselves.
-- In a version, a file is written "files/<id>".

-- What the studio sets for itself. Each part that needs a setting reads it here, with its own answer when nothing was set.
create table g.settings (what text primary key check (what ~ '^[a-z][a-z0-9_]{1,40}$'), value jsonb not null, by_id uuid references g.people(id), at timestamptz not null default clock_timestamp());
create table g.files (
  id uuid primary key, kind text not null check (kind in ('preview', 'final', 'cover', 'receipt', 'photo', 'still')),
  on_id uuid not null, reel_id uuid references g.reels(id), brand_id uuid references g.brands(id),
  name text not null check (length(trim(name)) between 1 and 200), type text not null check (length(type) between 3 and 120), size bigint not null check (size > 0),
  mark text not null default '',          -- tells a file from another one of the same name, so the same one carries on
  store text not null check (store in ('r2', 'shelf')), key text not null unique, upload text,
  by_id uuid not null references g.people(id), at timestamptz not null default clock_timestamp(), done_at timestamptz, gone boolean not null default false
);
create index on g.files (reel_id); create index on g.files (kind, on_id);
create table g.file_parts (file_id uuid not null references g.files(id), n int not null check (n between 1 and 10000), etag text not null check (length(etag) between 1 and 200), primary key (file_id, n));
alter table g.settings enable row level security; alter table g.files enable row level security; alter table g.file_parts enable row level security;
revoke all on table g.settings, g.files, g.file_parts from public, authenticated, anon;

create function g.setting(p_what text, p_else jsonb) returns jsonb language sql stable security definer set search_path = '' as $$ select coalesce((select value from g.settings where what = p_what), p_else) $$;
create function g.boss(me g.people) returns boolean language sql immutable set search_path = '' as $$ select me.id is not null and not me.gone and coalesce(me.role in ('founder', 'producer'), false) $$;

-- ---------- room ----------
-- How much is taken on each side, and how much there is. On R2, what is still on its way counts too.
create function g.room(p_store text) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare used bigint := 0; lim numeric;
begin
  if p_store = 'r2' then
    select coalesce(sum(size), 0) into used from g.files where store = 'r2' and (done_at is not null or at > now() - interval '7 days');
    lim := (g.setting('room_r2_gb', '10')#>>'{}')::numeric;
  else
    -- Everything on the shelves, the live app's files too: they share one room.
    if exists (select 1 from information_schema.columns where table_schema = 'storage' and table_name = 'objects' and column_name = 'metadata') then
      execute $q$select coalesce(sum((metadata->>'size')::bigint), 0) from storage.objects$q$ into used;
    else select coalesce(sum(size), 0) into used from g.files where store = 'shelf' and done_at is not null; end if;
    lim := (g.setting('room_shelf_gb', '1')#>>'{}')::numeric;
  end if;
  return jsonb_build_object('used', used, 'all', (lim * 1073741824)::bigint);
end
$$;
create function g.space() returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  if not g.boss(g.me()) then raise exception 'not_you'; end if;
  return jsonb_build_object('r2', g.room('r2'), 'shelf', g.room('shelf'),
    'files', (select coalesce(jsonb_agg(jsonb_build_object('month', x.month, 'name', x.name, 'brand', x.brand, 'size', x.size, 'n', x.n) order by x.size desc), '[]') from (
      select r.month_id as month, max(m.name) as name, max(b.name) as brand, sum(f.size) as size, count(*) as n from g.files f left join g.reels r on r.id = f.reel_id left join g.months m on m.id = r.month_id left join g.brands b on b.id = f.brand_id
      where f.done_at is not null group by 1) x));
end
$$;

-- ---------- who ----------
create function g.may_put(me g.people, p_kind text, p_on uuid) returns boolean language plpgsql stable security definer set search_path = '' as $$
declare r g.reels;
begin
  if me.id is null or me.gone or me.side <> 'gecko' then return false; end if;
  if p_kind in ('preview', 'final', 'cover', 'still') then
    select * into r from g.reels where id = p_on;
    if r.id is null or r.gone or not g.sees(me, r.brand_id) then return false; end if;
    return g.boss(me) or p_kind = 'still' or g.cuts_it(me, r);
  end if;
  return g.boss(me);
end
$$;
-- 'yes', 'balance_first', or 'not_found'. What isn't yours and what doesn't exist get the same answer.
create function g.file_right(me g.people, f g.files) returns text language plpgsql stable security definer set search_path = '' as $$
declare r g.reels; inside text := '%' || f.id || '%';
begin
  if me.id is null or me.gone or f.id is null or f.gone or f.done_at is null then return 'not_found'; end if;
  if g.boss(me) then return 'yes'; end if;
  if f.reel_id is null then return case when me.side = 'gecko' and f.kind = 'photo' then 'yes' else 'not_found' end; end if;
  select * into r from g.reels where id = f.reel_id;
  if r.gone or not g.sees(me, r.brand_id) then return 'not_found'; end if;
  if me.side = 'gecko' then return 'yes'; end if;
  if f.kind = 'preview' and exists (select 1 from g.versions v where v.reel_id = r.id and v.what = 'cut' and v.given and v.content::text like inside) then return 'yes'; end if;
  if f.kind in ('final', 'cover') and r.step in ('ready', 'live') and exists (select 1 from g.versions v where v.reel_id = r.id and v.what = 'final' and v.given and v.content::text like inside) then
    return case when g.gate_open(r.month_id, 'files') then 'yes' else 'balance_first' end;
  end if;
  return 'not_found';
end
$$;

-- ---------- a file goes up ----------
-- Asked again with the same file, by the same person: the same upload, with the parts that have landed.
create function g.file_start(p_id uuid, p_kind text, p_on uuid, p_store text, p_data jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare me g.people := g.me(); f g.files; r g.reels; sz bigint; room jsonb; nm text; ty text;
begin
  if me.id is null then raise exception 'sign_in'; end if;
  if p_id is null or p_on is null or jsonb_typeof(p_data) is distinct from 'object' or coalesce(p_store, '') not in ('r2', 'shelf') then raise exception 'bad_call'; end if;
  if not g.may_put(me, p_kind, p_on) then raise exception 'not_you'; end if;
  nm := left(trim(regexp_replace(coalesce(p_data->>'name', ''), '[[:cntrl:]/\\]+', ' ', 'g')), 200); ty := lower(coalesce(p_data->>'type', ''));
  begin sz := (p_data->>'size')::bigint; exception when others then raise exception 'bad_call'; end;
  if nm = '' or coalesce(sz, 0) <= 0 then raise exception 'bad_call'; end if;
  if ty !~ '^[a-z0-9.+-]+/[a-z0-9.+-]+$' then ty := 'application/octet-stream'; end if;
  if (p_kind = 'preview' and ty !~ '^(video/(mp4|quicktime|webm)|image/(jpeg|png|webp))$') or (p_kind in ('cover', 'photo', 'still') and ty !~ '^image/(jpeg|png|webp)$')
    or (p_kind = 'receipt' and ty !~ '^(image/(jpeg|png|webp)|application/pdf)$') then raise exception 'wrong_kind'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('g.files', 12));
  select * into f from g.files where id = p_id;
  if f.id is not null and (f.by_id <> me.id or f.kind <> p_kind or f.on_id <> p_on) then raise exception 'bad_call'; end if;
  if f.id is null then
    select * into f from g.files x where x.by_id = me.id and x.kind = p_kind and x.on_id = p_on and x.name = nm and x.size = sz and x.mark = left(coalesce(p_data->>'mark', ''), 100) and x.store = p_store
      and x.done_at is null and not x.gone and x.at > now() - interval '6 days' order by x.at desc limit 1;
  end if;
  if f.id is null then
    if sz > (case p_store when 'r2' then 5368709120 else 52428800 end) then raise exception 'too_big'; end if;
    room := g.room(p_store);
    if (room->>'used')::bigint + sz > (room->>'all')::bigint then raise exception 'no_room'; end if;
    if p_kind in ('preview', 'final', 'cover', 'still') then select * into r from g.reels where id = p_on; end if;
    insert into g.files (id, kind, on_id, reel_id, brand_id, name, type, size, mark, store, key, by_id)
      values (p_id, p_kind, p_on, r.id, r.brand_id, nm, ty, sz, left(coalesce(p_data->>'mark', ''), 100), p_store, case p_store when 'r2' then 'next/' else '' end || p_kind || '/' || p_id, me.id) returning * into f;
  end if;
  return jsonb_build_object('id', f.id, 'store', f.store, 'key', f.key, 'type', f.type, 'name', f.name, 'size', f.size, 'upload', f.upload, 'done', f.done_at is not null,
    'parts', (select coalesce(jsonb_agg(p.n order by p.n), '[]') from g.file_parts p where p.file_id = f.id));
end
$$;
create function g.my_file(p_id uuid) returns g.files language plpgsql security definer set search_path = '' as $$
declare me g.people := g.me(); f g.files;
begin
  if me.id is null then raise exception 'sign_in'; end if;
  select * into f from g.files where id = p_id and by_id = me.id and not gone for update;
  if f.id is null then raise exception 'not_found'; end if;
  return f;
end
$$;
-- The worker writes down the upload it opened, and each part that landed. The first upload wins if two were opened at once.
create function g.file_part(p_id uuid, p_data jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare f g.files := g.my_file(p_id);
begin
  if f.done_at is null then
    if p_data ? 'upload' then update g.files set upload = coalesce(upload, p_data->>'upload') where id = f.id returning * into f; end if;
    if p_data ? 'n' then
      insert into g.file_parts (file_id, n, etag) values (f.id, (p_data->>'n')::int, p_data->>'etag') on conflict (file_id, n) do update set etag = excluded.etag;
    end if;
  end if;
  return jsonb_build_object('id', f.id, 'store', f.store, 'key', f.key, 'size', f.size, 'upload', f.upload, 'done', f.done_at is not null,
    'parts', (select coalesce(jsonb_agg(jsonb_build_object('partNumber', p.n, 'etag', p.etag) order by p.n), '[]') from g.file_parts p where p.file_id = f.id));
end
$$;
create function g.file_done(p_id uuid) returns jsonb language plpgsql security definer set search_path = '' as $$
declare f g.files := g.my_file(p_id); here boolean := true;
begin
  if f.done_at is null then
    -- On the shelf, it has to be there before anybody is told that it is.
    if f.store = 'shelf' and exists (select 1 from information_schema.tables where table_schema = 'storage' and table_name = 'objects') then
      execute 'select exists (select 1 from storage.objects where bucket_id = $1 and name = $2)' into here using 'files', f.key;
    end if;
    if not here then raise exception 'not_now'; end if;
    update g.files set done_at = clock_timestamp() where id = f.id;
  end if;
  return jsonb_build_object('id', f.id, 'name', f.name, 'size', f.size, 'type', f.type);
end
$$;

-- ---------- a file is opened ----------
create function g.file_open(p_id uuid) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare me g.people := g.me(); f g.files; x text;
begin
  if me.id is null then raise exception 'sign_in'; end if;
  select * into f from g.files where id = p_id; x := g.file_right(me, f);
  if x <> 'yes' then raise exception '%', x; end if;
  return jsonb_build_object('store', f.store, 'key', f.key, 'name', f.name, 'type', f.type, 'size', f.size);
end
$$;
-- For the shelf: may this person put, or read, what is kept under this name?
create function g.may_shelf(p_name text, p_put boolean) returns boolean language plpgsql stable security definer set search_path = '' as $$
declare me g.people := g.me(); f g.files;
begin
  select * into f from g.files where key = p_name and store = 'shelf';
  if f.id is null or me.id is null then return false; end if;
  return case when p_put then f.by_id = me.id and f.done_at is null and not f.gone and g.may_put(me, f.kind, f.on_id) else g.file_right(me, f) = 'yes' end;
end
$$;

-- ---------- the presses that carry files ----------
-- A file named in a press has to be this reel's, and all there. What is written down about it comes from here, never from the press.
create function g.reel_file(p_reel uuid, p_id text, p_kinds text[]) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare f g.files;
begin
  begin select * into f from g.files where id = p_id::uuid; exception when invalid_text_representation then raise exception 'needs_files'; end;
  if f.id is null or f.reel_id is distinct from p_reel or f.done_at is null or f.gone or not f.kind = any (p_kinds) then raise exception 'needs_files'; end if;
  return jsonb_build_object('id', f.id, 'name', f.name, 'size', f.size, 'type', f.type);
end
$$;
create function g.final_content(p_reel uuid, c jsonb) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare fs jsonb := '[]'; x jsonb; link text := trim(coalesce(c->>'link', ''));
begin
  if jsonb_typeof(c) is distinct from 'object' then raise exception 'needs_content'; end if;
  if jsonb_typeof(c->'files') = 'array' then for x in select e from jsonb_array_elements(c->'files') e loop fs := fs || g.reel_file(p_reel, coalesce(x->>'id', x#>>'{}'), array['final']); end loop; end if;
  if link <> '' and link !~ '^https://[^\s]+\.[^\s]+$' then raise exception 'bad_call'; end if;
  if jsonb_array_length(fs) = 0 and link = '' then raise exception 'needs_content'; end if;
  return jsonb_strip_nulls(jsonb_build_object('link', nullif(link, ''), 'files', case when jsonb_array_length(fs) > 0 then fs end, 'caption', nullif(left(trim(coalesce(c->>'caption', '')), 4000), ''),
    'title', nullif(left(trim(coalesce(c->>'title', '')), 200), ''), 'cover', case when c->>'cover' is not null then g.reel_file(p_reel, coalesce(c->'cover'->>'id', c->>'cover'), array['cover']) end));
end
$$;

-- A version somebody watches: {file, seconds, changed}, with a second start of the same video in b, or the pictures of a
-- carousel or a photo set, in their order: {files: [...], changed}.
create function g.cut_content(p_reel uuid, c jsonb) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare fs jsonb := '[]'; x jsonb; one jsonb; b jsonb := '{}'; r_kind text;
begin
  if jsonb_typeof(c->'title') = 'string' then b := jsonb_build_object('title', left(c->>'title', 300)); end if;
  if jsonb_typeof(c->'files') = 'array' then
    select kind into r_kind from g.reels where id = p_reel;
    if r_kind = 'reel' then raise exception 'wrong_kind'; end if;
    if jsonb_array_length(c->'files') not between 1 and 60 then raise exception 'needs_files'; end if;
    for x in select e from jsonb_array_elements(c->'files') e loop
      one := g.reel_file(p_reel, coalesce(x->>'id', x#>>'{}'), array['preview']);
      if one->>'type' not like 'image/%' then raise exception 'wrong_kind'; end if;
      fs := fs || one;
    end loop;
    return jsonb_build_object('files', fs, 'changed', left(coalesce(c->>'changed', ''), 500)) || b;
  end if;
  -- A video from before this storage has another address. It was checked where it went up.
  if c->>'file' like 'files/%' then perform g.reel_file(p_reel, substr(c->>'file', 7), array['preview']);
  elsif coalesce(c->>'file', '') !~ '^(cuts|previews)/' then raise exception 'needs_files'; end if;
  if jsonb_typeof(c->'b') = 'object' then
    if coalesce(c->'b'->>'file', '') not like 'files/%' or c->'b'->>'file' = c->>'file' then raise exception 'needs_files'; end if;
    perform g.reel_file(p_reel, substr(c->'b'->>'file', 7), array['preview']);
    b := b || jsonb_build_object('b', jsonb_build_object('file', c->'b'->>'file', 'seconds', case when jsonb_typeof(c->'b'->'seconds') = 'number' then c->'b'->'seconds' end));
  end if;
  return jsonb_build_object('file', c->>'file', 'seconds', case when jsonb_typeof(c->'seconds') = 'number' then c->'seconds' end, 'changed', left(coalesce(c->>'changed', ''), 500)) || b;
end
$$;
alter table g.tries drop constraint tries_content_check, add constraint tries_content_check check (jsonb_typeof(content) = 'object' and length(content::text) <= 40000);

-- What was handed over can be handed over again: a file was missing, or the wrong one. The client keeps the latest.
insert into g.rules (what, step, stand, who, needs, goes, then_stand, then_maker) values ('deliver', 'ready', 'sent', 'boss', '{files}', 'same', 'sent', 'gecko');

alter function g.press(uuid, text, uuid, text, jsonb) rename to press_post;
create function g.press(p_id uuid, p_what text, p_on uuid, p_seen text default null, p_data jsonb default '{}') returns jsonb
language plpgsql security definer set search_path = '' as $$
declare me g.people := g.me(); d jsonb := coalesce(p_data, '{}'); c jsonb; ours boolean := false; r g.reels; t g.tries; j g.events; nw jsonb;
begin
  c := case when jsonb_typeof(d->'content') = 'object' then d->'content' end;
  if p_what in ('send', 'cut_try', 'deliver') and c is not null and me.side = 'gecko' and not exists (select 1 from g.events x where x.id = p_id) then
    if p_what = 'deliver' then d := d || jsonb_build_object('content', g.final_content(p_on, c));
    elsif c->>'file' like 'files/%' or c ? 'files' or c ? 'b' then c := g.cut_content(p_on, c); d := d || jsonb_build_object('content', c); ours := true; end if;
  end if;
  if p_what is distinct from 'cut_try' or not ours then return g.press_post(p_id, p_what, p_on, p_seen, d); end if;

  -- cut_try, as before, with a file from here.
  if me.id is null then raise exception 'sign_in'; end if;
  if p_id is null or p_on is null then raise exception 'bad_call'; end if;
  if me.side <> 'gecko' or me.gone then raise exception 'not_you'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_id::text, 0));
  select * into j from g.events where id = p_id;
  if found then if j.person_id <> me.id then raise exception 'bad_call'; end if; return j.now; end if;
  select * into r from g.reels where id = p_on for update;
  if r.id is null or r.gone or not g.sees(me, r.brand_id) then raise exception 'not_found'; end if;
  if r.step <> 'edit' or r.stand = 'sent' then raise exception 'not_now'; end if;
  if not g.cuts_it(me, r) then raise exception 'not_you'; end if;
  insert into g.tries (id, reel_id, n, content, by_id) values (p_id, r.id, 1 + coalesce((select max(y.n) from g.tries y where y.reel_id = r.id), 0),
    c, me.id) returning * into t;
  update g.reels set cut_on = coalesce(cut_on, clock_timestamp()), editor_id = coalesce(editor_id, me.id) where id = r.id;
  nw := jsonb_build_object('on', r.id, 'n', t.n);
  insert into g.events (id, person_id, brand_id, month_id, reel_id, what, data, was, now) values (p_id, me.id, r.brand_id, r.month_id, r.id, p_what, d, '{}', nw);
  perform g.ping(r.brand_id, array['gecko']);
  return nw;
end
$$;

revoke all on function g.setting(text, jsonb), g.boss(g.people), g.room(text), g.space(), g.may_put(g.people, text, uuid), g.file_right(g.people, g.files), g.file_start(uuid, text, uuid, text, jsonb), g.my_file(uuid), g.file_part(uuid, jsonb), g.file_done(uuid),
  g.file_open(uuid), g.may_shelf(text, boolean), g.reel_file(uuid, text, text[]), g.final_content(uuid, jsonb), g.cut_content(uuid, jsonb), g.press(uuid, text, uuid, text, jsonb), g.press_post(uuid, text, uuid, text, jsonb) from public, authenticated, anon;
grant execute on function g.press(uuid, text, uuid, text, jsonb) to authenticated;

create function public.next_file_start(p_id uuid, p_kind text, p_on uuid, p_store text, p_data jsonb) returns jsonb language sql security definer set search_path = '' as $$ select g.file_start(p_id, p_kind, p_on, p_store, p_data) $$;
create function public.next_file_part(p_id uuid, p_data jsonb) returns jsonb language sql security definer set search_path = '' as $$ select g.file_part(p_id, p_data) $$;
create function public.next_file_done(p_id uuid) returns jsonb language sql security definer set search_path = '' as $$ select g.file_done(p_id) $$;
create function public.next_file_open(p_id uuid) returns jsonb language sql stable security definer set search_path = '' as $$ select g.file_open(p_id) $$;
create function public.next_may_shelf(p_name text, p_put boolean) returns boolean language sql stable security definer set search_path = '' as $$ select g.may_shelf(p_name, p_put) $$;
create function public.next_space() returns jsonb language sql stable security definer set search_path = '' as $$ select g.space() $$;
revoke all on function public.next_file_start(uuid, text, uuid, text, jsonb), public.next_file_part(uuid, jsonb), public.next_file_done(uuid), public.next_file_open(uuid), public.next_may_shelf(text, boolean), public.next_space() from public, anon, authenticated;
grant execute on function public.next_file_start(uuid, text, uuid, text, jsonb), public.next_file_part(uuid, jsonb), public.next_file_done(uuid), public.next_file_open(uuid), public.next_may_shelf(text, boolean), public.next_space() to authenticated;

-- The shelf for the time before R2. Private: an address is asked for each time, and stops after an hour.
do $do$
begin
  if exists (select 1 from information_schema.tables where table_schema = 'storage' and table_name = 'buckets') then
    insert into storage.buckets (id, name, public, file_size_limit) values ('files', 'files', false, 52428800) on conflict (id) do nothing;
    execute $p$create policy next_files_insert on storage.objects for insert to authenticated with check (bucket_id = 'files' and public.next_may_shelf(name, true))$p$;
    execute $p$create policy next_files_read on storage.objects for select to authenticated using (bucket_id = 'files' and public.next_may_shelf(name, false))$p$;
  end if;
end
$do$;

-- ==== 202612290013_next_review.sql ====
-- The new Gecko app, post-production made whole.
--
-- 1. already: a reel that is filmed goes to the edit, wherever its script stands. Nobody has to have said yes to its words.
-- 2. A client sees a reel once a video of it was given, even if its words never were. Its name is the one it was given with.
-- 3. Every version can be read, not only the last: two of them stand side by side.
-- 4. Two starts (A and B) of one video, and the pictures of a carousel or a photo set: part of a version since the files came.
--    A note stands on a file by that file's id, kept where a line's id would be.

create or replace function g.reels_for(me g.people, p_month uuid) returns jsonb language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'kind', r.kind, 'since', r.since, 'step', r.step, 'stand', r.stand, 'turn', g.turn(r), 'scope', r.scope,
      'title', coalesce(case when me.side = g.pen(r) then (select l.text from g.lines l where l.reel_id = r.id and l.kind = 'title') else coalesce(x.title, y.title) end, ''))
    order by r.pos, r.id), '[]')
  from g.reels r
  left join lateral (select (select e->>'text' from jsonb_array_elements(v.content) e where e->>'kind' = 'title' limit 1) title
    from g.versions v where v.reel_id = r.id and v.what = 'words' and v.given order by v.v desc limit 1) x on true
  left join lateral (select coalesce(v.content->>'title', '') title from g.versions v where v.reel_id = r.id and v.what = 'cut' and v.given order by v.v desc limit 1) y on true
  where r.month_id = p_month and not r.gone and (me.side = 'gecko' or x.title is not null or y.title is not null or g.pen(r) = me.side)
$$;

create or replace function g.cut_for(me g.people, r g.reels) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare cuts jsonb; f g.versions; final jsonb;
begin
  select coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object('b', v.content->'b', 'files', v.content->'files')) || jsonb_build_object('v', v.v, 'at', v.at, 'given', v.given, 'file', v.content->>'file',
      'seconds', v.content->'seconds', 'changed', coalesce(v.content->>'changed', '')) order by v.v desc), '[]') into cuts
    from g.versions v where v.reel_id = r.id and v.what = 'cut' and (me.side = 'gecko' or v.given);
  if r.step in ('ready', 'live') then
    select * into f from g.versions v where v.reel_id = r.id and v.what = 'final' and v.given order by v.v desc limit 1;
    if f.v is not null then
      -- Before the balance, a client knows the files are there, and not where.
      final := case when me.side = 'gecko' or g.gate_open(r.month_id, 'files') then f.content else '{"locked": true}'::jsonb end;
    end if;
  end if;
  return jsonb_build_object('cut', cuts->0, 'cuts', cuts, 'final', final,
    'notes', (select coalesce(jsonb_agg(jsonb_build_object('id', i.id, 'v', i.v, 'spot', i.spot, 'on', i.line_id, 'text', i.text, 'state', i.state, 'who', p.name, 'mine', p.id = me.id, 'at', i.at) order by i.v desc, i.line_id nulls first, i.spot nulls first, i.at, i.id), '[]')
      from g.items i join g.people p on p.id = i.by_id where i.reel_id = r.id and i.what = 'cut' and i.state <> 'withdrawn'));
end
$$;

alter function g.press(uuid, text, uuid, text, jsonb) rename to press_files;
create function g.press(p_id uuid, p_what text, p_on uuid, p_seen text default null, p_data jsonb default '{}') returns jsonb
language plpgsql security definer set search_path = '' as $$
declare me g.people := g.me(); d jsonb := coalesce(p_data, '{}'); r g.reels; j g.events; was jsonb; nw jsonb;
begin
  if p_what is distinct from 'already' then
    -- The last thing that happened to a video may be a plan or a try. That isn't a step to take back.
    if p_what = 'undo' and (select x.was ? 'step' from g.events x where x.reel_id = p_on and not x.undone order by x.n desc limit 1) is false then raise exception 'nothing_to_undo'; end if;
    -- A video whose words were never given goes to the client with its name, as it is today.
    if p_what = 'send' and jsonb_typeof(d->'content') = 'object' and me.side = 'gecko' and exists (select 1 from g.reels x where x.id = p_on and x.step = 'edit' and g.sees(me, x.brand_id))
      and not exists (select 1 from g.versions v where v.reel_id = p_on and v.what = 'words' and v.given) then
      d := d || jsonb_build_object('content', d->'content' || jsonb_build_object('title', coalesce((select l.text from g.lines l where l.reel_id = p_on and l.kind = 'title'), '')));
    end if;
    return g.press_files(p_id, p_what, p_on, p_seen, d);
  end if;
  if me.id is null then raise exception 'sign_in'; end if;
  if p_id is null or p_on is null or jsonb_typeof(d) <> 'object' then raise exception 'bad_call'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_id::text, 0));
  select * into j from g.events where id = p_id;
  if found then if j.person_id <> me.id then raise exception 'bad_call'; end if; return j.now; end if;
  select * into r from g.reels where id = p_on for update;
  if r.id is null or not g.sees(me, r.brand_id) then raise exception 'not_found'; end if;
  if not g.boss(me) then raise exception 'not_you'; end if;
  if r.gone or r.step not in ('idea', 'script', 'shoot') then raise exception 'not_now'; end if;
  was := g.core(r);
  -- The yes its words had, if they had one, stays with it. What they were still reading stays theirs to read.
  update g.reels set step = 'edit', stand = 'making', maker = 'gecko', on_table = null, scope = null, if_done = false, with_id = editor_id, since = clock_timestamp() where id = r.id returning * into r;
  nw := g.core(r);
  insert into g.events (id, person_id, brand_id, month_id, reel_id, what, data, was, now) values (p_id, me.id, r.brand_id, r.month_id, r.id, p_what, d, was, nw);
  return nw;
end
$$;

revoke all on function g.reels_for(g.people, uuid), g.cut_for(g.people, g.reels), g.press(uuid, text, uuid, text, jsonb), g.press_files(uuid, text, uuid, text, jsonb) from public, authenticated, anon;
grant execute on function g.press(uuid, text, uuid, text, jsonb) to authenticated;

-- ==== 202612290014_next_days.sql ====
-- The new Gecko app, shoots: one day, several brands and their reels, from the plan to the wrap.
--
-- 1. The shot list is not kept anywhere: it is read off the scripts. What is kept is what somebody did with it: the order they
--    want, "Got it", "Again", a note for the edit. A shot is a line of a script, a reel without lines, or a shot added to the day.
-- 2. A phone without signal sends its presses later, in their order, each with the hour it was made. Two phones on the same
--    shot: the later press counts. Nothing pressed on set is refused because the plan changed meanwhile.
-- 3. The date a client reads stays where it was (g.shoots, on their month). Planning a day tells nobody anything.
-- 4. The crew opens one day by its link, until two days after it, without phones (but the ones to call) and without money.
-- The press learns day, day_reels, day_thing, day_drop, day_link, day_state, shot and shot_note.

create table g.days (
  id uuid primary key, title text not null default '' check (length(title) <= 120), day date not null, at time, until time,
  place text not null default '' check (length(place) <= 200), address text not null default '' check (length(address) <= 400),
  map text not null default '' check (length(map) <= 1000 and (map = '' or map ~ '^https://[^\s"<>]+$')), note text not null default '' check (length(note) <= 4000),
  sort text not null default 'script' check (sort in ('script', 'place', 'own')), own jsonb not null default '[]' check (jsonb_typeof(own) = 'array' and length(own::text) <= 40000),
  split text not null default 'even' check (split in ('even', 'reels')), state text not null default 'plan' check (state in ('plan', 'on', 'wrapped')), began timestamptz, wrapped timestamptz,
  code text unique check (code ~ '^[a-z0-9]{20,40}$'), by_id uuid not null references g.people(id), made_at timestamptz not null default clock_timestamp(), gone boolean not null default false
);
create index on g.days (day) where not gone;
create table g.day_reels (day_id uuid not null references g.days(id), reel_id uuid not null references g.reels(id), pos int not null, gone boolean not null default false, primary key (day_id, reel_id));
create index on g.day_reels (reel_id);
create table g.day_things (
  id uuid primary key, day_id uuid not null references g.days(id), kind text not null check (kind in ('who', 'slot', 'gear', 'bring', 'shot', 'cost')), brand_id uuid references g.brands(id),
  data jsonb not null, pos double precision not null default 0, gone boolean not null default false, made_at timestamptz not null default clock_timestamp()
);
create index on g.day_things (day_id);
create table g.day_shots (day_id uuid not null references g.days(id), shot_id uuid not null, reel_id uuid references g.reels(id), state text not null default '' check (state in ('', 'got', 'again')), takes int not null default 0,
  at timestamptz not null, by_id uuid not null references g.people(id), primary key (day_id, shot_id));
create table g.day_notes (id uuid primary key, day_id uuid not null references g.days(id), shot_id uuid not null, reel_id uuid references g.reels(id), text text not null check (length(trim(text)) between 1 and 2000),
  at timestamptz not null, by_id uuid not null references g.people(id), gone boolean not null default false);
create index on g.day_notes (day_id); create index on g.day_notes (reel_id) where not gone;
create table g.day_log (id uuid primary key, n bigint generated always as identity, at timestamptz not null default clock_timestamp(), day_id uuid not null references g.days(id), person_id uuid not null references g.people(id),
  what text not null, target text not null, was jsonb, now jsonb, undone boolean not null default false);
create index on g.day_log (day_id, target, n);
do $do$ declare t text; begin
  foreach t in array array['days', 'day_reels', 'day_things', 'day_shots', 'day_notes', 'day_log'] loop
    execute format('alter table g.%I enable row level security', t); execute format('revoke all on table g.%I from public, authenticated, anon', t);
  end loop;
end $do$;

-- ---------- reading ----------
create function g.day_brands(p_day uuid) returns uuid[] language sql stable security definer set search_path = '' as $$
  select coalesce(array_agg(b order by first), '{}') from (select r.brand_id b, min(x.pos) first from g.day_reels x join g.reels r on r.id = x.reel_id where x.day_id = p_day and not x.gone and not r.gone group by 1) z
$$;
create function g.day_row(d g.days) returns jsonb language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('id', d.id, 'title', d.title, 'day', d.day, 'at', to_char(d.at, 'HH24:MI'), 'until', to_char(d.until, 'HH24:MI'), 'place', d.place, 'state', d.state, 'brands', to_jsonb(g.day_brands(d.id)),
    'reels', (select count(*) from g.day_reels x join g.reels r on r.id = x.reel_id where x.day_id = d.id and not x.gone and not r.gone))
$$;
-- The reels of a day with the lines a shot list is made of. Notes on a script stay in the office.
create function g.day_script(p_day uuid, p_crew boolean) returns jsonb language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'brand', r.brand_id, 'kind', r.kind,
      'title', coalesce((select l.text from g.lines l where l.reel_id = r.id and l.kind = 'title' limit 1), ''),
      'lines', (select coalesce(jsonb_agg(jsonb_build_object('id', l.id, 'kind', l.kind, 'text', l.text, 'pos', l.pos, 'rev', l.rev, 'about', case when p_crew then l.about - 'alts' - 'aloud' else l.about end) order by l.pos, l.id), '[]')
        from g.lines l where l.reel_id = r.id and not l.gone and l.kind not in ('note', 'caption')))
      || case when p_crew then '{}'::jsonb else jsonb_build_object('month', r.month_id, 'step', r.step, 'stand', r.stand, 'since', r.since, 'turn', g.turn(r), 'scope', r.scope, 'code', r.code) end order by x.pos, r.id), '[]')
  from g.day_reels x join g.reels r on r.id = x.reel_id join g.months m on m.id = r.month_id where x.day_id = p_day and not x.gone and not r.gone and not m.gone
$$;
create function g.day(p_day uuid) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare me g.people := g.me(); d g.days;
begin
  if me.id is null then raise exception 'sign_in'; end if;
  if not g.boss(me) then raise exception 'not_you'; end if;
  select * into d from g.days where id = p_day and not gone;
  if d.id is null then raise exception 'not_found'; end if;
  return g.day_row(d) || jsonb_build_object('today', g.today(), 'address', d.address, 'map', d.map, 'note', d.note, 'sort', d.sort, 'own', d.own, 'split', d.split, 'began', d.began, 'wrapped', d.wrapped, 'code', d.code,
    'script', g.day_script(d.id, false),
    'things', (select coalesce(jsonb_agg(t.data || jsonb_build_object('id', t.id, 'kind', t.kind, 'brand', t.brand_id, 'pos', t.pos) order by t.pos, t.made_at, t.id), '[]') from g.day_things t where t.day_id = d.id and not t.gone),
    'marks', (select coalesce(jsonb_agg(jsonb_build_object('shot', s.shot_id, 'state', s.state, 'takes', s.takes, 'at', s.at, 'who', p.name) order by s.at, s.shot_id), '[]') from g.day_shots s join g.people p on p.id = s.by_id where s.day_id = d.id),
    'notes', (select coalesce(jsonb_agg(jsonb_build_object('id', n.id, 'shot', n.shot_id, 'text', n.text, 'at', n.at, 'who', p.name) order by n.at, n.id), '[]') from g.day_notes n join g.people p on p.id = n.by_id where n.day_id = d.id and not n.gone),
    -- How long the last five wrapped days really took, for the next guess.
    'past', (select jsonb_build_object('days', count(*), 'shots', coalesce(sum(z.shots), 0), 'minutes', coalesce(round(sum(z.minutes)), 0)) from (
      select extract(epoch from y.wrapped - y.began) / 60 minutes, (select count(*) from g.day_shots s where s.day_id = y.id and s.state = 'got') shots
      from g.days y where y.state = 'wrapped' and not y.gone and y.id <> d.id and y.wrapped - y.began between interval '1 hour' and interval '18 hours' order by y.day desc limit 5) z where z.shots > 0),
    -- What each client reads about their shoot today, and whether their deposit is in.
    'told', (select coalesce(jsonb_agg(jsonb_build_object('month', m.id, 'brand', m.brand_id, 'name', m.name, 'shoot', g.shoot_of(m.id), 'open', g.gate_open(m.id, 'shoot')) order by m.at), '[]')
      from g.months m where not m.gone and m.id in (select r.month_id from g.day_reels x join g.reels r on r.id = x.reel_id where x.day_id = d.id and not x.gone and not r.gone)));
end
$$;
create function g.crew_day(p_code text) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare d g.days;
begin
  if p_code is null or p_code !~ '^[a-z0-9]{20,40}$' then return null; end if;
  select * into d from g.days where code = p_code and not gone and day >= g.today() - 2;
  if d.id is null then return null; end if;
  return (g.day_row(d) - 'id' - 'brands' - 'reels') || jsonb_build_object('today', g.today(), 'address', d.address, 'map', d.map, 'note', d.note, 'sort', d.sort, 'own', d.own, 'script', g.day_script(d.id, true),
    'brands', (select coalesce(jsonb_agg(jsonb_build_object('id', b.id, 'name', b.name) order by lower(b.name)), '[]') from g.brands b where b.id = any(g.day_brands(d.id)) or b.id in (select t.brand_id from g.day_things t where t.day_id = d.id and not t.gone and t.kind <> 'cost')),
    'things', (select coalesce(jsonb_agg((case when t.kind = 'who' and (t.data->>'show')::boolean is not true then t.data - 'phone' else t.data end) - 'book' || jsonb_build_object('id', t.id, 'kind', t.kind, 'brand', t.brand_id, 'pos', t.pos) order by t.pos, t.made_at, t.id), '[]')
      from g.day_things t where t.day_id = d.id and not t.gone and t.kind <> 'cost'),
    'marks', (select coalesce(jsonb_agg(jsonb_build_object('shot', s.shot_id, 'state', s.state, 'takes', s.takes, 'at', s.at) order by s.at, s.shot_id), '[]') from g.day_shots s where s.day_id = d.id));
end
$$;

alter function g.home() rename to home_today;
create function g.home() returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare x jsonb := g.home_today();
begin
  if not g.boss(g.me()) then return x; end if;
  return x || jsonb_build_object('days', (select coalesce(jsonb_agg(g.day_row(d) order by d.day desc, d.at desc nulls last, d.id), '[]') from (select * from g.days where not gone order by day desc limit 80) d));
end
$$;
-- A day with its own page stands on the calendar once. The date a client was given is behind it, when it is the same one.
alter function g.calendar(date, date) rename to calendar_cuts;
create function g.calendar(p_from date, p_to date) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare x jsonb := g.calendar_cuts(p_from, p_to);
begin
  if not g.boss(g.me()) then return x; end if;
  return x || jsonb_build_object(
    'days', (select coalesce(jsonb_agg(g.day_row(d) order by d.day, d.at nulls first, d.id), '[]') from g.days d where not d.gone and d.day between p_from and p_to),
    'shoots', (select coalesce(jsonb_agg(s order by o), '[]') from jsonb_array_elements(x->'shoots') with ordinality y(s, o)
      where not exists (select 1 from g.days d join g.day_reels z on z.day_id = d.id and not z.gone join g.reels r on r.id = z.reel_id where not d.gone and not r.gone and d.day = (s->>'day')::date and r.month_id = (s->>'month')::uuid)));
end
$$;
-- What was said on set about a reel, for whoever cuts it.
alter function g.cut_for(g.people, g.reels) rename to cut_versions;
create function g.cut_for(me g.people, r g.reels) returns jsonb language sql stable security definer set search_path = '' as $$
  select g.cut_versions(me, r) || case when me.side = 'gecko' then jsonb_build_object('set', (select coalesce(jsonb_agg(jsonb_build_object('id', n.id, 'text', n.text, 'who', p.name, 'at', n.at, 'about', coalesce((select l.text from g.lines l where l.id = n.shot_id), '')) order by n.at, n.id), '[]')
    from g.day_notes n join g.people p on p.id = n.by_id where n.reel_id = r.id and not n.gone)) else '{}'::jsonb end
$$;

-- ---------- changing ----------
-- What may stand in a thing of a day, and nothing else.
create function g.day_thing(p_kind text, d jsonb) returns jsonb language plpgsql stable set search_path = '' as $$
declare x jsonb; k text;
  say text := trim(coalesce(d->>'text', ''));
begin
  foreach k in array array['name', 'role', 'phone', 'text', 'where', 'label'] loop if length(coalesce(d->>k, '')) > 500 then raise exception 'bad_call'; end if; end loop;
  if p_kind = 'who' then
    if trim(coalesce(d->>'name', '')) = '' then raise exception 'needs_words'; end if;
    x := jsonb_build_object('name', trim(d->>'name'), 'role', trim(coalesce(d->>'role', '')), 'phone', trim(coalesce(d->>'phone', '')), 'at', to_char(nullif(d->>'at', '')::time, 'HH24:MI'), 'show', coalesce((d->>'show')::boolean, false))
      -- Who it is in the studio's own book, so that day is a busy one there.
      || jsonb_strip_nulls(jsonb_build_object('book', nullif(d->>'book', '')::uuid));
  elsif p_kind = 'slot' then
    x := jsonb_build_object('at', to_char((d->>'at')::time, 'HH24:MI'), 'text', say);
    if x->>'at' is null then raise exception 'bad_call'; end if;
  elsif p_kind = 'cost' then
    if trim(coalesce(d->>'label', '')) = '' then raise exception 'needs_words'; end if;
    x := jsonb_build_object('label', trim(d->>'label'), 'amount', round((d->>'amount')::numeric, 3));
    if coalesce((x->>'amount')::numeric, -1) not between 0 and 1000000 then raise exception 'bad_call'; end if;
  else
    if say = '' then raise exception 'needs_words'; end if;
    x := jsonb_build_object('text', say);
    if p_kind = 'shot' then
      if coalesce(d->>'what', '') not in ('broll', 'photo') then raise exception 'bad_call'; end if;
      x := x || jsonb_strip_nulls(jsonb_build_object('what', d->>'what', 'where', nullif(trim(coalesce(d->>'where', '')), ''), 'light', left(nullif(d->>'light', ''), 40), 'lens', (d->>'lens')::int, 'nice', case when (d->>'nice')::boolean then true end));
    else x := x || jsonb_build_object('ok', coalesce((d->>'ok')::boolean, false)); end if;
  end if;
  return x;
end
$$;

alter function g.press(uuid, text, uuid, text, jsonb) rename to press_review;
create function g.press(p_id uuid, p_what text, p_on uuid, p_seen text default null, p_data jsonb default '{}') returns jsonb
language plpgsql security definer set search_path = '' as $$
declare me g.people := g.me(); d jsonb := coalesce(p_data, '{}'); e g.day_log; old g.day_log; x g.days; t g.day_things; s g.day_shots; m g.day_notes; r g.reels; j g.events;
  was jsonb; nw jsonb; goal text; shot uuid; reel uuid; made timestamptz; list jsonb := '[]'; b uuid; i int; brands uuid[];
begin
  if p_what = 'undo' then select * into old from g.day_log where id = p_on; end if;
  if p_what is null or (p_what not in ('day', 'day_reels', 'day_thing', 'day_drop', 'day_link', 'day_state', 'shot', 'shot_note') and old.id is null) then return g.press_review(p_id, p_what, p_on, p_seen, p_data); end if;
  if me.id is null then raise exception 'sign_in'; end if;
  if p_id is null or p_on is null or jsonb_typeof(d) <> 'object' then raise exception 'bad_call'; end if;
  if not g.boss(me) then raise exception 'not_you'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_id::text, 0));
  select * into e from g.day_log where id = p_id;
  if found then if e.person_id <> me.id then raise exception 'bad_call'; end if; return e.now; end if;
  if exists (select 1 from g.events y where y.id = p_id) or exists (select 1 from g.date_log y where y.id = p_id) then raise exception 'bad_call'; end if;
  -- One at a time on the same day.
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(coalesce(old.day_id, p_on)::text, 1));
  select * into x from g.days where id = coalesce(old.day_id, p_on) for update;
  if old.id is null and ((x.id is null and p_what <> 'day') or x.gone) then raise exception 'not_found'; end if;
  brands := g.day_brands(x.id);

  begin
    made := least(coalesce((d->>'at_time')::timestamptz, clock_timestamp()), clock_timestamp());
    if p_what = 'day' then
      goal := 'day'; if x.id is not null then was := to_jsonb(x); end if;
      if d->>'day' !~ '^\d{4}-\d\d-\d\d$' then raise exception 'bad_call'; end if;  -- a date can also read "tomorrow", and ours are days
      if x.id is null then insert into g.days (id, day, by_id) values (p_on, (d->>'day')::date, me.id) returning * into x; end if;
      update g.days y set title = case when d ? 'title' then trim(coalesce(d->>'title', '')) else y.title end, day = coalesce((d->>'day')::date, y.day),
        at = case when d ? 'at' then nullif(d->>'at', '')::time else y.at end, until = case when d ? 'until' then nullif(d->>'until', '')::time else y.until end,
        place = case when d ? 'place' then trim(coalesce(d->>'place', '')) else y.place end, address = case when d ? 'address' then trim(coalesce(d->>'address', '')) else y.address end,
        map = case when d ? 'map' then trim(coalesce(d->>'map', '')) else y.map end, note = case when d ? 'note' then trim(coalesce(d->>'note', '')) else y.note end,
        sort = coalesce(d->>'sort', y.sort), own = coalesce(d->'own', y.own), split = coalesce(d->>'split', y.split) where y.id = x.id returning * into x;
      nw := g.day_row(x);
    elsif p_what = 'day_reels' then
      goal := 'reels';
      if jsonb_typeof(d->'reels') is distinct from 'array' or jsonb_array_length(d->'reels') > 100 then raise exception 'bad_call'; end if;
      select coalesce(jsonb_agg(z.reel_id order by z.pos), '[]') into was from g.day_reels z where z.day_id = x.id and not z.gone;
      if exists (select 1 from jsonb_array_elements_text(d->'reels') y(id) where not exists (select 1 from g.reels q where q.id = y.id::uuid and not q.gone and q.kind <> 'carousel' and g.sees(me, q.brand_id))) then raise exception 'not_found'; end if;
      perform g.put_day_reels(x.id, d->'reels'); nw := jsonb_build_object('reels', d->'reels');
    elsif p_what = 'day_thing' then
      select * into t from g.day_things where id = (d->>'id')::uuid;
      goal := 'thing ' || coalesce(d->>'id', ''); if t.id is not null then was := to_jsonb(t); end if;
      if d->>'id' is null or (t.id is not null and (t.day_id <> x.id or t.kind is distinct from d->>'kind')) then raise exception 'bad_call'; end if;
      b := nullif(d->>'brand', '')::uuid;
      if b is not null and not exists (select 1 from g.brands y where y.id = b and not y.gone and g.sees(me, y.id)) then raise exception 'not_found'; end if;
      if (d->>'gone')::boolean then
        if t.id is null then raise exception 'not_found'; end if;
        update g.day_things set gone = true where id = t.id returning * into t;
      else
        insert into g.day_things as y (id, day_id, kind, brand_id, data, pos) values ((d->>'id')::uuid, x.id, d->>'kind', b, g.day_thing(d->>'kind', d), coalesce((d->>'pos')::double precision, 0))
          on conflict (id) do update set brand_id = excluded.brand_id, data = excluded.data, pos = case when d ? 'pos' then excluded.pos else y.pos end, gone = false returning * into t;
      end if;
      nw := jsonb_build_object('thing', t.id);
    elsif p_what = 'day_drop' then
      goal := 'day'; was := to_jsonb(x); update g.days set gone = true where id = x.id returning * into x; nw := jsonb_build_object('dropped', x.id);
    elsif p_what = 'day_link' then
      goal := 'link'; was := jsonb_build_object('code', x.code);
      begin update g.days set code = nullif(d->>'code', '') where id = x.id returning * into x; exception when unique_violation then raise exception 'bad_call'; end;
      nw := jsonb_build_object('code', x.code);
    elsif p_what = 'day_state' then
      goal := 'state';
      if d->>'state' = 'on' then
        was := jsonb_build_object('state', x.state, 'began', x.began, 'wrapped', x.wrapped);
        update g.days set state = 'on', began = coalesce(x.began, made), wrapped = null where id = x.id;
      elsif d->>'state' = 'wrapped' then
        -- What was filmed goes to the edit with the wrap. A reel that is there already, or is gone, is left as it is.
        for r in select q.* from g.reels q where q.id in (select y::uuid from jsonb_array_elements_text(coalesce(d->'filmed', '[]')) y) and not q.gone and q.step in ('idea', 'script', 'shoot') and q.kind <> 'carousel' and g.sees(me, q.brand_id) order by q.id for update loop
          insert into g.events (id, person_id, brand_id, month_id, reel_id, what, data, was, now) values (gen_random_uuid(), me.id, r.brand_id, r.month_id, r.id, case when r.step = 'shoot' then 'filmed' else 'already' end, jsonb_build_object('day', x.id), g.core(r),
            g.film(r.id)) returning * into j;
          list := list || jsonb_build_object('reel', r.id, 'n', j.n);
        end loop;
        was := jsonb_build_object('state', x.state, 'began', x.began, 'wrapped', x.wrapped, 'filmed', list);
        update g.days set state = 'wrapped', began = coalesce(x.began, made), wrapped = made where id = x.id;
      else raise exception 'bad_call'; end if;
      nw := jsonb_build_object('state', d->>'state');
    elsif p_what in ('shot', 'shot_note') then
      shot := (d->>'shot')::uuid;
      -- A line that was taken out, or a reel that moved to another day: it was filmed all the same.
      select coalesce((select l.reel_id from g.lines l where l.id = shot), (select q.id from g.reels q where q.id = shot)) into reel;
      if shot is null or (reel is null and not exists (select 1 from g.day_things y where y.id = shot and y.day_id = x.id and y.kind = 'shot')) then raise exception 'not_found'; end if;
      if reel is not null and not exists (select 1 from g.reels q where q.id = reel and g.sees(me, q.brand_id)) then raise exception 'not_found'; end if;
      if p_what = 'shot' then
        goal := 'shot ' || shot; select * into s from g.day_shots where day_id = x.id and shot_id = shot;
        if s.day_id is not null then was := to_jsonb(s); end if;
        if coalesce(d->>'state', '?') not in ('', 'got', 'again') then raise exception 'bad_call'; end if;
        if s.at is null or s.at <= made then
          insert into g.day_shots as y (day_id, shot_id, reel_id, state, takes, at, by_id) values (x.id, shot, reel, d->>'state', case when d->>'state' = '' then 0 else 1 end, made, me.id)
            on conflict (day_id, shot_id) do update set state = excluded.state, takes = y.takes + excluded.takes, at = excluded.at, by_id = excluded.by_id returning * into s;
        elsif d->>'state' <> '' then update g.day_shots y set takes = y.takes + 1 where y.day_id = x.id and y.shot_id = shot returning * into s; end if;
        nw := jsonb_build_object('shot', shot, 'state', s.state, 'takes', s.takes);
        if x.state = 'plan' and s.state <> '' then update g.days set state = 'on', began = coalesce(began, made) where id = x.id; end if;
      else
        goal := 'note ' || p_id;
        if trim(coalesce(d->>'text', '')) = '' then raise exception 'needs_words'; end if;
        insert into g.day_notes (id, day_id, shot_id, reel_id, text, at, by_id) values (p_id, x.id, shot, reel, trim(d->>'text'), made, me.id); nw := jsonb_build_object('note', p_id);
      end if;
    else  -- undo: your own, within ten minutes, if nobody touched the same thing since
      if old.person_id <> me.id or old.undone or old.what = 'undo' or old.at < clock_timestamp() - interval '10 minutes' or exists (select 1 from g.day_log y where y.day_id = old.day_id and y.target = old.target and y.n > old.n and not y.undone and y.what <> 'undo') then raise exception 'nothing_to_undo'; end if;
      goal := old.target;
      if old.what in ('day', 'day_drop') then
        if old.was is null then update g.days set gone = true where id = x.id;
        else update g.days y set (title, day, at, until, place, address, map, note, sort, own, split, gone) = (select z.title, z.day, z.at, z.until, z.place, z.address, z.map, z.note, z.sort, z.own, z.split, z.gone from jsonb_populate_record(null::g.days, old.was) z) where y.id = x.id; end if;
      elsif old.what = 'day_reels' then perform g.put_day_reels(x.id, old.was);
      elsif old.what = 'day_thing' then
        if old.was is null then update g.day_things set gone = true where id = (old.now->>'thing')::uuid;
        else update g.day_things y set (brand_id, data, pos, gone) = (select z.brand_id, z.data, z.pos, z.gone from jsonb_populate_record(null::g.day_things, old.was) z) where y.id = (old.now->>'thing')::uuid; end if;
      elsif old.what = 'day_link' then update g.days set code = old.was->>'code' where id = x.id;
      elsif old.what = 'day_state' then
        for j in select y.* from jsonb_array_elements(coalesce(old.was->'filmed', '[]')) f join g.events y on y.n = (f->>'n')::bigint loop
          if exists (select 1 from g.events y where y.reel_id = j.reel_id and y.n > j.n and not y.undone) then continue; end if;  -- somebody went on with that one
          update g.events set undone = true where id = j.id;
          update g.reels set step = j.was->>'step', stand = j.was->>'stand', maker = j.was->>'maker', on_table = (j.was->>'table')::int, scope = j.was->>'scope', if_done = (j.was->>'if_done')::boolean, ok = j.was->'ok',
            rounds_used = (j.was->>'rounds')::int, with_id = (j.was->>'with')::uuid, since = clock_timestamp() where id = j.reel_id;
          perform g.ping(j.brand_id, array['gecko', 'client']);
        end loop;
        update g.days set state = old.was->>'state', began = (old.was->>'began')::timestamptz, wrapped = (old.was->>'wrapped')::timestamptz where id = x.id;
      elsif old.what = 'shot' then
        shot := (old.now->>'shot')::uuid;
        if old.was is null then update g.day_shots set state = '', takes = 0 where day_id = x.id and shot_id = shot;
        else update g.day_shots y set (state, takes, at, by_id) = (select z.state, z.takes, z.at, z.by_id from jsonb_populate_record(null::g.day_shots, old.was) z) where y.day_id = x.id and y.shot_id = shot; end if;
      elsif old.what = 'shot_note' then update g.day_notes set gone = true where id = old.id;
      end if;
      update g.day_log set undone = true where id = old.id; nw := jsonb_build_object('undone', old.id);
    end if;
  exception when check_violation or not_null_violation or invalid_text_representation or invalid_datetime_format or datetime_field_overflow or numeric_value_out_of_range then raise exception 'bad_call'; end;

  insert into g.day_log (id, day_id, person_id, what, target, was, now) values (p_id, x.id, me.id, p_what, goal, was, nw);
  for b in select distinct y from unnest(brands || g.day_brands(x.id)) y loop perform g.ping(b, array['gecko']); end loop;
  perform g.ping_leads();
  return nw;
end
$$;
create function g.put_day_reels(p_day uuid, p_reels jsonb) returns void language plpgsql security definer set search_path = '' as $$
begin
  update g.day_reels set gone = true where day_id = p_day;
  insert into g.day_reels as y (day_id, reel_id, pos) select p_day, z.id::uuid, min(z.o)::int from jsonb_array_elements_text(p_reels) with ordinality z(id, o) group by 2 on conflict (day_id, reel_id) do update set pos = excluded.pos, gone = false;
end
$$;
-- A reel is in the can: the same place "It's already filmed" puts it.
create function g.film(p_reel uuid) returns jsonb language plpgsql security definer set search_path = '' as $$
declare r g.reels;
begin
  update g.reels set step = 'edit', stand = 'making', maker = 'gecko', on_table = null, scope = null, if_done = false, with_id = editor_id, since = clock_timestamp() where id = p_reel returning * into r;
  return g.core(r);
end
$$;

revoke all on function g.day_brands(uuid), g.day_row(g.days), g.day_script(uuid, boolean), g.day(uuid), g.crew_day(text), g.home(), g.home_today(), g.calendar(date, date), g.calendar_cuts(date, date), g.cut_for(g.people, g.reels), g.cut_versions(g.people, g.reels),
  g.day_thing(text, jsonb), g.press(uuid, text, uuid, text, jsonb), g.press_review(uuid, text, uuid, text, jsonb), g.put_day_reels(uuid, jsonb), g.film(uuid) from public, authenticated, anon;
grant execute on function g.press(uuid, text, uuid, text, jsonb), g.home() to authenticated;
create function public.next_day(p_day uuid) returns jsonb language sql stable security definer set search_path = '' as $$ select g.day(p_day) $$;
create function public.crew_day(p_code text) returns jsonb language sql stable security definer set search_path = '' as $$ select g.crew_day(p_code) $$;
revoke all on function public.next_day(uuid), public.crew_day(text) from public, anon, authenticated;
grant execute on function public.next_day(uuid) to authenticated;
grant execute on function public.crew_day(text) to anon, authenticated;

-- ==== 202612290015_next_book.sql ====
-- The new Gecko app, what the studio keeps: people, places and gear first; money, papers with a number, tasks and results after.
--
-- 1. One table for all of it, because all of it behaves the same way: somebody at Gecko writes it down, changes a field, sets it
--    aside, brings it back. What may stand in each kind is a list of fields (g.thing_spec), and nothing else gets in.
-- 2. A press carries only the fields it changes, so two people on the same page don't write over each other. It can be taken
--    back within ten minutes, field by field, and sent twice it counts once.
-- 3. A client reads none of this. What they are asked about a person or a place is a question of its own (kind 'ask'): they see
--    the photo, the name and Gecko's words, never the price, the phone or the notes.
-- The press learns item, item_drop, item_back and ask_answer.

create table g.things (
  id uuid primary key, kind text not null, brand_id uuid references g.brands(id), month_id uuid references g.months(id), reel_id uuid references g.reels(id),
  day date, data jsonb not null default '{}' check (jsonb_typeof(data) = 'object' and length(data::text) <= 200000),
  by_id uuid not null references g.people(id), made_at timestamptz not null default clock_timestamp(), changed_at timestamptz not null default clock_timestamp(), gone boolean not null default false
);
create index on g.things (kind, day) where not gone; create index on g.things (month_id) where month_id is not null; create index on g.things (brand_id) where brand_id is not null;
create table g.thing_log (id uuid primary key, n bigint generated always as identity, at timestamptz not null default clock_timestamp(), item_id uuid not null references g.things(id), person_id uuid not null references g.people(id),
  what text not null, was jsonb not null, undone boolean not null default false);
create index on g.thing_log (item_id, n);
alter table g.things enable row level security; alter table g.thing_log enable row level security;
revoke all on table g.things, g.thing_log from public, authenticated, anon;

-- ---------- what may stand in a thing ----------
-- t120: words, up to so many letters. n: a number. i: a whole one. b: yes or nothing. d: a day. h: an hour. u: an id. us: ids. ts: a list of
-- words. link: https. photo: a small picture. days: from, to, why. lines: what a paper lists. costs: a name and an amount. one:a|b: one of these. some:a|b: any of these. urls: links. script: the lines of a format. A ! at the end: it has to be there.
create function g.thing_spec(p_kind text) returns jsonb language sql immutable set search_path = '' as $$
  select case p_kind
    when 'person' then '{"name": "t120!", "is": "some:model|actor|ugc|voice|host|extra|crew", "gender": "one:woman|man|other", "age": "one:kid|teen|18|25|35|45|60", "speaks": "some:tunisian|french|english|arabic|italian|german|spanish", "craft": "some:camera|direct|edit|light|sound|makeup|hair|style|photo|design|motion|drone|assist|write", "height": "i250", "sizes": "t60", "reach": "i100000000", "rights": "t300", "works": "urls", "stand": "one:new|talking|ready|no", "pic": "link", "old": "ts", "role": "t120", "phone": "t60", "email": "t160", "ig": "t160", "link": "link", "city": "t80", "price": "n", "per": "one:hour|half|day|shoot|week|item", "rating": "i5", "tags": "ts", "note": "t4000", "photo": "photo", "photos": "us", "busy": "days"}'
    when 'place' then '{"name": "t120!", "type": "one:studio|home|shop|cafe|restaurant|outdoor|office|rental|other", "has": "some:daylight|kitchen|white|green|makeup|parking|quiet|power|garden|sea|lift|wifi", "size": "t60", "hours": "t120", "rules": "t1000", "works": "urls", "stand": "one:new|talking|ready|no", "pic": "link", "old": "ts", "role": "t120", "phone": "t60", "contact": "t120", "ig": "t160", "link": "link", "map": "link", "city": "t80", "address": "t400", "price": "n", "per": "one:hour|half|day|shoot|week|item", "rating": "i5", "light": "t400", "tags": "ts", "note": "t4000", "photo": "photo", "photos": "us", "busy": "days"}'
    when 'gear' then '{"name": "t120!", "house": "u", "pic": "link", "old": "ts", "role": "t120", "from": "t120", "phone": "t60", "link": "link", "count": "i10000", "price": "n", "per": "one:hour|half|day|shoot|week|item", "rating": "i5", "note": "t4000", "photo": "photo", "photos": "us"}'
    when 'ask' then '{"who": "u!", "words": "t500", "state": "one:yes|no", "answer": "t1000", "by": "t120", "at": "t40"}'
  end::jsonb
$$;
create function g.clean(d jsonb, spec jsonb) returns jsonb language plpgsql immutable set search_path = '' as $$
declare x jsonb := '{}'; k text; t text; v jsonb; s text; y text; n numeric; must boolean; e jsonb; list jsonb;
begin
  for k, t in select key, value#>>'{}' from jsonb_each(spec) loop
    must := right(t, 1) = '!'; t := rtrim(t, '!'); v := d->k; s := trim(coalesce(d->>k, ''));
    if v is null or jsonb_typeof(v) = 'null' or s = '' then
      if must then raise exception 'needs_words'; end if; continue;
    end if;
    if t ~ '^t\d+$' then
      if jsonb_typeof(v) <> 'string' or length(s) > substr(t, 2)::int then raise exception 'bad_call'; end if; v := to_jsonb(s);
    elsif t = 'n' then
      n := round(s::numeric, 3); if n not between 0 and 100000000 then raise exception 'bad_call'; end if; v := to_jsonb(n);
    elsif t ~ '^i\d+$' then
      n := s::int; if n not between 0 and substr(t, 2)::int then raise exception 'bad_call'; end if; if n = 0 then continue; end if; v := to_jsonb(n::int);
    elsif t = 'script' then
      if jsonb_typeof(v) <> 'array' or jsonb_array_length(v) not between 1 and 200 or length(v::text) > 60000 or exists (select 1 from jsonb_array_elements(v) z where jsonb_typeof(z) <> 'object' or coalesce(z->>'kind', '') not in ('idea', 'hook', 'see', 'say', 'sound', 'screen', 'slide', 'caption') or jsonb_typeof(coalesce(z->'about', '{}')) <> 'object') then raise exception 'bad_call'; end if;
    elsif t = 'b' then if not s::boolean then continue; end if; v := 'true';
    elsif t = 'd' then if s !~ '^\d{4}-\d\d-\d\d$' then raise exception 'bad_call'; end if; v := to_jsonb(s::date);
    elsif t = 'h' then v := to_jsonb(to_char(s::time, 'HH24:MI'));
    elsif t = 'u' then v := to_jsonb(s::uuid);
    elsif t = 'link' then if length(s) > 1000 or s !~ '^https://[^\s"<>]+$' then raise exception 'bad_call'; end if; v := to_jsonb(s);
    elsif t = 'photo' then if length(s) > 60000 or s !~ '^data:image/(jpeg|png|webp);base64,[A-Za-z0-9+/=]+$' then raise exception 'bad_call'; end if; v := to_jsonb(s);
    elsif t like 'one:%' then if not s = any (string_to_array(substr(t, 5), '|')) then raise exception 'bad_call'; end if; v := to_jsonb(s);
    elsif t in ('us', 'ts', 'days', 'lines', 'costs', 'urls') or t like 'some:%' then
      if jsonb_typeof(v) <> 'array' or jsonb_array_length(v) > 100 then raise exception 'bad_call'; end if;
      list := '[]';
      for e in select z from jsonb_array_elements(v) z loop
        if t = 'us' then list := list || to_jsonb((e#>>'{}')::uuid);
        elsif t like 'some:%' then y := e#>>'{}'; if not y = any (string_to_array(substr(t, 6), '|')) then raise exception 'bad_call'; end if; if not list @> to_jsonb(y) then list := list || to_jsonb(y); end if;
        elsif t = 'urls' then y := trim(e#>>'{}'); if y !~ '^https://[^\s"<>]+$' or length(y) > 1000 then raise exception 'bad_call'; end if; list := list || to_jsonb(y);
        elsif t = 'ts' then y := trim(e#>>'{}'); if length(y) > 500 then raise exception 'bad_call'; end if; if y <> '' then list := list || to_jsonb(y); end if;
        elsif t in ('lines', 'costs') then
          y := trim(coalesce(e->>'label', '')); if y = '' and coalesce(e->>'amount', e->>'unit', '') = '' then continue; end if;
          if y = '' then raise exception 'needs_words'; end if;
          if length(y) > 200 or length(coalesce(e->>'detail', '')) > 600 then raise exception 'bad_call'; end if;
          n := round(coalesce(nullif(e->>(case t when 'lines' then 'unit' else 'amount' end), ''), '0')::numeric, 3); if abs(n) > 100000000 then raise exception 'bad_call'; end if;
          if t = 'costs' then list := list || jsonb_build_object('label', y, 'amount', n);
          else
            if coalesce((e->>'qty')::numeric, 1) not between 0 and 100000 then raise exception 'bad_call'; end if;
            list := list || jsonb_strip_nulls(jsonb_build_object('label', y, 'detail', nullif(trim(coalesce(e->>'detail', '')), ''), 'qty', round(coalesce((e->>'qty')::numeric, 1), 3), 'unit', n));
          end if;
        else
          if e->>'from' is null or (e->>'from')::date > coalesce(e->>'to', e->>'from')::date or length(coalesce(e->>'why', '')) > 200 then raise exception 'bad_call'; end if;
          list := list || jsonb_strip_nulls(jsonb_build_object('from', (e->>'from')::date, 'to', coalesce(e->>'to', e->>'from')::date, 'why', nullif(trim(coalesce(e->>'why', '')), '')));
        end if;
      end loop;
      if jsonb_array_length(list) = 0 then continue; end if; v := list;
    else raise exception 'bad_call'; end if;
    x := x || jsonb_build_object(k, v);
  end loop;
  return x;
end
$$;

-- ---------- reading ----------
create function g.thing_row(i g.things) returns jsonb language sql stable security definer set search_path = '' as $$
  select i.data || jsonb_build_object('id', i.id, 'kind', i.kind, 'brand', i.brand_id, 'month', i.month_id, 'reel', i.reel_id, 'day', i.day, 'made', i.made_at)
$$;
-- People, places and gear, with the days that are taken: the ones somebody wrote down, and the shoots they are on.
create function g.list_book() returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare me g.people := g.me();
begin
  if me.id is null then raise exception 'sign_in'; end if;
  if not g.boss(me) then raise exception 'not_you'; end if;
  return jsonb_build_object('what', 'book', 'today', g.today(),
    'items', (select coalesce(jsonb_agg(g.thing_row(i) order by lower(i.data->>'name'), i.id), '[]') from g.things i where i.kind in ('person', 'place', 'gear') and not i.gone),
    'shoots', (select coalesce(jsonb_agg(jsonb_build_object('who', t.data->>'book', 'day', d.day, 'shoot', d.id) order by d.day), '[]') from g.day_things t join g.days d on d.id = t.day_id
      where t.kind = 'who' and t.data ? 'book' and not t.gone and not d.gone)
      || (select coalesce(jsonb_agg(jsonb_build_object('who', i.id, 'day', d.day, 'shoot', d.id) order by d.day), '[]') from g.things i join g.days d on lower(d.place) = lower(i.data->>'name')
      where i.kind = 'place' and not i.gone and not d.gone));
end
$$;
-- The lists of the studio, one door for all of them. Each says itself who may read it.
create function g.list(p_what text) returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  if p_what = 'book' then return g.list_book(); end if;
  raise exception 'bad_call';
end
$$;
-- What a client was asked about who and where. They read what is meant for them and nothing around it.
create function g.asks_for(me g.people, p_month uuid) returns jsonb language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', a.id, 'who', i.id, 'kind', i.kind, 'name', i.data->>'name', 'role', i.data->>'role', 'photo', i.data->>'photo', 'photos', i.data->'photos',
    'words', a.data->>'words', 'state', a.data->>'state', 'answer', a.data->>'answer', 'by', a.data->>'by', 'at', coalesce((a.data->>'at')::timestamptz, a.made_at))) order by a.data ? 'state', a.made_at, a.id), '[]')
  from g.things a join g.things i on i.id = (a.data->>'who')::uuid where a.kind = 'ask' and not a.gone and a.month_id = p_month and (me.side = 'client' or g.boss(me))
$$;
alter function g.month(uuid) rename to month_shelf;
create function g.month(p_month uuid) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare x jsonb := g.month_shelf(p_month);  -- asks who is there, and refuses
begin
  return x || jsonb_build_object('asks', g.asks_for(g.me(), p_month));
end
$$;
alter function g.home() rename to home_days;
create function g.home() returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare x jsonb := g.home_days(); me g.people := g.me();
begin
  if me.id is null then return x; end if;
  if me.side = 'client' or g.boss(me) then
    -- What waits for a client, and for two days what they answered.
    x := x || jsonb_build_object('asks', (select coalesce(jsonb_agg(jsonb_build_object('id', a.id, 'month', a.month_id, 'brand', a.brand_id, 'name', i.data->>'name', 'state', a.data->>'state', 'by', a.data->>'by', 'at', coalesce((a.data->>'at')::timestamptz, a.made_at)) order by a.made_at), '[]')
      from g.things a join g.things i on i.id = (a.data->>'who')::uuid join g.months m on m.id = a.month_id
      where a.kind = 'ask' and not a.gone and not m.gone and g.sees(me, a.brand_id) and (not a.data ? 'state' or (a.data->>'at')::timestamptz > now() - interval '2 days')));
  end if;
  if g.boss(me) then
    x := x || jsonb_build_object('book', (select coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', i.id, 'kind', i.kind, 'name', i.data->>'name', 'role', i.data->>'role')) order by lower(i.data->>'name'), i.id), '[]')
      from g.things i where i.kind in ('person', 'place', 'gear') and not i.gone));
  end if;
  return x;
end
$$;
-- A photo of somebody a client is asked about.
alter function g.file_right(g.people, g.files) rename to file_right_reel;
create function g.file_right(me g.people, f g.files) returns text language plpgsql stable security definer set search_path = '' as $$
begin
  if me.id is not null and not me.gone and me.side = 'client' and f.kind = 'photo' and f.done_at is not null and not f.gone
    and exists (select 1 from g.things a where a.kind = 'ask' and not a.gone and a.data->>'who' = f.on_id::text and g.sees(me, a.brand_id)) then return 'yes'; end if;
  return g.file_right_reel(me, f);
end
$$;

-- ---------- changing ----------
-- May this person write this? The founder and the producer may write everything there is so far.
create function g.thing_may(me g.people, i g.things, p_what text, d jsonb) returns boolean language sql stable security definer set search_path = '' as $$ select g.boss(me) $$;
-- What has to be true of a thing as a whole, once its fields are clean.
create function g.thing_check(i g.things) returns void language plpgsql stable security definer set search_path = '' as $$
begin
  if i.kind = 'ask' and (i.month_id is null or not exists (select 1 from g.things y where y.id = (i.data->>'who')::uuid and y.kind in ('person', 'place'))) then raise exception 'not_found'; end if;
  if i.data ? 'photos' and exists (select 1 from jsonb_array_elements_text(i.data->'photos') p where not exists (select 1 from g.files f where f.id = p::uuid and f.kind = 'photo' and f.on_id = i.id and f.done_at is not null and not f.gone)) then raise exception 'needs_files'; end if;
end
$$;
-- Who hears about it, besides the screens of Gecko.
create function g.thing_tell(i g.things) returns void language plpgsql security definer set search_path = '' as $$
begin
  if i.brand_id is not null then perform g.ping(i.brand_id, case when i.kind = 'ask' then array['gecko', 'client'] else array['gecko'] end); end if;
  perform g.ping_leads();
end
$$;

alter function g.press(uuid, text, uuid, text, jsonb) rename to press_days;
create function g.press(p_id uuid, p_what text, p_on uuid, p_seen text default null, p_data jsonb default '{}') returns jsonb
language plpgsql security definer set search_path = '' as $$
declare me g.people := g.me(); d jsonb := coalesce(p_data, '{}'); i g.things; old g.things; e g.thing_log; l g.thing_log; was jsonb; spec jsonb; m g.months; r g.reels; k text;
begin
  if p_what = 'undo' then select * into l from g.thing_log where id = p_on; end if;
  if p_what is null or (p_what not in ('item', 'item_drop', 'item_back', 'ask_answer') and l.id is null) then return g.press_days(p_id, p_what, p_on, p_seen, p_data); end if;
  if me.id is null then raise exception 'sign_in'; end if;
  if p_id is null or p_on is null or jsonb_typeof(d) <> 'object' then raise exception 'bad_call'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_id::text, 0));
  select * into e from g.thing_log where id = p_id;
  if found then if e.person_id <> me.id then raise exception 'bad_call'; end if; return jsonb_build_object('item', e.item_id); end if;
  if exists (select 1 from g.events y where y.id = p_id) or exists (select 1 from g.day_log y where y.id = p_id) then raise exception 'bad_call'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(coalesce(l.item_id, p_on)::text, 2));
  select * into i from g.things where id = coalesce(l.item_id, p_on) for update; old := i;

  if p_what = 'ask_answer' then
    if i.id is null or i.kind <> 'ask' or i.gone or not g.sees(me, i.brand_id) then raise exception 'not_found'; end if;
    if me.side <> 'client' or not g.decides(me, i.brand_id) then raise exception 'not_you'; end if;
    i.data := g.clean(i.data - 'answer' || jsonb_build_object('state', d->>'state', 'answer', d->>'answer', 'by', me.name, 'at', to_char(clock_timestamp() at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"')), g.thing_spec('ask'));
    if not i.data ? 'state' then raise exception 'bad_call'; end if;
  elsif p_what = 'undo' then  -- your own, within ten minutes, if nobody touched the same thing since
    if l.person_id <> me.id or l.undone or l.what = 'undo' or l.at < clock_timestamp() - interval '10 minutes' or exists (select 1 from g.thing_log y where y.item_id = l.item_id and y.n > l.n and not y.undone and y.what <> 'undo') then raise exception 'nothing_to_undo'; end if;
    i.gone := (l.was->>'gone')::boolean; i.day := (l.was->>'day')::date; i.brand_id := (l.was->>'brand')::uuid; i.month_id := (l.was->>'month')::uuid; i.reel_id := (l.was->>'reel')::uuid;
    for k in select jsonb_object_keys(l.was->'data') loop
      i.data := case when jsonb_typeof(l.was->'data'->k) = 'null' then i.data - k else i.data || jsonb_build_object(k, l.was->'data'->k) end;
    end loop;
    update g.thing_log set undone = true where id = l.id;
  else
    if i.id is null then
      if p_what <> 'item' then raise exception 'not_found'; end if;
      i.id := p_on; i.kind := d->>'kind'; i.by_id := me.id; i.data := '{}'; i.gone := false; i.made_at := clock_timestamp();
    end if;
    spec := g.thing_spec(i.kind);
    if spec is null or (d ? 'kind' and d->>'kind' <> i.kind) then raise exception 'bad_call'; end if;
    if not g.thing_may(me, i, p_what, d) then raise exception 'not_you'; end if;
    begin
      if p_what = 'item' then
        if d ? 'month' then i.month_id := nullif(d->>'month', '')::uuid; end if;
        if d ? 'brand' then i.brand_id := nullif(d->>'brand', '')::uuid; end if;
        if d ? 'reel' then i.reel_id := nullif(d->>'reel', '')::uuid; end if;
        if d ? 'day' then if coalesce(d->>'day', '') !~ '^(\d{4}-\d\d-\d\d)?$' then raise exception 'bad_call'; end if; i.day := nullif(d->>'day', '')::date; end if;
        -- An answer is the client's to give. Asked again, or in other words, the question is open again.
        if i.kind = 'ask' then d := d - 'state' - 'answer' - 'by' - 'at'; i.data := i.data - 'state' - 'answer' - 'by' - 'at'; end if;
        i.data := g.clean(i.data || d, spec);
        if i.reel_id is not null then select * into r from g.reels where id = i.reel_id and not gone; if r.id is null then raise exception 'not_found'; end if; i.month_id := r.month_id; end if;
        if i.month_id is not null then select * into m from g.months where id = i.month_id and not gone; if m.id is null then raise exception 'not_found'; end if; i.brand_id := m.brand_id; end if;
        if i.brand_id is not null and not exists (select 1 from g.brands b where b.id = i.brand_id and not b.gone and g.sees(me, b.id)) then raise exception 'not_found'; end if;
      else i.gone := p_what = 'item_drop'; end if;
    exception when check_violation or not_null_violation or invalid_text_representation or invalid_datetime_format or datetime_field_overflow or numeric_value_out_of_range then raise exception 'bad_call'; end;
  end if;
  if not i.gone then perform g.thing_check(i); end if;

  if old.id is null then insert into g.things (id, kind, brand_id, month_id, reel_id, day, data, by_id) values (i.id, i.kind, i.brand_id, i.month_id, i.reel_id, i.day, i.data, me.id);
    old := i; old.gone := true;  -- taking back a new thing sets it aside, whole
  else update g.things set brand_id = i.brand_id, month_id = i.month_id, reel_id = i.reel_id, day = i.day, data = i.data, gone = i.gone, changed_at = clock_timestamp() where id = i.id; end if;
  -- Only what changed is written down, so taking it back leaves the rest alone.
  select jsonb_build_object('gone', old.gone, 'day', old.day, 'brand', old.brand_id, 'month', old.month_id, 'reel', old.reel_id,
    'data', coalesce(jsonb_object_agg(z.key, coalesce(old.data->z.key, 'null')) filter (where z.key is not null), '{}')) into was
    from (select key from jsonb_object_keys(old.data || i.data) key where old.data->key is distinct from i.data->key) z;
  insert into g.thing_log (id, item_id, person_id, what, was) values (p_id, i.id, me.id, p_what, was);
  perform g.thing_tell(i);
  return jsonb_build_object('item', i.id);
end
$$;

revoke all on function g.thing_spec(text), g.clean(jsonb, jsonb), g.thing_row(g.things), g.list_book(), g.list(text), g.asks_for(g.people, uuid), g.month(uuid), g.month_shelf(uuid), g.home(), g.home_days(), g.file_right(g.people, g.files), g.file_right_reel(g.people, g.files),
  g.thing_may(g.people, g.things, text, jsonb), g.thing_check(g.things), g.thing_tell(g.things), g.press(uuid, text, uuid, text, jsonb), g.press_days(uuid, text, uuid, text, jsonb) from public, authenticated, anon;
grant execute on function g.press(uuid, text, uuid, text, jsonb), g.home(), g.month(uuid) to authenticated;
create function public.next_list(p_what text) returns jsonb language sql stable security definer set search_path = '' as $$ select g.list(p_what) $$;
revoke all on function public.next_list(text) from public, anon, authenticated;
grant execute on function public.next_list(text) to authenticated;

-- ==== 202612290016_next_money.sql ====
-- The new Gecko app, finance: what came in and went out, what is owed, quotes and invoices with a number, and what a month leaves.
--
-- 1. A client's payments stay where they are (g.money, on their month): they open the shoot and the files. Everything else is a
--    line the studio writes down: a cost, somebody to pay, money from somewhere else.
-- 2. A quote or an invoice is a draft until it is given its number. From then on nothing in it changes: it is paid, answered, or
--    cancelled. Numbers follow each other without a hole, and go on from the live app's.
-- 3. No tax is worked out here. What the studio wants on a paper, it writes as a line of its own.
-- 4. Nobody but the founder and the producer reads any of it. A client reads their own papers, if they may see money.
-- The press learns doc_number and month_price.

create or replace function g.thing_spec(p_kind text) returns jsonb language sql immutable set search_path = '' as $$
  select case p_kind
    when 'person' then '{"name": "t120!", "is": "some:model|actor|ugc|voice|host|extra|crew", "gender": "one:woman|man|other", "age": "one:kid|teen|18|25|35|45|60", "speaks": "some:tunisian|french|english|arabic|italian|german|spanish", "craft": "some:camera|direct|edit|light|sound|makeup|hair|style|photo|design|motion|drone|assist|write", "height": "i250", "sizes": "t60", "reach": "i100000000", "rights": "t300", "works": "urls", "stand": "one:new|talking|ready|no", "pic": "link", "old": "ts", "role": "t120", "phone": "t60", "email": "t160", "ig": "t160", "link": "link", "city": "t80", "price": "n", "per": "one:hour|half|day|shoot|week|item", "rating": "i5", "tags": "ts", "note": "t4000", "photo": "photo", "photos": "us", "busy": "days"}'
    when 'place' then '{"name": "t120!", "type": "one:studio|home|shop|cafe|restaurant|outdoor|office|rental|other", "has": "some:daylight|kitchen|white|green|makeup|parking|quiet|power|garden|sea|lift|wifi", "size": "t60", "hours": "t120", "rules": "t1000", "works": "urls", "stand": "one:new|talking|ready|no", "pic": "link", "old": "ts", "role": "t120", "phone": "t60", "contact": "t120", "ig": "t160", "link": "link", "map": "link", "city": "t80", "address": "t400", "price": "n", "per": "one:hour|half|day|shoot|week|item", "rating": "i5", "light": "t400", "tags": "ts", "note": "t4000", "photo": "photo", "photos": "us", "busy": "days"}'
    when 'gear' then '{"name": "t120!", "house": "u", "pic": "link", "old": "ts", "role": "t120", "from": "t120", "phone": "t60", "link": "link", "count": "i10000", "price": "n", "per": "one:hour|half|day|shoot|week|item", "rating": "i5", "note": "t4000", "photo": "photo", "photos": "us"}'
    when 'ask' then '{"who": "u!", "words": "t500", "state": "one:yes|no", "answer": "t1000", "by": "t120", "at": "t40"}'
    -- day: when it is due. paid: the day it moved. who: from whom or to whom. cost: the cost of a shoot it pays.
    when 'line' then '{"dir": "one:in|out!", "label": "t200!", "amount": "n!", "paid": "d", "who": "t160", "book": "u", "cost": "u", "cat": "one:shoot|edit|crew|place|gear|travel|food|props|app|ads|office|other", "how": "one:cash|transfer|cheque|card|other", "ref": "t80", "receipt": "u", "note": "t2000", "old": "ts"}'
    when 'doc' then '{"type": "one:quote|invoice!", "lang": "one:fr|en!", "number": "t20", "state": "one:sent|paid|yes|no|void", "title": "t160!", "to": "t200!", "address": "t400", "contact": "t200", "intro": "t1000", "lines": "lines", "less": "n", "more": "costs", "until": "d", "inside": "t1000", "outside": "t1000", "terms": "t1000", "seller": "t1000", "paid": "d", "money": "u", "costs": "costs", "note": "t2000", "old": "ts"}'
    when 'plan' then '{"name": "t120!", "name_fr": "t120", "words": "t600", "words_fr": "t600", "price": "n!", "deposit": "n", "reels": "i200", "off": "b"}'
    when 'rate' then '{"label": "t120!", "amount": "n!", "per": "one:day|reel|month|shoot"}'
    when 'studio' then '{"goal": "n", "days": "i90", "valid": "i90", "seller": "t1000", "seller_en": "t1000", "terms": "t1000", "terms_en": "t1000"}'
  end::jsonb
$$;

-- What the studio starts with, until somebody changes it. The same ids each time, so a change lands on the same thing.
create function g.usual(p_kinds text[]) returns jsonb language sql stable security definer set search_path = '' as $$
  with x(n, kind, data) as (values
    (1, 'plan', '{"name": "The Test", "name_fr": "Le Test", "words": "3 reels and a carousel from one shoot", "words_fr": "3 reels et un carrousel en un tournage", "price": 1290, "deposit": 1290, "reels": 3}'::jsonb),
    (2, 'plan', '{"name": "Presence", "name_fr": "Présence", "words": "10 reels a month, two hooks each", "words_fr": "10 reels par mois, deux accroches chacun", "price": 2999, "deposit": 1499.5, "reels": 10}'),
    (3, 'plan', '{"name": "Growth", "name_fr": "Croissance", "words": "15 reels a month, two hooks each", "words_fr": "15 reels par mois, deux accroches chacun", "price": 3799, "deposit": 1899.5, "reels": 15}'),
    (4, 'plan', '{"name": "Ramadan pack", "name_fr": "Pack Ramadan", "words": "6 reels and 2 carousels from one shoot day", "words_fr": "6 reels et 2 carrousels en une journée", "price": 1990, "deposit": 995, "reels": 6}'),
    (5, 'plan', '{"name": "A shared shoot day", "name_fr": "Une journée partagée", "words": "2 reels, on a day with other brands", "words_fr": "2 reels, une journée avec d''autres marques", "price": 590, "deposit": 240, "reels": 2}'),
    (6, 'plan', '{"name": "A collaboration", "name_fr": "Une collaboration", "words": "4 reels, filmed in one morning", "words_fr": "4 reels, filmés en une matinée", "price": 490, "deposit": 490, "reels": 4}'),
    (11, 'rate', '{"label": "Assistant", "amount": 120, "per": "day"}'), (12, 'rate', '{"label": "Camera or director", "amount": 350, "per": "day"}'), (13, 'rate', '{"label": "Editing", "amount": 60, "per": "reel"}'),
    (20, 'studio', '{"goal": 3000, "days": 7, "valid": 14, "seller": "GECKO Creative Studio\nTunis", "seller_en": "GECKO Creative Studio\nTunis"}'))
  select coalesce(jsonb_agg(x.data || jsonb_build_object('id', ('00000000-0000-4000-9000-' || lpad(x.n::text, 12, '0'))::uuid, 'kind', x.kind, 'usual', true) order by x.n), '[]')
    from x where x.kind = any (p_kinds) and not exists (select 1 from g.things t where t.id = ('00000000-0000-4000-9000-' || lpad(x.n::text, 12, '0'))::uuid)
$$;

create function g.doc_total(d jsonb) returns numeric language sql immutable set search_path = '' as $$
  select round(coalesce((select sum((x->>'qty')::numeric * (x->>'unit')::numeric) from jsonb_array_elements(coalesce(d->'lines', '[]')) x), 0) - coalesce((d->>'less')::numeric, 0)
    + coalesce((select sum((x->>'amount')::numeric) from jsonb_array_elements(coalesce(d->'more', '[]')) x), 0), 3)
$$;
-- The next number: GK-2027-004 for an invoice, GK-D-2027-004 for a quote. The live app's invoices are counted too.
create function g.doc_next(p_type text, p_day date) returns text language plpgsql stable security definer set search_path = '' as $$
declare head text := case p_type when 'quote' then 'GK-D-' else 'GK-' end || to_char(p_day, 'YYYY') || '-'; n int; m int;
begin
  select coalesce(max(substr(t.data->>'number', length(head) + 1)::int), 0) into n from g.things t where t.kind = 'doc' and t.data->>'number' ~ ('^' || head || '\d+$');
  if p_type = 'invoice' and exists (select 1 from information_schema.columns where table_schema = 'public' and table_name = 'invoices' and column_name = 'number') then
    execute 'select max(substr(number, length($1) + 1)::int) from public.invoices where number ~ (''^'' || $1 || ''\d+$'')' into m using head; n := greatest(n, coalesce(m, 0));
  end if;
  return head || lpad((n + 1)::text, 3, '0');
end
$$;

-- ---------- reading ----------
create function g.list_money() returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare me g.people := g.me();
begin
  if me.id is null then raise exception 'sign_in'; end if;
  if not g.boss(me) then raise exception 'not_you'; end if;
  return jsonb_build_object('what', 'money', 'today', g.today(),
    'items', (select coalesce(jsonb_agg(g.thing_row(i) order by i.day desc nulls first, i.made_at desc, i.id), '[]') from g.things i where i.kind in ('line', 'doc', 'plan', 'rate', 'studio') and not i.gone) || g.usual(array['plan', 'rate', 'studio']),
    'next', jsonb_build_object('invoice', g.doc_next('invoice', g.today()), 'quote', g.doc_next('quote', g.today())),
    -- What clients pay. A first half is due as soon as the month is open, the rest once there is something ready to take.
    'payments', (select coalesce(jsonb_agg(jsonb_build_object('id', y.id, 'month', m.id, 'brand', m.brand_id, 'name', m.name, 'label', y.label, 'amount', y.amount, 'paid', y.paid_on, 'made', m.at,
        'now', y.opens is distinct from 'files' or exists (select 1 from g.reels r where r.month_id = m.id and not r.gone and r.step in ('ready', 'live'))) order by m.at desc, y.opens = 'files', y.label), '[]')
      from g.money y join g.months m on m.id = y.month_id join g.brands b on b.id = m.brand_id where not m.gone and not b.gone and y.dir = 'in' and y.amount > 0),
    -- What each shoot costs, and the months that were on it.
    'shoots', (select coalesce(jsonb_agg(jsonb_build_object('id', d.id, 'day', d.day, 'title', d.title, 'split', d.split,
        'costs', (select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'label', t.data->>'label', 'amount', (t.data->>'amount')::numeric, 'brand', t.brand_id) order by t.pos, t.made_at), '[]') from g.day_things t where t.day_id = d.id and t.kind = 'cost' and not t.gone),
        'months', (select coalesce(jsonb_agg(jsonb_build_object('month', z.month_id, 'brand', z.brand_id, 'n', z.n)), '[]') from (select r.month_id, r.brand_id, count(*) n from g.day_reels q join g.reels r on r.id = q.reel_id where q.day_id = d.id and not q.gone and not r.gone group by 1, 2) z)) order by d.day desc), '[]')
      from g.days d where not d.gone and exists (select 1 from g.day_things t where t.day_id = d.id and t.kind = 'cost' and not t.gone)));
end
$$;
create or replace function g.list(p_what text) returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  if p_what = 'book' then return g.list_book(); end if;
  if p_what = 'money' then return g.list_money(); end if;
  raise exception 'bad_call';
end
$$;
-- A payment of nothing is no payment.
create or replace function g.money_for(me g.people, p_month uuid) returns jsonb language sql stable security definer set search_path = '' as $$
  select case when me.role in ('founder', 'producer') or exists (select 1 from g.seats s join g.months m on m.brand_id = s.brand_id where m.id = p_month and s.person_id = me.id and s.money and me.side = 'client') then
    (select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'label', x.label, 'amount', x.amount, 'paid_on', x.paid_on, 'opens', x.opens) order by x.opens desc nulls last, x.label), '[]') from g.money x where x.month_id = p_month and x.dir = 'in' and x.amount > 0) end
$$;
-- The papers of a month, once they have a number: what they say, and nothing Gecko wrote for itself.
create function g.docs_for(me g.people, p_month uuid) returns jsonb language sql stable security definer set search_path = '' as $$
  select case when g.boss(me) or exists (select 1 from g.seats s join g.months m on m.brand_id = s.brand_id where m.id = p_month and s.person_id = me.id and s.money and me.side = 'client') then
    (select coalesce(jsonb_agg((g.thing_row(i) - 'costs' - 'note' - 'old' - 'made') || jsonb_build_object('total', g.doc_total(i.data), 'paid', coalesce(i.data->>'paid', (select y.paid_on::text from g.money y where y.id = (i.data->>'money')::uuid))) order by i.day desc, i.data->>'number' desc), '[]')
      from g.things i where i.kind = 'doc' and i.month_id = p_month and not i.gone and i.data ? 'number' and i.data->>'state' is distinct from 'void') end
$$;
alter function g.month(uuid) rename to month_asks;
create function g.month(p_month uuid) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare x jsonb := g.month_asks(p_month);  -- asks who is there, and refuses
begin
  return x || jsonb_build_object('docs', g.docs_for(g.me(), p_month));
end
$$;

-- ---------- changing ----------
-- What has a number is out of our hands: it can be paid, answered or cancelled, and that is all.
create or replace function g.thing_may(me g.people, i g.things, p_what text, d jsonb) returns boolean language plpgsql stable security definer set search_path = '' as $$
begin
  if not g.boss(me) then return false; end if;
  if i.kind = 'doc' then
    if i.data ? 'number' and (p_what = 'item_drop' or exists (select 1 from jsonb_object_keys(d) k where k not in ('kind', 'state', 'paid', 'note', 'costs'))) then raise exception 'not_now'; end if;
    if not i.data ? 'number' and (d ? 'number' or d ? 'state' or d ? 'paid') then raise exception 'bad_call'; end if;
  end if;
  return true;
end
$$;
create or replace function g.thing_check(i g.things) returns void language plpgsql stable security definer set search_path = '' as $$
begin
  if i.kind = 'ask' and (i.month_id is null or not exists (select 1 from g.things y where y.id = (i.data->>'who')::uuid and y.kind in ('person', 'place'))) then raise exception 'not_found'; end if;
  if i.data ? 'photos' and exists (select 1 from jsonb_array_elements_text(i.data->'photos') p where not exists (select 1 from g.files f where f.id = p::uuid and f.kind = 'photo' and f.on_id = i.id and f.done_at is not null and not f.gone)) then raise exception 'needs_files'; end if;
  if i.data ? 'receipt' and not exists (select 1 from g.files f where f.id = (i.data->>'receipt')::uuid and f.kind = 'receipt' and f.on_id = i.id and f.done_at is not null and not f.gone) then raise exception 'needs_files'; end if;
  if i.data ? 'money' and not exists (select 1 from g.money y where y.id = (i.data->>'money')::uuid and y.month_id = i.month_id) then raise exception 'not_found'; end if;
end
$$;
create or replace function g.thing_tell(i g.things) returns void language plpgsql security definer set search_path = '' as $$
begin
  if i.brand_id is not null then perform g.ping(i.brand_id, case when i.kind = 'ask' or (i.kind = 'doc' and i.data ? 'number') then array['gecko', 'client'] else array['gecko'] end); end if;
  perform g.ping_leads();
end
$$;

alter function g.press(uuid, text, uuid, text, jsonb) rename to press_things;
create function g.press(p_id uuid, p_what text, p_on uuid, p_seen text default null, p_data jsonb default '{}') returns jsonb
language plpgsql security definer set search_path = '' as $$
declare me g.people := g.me(); d jsonb := coalesce(p_data, '{}'); i g.things; l g.thing_log; e g.events; m g.months; cost numeric; first numeric; was jsonb; k text; want jsonb; x jsonb; c g.money; undoing boolean := false;
begin
  if p_what = 'undo' then
    select * into l from g.thing_log where id = p_on;
    if l.what = 'doc_number' then
      -- A number that another paper came after stays: there would be a hole.
      select * into i from g.things where id = l.item_id; k := i.data->>'number';
      if exists (select 1 from g.things t where t.kind = 'doc' and t.id <> i.id and t.data->>'type' = i.data->>'type' and left(t.data->>'number', -3) = left(k, -3) and t.data->>'number' > k) then raise exception 'nothing_to_undo'; end if;
    end if;
    select * into e from g.events where id = p_on; undoing := e.what = 'month_price';
  end if;
  if p_what is null or (p_what not in ('doc_number', 'month_price') and not coalesce(undoing, false)) then return g.press_things(p_id, p_what, p_on, p_seen, p_data); end if;
  if me.id is null then raise exception 'sign_in'; end if;
  if p_id is null or p_on is null then raise exception 'bad_call'; end if;
  if not g.boss(me) then raise exception 'not_you'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_id::text, 0));

  if p_what = 'doc_number' then
    select * into l from g.thing_log where id = p_id;
    if found then if l.person_id <> me.id then raise exception 'bad_call'; end if; return jsonb_build_object('item', l.item_id, 'number', (select t.data->>'number' from g.things t where t.id = l.item_id)); end if;
    -- One paper at a time gets a number.
    perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('g.numbers', 16));
    select * into i from g.things where id = p_on and kind = 'doc' and not gone for update;
    if i.id is null then raise exception 'not_found'; end if;
    if i.data ? 'number' then raise exception 'not_now'; end if;
    if jsonb_array_length(coalesce(i.data->'lines', '[]')) = 0 or g.doc_total(i.data) < 0 then raise exception 'needs_content'; end if;
    was := jsonb_build_object('gone', false, 'day', i.day, 'brand', i.brand_id, 'month', i.month_id, 'reel', i.reel_id, 'data', '{"number": null, "state": null}'::jsonb);
    k := g.doc_next(i.data->>'type', coalesce(i.day, g.today()));
    update g.things set data = data || jsonb_build_object('number', k, 'state', 'sent'), day = coalesce(day, g.today()), changed_at = clock_timestamp() where id = i.id returning * into i;
    insert into g.thing_log (id, item_id, person_id, what, was) values (p_id, i.id, me.id, p_what, was);
    perform g.thing_tell(i);
    return jsonb_build_object('item', i.id, 'number', k);
  end if;

  -- The price of a month, and how it is paid. What has arrived isn't changed by it.
  if undoing then
    if e.person_id <> me.id or e.undone or e.at < clock_timestamp() - interval '10 minutes' or exists (select 1 from g.events y where y.month_id = e.month_id and y.n > e.n and not y.undone and y.what in ('month_price', 'paid', 'unpaid', 'open_anyway')) then raise exception 'nothing_to_undo'; end if;
    if exists (select 1 from g.events y where y.id = p_id) then return '{}'; end if;
    select * into m from g.months where id = e.month_id for update;
    want := e.was->'rows'; cost := (e.was->>'price')::numeric;
  else
    if exists (select 1 from g.events y where y.id = p_id) then return '{}'; end if;
    select * into m from g.months where id = p_on and not gone for update;
    if m.id is null or not g.sees(me, m.brand_id) then raise exception 'not_found'; end if;
    begin cost := round((d->>'price')::numeric, 3); first := round(coalesce(nullif(d->>'deposit', ''), d->>'price')::numeric, 3); exception when others then raise exception 'bad_call'; end;
    if cost is null or cost not between 0 and 100000000 or first not between 0 and cost then raise exception 'bad_call'; end if;
    want := case when first = cost then jsonb_build_array(jsonb_build_object('label', 'full', 'amount', cost, 'opens', 'shoot'))
      when first = 0 then jsonb_build_array(jsonb_build_object('label', 'balance', 'amount', cost, 'opens', 'files'))
      else jsonb_build_array(jsonb_build_object('label', 'deposit', 'amount', first, 'opens', 'shoot'), jsonb_build_object('label', 'balance', 'amount', cost - first, 'opens', 'files')) end;
  end if;
  was := jsonb_build_object('price', m.price, 'rows', (select coalesce(jsonb_agg(jsonb_build_object('label', y.label, 'amount', y.amount, 'opens', y.opens)), '[]') from g.money y where y.month_id = m.id and y.dir = 'in'));
  for c in select * from g.money y where y.month_id = m.id and y.dir = 'in' for update loop
    select z into x from jsonb_array_elements(want) z where z->>'label' = c.label limit 1;
    if c.paid_on is not null and c.amount > 0 and (x is null or (x->>'amount')::numeric <> c.amount) then raise exception 'paid_already'; end if;
    update g.money set amount = coalesce((x->>'amount')::numeric, 0), opens = x->>'opens', paid_on = case when x is null or c.amount = 0 then null else c.paid_on end where id = c.id;
  end loop;
  insert into g.money (month_id, dir, label, amount, opens) select m.id, 'in', z->>'label', (z->>'amount')::numeric, z->>'opens' from jsonb_array_elements(want) z where not exists (select 1 from g.money y where y.month_id = m.id and y.dir = 'in' and y.label = z->>'label');
  update g.months set price = cost where id = m.id;
  if undoing then update g.events set undone = true where id = e.id; end if;
  insert into g.events (id, person_id, brand_id, month_id, what, data, was, now) values (p_id, me.id, m.brand_id, m.id, p_what, d, was, jsonb_build_object('price', cost));
  perform g.ping(m.brand_id, array['gecko', 'client']); perform g.ping_leads();
  return '{}';
end
$$;

revoke all on function g.usual(text[]), g.doc_total(jsonb), g.doc_next(text, date), g.list_money(), g.docs_for(g.people, uuid), g.month(uuid), g.month_asks(uuid), g.press(uuid, text, uuid, text, jsonb), g.press_things(uuid, text, uuid, text, jsonb) from public, authenticated, anon;
grant execute on function g.press(uuid, text, uuid, text, jsonb), g.month(uuid) to authenticated;

-- ==== 202612290017_next_studio.sql ====
-- The new Gecko app, brands, the website, and tasks.
--
-- 1. One page per brand, from the first message to the last month. What the lead already said is read from there until somebody
--    writes something else: nothing is typed twice.
-- 2. What the website writes stays where it writes it (public.leads, public.submit_website_lead: neither is touched). It is read
--    from there and becomes a lead here, once. Somebody already known isn't a second lead: their message goes on the one we have.
-- 3. A task is somebody's, for a day. One that comes back moves to its next day when it is done.
-- 4. An editor reads the voice of the brands they cut, and their own tasks. Not who pays, not a phone number.
-- The press learns brand_name.

create or replace function g.thing_spec(p_kind text) returns jsonb language sql immutable set search_path = '' as $$
  select case p_kind
    when 'person' then '{"name": "t120!", "is": "some:model|actor|ugc|voice|host|extra|crew", "gender": "one:woman|man|other", "age": "one:kid|teen|18|25|35|45|60", "speaks": "some:tunisian|french|english|arabic|italian|german|spanish", "craft": "some:camera|direct|edit|light|sound|makeup|hair|style|photo|design|motion|drone|assist|write", "height": "i250", "sizes": "t60", "reach": "i100000000", "rights": "t300", "works": "urls", "stand": "one:new|talking|ready|no", "pic": "link", "old": "ts", "role": "t120", "phone": "t60", "email": "t160", "ig": "t160", "link": "link", "city": "t80", "price": "n", "per": "one:hour|half|day|shoot|week|item", "rating": "i5", "tags": "ts", "note": "t4000", "photo": "photo", "photos": "us", "busy": "days"}'
    when 'place' then '{"name": "t120!", "type": "one:studio|home|shop|cafe|restaurant|outdoor|office|rental|other", "has": "some:daylight|kitchen|white|green|makeup|parking|quiet|power|garden|sea|lift|wifi", "size": "t60", "hours": "t120", "rules": "t1000", "works": "urls", "stand": "one:new|talking|ready|no", "pic": "link", "old": "ts", "role": "t120", "phone": "t60", "contact": "t120", "ig": "t160", "link": "link", "map": "link", "city": "t80", "address": "t400", "price": "n", "per": "one:hour|half|day|shoot|week|item", "rating": "i5", "light": "t400", "tags": "ts", "note": "t4000", "photo": "photo", "photos": "us", "busy": "days"}'
    when 'gear' then '{"name": "t120!", "house": "u", "pic": "link", "old": "ts", "role": "t120", "from": "t120", "phone": "t60", "link": "link", "count": "i10000", "price": "n", "per": "one:hour|half|day|shoot|week|item", "rating": "i5", "note": "t4000", "photo": "photo", "photos": "us"}'
    when 'ask' then '{"who": "u!", "words": "t500", "state": "one:yes|no", "answer": "t1000", "by": "t120", "at": "t40"}'
    -- day: when it is due. paid: the day it moved. who: from whom or to whom. cost: the cost of a shoot it pays.
    when 'line' then '{"dir": "one:in|out!", "label": "t200!", "amount": "n!", "paid": "d", "who": "t160", "book": "u", "cost": "u", "cat": "one:shoot|edit|crew|place|gear|travel|food|props|app|ads|office|other", "how": "one:cash|transfer|cheque|card|other", "ref": "t80", "receipt": "u", "note": "t2000", "old": "ts"}'
    when 'doc' then '{"type": "one:quote|invoice!", "lang": "one:fr|en!", "number": "t20", "state": "one:sent|paid|yes|no|void", "title": "t160!", "to": "t200!", "address": "t400", "contact": "t200", "intro": "t1000", "lines": "lines", "less": "n", "more": "costs", "until": "d", "inside": "t1000", "outside": "t1000", "terms": "t1000", "seller": "t1000", "paid": "d", "money": "u", "costs": "costs", "note": "t2000", "old": "ts"}'
    when 'plan' then '{"name": "t120!", "name_fr": "t120", "words": "t600", "words_fr": "t600", "price": "n!", "deposit": "n", "reels": "i200", "off": "b"}'
    when 'rate' then '{"label": "t120!", "amount": "n!", "per": "one:day|reel|month|shoot"}'
    when 'studio' then '{"goal": "n", "days": "i90", "valid": "i90", "seller": "t1000", "seller_en": "t1000", "terms": "t1000", "terms_en": "t1000"}'
    -- A brand has the id of its brand: there is one of these each.
    when 'brand' then '{"who": "t120", "phone": "t60", "email": "t160", "ig": "t160", "site": "link", "city": "t80", "address": "t400", "about": "t2000", "voice": "t2000", "dos": "t2000", "donts": "t2000", "note": "t4000", "logo": "photo"}'
    -- who: somebody at Gecko. day: by when. last: the day it was done before it came back. nudge: the message to a client it was.
    when 'task' then '{"title": "t200!", "who": "u", "at": "h", "done": "d", "by": "t120", "every": "one:day|week|two|month", "last": "d", "nudge": "t80", "note": "t2000"}'
  end::jsonb
$$;

-- ---------- brands ----------
-- Who they are, as far as anybody said: their lead, the name behind a yes, and what is written on their page, which wins.
create function g.brand_facts(p_brand uuid) returns jsonb language sql stable security definer set search_path = '' as $$
  select coalesce((select jsonb_strip_nulls(jsonb_build_object('who', nullif(l.who, ''), 'phone', nullif(l.phone, ''), 'email', nullif(l.email, ''), 'ig', nullif(l.ig, ''), 'city', nullif(l.area, ''), 'site', case when l.site ~* '^https?://' then l.site end, 'about', nullif(l.niche, '')))
      from g.offers o join g.leads l on l.id = o.lead_id where o.brand_id = p_brand and not o.gone order by o.at desc limit 1), '{}')
    || coalesce((select jsonb_strip_nulls(jsonb_build_object('who', nullif(o.contact->>'name', ''), 'phone', nullif(o.contact->>'phone', ''), 'email', nullif(o.contact->>'email', ''))) from g.offers o where o.brand_id = p_brand and not o.gone and o.contact is not null order by o.yes_at desc nulls last limit 1), '{}')
    || coalesce((select t.data from g.things t where t.id = p_brand and t.kind = 'brand' and not t.gone), '{}')
$$;
create function g.list_brands() returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare me g.people := g.me();
begin
  if me.id is null then raise exception 'sign_in'; end if;
  if not g.boss(me) then raise exception 'not_you'; end if;
  return jsonb_build_object('what', 'brands', 'today', g.today(), 'items', (select coalesce(jsonb_agg(jsonb_build_object('id', b.id, 'name', b.name, 'logo', f->'logo', 'who', f->'who', 'phone', f->'phone', 'city', f->'city',
      'months', (select count(*) from g.months m where m.brand_id = b.id and not m.gone), 'live', (select count(*) from g.reels r join g.months m on m.id = r.month_id where m.brand_id = b.id and not m.gone and not r.gone and r.step = 'live'),
      'last', (select max(m.at) from g.months m where m.brand_id = b.id and not m.gone),
      'offer', (select o.title from g.offers o where o.brand_id = b.id and not o.gone and o.paid_at is null and not o.closed order by o.at desc limit 1),
      'old', exists (select 1 from g.brought x join g.months m on m.id = x.month_id where m.brand_id = b.id and not m.gone)) order by lower(b.name), b.id), '[]')
    from g.brands b, lateral g.brand_facts(b.id) f where not b.gone));
end
$$;
create function g.list_brand(p_brand uuid) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare me g.people := g.me(); b g.brands; row jsonb;
begin
  if me.id is null then raise exception 'sign_in'; end if;
  if not g.boss(me) then raise exception 'not_you'; end if;
  select * into b from g.brands where id = p_brand and not gone;
  if b.id is null then raise exception 'not_found'; end if;
  select g.thing_row(t) into row from g.things t where t.id = b.id and t.kind = 'brand' and not t.gone;
  return jsonb_build_object('what', 'brand ' || b.id, 'today', g.today(), 'name', b.name, 'facts', g.brand_facts(b.id), 'items', case when row is null then '[]' else jsonb_build_array(row) end,
    'months', (select coalesce(jsonb_agg(jsonb_build_object('id', m.id, 'name', m.name, 'price', m.price, 'at', m.at, 'reels', (select count(*) from g.reels r where r.month_id = m.id and not r.gone), 'live', (select count(*) from g.reels r where r.month_id = m.id and not r.gone and r.step = 'live'),
        'paid', (select coalesce(sum(y.amount), 0) from g.money y where y.month_id = m.id and y.dir = 'in' and y.paid_on is not null), 'due', (select coalesce(sum(y.amount), 0) from g.money y where y.month_id = m.id and y.dir = 'in' and y.paid_on is null)) order by m.at desc, m.id), '[]') from g.months m where m.brand_id = b.id and not m.gone),
    'people', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'name', p.name, 'decides', s.decides, 'money', s.money, 'in', p.user_id is not null) order by lower(p.name), p.id), '[]') from g.seats s join g.people p on p.id = s.person_id where s.brand_id = b.id and p.side = 'client' and not p.gone),
    'forms', (select coalesce(jsonb_agg(g.form_row(f) order by f.at desc), '[]') from g.forms f join g.months m on m.id = f.month_id where m.brand_id = b.id and not f.gone and not m.gone),
    'offers', (select coalesce(jsonb_agg(jsonb_build_object('id', o.id, 'code', o.code, 'title', o.title, 'price', o.price, 'at', o.at, 'seen', o.seen, 'yes_at', o.yes_at, 'paid_at', o.paid_at) order by o.at desc), '[]') from g.offers o where o.brand_id = b.id and not o.gone),
    'papers', g.papers_for(me, b.id),
    'docs', (select coalesce(jsonb_agg(jsonb_build_object('id', i.id, 'type', i.data->'type', 'number', i.data->'number', 'title', i.data->'title', 'state', i.data->'state', 'day', i.day, 'total', g.doc_total(i.data)) order by i.day desc nulls first), '[]') from g.things i where i.kind = 'doc' and i.brand_id = b.id and not i.gone),
    'files', (select coalesce(jsonb_agg(jsonb_build_object('id', f.id, 'name', f.name, 'size', f.size, 'at', f.done_at, 'month', r.month_id) order by f.done_at desc), '[]') from g.files f join g.reels r on r.id = f.reel_id where r.brand_id = b.id and f.kind = 'final' and f.done_at is not null and not f.gone and not r.gone
      and exists (select 1 from g.versions v where v.reel_id = r.id and v.what = 'final' and v.given and v.content::text like '%' || f.id || '%')),
    'lead', (select jsonb_build_object('id', l.id, 'name', l.name, 'stage', l.stage) from g.offers o join g.leads l on l.id = o.lead_id where o.brand_id = b.id and not o.gone and not l.gone order by o.at desc limit 1),
    -- What happened, from the first message on: the lead's own lines, then everything pressed since.
    'log', (select coalesce(jsonb_agg(z.j order by z.at desc), '[]') from (select * from (
        select e.at, jsonb_build_object('id', e.id, 'at', e.at, 'what', e.what, 'who', p.name, 'me', p.id = me.id, 'name', e.data->>'name', 'undone', e.undone, 'month', e.month_id) j from g.events e join g.people p on p.id = e.person_id where e.brand_id = b.id and e.what <> 'undo'
        union all
        select x.at, jsonb_build_object('id', x.id, 'at', x.at, 'what', x.what, 'who', case when x.claude then 'Claude' else p.name end, 'me', p.id = me.id and not x.claude, 'text', x.text, 'lead', true, 'undone', x.undone)
          from g.lead_log x join g.people p on p.id = x.person_id where x.lead_id in (select o.lead_id from g.offers o where o.brand_id = b.id and not o.gone)) y order by at desc limit 120) z));
end
$$;

-- ---------- tasks ----------
create function g.list_tasks() returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare me g.people := g.me();
begin
  if me.id is null then raise exception 'sign_in'; end if;
  if me.side <> 'gecko' then raise exception 'not_you'; end if;
  return jsonb_build_object('what', 'tasks', 'today', g.today(), 'me', me.id,
    'items', (select coalesce(jsonb_agg(g.thing_row(t) || jsonb_build_object('title_of', (select l.text from g.lines l where l.reel_id = t.reel_id and l.kind = 'title' and not l.gone order by l.pos limit 1)) order by t.day nulls last, t.data->>'at' nulls first, t.made_at, t.id), '[]')
      from g.things t where t.kind = 'task' and not t.gone and (g.boss(me) or t.data->>'who' = me.id::text) and (not t.data ? 'done' or (t.data->>'done')::date > g.today() - 30)),
    'people', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'name', p.name, 'photo', p.photo) order by p.id <> me.id, lower(p.name)), '[]') from g.people p where p.side = 'gecko' and not p.gone and (g.boss(me) or p.id = me.id)));
end
$$;
create or replace function g.list(p_what text) returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  if p_what = 'book' then return g.list_book(); end if;
  if p_what = 'money' then return g.list_money(); end if;
  if p_what = 'tasks' then return g.list_tasks(); end if;
  if p_what = 'brands' then return g.list_brands(); end if;
  if p_what ~ '^brand [0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$' then return g.list_brand(substr(p_what, 7)::uuid); end if;
  raise exception 'bad_call';
end
$$;

-- An editor has tasks: their own, on brands they cut, and nothing else in here.
create or replace function g.thing_may(me g.people, i g.things, p_what text, d jsonb) returns boolean language plpgsql stable security definer set search_path = '' as $$
begin
  if not g.boss(me) then
    return coalesce(me.side = 'gecko' and i.kind = 'task' and (case when i.data = '{}' then true else i.data->>'who' = me.id::text end) and (not d ? 'who' or d->>'who' = me.id::text) and (i.data ? 'who' or d ? 'who'), false);
  end if;
  if i.kind = 'doc' then
    if i.data ? 'number' and (p_what = 'item_drop' or exists (select 1 from jsonb_object_keys(d) k where k not in ('kind', 'state', 'paid', 'note', 'costs'))) then raise exception 'not_now'; end if;
    if not i.data ? 'number' and (d ? 'number' or d ? 'state' or d ? 'paid') then raise exception 'bad_call'; end if;
  end if;
  return true;
end
$$;
create or replace function g.thing_check(i g.things) returns void language plpgsql stable security definer set search_path = '' as $$
begin
  if i.kind = 'ask' and (i.month_id is null or not exists (select 1 from g.things y where y.id = (i.data->>'who')::uuid and y.kind in ('person', 'place'))) then raise exception 'not_found'; end if;
  if i.kind = 'brand' and i.id is distinct from i.brand_id then raise exception 'bad_call'; end if;
  if i.kind = 'task' and i.data ? 'who' and not exists (select 1 from g.people p where p.id = (i.data->>'who')::uuid and p.side = 'gecko' and not p.gone) then raise exception 'not_found'; end if;
  if i.data ? 'photos' and exists (select 1 from jsonb_array_elements_text(i.data->'photos') p where not exists (select 1 from g.files f where f.id = p::uuid and f.kind = 'photo' and f.on_id = i.id and f.done_at is not null and not f.gone)) then raise exception 'needs_files'; end if;
  if i.data ? 'receipt' and not exists (select 1 from g.files f where f.id = (i.data->>'receipt')::uuid and f.kind = 'receipt' and f.on_id = i.id and f.done_at is not null and not f.gone) then raise exception 'needs_files'; end if;
  if i.data ? 'money' and not exists (select 1 from g.money y where y.id = (i.data->>'money')::uuid and y.month_id = i.month_id) then raise exception 'not_found'; end if;
end
$$;

-- What a month says about its brand: the logo for everybody in it, and how it speaks for whoever makes it.
alter function g.month(uuid) rename to month_docs;
create function g.month(p_month uuid) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare x jsonb := g.month_docs(p_month); d jsonb;  -- asks who is there, and refuses
begin
  select t.data into d from g.things t where t.id = (x->'brand'->>'id')::uuid and t.kind = 'brand' and not t.gone;
  if d is null then return x; end if;
  return x || jsonb_build_object('brand', (x->'brand') || jsonb_strip_nulls(jsonb_build_object('logo', d->'logo', 'voice', d->'voice', 'dos', d->'dos', 'donts', d->'donts')));
end
$$;
-- For whoever writes to clients: a number for each brand, wherever somebody left one.
alter function g.home() rename to home_book;
create function g.home() returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare x jsonb := g.home_book();
begin
  if not g.boss(g.me()) then return x; end if;
  return x || jsonb_build_object('reach', (select coalesce(jsonb_object_agg(b.id, jsonb_strip_nulls(jsonb_build_object('who', f->'who', 'phone', f->'phone', 'logo', f->'logo'))), '{}') from g.brands b, lateral g.brand_facts(b.id) f where not b.gone));
end
$$;

-- ---------- the website ----------
alter table g.leads add column source text not null default '';
create table g.web (id text primary key, lead_id uuid not null references g.leads(id), at timestamptz not null default clock_timestamp());
alter table g.web enable row level security;
revoke all on table g.web from public, authenticated, anon;
create or replace function g.lead_row(l g.leads) returns jsonb language sql stable set search_path = '' as $$
  select jsonb_build_object('id', l.id, 'name', l.name, 'kind', l.kind, 'niche', l.niche, 'area', l.area, 'phone', l.phone, 'email', l.email, 'ig', l.ig, 'offer', l.offer, 'rank', l.rank, 'fit', l.fit,
    'stage', l.stage, 'step', l.step, 'steps', jsonb_array_length(l.words), 'due', l.due, 'owner', l.owner_id, 'moved_at', l.moved_at) || case when l.source = '' then '{}'::jsonb else jsonb_build_object('source', l.source) end
$$;
create function g.digits(p text) returns text language sql immutable set search_path = '' as $$ select right(regexp_replace(coalesce(p, ''), '\D', '', 'g'), 8) $$;
-- Every message the website kept and nobody has here yet. Says how many came in.
create function g.web_in() returns int language plpgsql security definer set search_path = '' as $$
declare w record; l g.leads; f uuid; n int := 0; told jsonb; said text; k text; v jsonb;
begin
  if to_regclass('public.leads') is null then return 0; end if;
  select p.id into f from g.people p where p.role = 'founder' and not p.gone order by p.id limit 1;
  if f is null then return 0; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('g.web', 17));
  for w in execute $q$ select x.id, x.brand, x.contact, coalesce(x.whatsapp, x.phone, '') phone, x.sector, x.pack, x.extra, x.created_at from public.leads x
      where x.channel = 'Website' and x.extra->>'source' = 'website' and x.stage = 'prospect' and x.created_at > now() - interval '60 days' and not exists (select 1 from g.web y where y.id = x.id) order by x.created_at, x.id $q$ loop
    said := left(trim(coalesce(w.extra->>'message', '')), 2000);
    told := '[]';
    if said <> '' then told := told || jsonb_build_object('what', 'Message', 'text', said); end if;
    if coalesce(w.pack, '') <> '' then told := told || jsonb_build_object('what', 'Plan', 'text', w.pack); end if;
    if jsonb_typeof(w.extra->'answers') = 'object' then
      for k, v in select * from jsonb_each(w.extra->'answers') order by 1 limit 20 loop
        said := left(trim(case jsonb_typeof(v) when 'string' then v#>>'{}' when 'array' then (select string_agg(y#>>'{}', ', ') from jsonb_array_elements(v) y) else v::text end), 600);
        if coalesce(said, '') <> '' then told := told || jsonb_build_object('what', left(initcap(replace(k, '_', ' ')), 60), 'text', said); end if;
      end loop;
    end if;
    select * into l from g.leads y where not y.gone and y.stage <> 'lost' and ((length(g.digits(w.phone)) = 8 and g.digits(y.phone) = g.digits(w.phone)) or (coalesce(w.contact, '') <> '' and lower(y.email) = lower(w.contact))) order by y.moved_at desc limit 1 for update;
    if l.id is null then
      insert into g.leads (id, name, niche, phone, email, who, stage, due, source, facts, at, moved_at)
        values (gen_random_uuid(), w.brand, coalesce(w.sector, ''), w.phone, coalesce(w.contact, ''), coalesce(w.extra->>'person', ''), 'answered', g.today(), 'website', told, w.created_at, w.created_at) returning * into l;
    else
      -- They wrote to us: it is our move now, whatever we were waiting for. A client stays a client.
      update g.leads set facts = case when length((facts || told)::text) <= 19000 then facts || told else facts end, due = g.today(), source = case when source = '' then 'website' else source end, moved_at = clock_timestamp(), rev = rev + 1,
        stage = case when stage in ('found', 'ready', 'waiting') then 'answered' else stage end where id = l.id;
    end if;
    insert into g.lead_log (id, lead_id, person_id, what, text, at) values (gen_random_uuid(), l.id, f, 'web', left(coalesce(w.extra->>'message', ''), 4000), w.created_at);
    insert into g.web (id, lead_id) values (w.id, l.id);
    n := n + 1;
  end loop;
  if n > 0 then perform g.ping_leads(); end if;
  return n;
end
$$;
-- What came from the website: the new ones land now, and how many people looked.
create function public.next_web() returns jsonb language plpgsql security definer set search_path = '' as $$
declare me g.people := g.me(); n int; seen jsonb := '{}';
begin
  if me.id is null then raise exception 'sign_in'; end if;
  if not g.boss(me) then raise exception 'not_you'; end if;
  n := g.web_in();
  if to_regclass('public.site_events') is not null then
    execute $q$ select jsonb_build_object('today', coalesce(sum(count) filter (where kind = 'view' and day = current_date), 0), 'week', coalesce(sum(count) filter (where kind = 'view'), 0), 'talks', coalesce(sum(count) filter (where kind = 'wa_click'), 0)) from public.site_events where day > current_date - 7 $q$ into seen;
  end if;
  return seen || jsonb_build_object('came', n, 'waiting', (select count(*) from g.leads l where not l.gone and l.source = 'website' and l.stage = 'answered' and l.due <= g.today()));
end
$$;
revoke all on function public.next_web() from public, anon, authenticated;
grant execute on function public.next_web() to authenticated;

-- ---------- the press ----------
alter function g.press(uuid, text, uuid, text, jsonb) rename to press_money;
create function g.press(p_id uuid, p_what text, p_on uuid, p_seen text default null, p_data jsonb default '{}') returns jsonb
language plpgsql security definer set search_path = '' as $$
declare me g.people := g.me(); e g.events; b g.brands; nm text; undoing boolean := false;
begin
  if p_what = 'undo' then select * into e from g.events where id = p_on; undoing := coalesce(e.what = 'brand_name', false); end if;
  if p_what is distinct from 'brand_name' and not undoing then return g.press_money(p_id, p_what, p_on, p_seen, p_data); end if;
  if me.id is null then raise exception 'sign_in'; end if;
  if p_id is null or p_on is null then raise exception 'bad_call'; end if;
  if not g.boss(me) then raise exception 'not_you'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_id::text, 0));
  if exists (select 1 from g.events y where y.id = p_id) then return '{}'; end if;
  if undoing and (e.person_id <> me.id or e.undone or e.at < clock_timestamp() - interval '10 minutes' or exists (select 1 from g.events y where y.brand_id = e.brand_id and y.what = 'brand_name' and y.n > e.n and not y.undone)) then raise exception 'nothing_to_undo'; end if;
  select * into b from g.brands where id = case when undoing then e.brand_id else p_on end and not gone for update;
  if b.id is null then raise exception 'not_found'; end if;
  nm := case when undoing then e.was->>'name' else trim(coalesce(p_data->>'name', '')) end;
  if length(nm) not between 1 and 160 then raise exception 'needs_words'; end if;
  update g.brands set name = nm where id = b.id;
  if undoing then update g.events set undone = true where id = e.id; end if;
  insert into g.events (id, person_id, brand_id, what, data, was, now) values (p_id, me.id, b.id, case when undoing then 'undo' else 'brand_name' end, jsonb_build_object('name', nm), jsonb_build_object('name', b.name), jsonb_build_object('name', nm));
  perform g.ping(b.id, array['gecko', 'client']); perform g.ping_leads();
  return '{}';
end
$$;

revoke all on function g.brand_facts(uuid), g.list_brands(), g.list_brand(uuid), g.list_tasks(), g.web_in(), g.digits(text), g.month(uuid), g.month_docs(uuid), g.home(), g.home_book(), g.press(uuid, text, uuid, text, jsonb), g.press_money(uuid, text, uuid, text, jsonb) from public, authenticated, anon;
grant execute on function g.press(uuid, text, uuid, text, jsonb), g.home(), g.month(uuid) to authenticated;

-- ==== 202612290018_next_results.sql ====
-- The new Gecko app, results: what a reel did, what a month did, and what our formats and first lines learn from it.
--
-- 1. Numbers are typed or pasted by the founder or the producer, seven and thirty days after a reel went online. One set for each
--    age, place and start of a reel.
-- 2. A client reads them once their month's report was given, and never before: until then the month says nothing about them.
-- 3. A format can be our own: a reel, with its words taken out or left in.
-- 4. What a client's own page needs besides: the address of their shoot, and who else can open their month.

create or replace function g.thing_spec(p_kind text) returns jsonb language sql immutable set search_path = '' as $$
  select case p_kind
    when 'person' then '{"name": "t120!", "is": "some:model|actor|ugc|voice|host|extra|crew", "gender": "one:woman|man|other", "age": "one:kid|teen|18|25|35|45|60", "speaks": "some:tunisian|french|english|arabic|italian|german|spanish", "craft": "some:camera|direct|edit|light|sound|makeup|hair|style|photo|design|motion|drone|assist|write", "height": "i250", "sizes": "t60", "reach": "i100000000", "rights": "t300", "works": "urls", "stand": "one:new|talking|ready|no", "pic": "link", "old": "ts", "role": "t120", "phone": "t60", "email": "t160", "ig": "t160", "link": "link", "city": "t80", "price": "n", "per": "one:hour|half|day|shoot|week|item", "rating": "i5", "tags": "ts", "note": "t4000", "photo": "photo", "photos": "us", "busy": "days"}'
    when 'place' then '{"name": "t120!", "type": "one:studio|home|shop|cafe|restaurant|outdoor|office|rental|other", "has": "some:daylight|kitchen|white|green|makeup|parking|quiet|power|garden|sea|lift|wifi", "size": "t60", "hours": "t120", "rules": "t1000", "works": "urls", "stand": "one:new|talking|ready|no", "pic": "link", "old": "ts", "role": "t120", "phone": "t60", "contact": "t120", "ig": "t160", "link": "link", "map": "link", "city": "t80", "address": "t400", "price": "n", "per": "one:hour|half|day|shoot|week|item", "rating": "i5", "light": "t400", "tags": "ts", "note": "t4000", "photo": "photo", "photos": "us", "busy": "days"}'
    when 'gear' then '{"name": "t120!", "house": "u", "pic": "link", "old": "ts", "role": "t120", "from": "t120", "phone": "t60", "link": "link", "count": "i10000", "price": "n", "per": "one:hour|half|day|shoot|week|item", "rating": "i5", "note": "t4000", "photo": "photo", "photos": "us"}'
    when 'ask' then '{"who": "u!", "words": "t500", "state": "one:yes|no", "answer": "t1000", "by": "t120", "at": "t40"}'
    -- day: when it is due. paid: the day it moved. who: from whom or to whom. cost: the cost of a shoot it pays.
    when 'line' then '{"dir": "one:in|out!", "label": "t200!", "amount": "n!", "paid": "d", "who": "t160", "book": "u", "cost": "u", "cat": "one:shoot|edit|crew|place|gear|travel|food|props|app|ads|office|other", "how": "one:cash|transfer|cheque|card|other", "ref": "t80", "receipt": "u", "note": "t2000", "old": "ts"}'
    when 'doc' then '{"type": "one:quote|invoice!", "lang": "one:fr|en!", "number": "t20", "state": "one:sent|paid|yes|no|void", "title": "t160!", "to": "t200!", "address": "t400", "contact": "t200", "intro": "t1000", "lines": "lines", "less": "n", "more": "costs", "until": "d", "inside": "t1000", "outside": "t1000", "terms": "t1000", "seller": "t1000", "paid": "d", "money": "u", "costs": "costs", "note": "t2000", "old": "ts"}'
    when 'plan' then '{"name": "t120!", "name_fr": "t120", "words": "t600", "words_fr": "t600", "price": "n!", "deposit": "n", "reels": "i200", "off": "b"}'
    when 'rate' then '{"label": "t120!", "amount": "n!", "per": "one:day|reel|month|shoot"}'
    when 'studio' then '{"goal": "n", "days": "i90", "valid": "i90", "seller": "t1000", "seller_en": "t1000", "terms": "t1000", "terms_en": "t1000"}'
    -- A brand has the id of its brand: there is one of these each.
    when 'brand' then '{"who": "t120", "phone": "t60", "email": "t160", "ig": "t160", "site": "link", "city": "t80", "address": "t400", "about": "t2000", "voice": "t2000", "dos": "t2000", "donts": "t2000", "note": "t4000", "logo": "photo"}'
    -- who: somebody at Gecko. day: by when. last: the day it was done before it came back. nudge: the message to a client it was.
    when 'task' then '{"title": "t200!", "who": "u", "at": "h", "done": "d", "by": "t120", "every": "one:day|week|two|month", "last": "d", "nudge": "t80", "note": "t2000"}'
    -- What a reel did. at: seven days or thirty after it went online. hook: which of its two starts. day: when it went online.
    when 'result' then '{"at": "one:7|30!", "views": "i2000000000", "reach": "i2000000000", "likes": "i2000000000", "comments": "i2000000000", "saves": "i2000000000", "shares": "i2000000000", "follows": "i2000000000", "watch": "n", "hook": "one:a|b", "where": "one:instagram|tiktok|facebook|youtube|other", "link": "link", "note": "t1000"}'
    -- One for each month, with its id. given: the day the client could open it.
    when 'report' then '{"words": "t4000", "next": "t4000", "given": "d"}'
    -- A format of ours, made out of a reel.
    when 'format' then '{"name": "t120!", "line": "t600", "why": "t600", "seconds": "i600", "reel_kind": "one:reel|carousel|photos", "lines": "script!"}'
  end::jsonb
$$;
create or replace function g.thing_check(i g.things) returns void language plpgsql stable security definer set search_path = '' as $$
begin
  if i.kind = 'ask' and (i.month_id is null or not exists (select 1 from g.things y where y.id = (i.data->>'who')::uuid and y.kind in ('person', 'place'))) then raise exception 'not_found'; end if;
  if i.kind = 'brand' and i.id is distinct from i.brand_id then raise exception 'bad_call'; end if;
  if i.kind = 'task' and i.data ? 'who' and not exists (select 1 from g.people p where p.id = (i.data->>'who')::uuid and p.side = 'gecko' and not p.gone) then raise exception 'not_found'; end if;
  if i.kind = 'report' and i.id is distinct from i.month_id then raise exception 'bad_call'; end if;
  if i.kind = 'result' then
    if i.reel_id is null or not exists (select 1 from g.reels r where r.id = i.reel_id and r.step = 'live') then raise exception 'not_now'; end if;
    if exists (select 1 from g.things y where y.kind = 'result' and not y.gone and y.id <> i.id and y.reel_id = i.reel_id and y.data->>'at' = i.data->>'at' and coalesce(y.data->>'hook', '') = coalesce(i.data->>'hook', '') and coalesce(y.data->>'where', '') = coalesce(i.data->>'where', '')) then raise exception 'exists'; end if;
  end if;
  if i.data ? 'photos' and exists (select 1 from jsonb_array_elements_text(i.data->'photos') p where not exists (select 1 from g.files f where f.id = p::uuid and f.kind = 'photo' and f.on_id = i.id and f.done_at is not null and not f.gone)) then raise exception 'needs_files'; end if;
  if i.data ? 'receipt' and not exists (select 1 from g.files f where f.id = (i.data->>'receipt')::uuid and f.kind = 'receipt' and f.on_id = i.id and f.done_at is not null and not f.gone) then raise exception 'needs_files'; end if;
  if i.data ? 'money' and not exists (select 1 from g.money y where y.id = (i.data->>'money')::uuid and y.month_id = i.month_id) then raise exception 'not_found'; end if;
end
$$;
create or replace function g.thing_tell(i g.things) returns void language plpgsql security definer set search_path = '' as $$
begin
  if i.brand_id is not null then perform g.ping(i.brand_id, case when i.kind in ('ask', 'report', 'brand') or (i.kind = 'doc' and i.data ? 'number') or (i.kind = 'result' and exists (select 1 from g.things p where p.id = i.month_id and p.kind = 'report' and not p.gone and p.data ? 'given')) then array['gecko', 'client'] else array['gecko'] end); end if;
  perform g.ping_leads();
end
$$;

-- What one reel did, for its month's report. The note stays with us.
create function g.results_for(me g.people, p_month uuid) returns jsonb language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg((case when me.side = 'gecko' then i.data else i.data - 'note' end) || jsonb_build_object('id', i.id, 'reel', i.reel_id, 'day', i.day) order by i.made_at, i.id), '[]') from g.things i where i.kind = 'result' and i.month_id = p_month and not i.gone
$$;
-- Every reel that is online, with its first lines, and every number we have.
create function g.list_results() returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare me g.people := g.me();
begin
  if me.id is null then raise exception 'sign_in'; end if;
  if not g.boss(me) then raise exception 'not_you'; end if;
  return jsonb_build_object('what', 'results', 'today', g.today(),
    'items', (select coalesce(jsonb_agg(g.thing_row(i) order by i.made_at, i.id), '[]') from g.things i left join g.months m on m.id = i.month_id where i.kind in ('result', 'report') and not i.gone and not coalesce(m.gone, false)),
    'reels', (select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'month', m.id, 'month_name', m.name, 'brand', r.brand_id, 'kind', r.kind, 'format', r.format, 'day', (r.since at time zone 'Africa/Tunis')::date,
        'title', coalesce((select l.text from g.lines l where l.reel_id = r.id and l.kind = 'title' and not l.gone order by l.pos limit 1), ''),
        'hooks', (select coalesce(jsonb_agg(l.text order by l.pos, l.id), '[]') from g.lines l where l.reel_id = r.id and l.kind = 'hook' and not l.gone and trim(l.text) <> ''),
        'two', exists (select 1 from g.versions v where v.reel_id = r.id and v.what = 'cut' and v.content ? 'b')) order by r.since desc, r.id), '[]')
      from g.reels r join g.months m on m.id = r.month_id where r.step = 'live' and not r.gone and not m.gone));
end
$$;
-- Formats of our own, for whoever writes, and what each format did so far: how many reels, and their views.
create function g.list_formats() returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare me g.people := g.me();
begin
  if me.id is null then raise exception 'sign_in'; end if;
  if not g.boss(me) then raise exception 'not_you'; end if;
  return jsonb_build_object('what', 'formats', 'today', g.today(),
    'items', (select coalesce(jsonb_agg(g.thing_row(i) order by lower(i.data->>'name'), i.id), '[]') from g.things i where i.kind = 'format' and not i.gone),
    'did', (select coalesce(jsonb_object_agg(z.format, z.did), '{}') from (select y.format, jsonb_agg(y.views order by y.views) did from (
        select distinct on (r.id) r.id, r.format, (i.data->>'views')::bigint views from g.things i join g.reels r on r.id = i.reel_id where i.kind = 'result' and not i.gone and not r.gone and r.format is not null and i.data ? 'views' order by r.id, (i.data->>'at')::int desc, (i.data->>'views')::bigint desc) y group by y.format) z));
end
$$;
create or replace function g.list(p_what text) returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  if p_what = 'book' then return g.list_book(); end if;
  if p_what = 'money' then return g.list_money(); end if;
  if p_what = 'tasks' then return g.list_tasks(); end if;
  if p_what = 'brands' then return g.list_brands(); end if;
  if p_what = 'results' then return g.list_results(); end if;
  if p_what = 'formats' then return g.list_formats(); end if;
  if p_what ~ '^brand [0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$' then return g.list_brand(substr(p_what, 7)::uuid); end if;
  raise exception 'bad_call';
end
$$;

alter function g.month(uuid) rename to month_brand;
create function g.month(p_month uuid) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare x jsonb := g.month_brand(p_month); me g.people := g.me(); r jsonb; d g.days;  -- asks who is there, and refuses
begin
  select i.data into r from g.things i where i.id = p_month and i.kind = 'report' and not i.gone;
  if g.boss(me) or (me.side = 'client' and r ? 'given') then x := x || jsonb_build_object('report', coalesce(r, '{}'), 'results', g.results_for(me, p_month)); end if;
  -- The day we film them has a page of its own at Gecko. Its address is all a client needs of it.
  if jsonb_typeof(x->'shoot') = 'object' then
    select y.* into d from g.days y where not y.gone and y.day = (x->'shoot'->>'day')::date and exists (select 1 from g.day_reels q join g.reels z on z.id = q.reel_id where q.day_id = y.id and not q.gone and z.month_id = p_month) order by y.made_at limit 1;
    if d.id is not null then x := x || jsonb_build_object('shoot', (x->'shoot') || jsonb_strip_nulls(jsonb_build_object('address', nullif(d.address, ''), 'map', nullif(d.map, '')))); end if;
  end if;
  if me.side = 'client' then
    x := x || jsonb_build_object('with', (select coalesce(jsonb_agg(jsonb_build_object('name', p.name, 'me', p.id = me.id, 'decides', s.decides, 'money', s.money) order by p.id <> me.id, lower(p.name)), '[]') from g.seats s join g.people p on p.id = s.person_id where s.brand_id = (x->'brand'->>'id')::uuid and p.side = 'client' and not p.gone));
  end if;
  return x;
end
$$;

revoke all on function g.thing_spec(text), g.thing_check(g.things), g.thing_tell(g.things), g.results_for(g.people, uuid), g.list_results(), g.list_formats(), g.list(text), g.month(uuid), g.month_brand(uuid) from public, authenticated, anon;
grant execute on function g.month(uuid) to authenticated;
