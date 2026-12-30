-- The new Gecko app: who opened a delivery, when, on what, for how long, and what they watched.
--
-- 1. A visit has no name and no place. What is kept is the kind of device, the times, and what was opened. No address of a connection, no city,
--    nothing that says who somebody is, and nothing that ties two visits together.
-- 2. Gecko's own visits are never written down: whoever is signed in as Gecko is told no, and the browser stops telling.
-- 3. The browser sends a visit as it stands, again and again. The same news twice changes nothing, and an older one never takes anything back.
-- 4. Everything that comes in here comes from outside: numbers are held to what is possible, and words are cut short.
-- 5. Only the founder reads it.

-- A delivery that was here before today says since when it is counted.
alter table g.deliveries add column counted_from timestamptz not null default clock_timestamp();

create table g.delivery_visits (
  id uuid primary key, delivery_id uuid not null references g.deliveries(id), at timestamptz not null, last_at timestamptz not null,
  stay int not null default 0 check (stay >= 0),   -- seconds with the page in front of them
  nth int not null default 0 check (nth >= 0),     -- how many times that browser had it open, this one counted. 0 where it can't tell
  device jsonb not null default '{}' check (jsonb_typeof(device) = 'object')
);
create index on g.delivery_visits (delivery_id, at desc);
create table g.delivery_looks (
  visit_id uuid not null references g.delivery_visits(id), item text not null check (length(item) <= 40), kind text not null check (kind in ('video', 'ad', 'invoice', 'broll', 'finals')),
  first_at timestamptz not null, last_at timestamptz not null, n int not null default 0 check (n >= 0),   -- times it was started, or opened
  sec int not null default 0 check (sec >= 0), part int not null default 0 check (part between 0 and 100),  -- seconds played, and how much of the video that covers
  bad boolean not null default false,  -- they pressed play and it never started
  primary key (visit_id, item)
);
alter table g.delivery_visits enable row level security;
alter table g.delivery_looks enable row level security;
revoke all on table g.delivery_visits, g.delivery_looks from public, authenticated, anon;

create function g.count_in(x jsonb, p_most int) returns int language sql immutable set search_path = '' as $$
  select case when jsonb_typeof(x) = 'number' then least(greatest(floor((x #>> '{}')::numeric), 0), p_most)::int else 0 end
$$;
create function g.device_in(x jsonb) returns jsonb language sql immutable set search_path = '' as $$
  select jsonb_build_object('kind', case when x->>'kind' in ('phone', 'tablet', 'computer') then x->>'kind' end, 'w', g.count_in(x->'w', 20000), 'h', g.count_in(x->'h', 20000))
    || (select jsonb_object_agg(k, left(regexp_replace(coalesce(x->>k, ''), '[^A-Za-z0-9 ._()+-]', '', 'g'), 40)) from unnest(array['system', 'browser', 'model']) k)
$$;

-- ---------- the client's browser tells ----------
-- True: it is counted. False: it isn't, and there is no need to tell any more.
create function g.delivery_seen(p_code text, p_visit uuid, p_data jsonb) returns boolean language plpgsql security definer set search_path = '' as $$
declare d g.deliveries; v g.delivery_visits; me g.people := g.me(); f g.delivery_files; it record; t timestamptz := clock_timestamp();
  s int; k text; was int; had boolean; news boolean := false;
begin
  if p_visit is null or jsonb_typeof(p_data) is distinct from 'object' or length(p_data::text) > 60000 then raise exception 'bad_call'; end if;
  if me.side is not distinct from 'gecko' then return false; end if;
  select * into d from g.deliveries where code = p_code and not closed;
  if d.id is null then return false; end if;
  s := g.count_in(p_data->'stay', 86400);
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_visit::text, 30));
  select * into v from g.delivery_visits where id = p_visit for update;
  if v.id is null then
    -- Somebody who plays with the address can't fill the database.
    if (select count(*) from g.delivery_visits y where y.delivery_id = d.id) >= 5000 then return false; end if;
    insert into g.delivery_visits (id, delivery_id, at, last_at, stay, nth, device)
      values (p_visit, d.id, t - make_interval(secs => least(s, 3600)), t, least(s, 3600), g.count_in(p_data->'nth', 100000), g.device_in(coalesce(p_data->'device', '{}')));
    news := true;
  elsif v.delivery_id <> d.id then return false;
  else
    -- Nobody stays longer than the time that went by.
    update g.delivery_visits set last_at = t, stay = greatest(stay, least(s, extract(epoch from t - at)::int + 5)), device = g.device_in(coalesce(p_data->'device', device)) where id = v.id;
  end if;

  if jsonb_typeof(p_data->'items') = 'object' then
    for it in select key, value from jsonb_each(p_data->'items') limit 250 loop
      if it.key = 'broll' and d.broll <> '' then k := 'broll';
      elsif it.key = 'finals' and d.paid_at is not null then k := 'finals';
      elsif it.key ~ '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$' then
        select * into f from g.delivery_files where id = it.key::uuid and delivery_id = d.id;
        continue when f.id is null; k := f.kind;
      else continue; end if;
      was := g.count_in(it.value->'n', 10000); had := coalesce(it.value->'bad' = 'true', false) and was = 0;
      continue when was = 0 and not had;
      if was > coalesce((select l.n from g.delivery_looks l where l.visit_id = p_visit and l.item = it.key), 0) then news := true; end if;
      insert into g.delivery_looks as l (visit_id, item, kind, first_at, last_at, n, sec, part, bad)
        values (p_visit, it.key, k, t, t, was, g.count_in(it.value->'sec', 86400), g.count_in(it.value->'part', 100), had)
        on conflict (visit_id, item) do update set last_at = case when excluded.n > l.n then t else l.last_at end, n = greatest(l.n, excluded.n), sec = greatest(l.sec, excluded.sec),
          part = greatest(l.part, excluded.part), bad = excluded.bad and l.n = 0;
    end loop;
  end if;
  if news then perform g.ping_leads(); end if;  -- the founder's page, if it is open, reads again
  return true;
end
$$;

-- ---------- the founder reads ----------
create function g.delivery_visits(p_id uuid) returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  if not g.delivers() then raise exception 'not_you'; end if;
  if not exists (select 1 from g.deliveries d where d.id = p_id) then raise exception 'not_found'; end if;
  return (select jsonb_build_object('n', count(*), 'stay', coalesce(sum(v.stay), 0), 'devices', count(*) filter (where v.nth = 1), 'unsure', count(*) filter (where v.nth = 0)) from g.delivery_visits v where v.delivery_id = p_id)
    || jsonb_build_object(
      'items', (select coalesce(jsonb_agg(x), '[]') from (select l.item, l.kind, sum(l.n) n, sum(l.sec) sec, max(l.part) part, bool_or(l.bad) bad, max(l.last_at) last
          from g.delivery_looks l join g.delivery_visits v on v.id = l.visit_id where v.delivery_id = p_id group by l.item, l.kind) x),
      'list', (select coalesce(jsonb_agg(jsonb_build_object('id', v.id, 'at', v.at, 'last', v.last_at, 'stay', v.stay, 'nth', v.nth, 'device', v.device,
            'looks', (select coalesce(jsonb_agg(jsonb_build_object('item', l.item, 'kind', l.kind, 'title', coalesce((select f.title from g.delivery_files f where f.id::text = l.item), ''), 'first', l.first_at, 'last', l.last_at,
                'n', l.n, 'sec', l.sec, 'part', l.part, 'bad', l.bad) order by l.first_at, l.item), '[]') from g.delivery_looks l where l.visit_id = v.id)) order by v.at desc), '[]')
          from (select * from g.delivery_visits y where y.delivery_id = p_id order by y.at desc limit 300) v));
end
$$;
-- The list says the two things he asks first: how often it was opened, and how many of the videos that are on it were played.
create or replace function g.deliveries() returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  if not g.delivers() then raise exception 'not_you'; end if;
  return jsonb_build_object('used', g.delivery_room(), 'list', (select coalesce(jsonb_agg(jsonb_build_object('id', d.id, 'code', d.code, 'name', d.name, 'title', d.title, 'lang', d.lang, 'due', d.due, 'had', d.had, 'had_on', d.had_on,
      'broll', d.broll, 'finals', d.finals, 'paid_at', d.paid_at, 'closed', d.closed, 'at', d.at,
      'seen', (select jsonb_build_object('n', count(*), 'last', max(v.at), 'from', case when d.counted_from > d.at + interval '1 minute' then d.counted_from end,
          'watched', (select count(*) from g.delivery_files f where f.delivery_id = d.id and f.kind = 'video' and not f.gone
            and exists (select 1 from g.delivery_looks l join g.delivery_visits y on y.id = l.visit_id where y.delivery_id = d.id and l.item = f.id::text and l.n > 0)))
        from g.delivery_visits v where v.delivery_id = d.id),
      'files', (select coalesce(jsonb_agg(g.delivery_file_row(f) || jsonb_build_object('size', f.size, 'pos', f.pos, 'gone', f.gone) order by f.pos, f.at, f.id), '[]') from g.delivery_files f where f.delivery_id = d.id and f.file <> '')) order by d.at desc), '[]')
    from g.deliveries d));
end
$$;

revoke all on function g.count_in(jsonb, int), g.device_in(jsonb), g.delivery_seen(text, uuid, jsonb), g.delivery_visits(uuid), g.deliveries() from public, authenticated, anon;
create function public.delivery_seen(p_code text, p_visit uuid, p_data jsonb) returns boolean language sql security definer set search_path = '' as $$ select g.delivery_seen(p_code, p_visit, p_data) $$;
create function public.next_delivery_visits(p_id uuid) returns jsonb language sql stable security definer set search_path = '' as $$ select g.delivery_visits(p_id) $$;
revoke all on function public.delivery_seen(text, uuid, jsonb), public.next_delivery_visits(uuid) from public, anon, authenticated;
-- The one door more for somebody signed out. It takes a visit in and gives nothing back but yes or no.
grant execute on function public.delivery_seen(text, uuid, jsonb) to anon, authenticated;
grant execute on function public.next_delivery_visits(uuid) to authenticated;
