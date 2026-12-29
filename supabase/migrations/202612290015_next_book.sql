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
        -- There is one of each of these, under an id of its own. Written again after it was taken back, it is there again.
        if i.kind in ('brand', 'report', 'studio') then i.gone := false; end if;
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
