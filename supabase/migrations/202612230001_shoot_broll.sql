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
