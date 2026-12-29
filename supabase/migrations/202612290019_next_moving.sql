-- The new Gecko app: moving in. What the live app holds for the studio itself comes over with a press, and the press can be made again.
--
-- 1. It only reads the live app's tables. Nothing in them is changed.
-- 2. g.came remembers what came, under the id it had. The same thing comes once, also when it was changed or set aside here since.
-- 3. A name that is here already isn't added a second time. A payment that a month or an invoice shows isn't a line as well.
-- 4. What a field here can't hold goes into the note beside it, in words. Nobody's gender is guessed.
-- 5. The latest of a campaign that was copied before: its new videos, versions, notes and yeses, each on the reel the founder said.
-- 6. Only the founder, and only from a studio where they are the founder. Ten minutes to take it back.

create table g.came (old text primary key, kind text not null, to_id uuid not null, press uuid not null, month_id uuid, at timestamptz not null default clock_timestamp(), gone boolean not null default false);  -- month_id: a line or an invoice that turned out to be a payment of that month
create index on g.came (press);
create table g.moves (id uuid primary key, n bigint generated always as identity, at timestamptz not null default clock_timestamp(), person_id uuid not null references g.people(id), what text not null, was jsonb not null default '{}', now jsonb not null default '{}', undone boolean not null default false);
alter table g.came enable row level security; alter table g.moves enable row level security;
revoke all on table g.came, g.moves from public, authenticated, anon;

-- The studios of the live app where this login is the founder.
create function g.my_old() returns uuid[] language plpgsql stable security definer set search_path = '' as $$
begin
  if coalesce((g.me()).role, '') <> 'founder' then raise exception 'not_you'; end if;
  return array(select w.workspace_id from public.workspace_members w where w.user_id = auth.uid() and w.role = 'founder');
end
$$;
-- The brand here that a client of the live app became.
create function g.old_brand(p_workspace uuid, p_client text) returns uuid language plpgsql stable security definer set search_path = '' as $$
declare b uuid;
begin
  if p_client is null then return null; end if;
  select m.brand_id into b from g.brought x join g.months m on m.id = x.month_id where x.workspace_id = p_workspace and x.client_id = p_client and not m.gone order by x.at limit 1;
  if b is null then select y.id into b from g.brands y join public.clients c on c.workspace_id = p_workspace and c.id = p_client and lower(trim(c.brand)) = lower(y.name) where not y.gone limit 1; end if;
  return b;
end
$$;
create function g.old_name(p_workspace uuid, p_client text) returns text language plpgsql stable security definer set search_path = '' as $$
begin return (select nullif(trim(c.brand), '') from public.clients c where c.workspace_id = p_workspace and c.id = p_client); end
$$;
-- Words, one under the other, without the empty ones.
create function g.stack(variadic p text[]) returns text language sql immutable set search_path = '' as $$ select nullif(string_agg(trim(x), e'\n' order by o), '') from unnest(p) with ordinality q(x, o) where trim(coalesce(x, '')) <> '' $$;
create function g.https(p text) returns text language sql immutable set search_path = '' as $$ select case when trim(coalesce(p, '')) ~ '^https://[^\s"<>]+$' and length(trim(p)) <= 1000 then trim(p) end $$;
-- "250 a day", "la journée", "par reel": what a price is for, if somebody wrote it.
create function g.per(p text) returns text language sql immutable set search_path = '' as $$
  select case when p ~* '(half|demi)' then 'half' when p ~* '(hour|heure|/h\M)' then 'hour' when p ~* '(week|semaine)' then 'week' when p ~* '(shoot|tournage)' then 'shoot' when p ~* '(day|jour)' then 'day' when p ~* '(reel|vid|each|piece|pièce|item|post)' then 'item' end
$$;

-- One thing, cleaned as if somebody had typed it. True: it came. False: it is here already.
create function g.move_in(p_press uuid, me g.people, p_old text, p_kind text, d jsonb, p_day date default null, p_brand uuid default null, p_month uuid default null) returns boolean language plpgsql set search_path = '' as $$
declare i uuid := gen_random_uuid(); c g.came; back boolean;
begin
  select * into c from g.came where old = p_old;
  if c.old is not null and not c.gone then return false; end if;
  -- It came before and was taken back: the same one is there again. If somebody brought it back by hand, it is theirs, as it is.
  if c.kind = p_kind and exists (select 1 from g.things t where t.id = c.to_id) then
    update g.things set gone = false, brand_id = p_brand, month_id = p_month, day = p_day, data = data || g.clean(jsonb_strip_nulls(d), g.thing_spec(p_kind)), changed_at = clock_timestamp() where id = c.to_id and gone;
    back := found;
    update g.came set gone = false, press = case when back then p_press else press end, month_id = null, at = clock_timestamp() where old = p_old;
    return back;
  end if;
  insert into g.things (id, kind, brand_id, month_id, day, data, by_id) values (i, p_kind, p_brand, p_month, p_day, g.clean(jsonb_strip_nulls(d), g.thing_spec(p_kind)), me.id);
  insert into g.came (old, kind, to_id, press) values (p_old, p_kind, i, p_press) on conflict (old) do update set to_id = i, kind = p_kind, press = p_press, gone = false, at = clock_timestamp();
  return true;
end
$$;
create function g.came_as(p_press uuid, p_old text, p_kind text, p_to uuid) returns void language sql set search_path = '' as $$
  insert into g.came (old, kind, to_id, press) values (p_old, p_kind, p_to, p_press) on conflict (old) do update set to_id = p_to, kind = p_kind, press = p_press, gone = false, at = clock_timestamp()
$$;
create function g.has_come(p_old text) returns boolean language sql stable set search_path = '' as $$ select exists (select 1 from g.came c where c.old = p_old and not c.gone) $$;
-- Somebody or a place of that name, here already.
create function g.knows(p_name text, p_kinds text[]) returns uuid language sql stable set search_path = '' as $$
  select t.id from g.things t where not t.gone and t.kind = any (p_kinds) and lower(regexp_replace(trim(t.data->>'name'), '\s+', ' ', 'g')) = lower(regexp_replace(trim(p_name), '\s+', ' ', 'g')) order by t.made_at limit 1
$$;

-- ---------- people, places, gear ----------
create function g.move_people(p_press uuid, me g.people) returns jsonb language plpgsql set search_path = '' as $$
declare ws uuid[] := g.my_old(); x record; y record; d jsonb; k text; n int := 0; known int := 0; bad jsonb := '[]'; house uuid; busy jsonb; r text;
begin
  for x in select * from public.studio_roster t where t.workspace_id = any (ws) order by t.created_at, t.id loop
    r := lower(trim(x.role)); k := case when x.kind in ('talent', 'creator') then 'person' else 'place' end;
    if not g.has_come('roster:' || x.id) then
      house := g.knows(x.name, array[k]);
      if house is not null then known := known + 1; perform g.came_as(p_press, 'roster:' || x.id, 'known', house);
      else
        begin
          -- Days in a row are one line.
          select jsonb_agg(jsonb_build_object('from', q.a, 'to', q.b) order by q.a) into busy from (select min(v) a, max(v) b from (select v, v - (row_number() over (order by v))::int g from (select distinct v from unnest(x.busy_on) v where v >= g.today()) u) s group by g order by 1 limit 100) q;
          d := jsonb_build_object('name', trim(x.name), 'city', x.city, 'phone', x.phone, 'ig', x.instagram, 'price', x.rate, 'per', g.per(x.rate_note), 'rating', x.rating, 'tags', to_jsonb(x.tags), 'busy', busy, 'pic', g.https(x.photo_url),
            'works', case when g.https(x.link) is not null then jsonb_build_array(g.https(x.link)) end, 'stand', case when x.hidden then 'no' end,
            'note', left(g.stack(x.notes, x.rate_note, case when g.https(x.link) is null then x.link end, case when g.https(x.photo_url) is null then x.photo_url end, case when k = 'place' then x.email end), 4000));
          if k = 'person' then
            d := d || jsonb_build_object('email', x.email, 'is', jsonb_build_array(case when x.kind = 'creator' then 'ugc' when r = 'actor' then 'actor' when r = 'model' then 'model' when r = 'creator' then 'ugc' when r = 'voice' then 'voice' when r = 'extra' then 'extra' when r = 'host' then 'host' when r = '' then 'model' else 'actor' end)
                || case when x.kind = 'creator' and r = 'voice' then '["voice"]'::jsonb else '[]'::jsonb end,
              'role', case when r not in ('', 'actor', 'model', 'creator', 'voice', 'extra', 'host', 'ugc creator') then x.role end);
          else
            d := d || jsonb_build_object('type', case when r in ('studio', 'photo studio', 'video studio') then 'studio' when r = 'home' then 'home' when r = 'shop' then 'shop' when r in ('café', 'cafe') then 'cafe' when r = 'restaurant' then 'restaurant' when r = 'outdoor' then 'outdoor' when r = 'office' then 'office'
                when r in ('rental house', 'lighting', 'sound', 'drone') then 'rental' when x.kind = 'studio' then 'studio' else 'other' end,
              'role', case when r not in ('', 'studio', 'home', 'shop', 'café', 'cafe', 'restaurant', 'outdoor', 'office', 'rental house') then x.role end);
          end if;
          if g.move_in(p_press, me, 'roster:' || x.id, k, d) then n := n + 1; end if;
        exception when others then bad := bad || to_jsonb(x.name); end;
      end if;
    end if;
    -- What a place rents is gear, from that place.
    select c.to_id into house from g.came c where c.old = 'roster:' || x.id and not c.gone;
    if house is not null and k = 'place' then
      for y in select e, o from jsonb_array_elements(x.gear) with ordinality q(e, o) where trim(coalesce(e->>'name', '')) <> '' loop
        if g.has_come('gear:' || x.id || ':' || lower(trim(y.e->>'name'))) then continue; end if;
        begin
          if g.move_in(p_press, me, 'gear:' || x.id || ':' || lower(trim(y.e->>'name')), 'gear', jsonb_build_object('name', left(trim(y.e->>'name'), 120), 'house', house, 'price', y.e->'rate', 'per', g.per(y.e->>'unit'), 'note', case when g.per(y.e->>'unit') is null then y.e->>'unit' end)) then n := n + 1; end if;
        exception when others then bad := bad || to_jsonb(y.e->>'name'); end;
      end loop;
    end if;
  end loop;
  -- Faces and places that were proposed to a client, and never put on the studio's own lists.
  for x in select * from public.production_options t where t.workspace_id = any (ws) and t.kind in ('talent', 'location') order by t.created_at, t.id loop
    if g.has_come('option:' || x.id) then continue; end if;
    k := case x.kind when 'talent' then 'person' else 'place' end; house := g.knows(x.name, array[k]);
    if house is not null then known := known + 1; perform g.came_as(p_press, 'option:' || x.id, 'known', house); continue; end if;
    begin
      d := jsonb_build_object('name', trim(x.name), 'price', nullif(x.cost, 0), 'per', g.per(x.cost_note), 'works', case when g.https(x.link) is not null then jsonb_build_array(g.https(x.link)) end,
        'old', (select jsonb_agg('photo:' || p) from unnest(x.photos) p), 'note', left(g.stack(x.details, x.private_notes, x.cost_note, x.usage_terms, case when g.https(x.link) is null then x.link end), 4000));
      if k = 'person' then d := d || jsonb_build_object('is', jsonb_build_array(case when x.role ~* 'voi' then 'voice' when x.role ~* 'extra|figur' then 'extra' when x.role ~* 'model|mannequin' then 'model' else 'actor' end), 'role', case when x.role !~* '^(main|extra|voice|model|actor)?$' then x.role end);
      else d := d || jsonb_build_object('type', case when x.role ~* 'studio' then 'studio' when x.role ~* 'home|house|flat|maison|appart|villa' then 'home' when x.role ~* 'shop|boutique' then 'shop' when x.role ~* 'caf' then 'cafe' else 'other' end, 'city', x.role); end if;
      if g.move_in(p_press, me, 'option:' || x.id, k, d) then n := n + 1; end if;
    exception when others then bad := bad || to_jsonb(x.name); end;
  end loop;
  -- Whoever worked on a shoot. The same name on two days is one person, with the last number they gave.
  for x in select distinct on (lower(trim(t.name))) t.*, (select y2.phone from public.shoot_day_people y2 where y2.workspace_id = t.workspace_id and lower(trim(y2.name)) = lower(trim(t.name)) and y2.phone <> '' order by y2.created_at desc limit 1) last_phone
      from public.shoot_day_people t where t.workspace_id = any (ws) and t.side in ('crew', 'talent') and t.removed_at is null order by lower(trim(t.name)), t.created_at desc loop
    k := 'crew:' || lower(trim(x.name));
    if g.has_come(k) then continue; end if;
    house := g.knows(x.name, array['person']);
    if house is not null then known := known + 1; perform g.came_as(p_press, k, 'known', house); continue; end if;
    begin
      if g.move_in(p_press, me, k, 'person', jsonb_build_object('name', trim(x.name), 'phone', x.last_phone, 'role', x.role, 'is', jsonb_build_array(case x.side when 'crew' then 'crew' else 'actor' end))) then n := n + 1; end if;
    exception when others then bad := bad || to_jsonb(x.name); end;
  end loop;
  return jsonb_build_object('new', n, 'known', known, 'left', bad);
end
$$;

-- ---------- money ----------
-- A delivery says what its client still owes, and it is newer than the old app's pages: a payment of that amount isn't copied as paid.
-- The one that did arrive (a deposit, or the day the delivery names) is.
create function g.still_owed(p_brand uuid, p_amount numeric, p_label text, p_on date) returns boolean language sql stable security definer set search_path = '' as $$
  select p_label is distinct from 'deposit' and exists (select 1 from g.deliveries d join g.brands b on lower(trim(b.name)) = lower(trim(d.name))
    where b.id = p_brand and d.paid_at is null and d.due = p_amount and (d.had_on is null or p_on is distinct from d.had_on)) $$;

create function g.move_money(p_press uuid, me g.people) returns jsonb language plpgsql set search_path = '' as $$
declare ws uuid[] := g.my_old(); x record; d jsonb; n int := 0; known int := 0; bad jsonb := '[]'; b uuid; m uuid; pay g.money; tax numeric; paid jsonb := '[]'; s record; way text; owed boolean;
begin
  for x in select * from public.invoices t where t.workspace_id = any (ws) order by t.issue_date, t.number nulls last, t.created_at loop
    if g.has_come('invoice:' || x.id) then continue; end if;
    b := g.old_brand(x.workspace_id, x.client_id); pay := null; m := null; owed := x.status = 'paid' and g.still_owed(b, x.total, x.kind, x.paid_on);
    -- An invoice for a payment that a month shows is about that payment. The money is counted there, once.
    if x.status <> 'void' then
      select y.* into pay from g.money y join g.months z on z.id = y.month_id join g.brought w on w.month_id = z.id
        where w.workspace_id = x.workspace_id and w.client_id = x.client_id and not z.gone and y.dir = 'in' and y.amount = x.total and (x.project_id is null or w.project_id = x.project_id)
          and not exists (select 1 from g.things t where t.kind = 'doc' and not t.gone and t.data->>'money' = y.id::text) order by y.label <> x.kind, z.at limit 1;
    end if;
    m := pay.month_id;
    if m is null then select w.month_id into m from g.brought w join g.months z on z.id = w.month_id where w.workspace_id = x.workspace_id and w.client_id = x.client_id and w.project_id = x.project_id and not z.gone limit 1; end if;
    begin
      tax := x.total - coalesce((select sum((l->>'qty')::numeric * (l->>'unit')::numeric) from jsonb_array_elements(x.lines) l), 0);
      d := jsonb_build_object('type', 'invoice', 'lang', x.lang, 'number', x.number, 'state', case when owed then 'sent' else nullif(x.status, 'draft') end, 'paid', case when not owed then x.paid_on end, 'until', x.due_date, 'money', pay.id,
        'title', coalesce(nullif(trim(x.title), ''), case x.kind when 'deposit' then case x.lang when 'en' then 'Deposit' else 'Acompte' end when 'balance' then case x.lang when 'en' then 'Balance' else 'Solde' end when 'month' then case x.lang when 'en' then 'A month of reels' else 'Un mois de reels' end else case x.lang when 'en' then 'Invoice' else 'Facture' end end),
        'to', left(coalesce(nullif(trim(x.bill_to->>'name'), ''), g.old_name(x.workspace_id, x.client_id), x.client_id), 200), 'address', left(g.stack(x.bill_to->>'address', x.bill_to->>'taxId'), 400), 'contact', left(g.stack(x.bill_to->>'contact', x.bill_to->>'email'), 200),
        'lines', (select jsonb_agg(l - 'taxed' - 'optionId') from jsonb_array_elements(x.lines) l), 'less', case when tax < 0 then -tax end,
        'more', case when tax > 0 then jsonb_build_array(jsonb_build_object('label', left(coalesce((select string_agg(l->>'label', ', ') from jsonb_array_elements(x.taxes) l), 'Total'), 200), 'amount', tax)) end,
        'seller', left(g.stack(x.seller->>'legalName', x.seller->>'name', x.seller->>'address', x.seller->>'taxId', x.seller->>'contact'), 1000), 'terms', left(x.seller->>'payment', 1000), 'note', left(g.stack(x.note, x.void_reason, x.paid_how), 2000),
        -- The tax fields of the live app, as they were.
        'old', (select jsonb_agg(left(l::text, 500)) from jsonb_array_elements(x.taxes) l));
      if g.move_in(p_press, me, 'invoice:' || x.id, 'doc', d, x.issue_date, b, m) then
        n := n + 1;
        if pay.id is not null and pay.paid_on is null and x.status = 'paid' and not owed and not g.still_owed(b, pay.amount, pay.label, null) then update g.money set paid_on = x.paid_on where id = pay.id; paid := paid || to_jsonb(pay.id); end if;
      end if;
    exception when others then bad := bad || to_jsonb(coalesce(x.number, x.title)); end;
  end loop;

  for x in select * from public.finance_entries t where t.workspace_id = any (ws) order by coalesce(t.done_on, t.due_on), t.created_at loop
    if g.has_come('entry:' || x.id) then continue; end if;
    b := g.old_brand(x.workspace_id, x.client_id); pay := null; owed := x.kind = 'in' and x.status = 'done' and g.still_owed(b, x.amount, x.category, x.done_on);
    -- Written down beside its invoice: the invoice says it already.
    if x.kind = 'in' and trim(x.reference) <> '' then
      select t.id into m from g.things t where t.kind = 'doc' and not t.gone and t.data->>'number' = trim(x.reference) limit 1;
      if m is not null then perform g.came_as(p_press, 'entry:' || x.id, 'known', m); known := known + 1; continue; end if;
    end if;
    -- A payment of a month that was copied: it is on the month, and says the day it came.
    if x.kind = 'in' and x.client_id is not null and x.category in ('client', 'deposit') then
      select y.* into pay from g.money y join g.months z on z.id = y.month_id join g.brought w on w.month_id = z.id
        where w.workspace_id = x.workspace_id and w.client_id = x.client_id and not z.gone and y.dir = 'in' and y.amount = x.amount
          and not exists (select 1 from g.came c where c.kind = 'payment' and c.to_id = y.id and not c.gone)
          and not exists (select 1 from g.things t where t.kind = 'doc' and not t.gone and t.data->>'money' = y.id::text and x.status = 'planned' and t.data->>'state' = 'paid')
        order by (x.category = 'deposit') <> (y.label = 'deposit'), (y.paid_on is null) <> (x.status = 'planned'), z.at limit 1;
      if pay.id is not null then
        perform g.came_as(p_press, 'entry:' || x.id, 'payment', pay.id); known := known + 1;
        if pay.paid_on is null and x.status = 'done' and not g.still_owed(b, pay.amount, pay.label, null) then update g.money set paid_on = x.done_on where id = pay.id; paid := paid || to_jsonb(pay.id); end if;
        continue;
      end if;
    end if;
    begin
      way := case when x.method in ('d17', 'flouci') then 'other' else nullif(x.method, '') end;
      d := jsonb_build_object('dir', x.kind, 'label', trim(x.title), 'amount', x.amount, 'paid', case when x.status = 'done' and not owed then x.done_on end, 'who', coalesce(nullif(trim(x.counterparty), ''), case when b is null then left(g.old_name(x.workspace_id, x.client_id), 160) end), 'how', way, 'ref', x.reference,
        'cat', case x.category when 'talent' then 'crew' when 'location' then 'place' when 'props' then 'props' when 'crew' then 'crew' when 'gear' then 'gear' when 'equipment' then 'gear' when 'transport' then 'travel' when 'food' then 'food' when 'ads' then 'ads' when 'software' then 'app' when 'rent' then 'office' when 'utilities' then 'office' else case when x.kind = 'out' then 'other' end end,
        'note', left(g.stack(x.note, case when x.method in ('d17', 'flouci') then initcap(x.method) end, case when x.category in ('salaries', 'taxes', 'bank', 'capital', 'refund', 'other-in') then initcap(replace(x.category, '-in', '')) end), 2000),
        'old', case when x.vat_rate > 0 then jsonb_build_array('TVA ' || trim_scale(x.vat_rate) || ' %') else '[]' end || coalesce((select jsonb_agg('receipt:' || p) from unnest(x.receipts) p), '[]'));
      if g.move_in(p_press, me, 'entry:' || x.id, 'line', d, case when x.status = 'done' then x.done_on else x.due_on end, b) then n := n + 1; end if;
    exception when others then bad := bad || to_jsonb(x.title); end;
  end loop;

  -- What stands on our invoices, if nobody wrote it here yet.
  select * into s from public.invoice_settings t where t.workspace_id = any (ws) and trim(t.legal_name || t.payment) <> '' limit 1;
  if s.workspace_id is not null and not exists (select 1 from g.things t where t.id = '00000000-0000-4000-9000-000000000020' and not t.gone) and not g.has_come('details') then
    begin
      insert into g.things (id, kind, data, by_id) values ('00000000-0000-4000-9000-000000000020', 'studio', g.clean(jsonb_strip_nulls(jsonb_build_object('goal', 3000, 'valid', 14, 'days', s.due_days, 'seller', left(g.stack(s.legal_name, s.address, s.tax_id, s.contact), 1000), 'seller_en', left(g.stack(s.legal_name, s.address, s.tax_id, s.contact), 1000), 'terms', s.payment, 'terms_en', s.payment)), g.thing_spec('studio')), me.id) on conflict (id) do update set data = excluded.data, gone = false, changed_at = clock_timestamp();
      perform g.came_as(p_press, 'details', 'studio', '00000000-0000-4000-9000-000000000020'); n := n + 1;
    exception when others then bad := bad || to_jsonb(s.legal_name); end;
  end if;
  return jsonb_build_object('new', n, 'known', known, 'left', bad, 'paid', paid);
end
$$;

-- A campaign that comes after its money: what was a line or an invoice by itself is a payment of the month now, and is counted there.
create function g.settle(p_month uuid) returns void language plpgsql security definer set search_path = '' as $$
declare b g.brought; pay record; x record;
begin
  select * into b from g.brought where month_id = p_month;
  for pay in select y.*, m.brand_id from g.money y join g.months m on m.id = y.month_id where y.month_id = p_month and y.dir = 'in' and y.amount > 0 order by y.label <> 'deposit' loop
    -- Its invoice, if there is one that is for no other payment.
    select t.id, i.paid_on into x from public.invoices i join g.came c on c.old = 'invoice:' || i.id and not c.gone join g.things t on t.id = c.to_id and not t.gone
      where i.workspace_id = b.workspace_id and i.client_id = b.client_id and i.status <> 'void' and i.total = pay.amount and not t.data ? 'money' order by i.kind <> pay.label, i.issue_date limit 1;
    if x.id is not null then
      if g.still_owed(pay.brand_id, pay.amount, pay.label, null) then x.paid_on := null; end if;
      update g.things set data = data || jsonb_build_object('money', pay.id), month_id = p_month, brand_id = pay.brand_id, changed_at = clock_timestamp() where id = x.id;
      update g.came set month_id = p_month where to_id = x.id and not gone and kind = 'doc';
      update g.money set paid_on = coalesce(paid_on, x.paid_on) where id = pay.id;
    end if;
    x := null;
    -- And the line somebody wrote when it came in.
    select t.id, f.done_on, f.status into x from public.finance_entries f join g.came c on c.old = 'entry:' || f.id and not c.gone and c.kind = 'line' join g.things t on t.id = c.to_id and not t.gone
      where f.workspace_id = b.workspace_id and f.client_id = b.client_id and f.kind = 'in' and f.category in ('client', 'deposit') and f.amount = pay.amount order by (f.category = 'deposit') <> (pay.label = 'deposit'), f.done_on limit 1;
    if x.id is not null then
      update g.things set gone = true, changed_at = clock_timestamp() where id = x.id;
      update g.came set month_id = p_month where to_id = x.id and not gone and kind = 'line';
      if x.status = 'done' and not g.still_owed(pay.brand_id, pay.amount, pay.label, null) then update g.money set paid_on = coalesce(paid_on, x.done_on) where id = pay.id; end if;
    end if;
    x := null;
  end loop;
  -- What a delivery says is newer: this half is still to pay, and that one came on that day.
  update g.money y set paid_on = null from g.months m where m.id = y.month_id and m.id = p_month and y.dir = 'in' and y.paid_on is not null and g.still_owed(m.brand_id, y.amount, y.label, null);
  update g.money y set paid_on = d.had_on from g.months m, g.brands r, g.deliveries d where m.id = y.month_id and m.id = p_month and r.id = m.brand_id and lower(trim(r.name)) = lower(trim(d.name))
    and y.dir = 'in' and y.label = 'deposit' and y.paid_on = g.today() and d.had = y.amount and d.had_on is not null;
end
$$;
-- The campaign was taken back: they stand by themselves again.
create function g.unsettle(p_month uuid) returns void language plpgsql security definer set search_path = '' as $$
begin
  update g.things t set gone = false, changed_at = clock_timestamp() from g.came c where c.month_id = p_month and c.to_id = t.id and c.kind = 'line' and not c.gone;
  update g.things t set data = data - 'money', month_id = null, changed_at = clock_timestamp() from g.came c where c.month_id = p_month and c.to_id = t.id and c.kind = 'doc' and not c.gone;
  update g.came set month_id = null where month_id = p_month;
  -- What had only been marked on its payments can come again by itself.
  update g.came c set gone = true from g.money y where y.month_id = p_month and c.kind = 'payment' and c.to_id = y.id;
end
$$;

-- ---------- open tasks, and what is still to come in the calendar ----------
create function g.move_tasks(p_press uuid, me g.people) returns jsonb language plpgsql set search_path = '' as $$
declare ws uuid[] := g.my_old(); x record; n int := 0; bad jsonb := '[]'; b uuid; who uuid;
begin
  for x in select t.*, null::text as at_time from public.tasks t where t.workspace_id = any (ws) and t.done_at is null order by t.due nulls last, t.created_at loop
    if g.has_come('task:' || x.id) then continue; end if;
    b := g.old_brand(x.workspace_id, x.client_id);
    select p.id into who from g.people p where p.side = 'gecko' and not p.gone and trim(x.assignee_name) <> '' and split_part(lower(trim(p.name)), ' ', 1) = split_part(lower(trim(x.assignee_name)), ' ', 1) order by lower(p.name) <> lower(trim(x.assignee_name)) limit 1;
    begin
      if g.move_in(p_press, me, 'task:' || x.id, 'task', jsonb_build_object('title', trim(x.title), 'who', who, 'note', left(g.stack(x.notes, case when who is null then x.assignee_name end, case when b is null then g.old_name(x.workspace_id, x.client_id) end), 2000)), x.due, b) then n := n + 1; end if;
    exception when others then bad := bad || to_jsonb(x.title); end;
  end loop;
  for x in select * from public.studio_events t where t.workspace_id = any (ws) and t.day >= g.today() order by t.day, t.at_time loop
    if g.has_come('event:' || x.id) then continue; end if;
    b := g.old_brand(x.workspace_id, x.client_id);
    begin
      if g.move_in(p_press, me, 'event:' || x.id, 'task', jsonb_build_object('title', trim(x.title), 'at', nullif(x.at_time, ''), 'who', me.id, 'note', left(g.stack(x.notes, x.link, case when b is null then g.old_name(x.workspace_id, x.client_id) end), 2000)), x.day, b) then n := n + 1; end if;
    exception when others then bad := bad || to_jsonb(x.title); end;
  end loop;
  return jsonb_build_object('new', n, 'known', 0, 'left', bad);
end
$$;

-- ---------- the latest of a campaign ----------
-- The reel here that shows a video of the live app: its files stand under the video's own id.
create function g.reel_of(p_cut uuid) returns uuid language sql stable set search_path = '' as $$
  select v.reel_id from g.versions v join g.reels r on r.id = v.reel_id where v.what = 'cut' and v.content->>'file' like 'previews/%/' || p_cut || '/%' and not r.gone order by r.since limit 1
$$;
-- A reel that got a video of its own here is ours now: nothing from the live app goes on it.
create function g.own_cut(p_reel uuid) returns boolean language sql stable set search_path = '' as $$ select exists (select 1 from g.versions v where v.reel_id = p_reel and v.what = 'cut' and coalesce(v.content->>'file', '') not like 'previews/%') $$;
create function g.cut_mark(p_cut uuid) returns text language plpgsql stable security definer set search_path = '' as $$
begin return (select md5(concat_ws('|', c.status, c.version, c.approved_version, c.final_link, exists (select 1 from public.posts p where p.cut_id = c.id), (select string_agg(n.created_at || n.body || n.done, '' order by n.created_at, n.body) from public.cut_notes n where n.cut_id = c.id))) from public.cuts c where c.id = p_cut); end
$$;
create function g.latest(p_month uuid) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare b g.brought;
begin
  select x.* into b from g.brought x join g.months m on m.id = x.month_id where x.month_id = p_month and not m.gone;
  if b.month_id is null then raise exception 'not_found'; end if;
  if not g.may_bring(b.workspace_id) then raise exception 'not_you'; end if;
  return jsonb_build_object(
    'videos', (select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'title', c.title, 'versions', c.version, 'notes', (select count(*) from public.cut_notes n where n.cut_id = c.id and trim(n.body) <> ''), 'status', c.status, 'reel', g.reel_of(c.id),
        'news', not exists (select 1 from g.came y where y.old = 'cut:' || c.id || ':' || g.cut_mark(c.id) and not y.gone)) order by c.position, c.title), '[]')
      from public.cuts c where c.workspace_id = b.workspace_id and c.project_id = b.project_id and c.version > 0),
    'reels', (select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'title', coalesce((select l.text from g.lines l where l.reel_id = r.id and l.kind = 'title' and not l.gone limit 1), ''), 'own', g.own_cut(r.id)) order by r.pos, r.id), '[]') from g.reels r where r.month_id = p_month and not r.gone));
end
$$;
create function g.bring_latest(p_press uuid, me g.people, p_month uuid, p_pairs jsonb) returns jsonb language plpgsql set search_path = '' as $$
declare b g.brought; m g.months; c record; r g.reels; x record; to_reel uuid; was jsonb := '{"reels": [], "fresh": [], "versions": [], "given": [], "items": [], "states": [], "paid": [], "events": []}'; ev uuid; n int := 0; notes int := 0; vs int := 0; who uuid; client uuid; it g.items; ti text; st text; sd text; tbl int; yes_ jsonb; opened boolean; p record; left_ jsonb := '[]'; seen uuid[] := '{}'; pos_n int;
begin
  select * into m from g.months where id = p_month and not gone; select * into b from g.brought where month_id = p_month;
  if b.month_id is null or m.id is null then raise exception 'not_found'; end if;
  if not g.may_bring(b.workspace_id) then raise exception 'not_you'; end if;
  if jsonb_typeof(p_pairs) is distinct from 'object' then raise exception 'bad_call'; end if;
  select q.id into client from g.people q join g.seats t on t.person_id = q.id where t.brand_id = m.brand_id and q.side = 'client' and not q.gone order by t.decides desc, q.id limit 1;
  for c in select * from public.cuts y where y.workspace_id = b.workspace_id and y.project_id = b.project_id and y.version > 0 order by y.position, y.title loop
    if not p_pairs ? c.id::text then continue; end if;
    -- Where it came before is where it goes. After that, where the founder said. Two videos don't share a reel.
    to_reel := g.reel_of(c.id);
    if to_reel is null then begin to_reel := nullif(p_pairs->>(c.id::text), 'new')::uuid; exception when others then raise exception 'bad_call'; end; end if;
    if to_reel is null then
      to_reel := gen_random_uuid(); select count(*) into pos_n from g.reels y where y.month_id = p_month;
      insert into g.reels (id, month_id, brand_id, kind, pos, step) values (to_reel, p_month, m.brand_id, 'reel', 'n' || lpad((pos_n + 1)::text, 3, '0'), 'edit');
      perform g.bring_line(to_reel, 'title', c.title, 'm', me.id); was := jsonb_set(was, '{fresh}', was->'fresh' || to_jsonb(to_reel));
    end if;
    select * into r from g.reels where id = to_reel and month_id = p_month and not gone for update;
    if r.id is null then raise exception 'not_found'; end if;
    if r.id = any (seen) or g.own_cut(r.id) or exists (select 1 from g.versions v where v.reel_id = r.id and v.what = 'cut' and v.content->>'file' not like 'previews/%/' || c.id || '/%') then left_ := left_ || to_jsonb(c.title); continue; end if;
    seen := seen || r.id; n := n + 1;
    was := jsonb_set(was, '{reels}', was->'reels' || jsonb_build_object('id', r.id, 'step', r.step, 'stand', r.stand, 'table', r.on_table, 'scope', r.scope, 'ok', r.ok, 'if_done', r.if_done));
    ti := coalesce((select l.text from g.lines l where l.reel_id = r.id and l.kind = 'title' and not l.gone limit 1), c.title);

    for x in select * from public.cut_versions y where y.cut_id = c.id order by y.version loop
      opened := c.status <> 'draft' or x.version < c.version;
      if exists (select 1 from g.versions v where v.reel_id = r.id and v.what = 'cut' and v.v = x.version) then
        if opened and exists (select 1 from g.versions v where v.reel_id = r.id and v.what = 'cut' and v.v = x.version and not v.given) then
          update g.versions set given = true where reel_id = r.id and what = 'cut' and v = x.version; was := jsonb_set(was, '{given}', was->'given' || jsonb_build_object('reel', r.id, 'v', x.version)); end if;
        continue;
      end if;
      insert into g.versions (reel_id, what, v, content, side, by_id, at, given) values (r.id, 'cut', x.version, jsonb_build_object('file', 'previews/' || x.path, 'seconds', x.seconds, 'changed', x.what_changed, 'title', ti), 'gecko', me.id, x.created_at, opened);
      was := jsonb_set(was, '{versions}', was->'versions' || jsonb_build_object('reel', r.id, 'what', 'cut', 'v', x.version)); vs := vs + 1;
    end loop;

    for x in select * from public.cut_notes y where y.cut_id = c.id and trim(y.body) <> '' order by y.created_at loop
      opened := x.from_client and not x.done and x.version = c.version and c.status in ('review', 'changes'); it := null;
      select * into it from g.items i where i.reel_id = r.id and i.what = 'cut' and i.at = x.created_at and i.text = trim(x.body) limit 1;
      if it.id is null then
        select q.id into who from g.people q left join g.seats t on t.person_id = q.id and t.brand_id = m.brand_id where not q.gone and lower(q.name) = lower(trim(x.author_name)) and q.side = case when x.from_client then 'client' else 'gecko' end and (q.side = 'gecko' or t.brand_id is not null) limit 1;
        insert into g.items (id, reel_id, what, v, spot, kind, text, by_id, at, state) values (gen_random_uuid(), r.id, 'cut', x.version, x.at_seconds, 'note', trim(x.body), coalesce(who, case when x.from_client then client end, me.id), x.created_at, case when opened then 'open' else 'taken' end) returning * into it;
        was := jsonb_set(was, '{items}', was->'items' || to_jsonb(it.id)); notes := notes + 1;
      elsif it.state = 'open' and not opened then
        update g.items set state = 'taken' where id = it.id; was := jsonb_set(was, '{states}', was->'states' || jsonb_build_object('id', it.id, 'state', it.state));
      end if;
    end loop;

    -- Where it stands. What went further here isn't pulled back.
    if r.step <> 'live' and not (r.step = 'ready' and c.status <> 'approved') then
      st := 'edit'; yes_ := r.ok; tbl := case when c.status in ('review', 'changes') then c.version end; sd := case c.status when 'review' then 'sent' when 'changes' then 'change' else 'making' end;
      if c.status = 'approved' then
        st := 'ready';
        if yes_->>'edit' is distinct from c.approved_version::text then
          yes_ := yes_ || jsonb_build_object('edit', c.approved_version);
          select q.id into who from g.people q join g.seats t on t.person_id = q.id and t.brand_id = m.brand_id where not q.gone and q.side = 'client' and lower(q.name) = lower(trim(coalesce(c.approved_by, ''))) limit 1;
          ev := gen_random_uuid(); was := jsonb_set(was, '{events}', was->'events' || to_jsonb(ev));
          insert into g.events (id, at, person_id, brand_id, month_id, reel_id, what, was, now) values (ev, coalesce(c.approved_at, clock_timestamp()), coalesce(who, client, me.id), m.brand_id, p_month, r.id, 'yes', jsonb_build_object('ok', r.ok), jsonb_build_object('ok', yes_));
        end if;
        if c.final_link is not null and not exists (select 1 from g.versions v where v.reel_id = r.id and v.what = 'final') then
          insert into g.versions (reel_id, what, v, content, side, by_id, at, given) values (r.id, 'final', 1, jsonb_build_object('link', c.final_link, 'note', c.final_note), 'gecko', me.id, coalesce(c.delivered_at, clock_timestamp()), true);
          was := jsonb_set(was, '{versions}', was->'versions' || jsonb_build_object('reel', r.id, 'what', 'final', 'v', 1));
        end if;
        if exists (select 1 from g.versions v where v.reel_id = r.id and v.what = 'final' and v.given) then tbl := (select max(v.v) from g.versions v where v.reel_id = r.id and v.what = 'final' and v.given); sd := 'sent'; end if;
        if exists (select 1 from public.posts y where y.cut_id = c.id) then st := 'live'; tbl := null; sd := 'making'; end if;
      end if;
      if r.step <> 'ready' or st = 'live' then update g.reels set step = st, stand = sd, on_table = tbl, scope = null, if_done = false, ok = yes_, since = case when step = st and stand = sd then since else clock_timestamp() end where id = r.id; end if;
    end if;
    perform g.came_as(p_press, 'cut:' || c.id || ':' || g.cut_mark(c.id), 'cut', r.id);
  end loop;

  -- What was paid there is paid here, on the payment it belongs to.
  select * into p from public.client_portals y where y.workspace_id = b.workspace_id and y.client_id = b.client_id;
  for x in select y.* from g.money y where y.month_id = p_month and y.dir = 'in' and y.paid_on is null and y.amount > 0 and ((y.label = 'deposit' and p.deposit_status = 'paid') or (y.label = 'balance' and p.balance_status = 'paid')) and not g.still_owed(m.brand_id, y.amount, y.label, null) for update loop
    update g.money set paid_on = coalesce((select max(i.paid_on) from public.invoices i where i.workspace_id = b.workspace_id and i.client_id = b.client_id and i.kind = x.label and i.status = 'paid'), g.today()) where id = x.id;
    was := jsonb_set(was, '{paid}', was->'paid' || to_jsonb(x.id));
  end loop;
  perform g.ping(m.brand_id, array['gecko', 'client']);
  return jsonb_build_object('was', was || jsonb_build_object('month', p_month), 'videos', n, 'versions', vs, 'notes', notes, 'left', left_);
end
$$;

-- ---------- the press ----------
-- move_in: people, money or tasks. latest: on a month that was copied, with {pairs: {video: reel or "new"}}.
alter function g.press(uuid, text, uuid, text, jsonb) rename to press_studio;
create function g.press(p_id uuid, p_what text, p_on uuid, p_seen text default null, p_data jsonb default '{}') returns jsonb
language plpgsql security definer set search_path = '' as $$
declare me g.people := g.me(); d jsonb := coalesce(p_data, '{}'); o g.moves; nw jsonb; w jsonb; x jsonb; r uuid; first_ boolean;
begin
  if p_what = 'undo' then select * into o from g.moves where id = p_on; end if;
  if p_what is null or (p_what not in ('move_in', 'latest') and o.id is null) then
    if p_what = 'undo' then select e.month_id into r from g.events e where e.id = p_on and e.what = 'bring' and not e.undone; end if;
    first_ := p_what = 'bring' and not exists (select 1 from g.events e where e.id = p_id);
    nw := g.press_studio(p_id, p_what, p_on, p_seen, p_data);
    if first_ then perform g.settle(p_on); elsif r is not null then perform g.unsettle(r); end if;
    return nw;
  end if;
  if me.id is null then raise exception 'sign_in'; end if;
  if me.role is distinct from 'founder' then raise exception 'not_you'; end if;
  if p_id is null or p_on is null or jsonb_typeof(d) <> 'object' then raise exception 'bad_call'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('g.moves', 19));
  if exists (select 1 from g.moves y where y.id = p_id) then return (select y.now from g.moves y where y.id = p_id); end if;

  if p_what = 'move_in' then
    nw := case d->>'what' when 'people' then g.move_people(p_id, me) when 'money' then g.move_money(p_id, me) when 'tasks' then g.move_tasks(p_id, me) end;
    if nw is null then raise exception 'bad_call'; end if;
    insert into g.moves (id, person_id, what, was, now) values (p_id, me.id, d->>'what', jsonb_build_object('paid', coalesce(nw->'paid', '[]')), nw - 'paid');
    perform g.ping_leads(); return nw - 'paid';
  elsif p_what = 'latest' then
    nw := g.bring_latest(p_id, me, p_on, d->'pairs');
    insert into g.moves (id, person_id, what, was, now) values (p_id, me.id, 'latest', nw->'was', nw - 'was');
    perform g.ping_leads(); return nw - 'was';
  end if;

  w := o.was;
  if o.person_id <> me.id or o.undone or o.at < clock_timestamp() - interval '10 minutes' or exists (select 1 from g.moves y where y.n > o.n and not y.undone and y.what = o.what and y.was->>'month' is not distinct from o.was->>'month') then raise exception 'nothing_to_undo'; end if;
  if o.what = 'latest' then
    if exists (select 1 from jsonb_array_elements(w->'reels') q join g.events e on e.reel_id = (q->>'id')::uuid where e.at > o.at) then raise exception 'nothing_to_undo'; end if;
    for x in select q from jsonb_array_elements(w->'reels') q loop
      -- What had come is put on a reel nobody sees. A yes that came with it is no longer a yes.
      r := gen_random_uuid(); insert into g.reels (id, month_id, brand_id, kind, pos, gone) select r, y.month_id, y.brand_id, 'reel', y.pos, true from g.reels y where y.id = (x->>'id')::uuid;
      update g.versions v set reel_id = r where v.reel_id = (x->>'id')::uuid and exists (select 1 from jsonb_array_elements(w->'versions') q where q->>'reel' = x->>'id' and q->>'what' = v.what and (q->>'v')::int = v.v);
      update g.items i set reel_id = r where i.reel_id = (x->>'id')::uuid and w->'items' ? i.id::text;
      update g.reels set step = x->>'step', stand = x->>'stand', on_table = (x->>'table')::int, scope = x->>'scope', ok = x->'ok', if_done = (x->>'if_done')::boolean, gone = w->'fresh' ? (x->>'id') where id = (x->>'id')::uuid;
    end loop;
    update g.events e set undone = true where w->'events' ? e.id::text;
    update g.versions v set given = false from jsonb_array_elements(w->'given') q where v.reel_id = (q->>'reel')::uuid and v.what = 'cut' and v.v = (q->>'v')::int;
    update g.items i set state = q->>'state' from jsonb_array_elements(w->'states') q where i.id = (q->>'id')::uuid;
    perform g.ping((select m.brand_id from g.months m where m.id = (w->>'month')::uuid), array['gecko', 'client']);
  else
    update g.things t set gone = true, changed_at = clock_timestamp() from g.came c where c.press = o.id and c.to_id = t.id and c.kind not in ('known', 'payment');
  end if;
  update g.money y set paid_on = null where w->'paid' ? y.id::text;
  update g.came set gone = true where press = o.id;
  update g.moves set undone = true where id = o.id;
  nw := jsonb_build_object('undone', o.id);
  insert into g.moves (id, person_id, what, now) values (p_id, me.id, 'undo', nw); perform g.ping_leads();
  return nw;
end
$$;

-- What there is to move, and what came. For the founder's page.
create function g.moving() returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare ws uuid[] := g.my_old();
begin
  return jsonb_build_object(
    'people', jsonb_build_object('there', (select count(*) + coalesce(sum(jsonb_array_length(t.gear)), 0) from public.studio_roster t where t.workspace_id = any (ws)) + (select count(*) from public.production_options t where t.workspace_id = any (ws) and t.kind in ('talent', 'location')) + (select count(distinct lower(trim(t.name))) from public.shoot_day_people t where t.workspace_id = any (ws) and t.side in ('crew', 'talent') and t.removed_at is null),
      'here', (select count(*) from g.came c where not c.gone and split_part(c.old, ':', 1) in ('roster', 'gear', 'option', 'crew'))),
    'money', jsonb_build_object('there', (select count(*) from public.finance_entries t where t.workspace_id = any (ws)) + (select count(*) from public.invoices t where t.workspace_id = any (ws)), 'here', (select count(*) from g.came c where not c.gone and split_part(c.old, ':', 1) in ('entry', 'invoice'))),
    'tasks', jsonb_build_object('there', (select count(*) from public.tasks t where t.workspace_id = any (ws) and t.done_at is null) + (select count(*) from public.studio_events t where t.workspace_id = any (ws) and t.day >= g.today()),
      'here', (select count(*) from g.came c where not c.gone and ((split_part(c.old, ':', 1) = 'task' and exists (select 1 from public.tasks t where t.id::text = split_part(c.old, ':', 2) and t.done_at is null)) or (split_part(c.old, ':', 1) = 'event' and exists (select 1 from public.studio_events t where t.id::text = split_part(c.old, ':', 2) and t.day >= g.today()))))),
    'months', (select coalesce(jsonb_agg(jsonb_build_object('id', m.id, 'news', (select count(*) from jsonb_array_elements(g.latest(m.id)->'videos') v where (v->>'news')::boolean)) order by b.at desc), '[]') from g.brought b join g.months m on m.id = b.month_id where not m.gone and b.workspace_id = any (ws)),
    'campaigns', (select count(*) from jsonb_array_elements(g.old()) q where q->>'brought' is null),
    -- Whose photo is still only in the live app: a public address, or a path on its private shelf.
    'photos', (select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'kind', t.kind, 'pic', t.data->>'pic', 'shelf', (select substr(p, 7) from jsonb_array_elements_text(coalesce(t.data->'old', '[]')) p where p like 'photo:%' limit 1))), '[]') from g.things t where not t.gone and t.kind in ('person', 'place') and not t.data ? 'photo' and (t.data ? 'pic' or t.data->'old'->>0 like 'photo:%')));
end
$$;

-- The pages somebody wrote in the live app, to take along as they are.
create function g.old_pages() returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare ws uuid[] := g.my_old();
begin
  return (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'title', p.title, 'at', p.updated_at, 'by', p.author_name, 'brand', g.old_name(p.workspace_id, p.client_id), 'blocks', p.blocks) order by p.updated_at desc), '[]') from public.studio_pages p where p.workspace_id = any (ws));
end
$$;

revoke all on function g.still_owed(uuid, numeric, text, date), g.my_old(), g.old_brand(uuid, text), g.old_name(uuid, text), g.stack(text[]), g.https(text), g.per(text), g.move_in(uuid, g.people, text, text, jsonb, date, uuid, uuid), g.came_as(uuid, text, text, uuid), g.has_come(text), g.knows(text, text[]),
  g.move_people(uuid, g.people), g.move_money(uuid, g.people), g.move_tasks(uuid, g.people), g.settle(uuid), g.unsettle(uuid), g.reel_of(uuid), g.own_cut(uuid), g.cut_mark(uuid), g.latest(uuid), g.bring_latest(uuid, g.people, uuid, jsonb), g.moving(), g.old_pages(),
  g.press(uuid, text, uuid, text, jsonb), g.press_studio(uuid, text, uuid, text, jsonb) from public, authenticated, anon;
grant execute on function g.press(uuid, text, uuid, text, jsonb) to authenticated;
create function public.next_moving() returns jsonb language sql stable security definer set search_path = '' as $$ select g.moving() $$;
create function public.next_latest(p_month uuid) returns jsonb language sql stable security definer set search_path = '' as $$ select g.latest(p_month) $$;
create function public.next_old_pages() returns jsonb language sql stable security definer set search_path = '' as $$ select g.old_pages() $$;
revoke all on function public.next_moving(), public.next_latest(uuid), public.next_old_pages() from public, anon, authenticated;
grant execute on function public.next_moving(), public.next_latest(uuid), public.next_old_pages() to authenticated;
