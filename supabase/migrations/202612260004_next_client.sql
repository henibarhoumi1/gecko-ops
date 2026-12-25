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
