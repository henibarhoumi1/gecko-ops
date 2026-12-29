-- The new Gecko app, three things around a month: what a month looks at (references and ideas, from both sides), and what is kept about a brand
-- (its strategy, documents, links to what Claude made, files), and an invitation to help with the day of a collaboration.
--
-- 1. A reference is a link, some words, or both, on a month or on one of its reels. What Gecko adds is Gecko's until Gecko shows it.
--    What a client adds is seen by both, belongs to them, and tells Gecko.
-- 2. A paper says who opens it: its author alone, the founder and the producer, or the client too. An editor opens none.
-- 3. The invitation is a wish, never a payment: it opens and closes nothing, and stands apart from the money of a month.
-- 4. Nothing is erased: what is taken away is gone for everybody, and can be put back by whoever took it.

-- ---------- references and ideas ----------
create table g.refs (
  id uuid primary key, month_id uuid not null references g.months(id), reel_id uuid references g.reels(id),
  by_id uuid not null references g.people(id), side text not null check (side in ('gecko', 'client')),
  url text not null default '' check (url = '' or (url ~* '^https?://[^\s]+$' and length(url) <= 2000)), text text not null default '' check (length(text) <= 4000),
  shown boolean not null default false, at timestamptz not null default clock_timestamp(), seen_at timestamptz, gone boolean not null default false,
  check (url <> '' or trim(text) <> '')
);
create index on g.refs (month_id);
alter table g.refs enable row level security;
revoke all on table g.refs from public, authenticated, anon;

-- `p_reels`: the reels this person sees in that month. A client never learns of another one.
create function g.refs_for(me g.people, p_month uuid, p_reels jsonb) returns jsonb language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'reel', r.reel_id, 'side', r.side, 'who', p.name, 'url', r.url, 'text', r.text, 'shown', r.shown, 'at', r.at,
      'fresh', me.side = 'gecko' and r.side = 'client' and r.seen_at is null) order by r.at, r.id), '[]')
  from g.refs r join g.people p on p.id = r.by_id
  where r.month_id = p_month and not r.gone and (r.reel_id is null or exists (select 1 from jsonb_array_elements(p_reels) e where e->>'id' = r.reel_id::text))
    and (me.side = 'gecko' or r.side = 'client' or r.shown)
$$;

create function g.save_ref(p_id uuid, p_month uuid, p_data jsonb) returns void language plpgsql security definer set search_path = '' as $$
declare me g.people := g.me(); br uuid; r g.refs; reel uuid; u text; t text; fresh boolean;
begin
  if me.id is null or me.gone then raise exception 'sign_in'; end if;
  if p_id is null or jsonb_typeof(p_data) is distinct from 'object' then raise exception 'bad_call'; end if;
  select m.brand_id into br from g.months m join g.brands b on b.id = m.brand_id where m.id = p_month and not m.gone and not b.gone;
  if br is null or not g.sees(me, br) then raise exception 'not_found'; end if;
  if (me.side = 'client' and not g.decides(me, br)) or (me.side = 'gecko' and coalesce(me.role, '') not in ('founder', 'producer')) then raise exception 'not_you'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_month::text, 13));
  select * into r from g.refs where id = p_id for update;
  fresh := r.id is null;
  if not fresh and (r.month_id <> p_month or r.side <> me.side) then raise exception 'not_you'; end if;  -- the other side's words are theirs
  u := trim(coalesce(p_data->>'url', r.url, '')); t := trim(coalesce(p_data->>'text', r.text, ''));
  if u = '' and t = '' then raise exception 'needs_words'; end if;
  if length(t) > 4000 or (u <> '' and (u !~* '^https?://[^\s]+$' or length(u) > 2000)) then raise exception 'bad_call'; end if;
  if fresh then
    reel := (p_data->>'reel')::uuid;
    if reel is not null and not exists (select 1 from jsonb_array_elements(g.reels_for(me, p_month)) e where e->>'id' = reel::text) then raise exception 'not_found'; end if;
    if (select count(*) from g.refs x where x.month_id = p_month and x.side = me.side) >= 300 then raise exception 'slow_down'; end if;
    insert into g.refs (id, month_id, reel_id, by_id, side, url, text, shown) values (p_id, p_month, reel, me.id, me.side, u, t, me.side = 'client' or coalesce((p_data->>'shown')::boolean, false));
    if me.side = 'client' then
      insert into g.events (id, person_id, brand_id, month_id, what, data) values (gen_random_uuid(), me.id, br, p_month, 'client_idea', '{}');  -- and this tells every open screen
      return;
    end if;
  else
    update g.refs set url = u, text = t, shown = side = 'client' or coalesce((p_data->>'shown')::boolean, shown), gone = coalesce((p_data->>'gone')::boolean, gone),
      seen_at = case when side = 'client' and (u <> url or t <> text) then null else seen_at end where id = p_id;
  end if;
  perform g.ping(br, array['gecko', 'client']);
end
$$;
-- Gecko read what the client added.
create function g.saw_refs(p_month uuid) returns void language plpgsql security definer set search_path = '' as $$
declare me g.people := g.me(); br uuid;
begin
  if me.id is null or me.gone then raise exception 'sign_in'; end if;
  if coalesce(me.role, '') not in ('founder', 'producer') then raise exception 'not_you'; end if;
  update g.refs set seen_at = clock_timestamp() where month_id = p_month and side = 'client' and seen_at is null;
  if found then select brand_id into br from g.months where id = p_month; perform g.ping(br, array['gecko']); end if;
end
$$;

-- ---------- papers ----------
create table g.papers (
  id uuid primary key, brand_id uuid references g.brands(id), kind text not null check (kind in ('strategy', 'text', 'link', 'file')),
  title text not null check (length(trim(title)) between 1 and 200), body text not null default '' check (length(body) <= 200000),
  url text not null default '' check (url = '' or (url ~* '^https?://[^\s]+$' and length(url) <= 2000)),
  file text not null default '', name text not null default '' check (length(name) <= 300), size bigint not null default 0,
  who text not null default 'gecko' check (who in ('me', 'gecko', 'client')),
  by_id uuid not null references g.people(id), at timestamptz not null default clock_timestamp(), changed_at timestamptz not null default clock_timestamp(), gone boolean not null default false,
  check (kind <> 'strategy' or brand_id is not null), check (kind <> 'link' or url <> ''), check (kind <> 'file' or file <> ''), check (who <> 'client' or brand_id is not null)
);
create index on g.papers (brand_id);
create unique index papers_one_strategy on g.papers (brand_id) where kind = 'strategy' and not gone;
alter table g.papers enable row level security;
revoke all on table g.papers from public, authenticated, anon;

create function g.opens(me g.people, p g.papers) returns boolean language sql stable security definer set search_path = '' as $$
  select coalesce(me.id is not null and not me.gone and not p.gone and case me.side
    when 'client' then p.who = 'client' and g.sees(me, p.brand_id) and exists (select 1 from g.brands b where b.id = p.brand_id and not b.gone)
    else me.role in ('founder', 'producer') and (p.who <> 'me' or p.by_id = me.id) end, false)
$$;
-- A paper in a list: everything but its words. A client isn't told who may open it, nor who wrote it.
create function g.paper_row(me g.people, p g.papers) returns jsonb language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('id', p.id, 'brand', p.brand_id, 'kind', p.kind, 'title', p.title, 'url', p.url, 'file', p.file, 'name', p.name, 'size', p.size, 'changed_at', p.changed_at)
    || case when me.side = 'gecko' then jsonb_build_object('who', p.who, 'mine', p.by_id = me.id, 'by', (select x.name from g.people x where x.id = p.by_id)) else '{}' end
$$;
create function g.papers_for(me g.people, p_brand uuid) returns jsonb language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(g.paper_row(me, p) order by p.kind = 'strategy' desc, p.changed_at desc, p.id), '[]') from g.papers p where (p_brand is null or p.brand_id = p_brand) and g.opens(me, p)
$$;
create function g.archive() returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare me g.people := g.me();
begin
  if me.id is null or me.gone then raise exception 'sign_in'; end if;
  if coalesce(me.role, '') not in ('founder', 'producer') then raise exception 'not_you'; end if;
  return g.papers_for(me, null);
end
$$;
create function g.paper(p_id uuid) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare me g.people := g.me(); p g.papers;
begin
  if me.id is null then raise exception 'sign_in'; end if;
  select * into p from g.papers where id = p_id;
  if p.id is null or not g.opens(me, p) then raise exception 'not_found'; end if;
  return g.paper_row(me, p) || jsonb_build_object('body', p.body);
end
$$;
-- Makes a paper, or changes the parts that are given. `seen`: the last change this person had read, when they change the words.
create function g.save_paper(p_id uuid, p_data jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare me g.people := g.me(); p g.papers; d jsonb := p_data; old uuid;
begin
  if me.id is null or me.gone then raise exception 'sign_in'; end if;
  if coalesce(me.role, '') not in ('founder', 'producer') then raise exception 'not_you'; end if;
  if p_id is null or jsonb_typeof(d) is distinct from 'object' then raise exception 'bad_call'; end if;
  if d ? 'title' and length(trim(coalesce(d->>'title', ''))) not between 1 and 200 then raise exception 'needs_words'; end if;
  if coalesce(d->>'who', 'gecko') not in ('me', 'gecko', 'client') or length(coalesce(d->>'body', '')) > 200000 or (coalesce(d->>'url', '') <> '' and (d->>'url' !~* '^https?://[^\s]+$' or length(d->>'url') > 2000)) then raise exception 'bad_call'; end if;
  if (d->>'brand') is not null and not exists (select 1 from g.brands b where b.id = (d->>'brand')::uuid and not b.gone) then raise exception 'not_found'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('g.papers', 13));
  select * into p from g.papers where id = p_id for update;
  if p.id is null then
    if coalesce(d->>'kind', '') not in ('strategy', 'text', 'link', 'file') or not d ? 'title' then raise exception 'bad_call'; end if;
    if (d->>'kind' = 'strategy' or d->>'who' = 'client') and d->>'brand' is null then raise exception 'bad_call'; end if;
    if d->>'kind' = 'link' and coalesce(d->>'url', '') = '' then raise exception 'needs_words'; end if;
    if d->>'kind' = 'file' and coalesce(d->>'file', '') !~ ('^' || p_id || '/[A-Za-z0-9._-]{1,40}$') then raise exception 'bad_call'; end if;
    if d->>'kind' = 'strategy' and exists (select 1 from g.papers x where x.brand_id = (d->>'brand')::uuid and x.kind = 'strategy' and not x.gone) then raise exception 'changed_since'; end if;
    insert into g.papers (id, brand_id, kind, title, body, url, file, name, size, who, by_id)
      values (p_id, (d->>'brand')::uuid, d->>'kind', trim(d->>'title'), coalesce(d->>'body', ''), coalesce(d->>'url', ''), case when d->>'kind' = 'file' then d->>'file' else '' end,
        left(coalesce(d->>'name', ''), 300), coalesce((d->>'size')::bigint, 0), coalesce(d->>'who', 'gecko'), me.id) returning * into p;
  else
    if p.who = 'me' and p.by_id <> me.id then raise exception 'not_found'; end if;
    if d->>'who' = 'me' and p.by_id <> me.id then raise exception 'not_you'; end if;  -- it would lock its author in and everybody else out
    if d ? 'body' and (d->>'seen')::timestamptz is distinct from p.changed_at then raise exception 'changed_since'; end if;
    old := p.brand_id;
    if d ? 'brand' then p.brand_id := (d->>'brand')::uuid; end if;
    p.who := coalesce(d->>'who', p.who); p.gone := coalesce((d->>'gone')::boolean, p.gone); p.title := coalesce(trim(d->>'title'), p.title); p.body := coalesce(d->>'body', p.body); p.url := coalesce(d->>'url', p.url);
    if (p.kind = 'link' and p.url = '') or (p.brand_id is null and (p.kind = 'strategy' or p.who = 'client')) then raise exception 'bad_call'; end if;
    if p.kind = 'strategy' and not p.gone and exists (select 1 from g.papers x where x.brand_id = p.brand_id and x.kind = 'strategy' and not x.gone and x.id <> p.id) then raise exception 'changed_since'; end if;
    update g.papers set brand_id = p.brand_id, who = p.who, gone = p.gone, title = p.title, body = p.body, url = p.url, changed_at = clock_timestamp() where id = p_id returning * into p;
    if old is not null and old is distinct from p.brand_id then perform g.ping(old, array['gecko', 'client']); end if;
  end if;
  if p.brand_id is not null then perform g.ping(p.brand_id, array['gecko', 'client']); end if;
  return g.paper_row(me, p) || jsonb_build_object('body', p.body);
end
$$;
-- The shelf of the files asks here each time: who may put one there, who may open it.
create function g.may_paper(p_name text, p_put boolean) returns boolean language plpgsql stable security definer set search_path = '' as $$
declare me g.people := g.me();
begin
  if me.id is null or me.gone then return false; end if;
  if p_put then return coalesce(me.role in ('founder', 'producer'), false) and p_name ~ '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}/[A-Za-z0-9._-]{1,40}$'; end if;
  return exists (select 1 from g.papers p where p.file = p_name and p.kind = 'file' and g.opens(me, p));
end
$$;

-- ---------- helping with the day ----------
create table g.helps (
  month_id uuid primary key references g.months(id), amount numeric(12,3) not null check (amount > 0), fr text not null default '' check (length(fr) <= 1000), en text not null default '' check (length(en) <= 1000),
  by_id uuid not null references g.people(id), changed_at timestamptz not null default clock_timestamp(), gone boolean not null default false
);
alter table g.helps enable row level security;
revoke all on table g.helps from public, authenticated, anon;
-- Null takes it back. The client's people all see it: it is there because Gecko put it there. An editor has no part in it.
create function g.save_help(p_month uuid, p_data jsonb) returns void language plpgsql security definer set search_path = '' as $$
declare me g.people := g.me(); br uuid; n numeric;
begin
  if me.id is null or me.gone then raise exception 'sign_in'; end if;
  if coalesce(me.role, '') not in ('founder', 'producer') then raise exception 'not_you'; end if;
  select m.brand_id into br from g.months m join g.brands b on b.id = m.brand_id where m.id = p_month and not m.gone and not b.gone;
  if br is null then raise exception 'not_found'; end if;
  if p_data is null or jsonb_typeof(p_data) = 'null' then
    update g.helps set gone = true, changed_at = clock_timestamp() where month_id = p_month;
  else
    if jsonb_typeof(p_data) <> 'object' or jsonb_typeof(p_data->'amount') is distinct from 'number' then raise exception 'bad_call'; end if;
    n := (p_data->>'amount')::numeric;
    if n <= 0 or n >= 1000000 or length(coalesce(p_data->>'fr', '')) > 1000 or length(coalesce(p_data->>'en', '')) > 1000 then raise exception 'bad_call'; end if;
    insert into g.helps (month_id, amount, fr, en, by_id) values (p_month, n, trim(coalesce(p_data->>'fr', '')), trim(coalesce(p_data->>'en', '')), me.id)
      on conflict (month_id) do update set amount = excluded.amount, fr = excluded.fr, en = excluded.en, by_id = excluded.by_id, changed_at = clock_timestamp(), gone = false;
  end if;
  perform g.ping(br, array['gecko', 'client']);
end
$$;

-- ---------- a month, and the first screen ----------
alter function g.month(uuid) rename to month_money;
create function g.month(p_month uuid) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare x jsonb := g.month_money(p_month); me g.people := g.me();  -- the first one asks who is there, and refuses
begin
  return x || jsonb_build_object('refs', g.refs_for(me, p_month, x->'reels'), 'papers', g.papers_for(me, (x->'brand'->>'id')::uuid),
    'help', case when me.side = 'client' or me.role in ('founder', 'producer') then (select jsonb_build_object('amount', h.amount, 'fr', h.fr, 'en', h.en) from g.helps h where h.month_id = p_month and not h.gone) end);
end
$$;
alter function g.home() rename to home_form;
create function g.home() returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare x jsonb := g.home_form(); me g.people := g.me();
begin
  if me.id is null or me.gone or coalesce(me.role, '') not in ('founder', 'producer') then return x; end if;
  return x || jsonb_build_object('ideas', (select coalesce(jsonb_agg(jsonb_build_object('month', y.month_id, 'n', y.n)), '[]') from (
    select r.month_id, count(*) n from g.refs r join g.months m on m.id = r.month_id join g.brands b on b.id = m.brand_id where r.side = 'client' and r.seen_at is null and not r.gone and not m.gone and not b.gone and g.sees(me, b.id) group by r.month_id) y));
end
$$;

revoke all on function g.refs_for(g.people, uuid, jsonb), g.save_ref(uuid, uuid, jsonb), g.saw_refs(uuid), g.opens(g.people, g.papers), g.paper_row(g.people, g.papers), g.papers_for(g.people, uuid), g.archive(), g.paper(uuid),
  g.save_paper(uuid, jsonb), g.may_paper(text, boolean), g.save_help(uuid, jsonb), g.month(uuid), g.month_money(uuid), g.home(), g.home_form() from public, authenticated, anon;
grant execute on function g.month(uuid), g.home() to authenticated;

create function public.next_ref_save(p_id uuid, p_month uuid, p_data jsonb) returns void language sql security definer set search_path = '' as $$ select g.save_ref(p_id, p_month, p_data) $$;
create function public.next_refs_seen(p_month uuid) returns void language sql security definer set search_path = '' as $$ select g.saw_refs(p_month) $$;
create function public.next_papers() returns jsonb language sql stable security definer set search_path = '' as $$ select g.archive() $$;
create function public.next_paper(p_id uuid) returns jsonb language sql stable security definer set search_path = '' as $$ select g.paper(p_id) $$;
create function public.next_paper_save(p_id uuid, p_data jsonb) returns jsonb language sql security definer set search_path = '' as $$ select g.save_paper(p_id, p_data) $$;
create function public.next_may_paper(p_name text, p_put boolean default false) returns boolean language sql stable security definer set search_path = '' as $$ select g.may_paper(p_name, p_put) $$;
create function public.next_help_save(p_month uuid, p_data jsonb default null) returns void language sql security definer set search_path = '' as $$ select g.save_help(p_month, p_data) $$;
revoke all on function public.next_help_save(uuid, jsonb), public.next_ref_save(uuid, uuid, jsonb), public.next_refs_seen(uuid), public.next_papers(), public.next_paper(uuid), public.next_paper_save(uuid, jsonb), public.next_may_paper(text, boolean) from public, anon, authenticated;
grant execute on function public.next_help_save(uuid, jsonb), public.next_ref_save(uuid, uuid, jsonb), public.next_refs_seen(uuid), public.next_papers(), public.next_paper(uuid), public.next_paper_save(uuid, jsonb), public.next_may_paper(text, boolean) to authenticated;

-- The files. Nothing on this shelf has an address: whoever may open a paper gets one that stops after an hour.
do $do$
begin
  if exists (select 1 from information_schema.tables where table_schema = 'storage' and table_name = 'buckets') then
    insert into storage.buckets (id, name, public, file_size_limit) values ('papers', 'papers', false, 52428800) on conflict (id) do nothing;
    execute $p$create policy papers_insert on storage.objects for insert to authenticated with check (bucket_id = 'papers' and public.next_may_paper(name, true))$p$;
    execute $p$create policy papers_read on storage.objects for select to authenticated using (bucket_id = 'papers' and public.next_may_paper(name, false))$p$;
  end if;
end
$do$;
