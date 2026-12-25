-- The new Gecko app, a proposal as a link: /for/brookie-x7k2m9. The document, their yes, the deposit, and then their month.
--
-- 1. The code at the end of the address is the key: whoever has the address may read. Nobody can guess it from the brand's name.
-- 2. A lead has no login. They reach two doors, and only with the code: read the proposal, and say yes to it.
-- 3. The yes is a person at the brand, and carries the fingerprint of the device it came from. When the deposit has arrived,
--    that device, and no other, opens the month.
-- 4. The deposit makes the month, with its price and its two payments. Nothing is typed twice, and nothing is deleted.

create table g.offers (
  id uuid primary key, brand_id uuid not null references g.brands(id), code text not null unique check (code ~ '^[a-z0-9]+(-[a-z0-9]+)*-[a-z0-9]{6}$' and length(code) <= 80),
  title text not null check (length(title) between 1 and 200), lang text not null default 'fr' check (lang in ('fr', 'en')),
  file text not null check (length(file) <= 200), pages jsonb not null default '[]' check (jsonb_typeof(pages) = 'array' and jsonb_array_length(pages) <= 60),  -- [{w, h}], one picture a page
  price numeric(12, 3) not null default 0 check (price >= 0), deposit numeric(12, 3) not null default 0 check (deposit >= 0),
  pay text not null default '' check (length(pay) <= 2000),   -- how they pay, in Gecko's words. Read only after a yes
  by_id uuid not null references g.people(id), at timestamptz not null default clock_timestamp(),
  opened_at timestamptz, seen_at timestamptz, seen int not null default 0,
  yes_at timestamptz, yes_person uuid references g.people(id), yes_hash text check (yes_hash ~ '^[0-9a-f]{64}$'), contact jsonb,
  paid_at timestamptz, month_id uuid references g.months(id),
  closed boolean not null default false, gone boolean not null default false, check (deposit <= price)
);
create index on g.offers (brand_id);
alter table g.offers enable row level security;
revoke all on table g.offers from public, authenticated, anon;

-- What Gecko sees of its proposals.
create function g.offers_for(me g.people) returns jsonb language sql stable security definer set search_path = '' as $$
  select case when me.role in ('founder', 'producer') then (select coalesce(jsonb_agg(jsonb_build_object('id', o.id, 'brand', o.brand_id, 'name', b.name, 'code', o.code, 'title', o.title, 'lang', o.lang,
      'price', o.price, 'deposit', o.deposit, 'pay', o.pay, 'at', o.at, 'seen', o.seen, 'seen_at', o.seen_at, 'yes_at', o.yes_at, 'contact', o.contact, 'paid_at', o.paid_at, 'month', o.month_id, 'closed', o.closed) order by o.at desc), '[]')
    from g.offers o join g.brands b on b.id = o.brand_id where not o.gone and not b.gone) end
$$;

-- ---------- the lead's two doors ----------
create function g.offer(p_code text, p_hash text) returns jsonb language plpgsql security definer set search_path = '' as $$
declare o g.offers; b g.brands; me g.people := g.me(); mine boolean;
begin
  select * into o from g.offers where code = p_code and not gone;
  select * into b from g.brands where id = o.brand_id;
  if o.id is null or b.gone then raise exception 'not_found'; end if;
  if o.closed and o.yes_at is null then return jsonb_build_object('closed', true, 'name', b.name, 'lang', o.lang); end if;
  mine := o.yes_hash is not null and o.yes_hash is not distinct from p_hash;
  return jsonb_build_object('name', b.name, 'title', o.title, 'lang', o.lang, 'file', o.file, 'pages', o.pages, 'price', o.price, 'deposit', o.deposit,
    'yes', o.yes_at is not null, 'mine', mine, 'who', case when mine then o.contact->>'name' end, 'pay', case when mine then o.pay end, 'paid', o.paid_at is not null, 'gecko', me.side is not distinct from 'gecko');
end
$$;
-- Opened, by somebody who isn't Gecko. Counted once an hour, so a page left open or read twice in a row is one reading.
create function g.offer_seen(p_code text) returns void language plpgsql security definer set search_path = '' as $$
declare o g.offers; me g.people := g.me();
begin
  if me.side is not distinct from 'gecko' then return; end if;
  update g.offers set opened_at = coalesce(opened_at, clock_timestamp()), seen_at = clock_timestamp(), seen = seen + 1
    where code = p_code and not gone and not closed and (seen_at is null or seen_at < clock_timestamp() - interval '1 hour') returning * into o;
  if o.id is not null then perform g.ping(o.brand_id, array['gecko']); end if;
end
$$;
create function g.offer_yes(p_code text, p_id uuid, p_hash text, p_data jsonb) returns void language plpgsql security definer set search_path = '' as $$
declare o g.offers; nm text := trim(coalesce(p_data->>'name', '')); ph text := trim(coalesce(p_data->>'phone', '')); em text := trim(coalesce(p_data->>'email', '')); who uuid;
begin
  if p_id is null or coalesce(p_hash, '') !~ '^[0-9a-f]{64}$' then raise exception 'bad_call'; end if;
  select * into o from g.offers where code = p_code and not gone for update;
  if o.id is null or exists (select 1 from g.brands b where b.id = o.brand_id and b.gone) then raise exception 'not_found'; end if;
  if o.yes_at is not null then if o.yes_hash = p_hash then return; end if; raise exception 'not_now'; end if;  -- the same yes twice, or somebody was faster
  if o.closed then raise exception 'not_now'; end if;
  if length(nm) not between 1 and 120 or length(regexp_replace(ph, '\D', '', 'g')) not between 8 and 15 or length(ph) > 40 or length(em) > 200 or (em <> '' and em !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$') then raise exception 'needs_words'; end if;
  insert into g.people (name, side, by_link) values (nm, 'client', true) returning id into who;
  insert into g.seats (person_id, brand_id, decides, money) values (who, o.brand_id, true, true);
  update g.offers set yes_at = clock_timestamp(), yes_person = who, yes_hash = p_hash, contact = jsonb_build_object('name', nm, 'phone', ph, 'email', em) where id = o.id;
  insert into g.events (id, person_id, brand_id, what, data) values (p_id, who, o.brand_id, 'offer_yes', jsonb_build_object('offer', o.id, 'name', o.title));
end
$$;

-- ---------- Gecko's presses ----------
-- offer: a proposal, with its brand if the brand is new. offer_shut and offer_open: nobody can say yes to it, or they can again.
-- offer_paid: the deposit is here. It opens the month, and the way in for whoever said yes.
alter function g.press(uuid, text, uuid, text, jsonb) rename to press_shoot;
create function g.press(p_id uuid, p_what text, p_on uuid, p_seen text default null, p_data jsonb default '{}') returns jsonb
language plpgsql security definer set search_path = '' as $$
declare me g.people := g.me(); e g.events; old g.events; o g.offers; b g.brands; d jsonb := coalesce(p_data, '{}'); was jsonb := '{}'; nw jsonb; brand uuid; month uuid; invite uuid; nm text; at_once boolean;
begin
  if p_what = 'undo' then select * into old from g.events where id = p_on and what in ('offer', 'offer_paid'); end if;
  if p_what is null or (p_what not in ('offer', 'offer_shut', 'offer_open', 'offer_paid') and old.id is null) then return g.press_shoot(p_id, p_what, p_on, p_seen, p_data); end if;

  if me.id is null then raise exception 'sign_in'; end if;
  if p_id is null or p_on is null or jsonb_typeof(d) <> 'object' then raise exception 'bad_call'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_id::text, 0));
  select * into e from g.events where id = p_id;
  if found then if e.person_id <> me.id then raise exception 'bad_call'; end if; return e.now; end if;
  if coalesce(me.role, '') not in ('founder', 'producer') then raise exception 'not_you'; end if;

  if p_what = 'offer' then
    brand := (d->>'brand')::uuid; nm := trim(coalesce(d->>'title', ''));
    if brand is null or exists (select 1 from g.offers x where x.id = p_on) then raise exception 'bad_call'; end if;
    if length(nm) not between 1 and 200 then raise exception 'needs_words'; end if;
    perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(brand::text, 3));
    select * into b from g.brands where id = brand;
    if b.id is null then
      if length(trim(coalesce(d->>'brand_name', ''))) not between 1 and 160 then raise exception 'needs_words'; end if;
      insert into g.brands (id, name) values (brand, trim(d->>'brand_name')) returning * into b; was := '{"new_brand": true}';
    elsif b.gone then raise exception 'not_found'; end if;
    begin
      insert into g.offers (id, brand_id, code, title, lang, file, pages, price, deposit, pay, by_id) values (p_on, brand, d->>'code', nm, coalesce(d->>'lang', 'fr'), d->>'file', coalesce(d->'pages', '[]'),
        coalesce((d->>'price')::numeric, 0), coalesce((d->>'deposit')::numeric, 0), trim(coalesce(d->>'pay', '')), me.id);
    exception when check_violation or not_null_violation or unique_violation or numeric_value_out_of_range or invalid_text_representation then raise exception 'bad_call'; end;
    nw := jsonb_build_object('offer', p_on, 'brand', brand); d := jsonb_build_object('offer', p_on, 'name', b.name);

  elsif p_what = 'undo' then
    if old.person_id <> me.id or old.undone or old.at < clock_timestamp() - interval '10 minutes' then raise exception 'nothing_to_undo'; end if;
    select * into o from g.offers where id = (old.data->>'offer')::uuid for update; brand := old.brand_id; month := old.month_id;
    if old.what = 'offer' then
      if o.opened_at is not null or o.yes_at is not null then raise exception 'nothing_to_undo'; end if;
      update g.offers set gone = true where id = o.id;
      if old.was ? 'new_brand' and not exists (select 1 from g.months x where x.brand_id = brand) and not exists (select 1 from g.offers x where x.brand_id = brand and not x.gone) then update g.brands set gone = true where id = brand; end if;
    else
      if exists (select 1 from g.reels r where r.month_id = month) or exists (select 1 from g.invites i where i.id = (old.now->>'invite')::uuid and i.opened_at is not null) then raise exception 'nothing_to_undo'; end if;
      update g.months set gone = true where id = month;
      update g.invites set gone = true where id = (old.now->>'invite')::uuid;
      update g.offers set paid_at = null, month_id = null where id = o.id;
    end if;
    update g.events set undone = true where id = old.id;
    d := jsonb_build_object('of', old.id, 'what', old.what); nw := jsonb_build_object('undone', old.id);

  else
    select * into o from g.offers where id = p_on and not gone for update;
    if o.id is null then raise exception 'not_found'; end if;
    brand := o.brand_id;
    if p_what in ('offer_shut', 'offer_open') then
      if o.yes_at is not null then raise exception 'not_now'; end if;
      update g.offers set closed = p_what = 'offer_shut' where id = o.id;
      nw := jsonb_build_object('offer', o.id);
    else
      if o.yes_at is null or o.paid_at is not null then raise exception 'not_now'; end if;
      month := (d->>'month')::uuid; nm := trim(coalesce(d->>'name', ''));
      if month is null or (d->>'invite')::uuid is null or exists (select 1 from g.months x where x.id = month) then raise exception 'bad_call'; end if;
      if length(nm) not between 1 and 80 then raise exception 'needs_words'; end if;
      if exists (select 1 from g.months x where x.brand_id = brand and x.name = nm and not x.gone) then raise exception 'month_exists'; end if;
      insert into g.months (id, brand_id, name, price) values (month, brand, nm, o.price);
      at_once := o.deposit >= o.price;
      if o.price > 0 then
        insert into g.money (month_id, dir, label, amount, opens, paid_on) values (month, 'in', case when at_once then 'full' else 'deposit' end, case when at_once then o.price else o.deposit end, 'shoot', current_date);
        if not at_once then insert into g.money (month_id, dir, label, amount, opens) values (month, 'in', 'balance', o.price - o.deposit, 'files'); end if;
      end if;
      -- The way in was made by the device that said yes. Three months: somebody may pay and open it much later.
      -- Pressed, taken back and pressed again: it is the same way in, open again.
      insert into g.invites (id, person_id, hash, by_id, until) values ((d->>'invite')::uuid, o.yes_person, o.yes_hash, me.id, clock_timestamp() + interval '90 days')
        on conflict (hash) do update set gone = false, until = excluded.until where invites.person_id = excluded.person_id and invites.opened_at is null returning id into invite;
      if invite is null then raise exception 'bad_call'; end if;
      update g.offers set paid_at = clock_timestamp(), month_id = month where id = o.id;
      nw := jsonb_build_object('month', month, 'invite', invite);
    end if;
    select * into b from g.brands where id = brand;
    d := jsonb_build_object('offer', o.id, 'name', b.name);
  end if;
  insert into g.events (id, person_id, brand_id, month_id, what, data, was, now) values (p_id, me.id, brand, month, p_what, d, was, nw);
  return nw;
end
$$;

alter function g.home() rename to home_before;
create function g.home() returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare x jsonb := g.home_before();
begin
  return case when x->'me'->>'role' in ('founder', 'producer') then x || jsonb_build_object('offers', g.offers_for(g.me())) else x end;
end
$$;

revoke all on function g.offers_for(g.people), g.offer(text, text), g.offer_seen(text), g.offer_yes(text, uuid, text, jsonb), g.press(uuid, text, uuid, text, jsonb), g.press_shoot(uuid, text, uuid, text, jsonb),
  g.home(), g.home_before() from public, authenticated, anon;
grant execute on function g.press(uuid, text, uuid, text, jsonb), g.home() to authenticated;

-- ---------- the doors ----------
-- next_* is for people with a login, and nobody else. lead_* is these three, for whoever holds the code of a proposal.
create function public.lead_offer(p_code text, p_hash text default null) returns jsonb language sql stable security definer set search_path = '' as $$ select g.offer(p_code, p_hash) $$;
create function public.lead_seen(p_code text) returns void language sql security definer set search_path = '' as $$ select g.offer_seen(p_code) $$;
create function public.lead_yes(p_code text, p_id uuid, p_hash text, p_data jsonb) returns void language sql security definer set search_path = '' as $$ select g.offer_yes(p_code, p_id, p_hash, p_data) $$;
-- Who may put a file away: the founder and the producer.
create function public.next_may_file() returns boolean language sql stable security definer set search_path = '' as $$ select coalesce((g.me()).role in ('founder', 'producer'), false) $$;
revoke all on function public.lead_offer(text, text), public.lead_seen(text), public.lead_yes(text, uuid, text, jsonb), public.next_may_file() from public, anon, authenticated;
grant execute on function public.lead_offer(text, text), public.lead_seen(text), public.lead_yes(text, uuid, text, jsonb) to anon, authenticated;
grant execute on function public.next_may_file() to authenticated;

-- The documents. A public shelf whose addresses can't be guessed or listed: they are handed out by g.offer, to whoever has the code.
do $do$
begin
  if exists (select 1 from information_schema.tables where table_schema = 'storage' and table_name = 'buckets') then
    insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
      values ('offers', 'offers', true, 26214400, array['application/pdf', 'image/webp', 'image/jpeg', 'image/png']) on conflict (id) do nothing;
    execute $p$create policy offers_insert on storage.objects for insert to authenticated with check (bucket_id = 'offers' and public.next_may_file())$p$;
  end if;
end
$do$;
