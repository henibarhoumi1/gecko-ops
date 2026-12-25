-- The new Gecko app, part 2 of 2: the way in, the doors, the live line.
-- Schema g holds the rules (part 1). Here: how the founder starts, how a client gets in with one link, how a month is
-- opened, the log a person can read, the number that tells every open screen something is new, and error reports.
--
-- 1. A browser reaches no table. It reaches the public.next_* functions at the end of this file, and nothing else.
-- 2. Everything that changes something goes through g.press: one id, one line in the log, one undo.
-- 3. A client's link is kept as a fingerprint only, works once, and stops after 14 days.
-- 4. A live message carries a number and nothing else. The screen then asks for what is new, with its own rights.

alter table g.people add column by_link boolean not null default false, add column gone boolean not null default false;
alter table g.brands add column gone boolean not null default false;
alter table g.months add column gone boolean not null default false, add column at timestamptz not null default clock_timestamp();
create index on g.months (brand_id);
create index on g.events (brand_id, n);

-- ---------- the live line ----------
-- One number for each side of a brand. It goes up when there is something new for that side. A client's number never moves
-- because somebody at Gecko is typing.
create table g.pulse (brand_id uuid not null references g.brands(id), side text not null check (side in ('gecko', 'client')),
  n bigint not null default 0, primary key (brand_id, side));
create function g.ping(p_brand uuid, p_sides text[]) returns void language plpgsql security definer set search_path = '' as $$
declare s text; x bigint;
begin
  foreach s in array p_sides loop
    insert into g.pulse as p (brand_id, side, n) values (p_brand, s, 1)
      on conflict (brand_id, side) do update set n = p.n + 1 returning n into x;
    -- Supabase Realtime. A plain PostgreSQL (the tests) may not have it, and a live message that fails never stops a press.
    if to_regprocedure('realtime.send(jsonb, text, text, boolean)') is not null then
      begin
        execute 'select realtime.send($1, $2, $3, true)' using jsonb_build_object('n', x), 'new', 'g:' || p_brand || ':' || s;
      exception when others then raise warning 'live message not sent: %', sqlerrm;
      end;
    end if;
  end loop;
end
$$;
create function g.on_event() returns trigger language plpgsql security definer set search_path = '' as $$
begin perform g.ping(new.brand_id, array['gecko', 'client']); return null; end
$$;
create trigger says_so after insert on g.events for each row execute function g.on_event();

-- May this person listen to that line? Gecko's people to Gecko's side of their brands, a client to the client's side.
create function g.hears(p_topic text) returns boolean language plpgsql stable security definer set search_path = '' as $$
declare me g.people := g.me(); part text[] := string_to_array(p_topic, ':');
begin
  if me.id is null or cardinality(part) is distinct from 3 or part[1] <> 'g' or part[3] <> me.side then return false; end if;
  if part[2] !~ '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$' then return false; end if;
  return g.sees(me, part[2]::uuid);
end
$$;
do $$
begin
  if to_regclass('realtime.messages') is not null then
    execute $p$create policy "next app: people hear their own brands" on realtime.messages for select to authenticated
      using (extension = 'broadcast' and (select g.hears((select realtime.topic()))))$p$;
  end if;
end
$$;

-- ---------- links ----------
create table g.invites (
  id uuid primary key, person_id uuid not null references g.people(id), hash text not null unique check (hash ~ '^[0-9a-f]{64}$'),
  by_id uuid not null references g.people(id), at timestamptz not null default clock_timestamp(),
  until timestamptz not null default clock_timestamp() + interval '14 days',
  opened_at timestamptz, opener text,       -- opener: a fingerprint of the device that opened it, so a lost answer can be asked for again
  gone boolean not null default false
);
create index on g.invites (person_id);

-- What the worker calls, with the server's own key, when somebody presses "Open my month". Claims the link for that device.
create function g.open_link(p_hash text, p_opener text) returns jsonb language plpgsql security definer set search_path = '' as $$
declare i g.invites; p g.people;
begin
  if coalesce(p_opener, '') !~ '^[0-9a-f]{64}$' then raise exception 'bad_call'; end if;
  select * into i from g.invites where hash = p_hash for update;
  if not found then raise exception 'link_unknown'; end if;
  select * into p from g.people where id = i.person_id;
  if i.gone or p.gone then raise exception 'link_replaced'; end if;
  -- The same device may ask again for a quarter of an hour: the first answer can get lost on the way.
  if i.opened_at is not null and (i.opener is distinct from p_opener or i.opened_at < clock_timestamp() - interval '15 minutes') then raise exception 'link_used'; end if;
  if i.opened_at is null and i.until < clock_timestamp() then raise exception 'link_old'; end if;
  update g.invites set opened_at = coalesce(opened_at, clock_timestamp()), opener = p_opener where id = i.id;
  return jsonb_build_object('person', p.id, 'name', p.name, 'user', p.user_id);
end
$$;
-- The worker made the login. Joins it to the person, once, and writes it in the log.
create function g.opened(p_hash text, p_opener text, p_user uuid) returns void language plpgsql security definer set search_path = '' as $$
declare i g.invites; p g.people; b uuid;
begin
  select * into i from g.invites where hash = p_hash and opener = p_opener and opened_at is not null and not gone for update;
  if not found or p_user is null then raise exception 'link_unknown'; end if;
  select * into p from g.people where id = i.person_id for update;
  if not p.by_link or (p.user_id is not null and p.user_id <> p_user) then raise exception 'bad_call'; end if;
  update g.people set user_id = p_user where id = p.id and user_id is null;
  for b in select brand_id from g.seats where person_id = p.id order by brand_id limit 1 loop
    insert into g.events (id, person_id, brand_id, what) values (i.id, p.id, b, 'opened') on conflict (id) do nothing;
  end loop;
end
$$;

-- ---------- the founder's first time ----------
-- Whoever is the founder in the live app is the founder here. Once.
create function g.may_begin() returns boolean language plpgsql stable security definer set search_path = '' as $$
begin
  if auth.uid() is null or to_regclass('public.workspace_members') is null then return false; end if;
  return not exists (select 1 from g.people where role = 'founder')
    and exists (select 1 from public.workspace_members m where m.user_id = auth.uid() and m.role = 'founder');
end
$$;
create function g.begin(p_name text) returns void language plpgsql security definer set search_path = '' as $$
begin
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('g.begin', 2));
  if (select role from g.people where user_id = auth.uid()) = 'founder' then return; end if;  -- pressed twice
  if not g.may_begin() then raise exception 'not_you'; end if;
  if length(trim(coalesce(p_name, ''))) not between 1 and 120 then raise exception 'needs_words'; end if;
  insert into g.people (user_id, name, side, role) values (auth.uid(), trim(p_name), 'gecko', 'founder');
end
$$;

-- ---------- the one door ----------
-- month: opens a month, with its brand if the brand is new. invite: a client's seat and a link. link: a new link for somebody
-- who has a seat, which closes the ones before it. undo: with the id of one of these presses. Everything else is a reel's
-- press, and g.act knows those.
create function g.press(p_id uuid, p_what text, p_on uuid, p_seen text default null, p_data jsonb default '{}') returns jsonb
language plpgsql security definer set search_path = '' as $$
declare me g.people := g.me(); e g.events; old g.events; b g.brands; m g.months; p g.people; d jsonb := coalesce(p_data, '{}'); was jsonb := '{}'; nw jsonb; brand uuid; month uuid; nm text; shut jsonb;
begin
  if me.id is null then raise exception 'sign_in'; end if;
  if p_id is null or p_what is null or p_on is null or jsonb_typeof(d) <> 'object' then raise exception 'bad_call'; end if;
  if p_what = 'undo' then select * into old from g.events where id = p_on and reel_id is null; end if;
  if p_what not in ('month', 'invite', 'link') and old.id is null then return g.act(p_id, p_what, p_on, p_seen, d); end if;

  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_id::text, 0));
  select * into e from g.events where id = p_id;
  if found then if e.person_id <> me.id then raise exception 'bad_call'; end if; return e.now; end if;
  -- What isn't yours and what doesn't exist get the same answer.
  if old.id is not null and not g.sees(me, old.brand_id) then raise exception 'not_found'; end if;
  if coalesce(me.role, '') not in ('founder', 'producer') then raise exception 'not_you'; end if;

  if p_what = 'month' then
    nm := trim(coalesce(d->>'name', '')); brand := (d->>'brand')::uuid;
    if brand is null then raise exception 'bad_call'; end if;
    if length(nm) not between 1 and 80 then raise exception 'needs_words'; end if;
    perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(brand::text, 3));
    select * into b from g.brands where id = brand;
    if b.id is null then
      if length(trim(coalesce(d->>'brand_name', ''))) not between 1 and 160 then raise exception 'needs_words'; end if;
      insert into g.brands (id, name) values (brand, trim(d->>'brand_name')) returning * into b; was := '{"new_brand": true}';
    elsif b.gone then raise exception 'not_found';
    end if;
    if exists (select 1 from g.months x where x.id = p_on) then raise exception 'bad_call'; end if;
    if exists (select 1 from g.months x where x.brand_id = brand and x.name = nm and not x.gone) then raise exception 'month_exists'; end if;
    insert into g.months (id, brand_id, name) values (p_on, brand, nm); month := p_on;
    nw := jsonb_build_object('month', p_on, 'brand', brand); d := jsonb_build_object('name', nm, 'brand_name', b.name);

  elsif p_what in ('invite', 'link') then
    if coalesce(d->>'hash', '') !~ '^[0-9a-f]{64}$' or (d->>'invite')::uuid is null then raise exception 'bad_call'; end if;
    if p_what = 'invite' then
      brand := p_on; nm := trim(coalesce(d->>'name', ''));
      if not exists (select 1 from g.brands x where x.id = brand and not x.gone) then raise exception 'not_found'; end if;
      if (d->>'person')::uuid is null then raise exception 'bad_call'; end if;
      if length(nm) not between 1 and 120 then raise exception 'needs_words'; end if;
      insert into g.people (id, name, side, by_link) values ((d->>'person')::uuid, nm, 'client', true) returning * into p;
      insert into g.seats (person_id, brand_id, decides, money) values (p.id, brand, coalesce((d->>'decides')::boolean, true), coalesce((d->>'money')::boolean, true));
    else
      select * into p from g.people where id = p_on and by_link and not gone for update;
      select s.brand_id into brand from g.seats s where s.person_id = p.id order by s.brand_id limit 1;
      if p.id is null or brand is null then raise exception 'not_found'; end if;
      with x as (update g.invites set gone = true where person_id = p.id and opened_at is null and not gone returning id) select coalesce(jsonb_agg(id), '[]') into shut from x;
      was := jsonb_build_object('shut', shut);
    end if;
    insert into g.invites (id, person_id, hash, by_id) values ((d->>'invite')::uuid, p.id, d->>'hash', me.id);
    nw := jsonb_build_object('person', p.id, 'invite', d->>'invite', 'until', (select x.until from g.invites x where x.id = (d->>'invite')::uuid));
    d := jsonb_build_object('person', p.id, 'name', p.name, 'invite', d->>'invite');  -- never the fingerprint

  else  -- undo: your own press, within ten minutes, if nothing has been built on it
    if old.person_id <> me.id or old.undone or old.what not in ('month', 'invite', 'link') or old.at < clock_timestamp() - interval '10 minutes' then raise exception 'nothing_to_undo'; end if;
    brand := old.brand_id; month := old.month_id;
    if old.what = 'month' then
      if exists (select 1 from g.reels r where r.month_id = month) or exists (select 1 from g.events x where x.n > old.n and not x.undone and x.what <> 'undo' and (x.month_id = month or (old.was ? 'new_brand' and x.brand_id = brand))) then raise exception 'nothing_to_undo'; end if;
      update g.months set gone = true where id = month;
      if old.was ? 'new_brand' then update g.brands set gone = true where id = brand; end if;
    else
      -- Somebody has already opened it: the link did its work, and taking it back would change nothing.
      update g.invites set gone = true where id = (old.data->>'invite')::uuid and opened_at is null and not gone;
      if not found then raise exception 'nothing_to_undo'; end if;
      if old.what = 'invite' then update g.people set gone = true where id = (old.data->>'person')::uuid;
      else update g.invites set gone = false where id in (select (x#>>'{}')::uuid from jsonb_array_elements(coalesce(old.was->'shut', '[]')) x) and opened_at is null; end if;
    end if;
    update g.events set undone = true where id = old.id;
    d := jsonb_build_object('of', old.id, 'what', old.what); nw := jsonb_build_object('undone', old.id);
  end if;

  insert into g.events (id, person_id, brand_id, month_id, what, data, was, now) values (p_id, me.id, brand, month, p_what, d, was, nw);
  return nw;
end
$$;

-- Typing, and then the live line: Gecko's screens always, the client's only when a client typed.
create function g.type(p_id uuid, p_ops jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare got jsonb := g.write(p_id, p_ops); br uuid; me g.people := g.me();
begin
  if not got ? 'again' then
    select r.brand_id into br from g.reels r where r.id = (p_ops->0->>'reel')::uuid;
    if br is not null then perform g.ping(br, case me.side when 'client' then array['gecko', 'client'] else array['gecko'] end); end if;
  end if;
  return got;
end
$$;

-- ---------- reading ----------
-- The reels of a month, as this person may see them. A client sees a reel once something was given to them, by the name it had then.
create function g.reels_for(me g.people, p_month uuid) returns jsonb language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'kind', r.kind, 'since', r.since, 'step', r.step, 'stand', r.stand, 'turn', g.turn(r), 'scope', r.scope,
      'title', coalesce(case when me.side = g.pen(r) then (select l.text from g.lines l where l.reel_id = r.id and l.kind = 'title') else x.title end, ''))
    order by r.pos, r.id), '[]')
  from g.reels r
  left join lateral (select (select e->>'text' from jsonb_array_elements(v.content) e where e->>'kind' = 'title' limit 1) title
    from g.versions v where v.reel_id = r.id and v.what = 'words' and v.given order by v.v desc limit 1) x on true
  where r.month_id = p_month and not r.gone and (me.side = 'gecko' or x.title is not null or g.pen(r) = me.side)
$$;
create function g.pulse_for(me g.people, p_brand uuid) returns bigint language sql stable security definer set search_path = '' as $$
  select coalesce((select n from g.pulse where brand_id = p_brand and side = me.side), 0)
$$;
-- Everything the first screen needs, in one answer.
create function g.home() returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare me g.people := g.me();
begin
  if auth.uid() is null then raise exception 'sign_in'; end if;
  if me.id is null or me.gone then return jsonb_build_object('me', null, 'may_begin', g.may_begin()); end if;
  return jsonb_build_object(
    'me', jsonb_build_object('id', me.id, 'name', me.name, 'side', me.side, 'role', me.role),
    'brands', (select coalesce(jsonb_agg(jsonb_build_object('id', b.id, 'name', b.name, 'n', g.pulse_for(me, b.id)) order by lower(b.name), b.id), '[]') from g.brands b where not b.gone and g.sees(me, b.id)),
    'months', (select coalesce(jsonb_agg(jsonb_build_object('id', m.id, 'brand', m.brand_id, 'name', m.name, 'reels', g.reels_for(me, m.id)) order by m.at desc, m.id), '[]')
      from g.months m join g.brands b on b.id = m.brand_id where not m.gone and not b.gone and g.sees(me, m.brand_id)),
    'problems', case when me.role = 'founder' then (select count(*) from g.problems where at > now() - interval '7 days') end);
end
$$;
create function g.month(p_month uuid) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare me g.people := g.me(); m g.months; b g.brands; boss boolean; mine jsonb;
begin
  if auth.uid() is null then raise exception 'sign_in'; end if;
  select * into m from g.months where id = p_month; select * into b from g.brands where id = m.brand_id;
  if me.id is null or me.gone or m.id is null or m.gone or b.gone or not g.sees(me, m.brand_id) then raise exception 'not_found'; end if;
  boss := coalesce(me.role in ('founder', 'producer'), false); mine := g.reels_for(me, m.id);
  return jsonb_build_object('id', m.id, 'name', m.name, 'brand', jsonb_build_object('id', b.id, 'name', b.name), 'n', g.pulse_for(me, b.id), 'reels', mine,
    -- How many more there are: a client may know that Gecko is writing, never what.
    'more', case when me.side = 'client' then (select count(*) from g.reels r where r.month_id = m.id and not r.gone) - jsonb_array_length(mine) else 0 end,
    'people', case when boss then (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'name', p.name, 'decides', s.decides, 'money', s.money,
        'in', p.user_id is not null, 'link', (select jsonb_build_object('until', i.until) from g.invites i where i.person_id = p.id and not i.gone and i.opened_at is null order by i.at desc limit 1)) order by lower(p.name), p.id), '[]')
      from g.seats s join g.people p on p.id = s.person_id where s.brand_id = b.id and p.side = 'client' and not p.gone) end,
    -- The log, newest first: this month's lines and the brand's own.
    'log', case when me.side = 'gecko' then (select coalesce(jsonb_agg(x.j order by x.n desc), '[]') from (
        select e.n, jsonb_build_object('id', e.id, 'at', e.at, 'what', e.what, 'who', p.name, 'me', p.id = me.id, 'name', e.data->>'name', 'undone', e.undone) j
        from g.events e join g.people p on p.id = e.person_id
        where e.brand_id = b.id and (e.month_id = m.id or e.month_id is null) and e.what <> 'undo' and (boss or e.reel_id is not null) order by e.n desc limit 40) x) end);
end
$$;

-- ---------- when something breaks ----------
-- What broke, on which page, and the presses before it. Never the words on the page.
create table g.problems (id uuid primary key, person_id uuid references g.people(id), at timestamptz not null default clock_timestamp(),
  page text not null, what text not null, presses jsonb not null default '[]', device text);
create index on g.problems (at);
create function g.problem(p_id uuid, p_data jsonb) returns void language plpgsql security definer set search_path = '' as $$
declare me g.people := g.me();
begin
  if me.id is null then raise exception 'sign_in'; end if;
  if p_id is null or jsonb_typeof(p_data) is distinct from 'object' then raise exception 'bad_call'; end if;
  if (select count(*) from g.problems where person_id = me.id and at > now() - interval '1 hour') >= 30 then return; end if;
  insert into g.problems (id, person_id, page, what, presses, device) values (p_id, me.id, left(coalesce(p_data->>'page', ''), 200), left(coalesce(p_data->>'what', ''), 1000),
    case when jsonb_typeof(p_data->'presses') = 'array' and length((p_data->'presses')::text) <= 8000 then p_data->'presses' else '[]' end, left(p_data->>'device', 300)) on conflict (id) do nothing;
end
$$;
create function g.problems_seen() returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare me g.people := g.me();
begin
  if me.role is distinct from 'founder' then raise exception 'not_you'; end if;
  return (select coalesce(jsonb_agg(x.j order by x.at desc), '[]') from (select z.at, jsonb_build_object('id', z.id, 'at', z.at, 'who', p.name, 'page', z.page, 'what', z.what, 'presses', z.presses) j
    from g.problems z left join g.people p on p.id = z.person_id order by z.at desc limit 50) x);
end
$$;

-- Somebody whose seat was taken back is nobody here, whatever their login says.
create or replace function g.me() returns g.people language sql stable security definer set search_path = '' as $$ select p from g.people p where p.user_id = auth.uid() and not p.gone $$;

-- ---------- what a browser can reach ----------
revoke all on all tables in schema g from public, authenticated, anon;
revoke all on all functions in schema g from public, authenticated, anon;
grant usage on schema g to authenticated, service_role;
grant execute on function g.press(uuid, text, uuid, text, jsonb), g.type(uuid, jsonb), g.read_version(uuid, text, int), g.read_page(uuid),
  g.home(), g.month(uuid), g.begin(text), g.hears(text), g.problem(uuid, jsonb), g.problems_seen() to authenticated;
grant execute on function g.open_link(text, text), g.opened(text, text, uuid) to service_role;

-- Supabase's API only shows schema public, so each door has a one-line front there. They add no rights: they run as whoever calls.
create function public.next_press(p_id uuid, p_what text, p_on uuid, p_seen text default null, p_data jsonb default '{}') returns jsonb language sql set search_path = '' as $$ select g.press(p_id, p_what, p_on, p_seen, p_data) $$;
create function public.next_type(p_id uuid, p_ops jsonb) returns jsonb language sql set search_path = '' as $$ select g.type(p_id, p_ops) $$;
create function public.next_page(p_reel uuid) returns jsonb language sql stable set search_path = '' as $$ select g.read_page(p_reel) $$;
create function public.next_version(p_reel uuid, p_what text, p_v int) returns jsonb language sql stable set search_path = '' as $$ select g.read_version(p_reel, p_what, p_v) $$;
create function public.next_home() returns jsonb language sql stable set search_path = '' as $$ select g.home() $$;
create function public.next_month(p_month uuid) returns jsonb language sql stable set search_path = '' as $$ select g.month(p_month) $$;
create function public.next_begin(p_name text) returns void language sql set search_path = '' as $$ select g.begin(p_name) $$;
create function public.next_problem(p_id uuid, p_data jsonb) returns void language sql set search_path = '' as $$ select g.problem(p_id, p_data) $$;
create function public.next_problems() returns jsonb language sql stable set search_path = '' as $$ select g.problems_seen() $$;
create function public.next_open_link(p_hash text, p_opener text) returns jsonb language sql set search_path = '' as $$ select g.open_link(p_hash, p_opener) $$;
create function public.next_opened(p_hash text, p_opener text, p_user uuid) returns void language sql set search_path = '' as $$ select g.opened(p_hash, p_opener, p_user) $$;
revoke all on function public.next_press(uuid, text, uuid, text, jsonb), public.next_type(uuid, jsonb), public.next_page(uuid), public.next_version(uuid, text, int), public.next_home(), public.next_month(uuid),
  public.next_begin(text), public.next_problem(uuid, jsonb), public.next_problems(), public.next_open_link(text, text), public.next_opened(text, text, uuid) from public, anon, authenticated;
grant execute on function public.next_press(uuid, text, uuid, text, jsonb), public.next_type(uuid, jsonb), public.next_page(uuid), public.next_version(uuid, text, int), public.next_home(), public.next_month(uuid),
  public.next_begin(text), public.next_problem(uuid, jsonb), public.next_problems() to authenticated;
grant execute on function public.next_open_link(text, text), public.next_opened(text, text, uuid) to service_role;
