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
