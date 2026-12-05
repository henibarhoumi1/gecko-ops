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
