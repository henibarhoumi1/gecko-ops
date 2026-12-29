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
    if i.data ? 'number' and (p_what = 'item_drop' or exists (select 1 from jsonb_object_keys(d) k where k not in ('kind', 'state', 'paid', 'note', 'costs', 'money', 'month', 'brand'))) then raise exception 'not_now'; end if;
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
