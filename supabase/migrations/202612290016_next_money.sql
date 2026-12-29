-- The new Gecko app, finance: what came in and went out, what is owed, quotes and invoices with a number, and what a month leaves.
--
-- 1. A client's payments stay where they are (g.money, on their month): they open the shoot and the files. Everything else is a
--    line the studio writes down: a cost, somebody to pay, money from somewhere else.
-- 2. A quote or an invoice is a draft until it is given its number. From then on nothing in it changes: it is paid, answered, or
--    cancelled. Numbers follow each other without a hole, and go on from the live app's.
-- 3. No tax is worked out here. What the studio wants on a paper, it writes as a line of its own.
-- 4. Nobody but the founder and the producer reads any of it. A client reads their own papers, if they may see money.
-- The press learns doc_number and month_price.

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
  end::jsonb
$$;

-- What the studio starts with, until somebody changes it. The same ids each time, so a change lands on the same thing.
create function g.usual(p_kinds text[]) returns jsonb language sql stable security definer set search_path = '' as $$
  with x(n, kind, data) as (values
    (1, 'plan', '{"name": "The Test", "name_fr": "Le Test", "words": "3 reels and a carousel from one shoot", "words_fr": "3 reels et un carrousel en un tournage", "price": 1290, "deposit": 1290, "reels": 3}'::jsonb),
    (2, 'plan', '{"name": "Presence", "name_fr": "Présence", "words": "10 reels a month, two hooks each", "words_fr": "10 reels par mois, deux accroches chacun", "price": 2999, "deposit": 1499.5, "reels": 10}'),
    (3, 'plan', '{"name": "Growth", "name_fr": "Croissance", "words": "15 reels a month, two hooks each", "words_fr": "15 reels par mois, deux accroches chacun", "price": 3799, "deposit": 1899.5, "reels": 15}'),
    (4, 'plan', '{"name": "Ramadan pack", "name_fr": "Pack Ramadan", "words": "6 reels and 2 carousels from one shoot day", "words_fr": "6 reels et 2 carrousels en une journée", "price": 1990, "deposit": 995, "reels": 6}'),
    (5, 'plan', '{"name": "A shared shoot day", "name_fr": "Une journée partagée", "words": "2 reels, on a day with other brands", "words_fr": "2 reels, une journée avec d''autres marques", "price": 590, "deposit": 240, "reels": 2}'),
    (6, 'plan', '{"name": "A collaboration", "name_fr": "Une collaboration", "words": "4 reels, filmed in one morning", "words_fr": "4 reels, filmés en une matinée", "price": 490, "deposit": 490, "reels": 4}'),
    (11, 'rate', '{"label": "Assistant", "amount": 120, "per": "day"}'), (12, 'rate', '{"label": "Camera or director", "amount": 350, "per": "day"}'), (13, 'rate', '{"label": "Editing", "amount": 60, "per": "reel"}'),
    (20, 'studio', '{"goal": 3000, "days": 7, "valid": 14, "seller": "GECKO Creative Studio\nTunis", "seller_en": "GECKO Creative Studio\nTunis"}'))
  select coalesce(jsonb_agg(x.data || jsonb_build_object('id', ('00000000-0000-4000-9000-' || lpad(x.n::text, 12, '0'))::uuid, 'kind', x.kind, 'usual', true) order by x.n), '[]')
    from x where x.kind = any (p_kinds) and not exists (select 1 from g.things t where t.id = ('00000000-0000-4000-9000-' || lpad(x.n::text, 12, '0'))::uuid and (x.kind <> 'studio' or not t.gone))
$$;

create function g.doc_total(d jsonb) returns numeric language sql immutable set search_path = '' as $$
  select round(coalesce((select sum((x->>'qty')::numeric * (x->>'unit')::numeric) from jsonb_array_elements(coalesce(d->'lines', '[]')) x), 0) - coalesce((d->>'less')::numeric, 0)
    + coalesce((select sum((x->>'amount')::numeric) from jsonb_array_elements(coalesce(d->'more', '[]')) x), 0), 3)
$$;
-- The next number: GK-2027-004 for an invoice, GK-D-2027-004 for a quote. The live app's invoices are counted too.
create function g.doc_next(p_type text, p_day date) returns text language plpgsql stable security definer set search_path = '' as $$
declare head text := case p_type when 'quote' then 'GK-D-' else 'GK-' end || to_char(p_day, 'YYYY') || '-'; n int; m int;
begin
  select coalesce(max(substr(t.data->>'number', length(head) + 1)::int), 0) into n from g.things t where t.kind = 'doc' and t.data->>'number' ~ ('^' || head || '\d+$');
  if p_type = 'invoice' and exists (select 1 from information_schema.columns where table_schema = 'public' and table_name = 'invoices' and column_name = 'number') then
    execute 'select max(substr(number, length($1) + 1)::int) from public.invoices where number ~ (''^'' || $1 || ''\d+$'')' into m using head; n := greatest(n, coalesce(m, 0));
  end if;
  return head || lpad((n + 1)::text, 3, '0');
end
$$;

-- ---------- reading ----------
create function g.list_money() returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare me g.people := g.me();
begin
  if me.id is null then raise exception 'sign_in'; end if;
  if not g.boss(me) then raise exception 'not_you'; end if;
  return jsonb_build_object('what', 'money', 'today', g.today(),
    'items', (select coalesce(jsonb_agg(g.thing_row(i) order by i.day desc nulls first, i.made_at desc, i.id), '[]') from g.things i where i.kind in ('line', 'doc', 'plan', 'rate', 'studio') and not i.gone) || g.usual(array['plan', 'rate', 'studio']),
    'next', jsonb_build_object('invoice', g.doc_next('invoice', g.today()), 'quote', g.doc_next('quote', g.today())),
    -- What clients pay. A first half is due as soon as the month is open, the rest once there is something ready to take.
    'payments', (select coalesce(jsonb_agg(jsonb_build_object('id', y.id, 'month', m.id, 'brand', m.brand_id, 'name', m.name, 'label', y.label, 'amount', y.amount, 'paid', y.paid_on, 'made', m.at,
        'now', y.opens is distinct from 'files' or exists (select 1 from g.reels r where r.month_id = m.id and not r.gone and r.step in ('ready', 'live'))) order by m.at desc, y.opens = 'files', y.label), '[]')
      from g.money y join g.months m on m.id = y.month_id join g.brands b on b.id = m.brand_id where not m.gone and not b.gone and y.dir = 'in' and y.amount > 0),
    -- What each shoot costs, and the months that were on it.
    'shoots', (select coalesce(jsonb_agg(jsonb_build_object('id', d.id, 'day', d.day, 'title', d.title, 'split', d.split,
        'costs', (select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'label', t.data->>'label', 'amount', (t.data->>'amount')::numeric, 'brand', t.brand_id) order by t.pos, t.made_at), '[]') from g.day_things t where t.day_id = d.id and t.kind = 'cost' and not t.gone),
        'months', (select coalesce(jsonb_agg(jsonb_build_object('month', z.month_id, 'brand', z.brand_id, 'n', z.n)), '[]') from (select r.month_id, r.brand_id, count(*) n from g.day_reels q join g.reels r on r.id = q.reel_id where q.day_id = d.id and not q.gone and not r.gone group by 1, 2) z)) order by d.day desc), '[]')
      from g.days d where not d.gone and exists (select 1 from g.day_things t where t.day_id = d.id and t.kind = 'cost' and not t.gone)));
end
$$;
create or replace function g.list(p_what text) returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  if p_what = 'book' then return g.list_book(); end if;
  if p_what = 'money' then return g.list_money(); end if;
  raise exception 'bad_call';
end
$$;
-- A payment of nothing is no payment.
create or replace function g.money_for(me g.people, p_month uuid) returns jsonb language sql stable security definer set search_path = '' as $$
  select case when me.role in ('founder', 'producer') or exists (select 1 from g.seats s join g.months m on m.brand_id = s.brand_id where m.id = p_month and s.person_id = me.id and s.money and me.side = 'client') then
    (select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'label', x.label, 'amount', x.amount, 'paid_on', x.paid_on, 'opens', x.opens) order by x.opens desc nulls last, x.label), '[]') from g.money x where x.month_id = p_month and x.dir = 'in' and x.amount > 0) end
$$;
-- The papers of a month, once they have a number: what they say, and nothing Gecko wrote for itself.
create function g.docs_for(me g.people, p_month uuid) returns jsonb language sql stable security definer set search_path = '' as $$
  select case when g.boss(me) or exists (select 1 from g.seats s join g.months m on m.brand_id = s.brand_id where m.id = p_month and s.person_id = me.id and s.money and me.side = 'client') then
    (select coalesce(jsonb_agg((g.thing_row(i) - 'costs' - 'note' - 'old' - 'made') || jsonb_build_object('total', g.doc_total(i.data), 'paid', coalesce(i.data->>'paid', (select y.paid_on::text from g.money y where y.id = (i.data->>'money')::uuid))) order by i.day desc, i.data->>'number' desc), '[]')
      from g.things i where i.kind = 'doc' and i.month_id = p_month and not i.gone and i.data ? 'number' and i.data->>'state' is distinct from 'void') end
$$;
alter function g.month(uuid) rename to month_asks;
create function g.month(p_month uuid) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare x jsonb := g.month_asks(p_month);  -- asks who is there, and refuses
begin
  return x || jsonb_build_object('docs', g.docs_for(g.me(), p_month));
end
$$;

-- ---------- changing ----------
-- What has a number is out of our hands: it can be paid, answered or cancelled, and that is all.
create or replace function g.thing_may(me g.people, i g.things, p_what text, d jsonb) returns boolean language plpgsql stable security definer set search_path = '' as $$
begin
  if not g.boss(me) then return false; end if;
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
  if i.data ? 'photos' and exists (select 1 from jsonb_array_elements_text(i.data->'photos') p where not exists (select 1 from g.files f where f.id = p::uuid and f.kind = 'photo' and f.on_id = i.id and f.done_at is not null and not f.gone)) then raise exception 'needs_files'; end if;
  if i.data ? 'receipt' and not exists (select 1 from g.files f where f.id = (i.data->>'receipt')::uuid and f.kind = 'receipt' and f.on_id = i.id and f.done_at is not null and not f.gone) then raise exception 'needs_files'; end if;
  if i.data ? 'money' and not exists (select 1 from g.money y where y.id = (i.data->>'money')::uuid and y.month_id = i.month_id) then raise exception 'not_found'; end if;
end
$$;
create or replace function g.thing_tell(i g.things) returns void language plpgsql security definer set search_path = '' as $$
begin
  if i.brand_id is not null then perform g.ping(i.brand_id, case when i.kind = 'ask' or (i.kind = 'doc' and i.data ? 'number') then array['gecko', 'client'] else array['gecko'] end); end if;
  perform g.ping_leads();
end
$$;

alter function g.press(uuid, text, uuid, text, jsonb) rename to press_things;
create function g.press(p_id uuid, p_what text, p_on uuid, p_seen text default null, p_data jsonb default '{}') returns jsonb
language plpgsql security definer set search_path = '' as $$
declare me g.people := g.me(); d jsonb := coalesce(p_data, '{}'); i g.things; l g.thing_log; e g.events; m g.months; cost numeric; first numeric; was jsonb; k text; want jsonb; x jsonb; c g.money; undoing boolean := false;
begin
  if p_what = 'undo' then
    select * into l from g.thing_log where id = p_on;
    if l.what = 'doc_number' then
      -- A number that another paper came after stays: there would be a hole.
      select * into i from g.things where id = l.item_id; k := i.data->>'number';
      if exists (select 1 from g.things t where t.kind = 'doc' and t.id <> i.id and t.data->>'type' = i.data->>'type' and left(t.data->>'number', -3) = left(k, -3) and t.data->>'number' > k) then raise exception 'nothing_to_undo'; end if;
    end if;
    select * into e from g.events where id = p_on; undoing := e.what = 'month_price';
  end if;
  if p_what is null or (p_what not in ('doc_number', 'month_price') and not coalesce(undoing, false)) then return g.press_things(p_id, p_what, p_on, p_seen, p_data); end if;
  if me.id is null then raise exception 'sign_in'; end if;
  if p_id is null or p_on is null then raise exception 'bad_call'; end if;
  if not g.boss(me) then raise exception 'not_you'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_id::text, 0));

  if p_what = 'doc_number' then
    select * into l from g.thing_log where id = p_id;
    if found then if l.person_id <> me.id then raise exception 'bad_call'; end if; return jsonb_build_object('item', l.item_id, 'number', (select t.data->>'number' from g.things t where t.id = l.item_id)); end if;
    -- One paper at a time gets a number.
    perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('g.numbers', 16));
    select * into i from g.things where id = p_on and kind = 'doc' and not gone for update;
    if i.id is null then raise exception 'not_found'; end if;
    if i.data ? 'number' then raise exception 'not_now'; end if;
    if jsonb_array_length(coalesce(i.data->'lines', '[]')) = 0 or g.doc_total(i.data) < 0 then raise exception 'needs_content'; end if;
    was := jsonb_build_object('gone', false, 'day', i.day, 'brand', i.brand_id, 'month', i.month_id, 'reel', i.reel_id, 'data', '{"number": null, "state": null}'::jsonb);
    k := g.doc_next(i.data->>'type', coalesce(i.day, g.today()));
    update g.things set data = data || jsonb_build_object('number', k, 'state', 'sent'), day = coalesce(day, g.today()), changed_at = clock_timestamp() where id = i.id returning * into i;
    insert into g.thing_log (id, item_id, person_id, what, was) values (p_id, i.id, me.id, p_what, was);
    perform g.thing_tell(i);
    return jsonb_build_object('item', i.id, 'number', k);
  end if;

  -- The price of a month, and how it is paid. What has arrived isn't changed by it.
  if undoing then
    if e.person_id <> me.id or e.undone or e.at < clock_timestamp() - interval '10 minutes' or exists (select 1 from g.events y where y.month_id = e.month_id and y.n > e.n and not y.undone and y.what in ('month_price', 'paid', 'unpaid', 'open_anyway')) then raise exception 'nothing_to_undo'; end if;
    if exists (select 1 from g.events y where y.id = p_id) then return '{}'; end if;
    select * into m from g.months where id = e.month_id for update;
    want := e.was->'rows'; cost := (e.was->>'price')::numeric;
  else
    if exists (select 1 from g.events y where y.id = p_id) then return '{}'; end if;
    select * into m from g.months where id = p_on and not gone for update;
    if m.id is null or not g.sees(me, m.brand_id) then raise exception 'not_found'; end if;
    begin cost := round((d->>'price')::numeric, 3); first := round(coalesce(nullif(d->>'deposit', ''), d->>'price')::numeric, 3); exception when others then raise exception 'bad_call'; end;
    if cost is null or cost not between 0 and 100000000 or first not between 0 and cost then raise exception 'bad_call'; end if;
    want := case when cost = 0 then '[]' when first = cost then jsonb_build_array(jsonb_build_object('label', 'full', 'amount', cost, 'opens', 'shoot'))
      when first = 0 then jsonb_build_array(jsonb_build_object('label', 'balance', 'amount', cost, 'opens', 'files'))
      else jsonb_build_array(jsonb_build_object('label', 'deposit', 'amount', first, 'opens', 'shoot'), jsonb_build_object('label', 'balance', 'amount', cost - first, 'opens', 'files')) end;
  end if;
  was := jsonb_build_object('price', m.price, 'rows', (select coalesce(jsonb_agg(jsonb_build_object('label', y.label, 'amount', y.amount, 'opens', y.opens)), '[]') from g.money y where y.month_id = m.id and y.dir = 'in'));
  for c in select * from g.money y where y.month_id = m.id and y.dir = 'in' for update loop
    select z into x from jsonb_array_elements(want) z where z->>'label' = c.label limit 1;
    if c.paid_on is not null and c.amount > 0 and (x is null or (x->>'amount')::numeric <> c.amount) then raise exception 'paid_already'; end if;
    update g.money set amount = coalesce((x->>'amount')::numeric, 0), opens = x->>'opens', paid_on = case when x is null or c.amount = 0 then null else c.paid_on end where id = c.id;
  end loop;
  insert into g.money (month_id, dir, label, amount, opens) select m.id, 'in', z->>'label', (z->>'amount')::numeric, z->>'opens' from jsonb_array_elements(want) z where not exists (select 1 from g.money y where y.month_id = m.id and y.dir = 'in' and y.label = z->>'label');
  update g.months set price = cost where id = m.id;
  if undoing then update g.events set undone = true where id = e.id; end if;
  insert into g.events (id, person_id, brand_id, month_id, what, data, was, now) values (p_id, me.id, m.brand_id, m.id, p_what, d, was, jsonb_build_object('price', cost));
  perform g.ping(m.brand_id, array['gecko', 'client']); perform g.ping_leads();
  return '{}';
end
$$;

revoke all on function g.usual(text[]), g.doc_total(jsonb), g.doc_next(text, date), g.list_money(), g.docs_for(g.people, uuid), g.month(uuid), g.month_asks(uuid), g.press(uuid, text, uuid, text, jsonb), g.press_things(uuid, text, uuid, text, jsonb) from public, authenticated, anon;
grant execute on function g.press(uuid, text, uuid, text, jsonb), g.month(uuid) to authenticated;
