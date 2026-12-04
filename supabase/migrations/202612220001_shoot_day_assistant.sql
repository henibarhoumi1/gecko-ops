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
