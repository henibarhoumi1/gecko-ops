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
