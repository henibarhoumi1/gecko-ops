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
            -- Taken back, with what it was before: that many tries, not one more.
            on conflict (day_id, shot_id) do update set state = excluded.state, takes = case when d ? 'takes' then least(greatest((d->>'takes')::int, 0), y.takes) else y.takes + excluded.takes end, at = excluded.at, by_id = excluded.by_id returning * into s;
        elsif d->>'state' <> '' and not d ? 'takes' then update g.day_shots y set takes = y.takes + 1 where y.day_id = x.id and y.shot_id = shot returning * into s; end if;
        nw := jsonb_build_object('shot', shot, 'state', s.state, 'takes', s.takes);
        if x.state = 'plan' and s.state <> '' then update g.days set state = 'on', began = coalesce(began, made) where id = x.id; end if;
      else
        if (d->>'gone')::boolean then
          goal := 'note ' || (d->>'id'); was := '{"gone": false}'; nw := jsonb_build_object('note', d->>'id');
          update g.day_notes set gone = true where id = (d->>'id')::uuid and day_id = x.id and not gone;
          if not found then raise exception 'not_found'; end if;
        else
        goal := 'note ' || p_id;
        if trim(coalesce(d->>'text', '')) = '' then raise exception 'needs_words'; end if;
        insert into g.day_notes (id, day_id, shot_id, reel_id, text, at, by_id) values (p_id, x.id, shot, reel, trim(d->>'text'), made, me.id); nw := jsonb_build_object('note', p_id);
        end if;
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
      elsif old.what = 'shot_note' then update g.day_notes set gone = old.was is null where id = (old.now->>'note')::uuid;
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
