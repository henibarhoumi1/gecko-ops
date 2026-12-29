-- The new Gecko app, a delivery as a link: /for/maison-lumiere-k7m2x9q4ab. The videos to watch, the ad, the invoice, and the final files.
--
-- 1. The code at the end of the address is the key: whoever has the address may watch. Ten letters nobody can guess, where a proposal has six.
-- 2. The link to the final files is a secret of Gecko's until the founder says the money is here. Before that no answer to a client carries
--    it, nor says that it exists. Taken back, it is a secret again.
-- 3. A client watches. There is nothing here for them to press, write or agree to.
-- 4. Only the founder makes a delivery, reads it from inside, and says that it is paid.

create table g.deliveries (
  id uuid primary key, code text not null unique check (code ~ '^[a-z0-9]+(-[a-z0-9]+)*-[a-z0-9]{10}$' and length(code) <= 80),
  name text not null check (length(trim(name)) between 1 and 160), title text not null default '' check (length(title) <= 200), lang text not null default 'fr' check (lang in ('fr', 'en')),
  due numeric(12, 3) not null default 0 check (due >= 0), had numeric(12, 3) not null default 0 check (had >= 0), had_on date,
  broll text not null default '' check (broll = '' or (broll ~* '^https://[^\s]+$' and length(broll) <= 2000)),
  finals text not null default '' check (finals = '' or (finals ~* '^https://[^\s]+$' and length(finals) <= 2000)),
  paid_at timestamptz, by_id uuid not null references g.people(id), at timestamptz not null default clock_timestamp(), closed boolean not null default false
);
create table g.delivery_files (
  id uuid primary key, delivery_id uuid not null references g.deliveries(id), kind text not null check (kind in ('video', 'ad', 'invoice')),
  title text not null default '' check (length(title) <= 200), file text not null check (file = '' or file ~ '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}/[a-z0-9._-]{1,40}$'),
  still text not null default '' check (still = '' or still ~ '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}/[a-z0-9._-]{1,40}$'),
  size bigint not null default 0 check (size >= 0), w int not null default 0 check (w between 0 and 20000), h int not null default 0 check (h between 0 and 20000),
  seconds numeric(8, 2) not null default 0 check (seconds >= 0), pos int not null default 0, at timestamptz not null default clock_timestamp(), gone boolean not null default false
);
create index on g.delivery_files (delivery_id);
alter table g.deliveries enable row level security;
alter table g.delivery_files enable row level security;
revoke all on table g.deliveries, g.delivery_files from public, authenticated, anon;

create function g.delivers() returns boolean language sql stable security definer set search_path = '' as $$
  select coalesce((select me.id is not null and not me.gone and me.role = 'founder' from g.me() me), false)
$$;
create function g.delivery_file_row(f g.delivery_files) returns jsonb language sql immutable set search_path = '' as $$
  select jsonb_build_object('id', f.id, 'kind', f.kind, 'title', f.title, 'file', f.file, 'still', f.still, 'w', f.w, 'h', f.h, 'seconds', f.seconds)
$$;

-- ---------- the client's one door ----------
create function g.delivery(p_code text) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare d g.deliveries;
begin
  select * into d from g.deliveries where code = p_code and not closed;
  if d.id is null then raise exception 'not_found'; end if;
  return jsonb_build_object('name', d.name, 'title', d.title, 'lang', d.lang, 'due', d.due, 'had', d.had, 'had_on', d.had_on, 'broll', d.broll, 'paid', d.paid_at is not null,
      'files', (select coalesce(jsonb_agg(g.delivery_file_row(f) order by f.pos, f.at, f.id), '[]') from g.delivery_files f where f.delivery_id = d.id and not f.gone))
    || case when d.paid_at is not null then jsonb_build_object('finals', d.finals) else '{}' end;
end
$$;

-- ---------- the founder's side ----------
-- How full the room is that every file of both apps shares, in bytes. Null where nobody can say.
create function g.delivery_room() returns bigint language plpgsql stable security definer set search_path = '' as $$
declare n bigint;
begin
  if exists (select 1 from information_schema.columns where table_schema = 'storage' and table_name = 'objects' and column_name = 'metadata') then
    execute $q$select coalesce(sum((metadata->>'size')::bigint), 0) from storage.objects$q$ into n;
  end if;
  return n;
end
$$;
create function g.deliveries() returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  if not g.delivers() then raise exception 'not_you'; end if;
  return jsonb_build_object('used', g.delivery_room(), 'list', (select coalesce(jsonb_agg(jsonb_build_object('id', d.id, 'code', d.code, 'name', d.name, 'title', d.title, 'lang', d.lang, 'due', d.due, 'had', d.had, 'had_on', d.had_on,
      'broll', d.broll, 'finals', d.finals, 'paid_at', d.paid_at, 'closed', d.closed, 'at', d.at,
      'files', (select coalesce(jsonb_agg(g.delivery_file_row(f) || jsonb_build_object('size', f.size, 'pos', f.pos, 'gone', f.gone) order by f.pos, f.at, f.id), '[]') from g.delivery_files f where f.delivery_id = d.id and f.file <> '')) order by d.at desc), '[]')
    from g.deliveries d));
end
$$;
-- Makes a delivery, or changes the parts that are given.
create function g.save_delivery(p_id uuid, p_data jsonb) returns void language plpgsql security definer set search_path = '' as $$
declare d g.deliveries; me g.people := g.me(); x jsonb := p_data;
begin
  if not g.delivers() then raise exception 'not_you'; end if;
  if p_id is null or jsonb_typeof(x) is distinct from 'object' then raise exception 'bad_call'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_id::text, 29));
  begin
    if not exists (select 1 from g.deliveries y where y.id = p_id) then
      if length(trim(coalesce(x->>'name', ''))) = 0 then raise exception 'needs_words'; end if;
      insert into g.deliveries (id, code, name, by_id) values (p_id, x->>'code', trim(x->>'name'), me.id);
    end if;
    select * into d from g.deliveries where id = p_id for update;
    if x ? 'name' then if length(trim(coalesce(x->>'name', ''))) = 0 then raise exception 'needs_words'; end if; d.name := trim(x->>'name'); end if;
    if x ? 'title' then d.title := trim(coalesce(x->>'title', '')); end if;
    if x ? 'lang' then d.lang := x->>'lang'; end if;
    if x ? 'due' then d.due := coalesce((x->>'due')::numeric, 0); end if;
    if x ? 'had' then d.had := coalesce((x->>'had')::numeric, 0); end if;
    if x ? 'had_on' then d.had_on := nullif(x->>'had_on', '')::date; end if;
    if x ? 'broll' then d.broll := trim(coalesce(x->>'broll', '')); end if;
    if x ? 'finals' then d.finals := trim(coalesce(x->>'finals', '')); end if;
    if x ? 'closed' then d.closed := coalesce((x->>'closed')::boolean, false); end if;
    update g.deliveries set name = d.name, title = d.title, lang = d.lang, due = d.due, had = d.had, had_on = d.had_on, broll = d.broll, finals = d.finals, closed = d.closed where id = p_id;
  exception when check_violation or not_null_violation or unique_violation or invalid_text_representation or invalid_datetime_format or datetime_field_overflow or numeric_value_out_of_range then raise exception 'bad_call'; end;
end
$$;
-- The money is here, or it isn't after all. It opens the final files, and closes them again.
create function g.delivery_paid(p_id uuid, p_done boolean) returns void language plpgsql security definer set search_path = '' as $$
begin
  if not g.delivers() then raise exception 'not_you'; end if;
  if p_done is null then raise exception 'bad_call'; end if;
  update g.deliveries set paid_at = case when p_done then coalesce(paid_at, clock_timestamp()) end where id = p_id;
  if not found then raise exception 'not_found'; end if;
end
$$;
-- A file that is on the shelf, or a change to one: its title, its place, whether it is there. One invoice at a time: a new one takes the old one's place.
create function g.save_delivery_file(p_id uuid, p_data jsonb) returns void language plpgsql security definer set search_path = '' as $$
declare f g.delivery_files; x jsonb := p_data; at_id uuid;
begin
  if not g.delivers() then raise exception 'not_you'; end if;
  if p_id is null or jsonb_typeof(x) is distinct from 'object' then raise exception 'bad_call'; end if;
  begin
    select * into f from g.delivery_files where id = p_id for update;
    if f.id is null then
      at_id := (x->>'delivery')::uuid;
      if coalesce(x->>'file', '') = '' or not exists (select 1 from g.deliveries d where d.id = at_id) then raise exception 'bad_call'; end if;
      perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(at_id::text, 29));
      if (select count(*) from g.delivery_files y where y.delivery_id = at_id and not y.gone) >= 200 then raise exception 'slow_down'; end if;
      insert into g.delivery_files (id, delivery_id, kind, title, file, still, size, w, h, seconds, pos) values (p_id, at_id, x->>'kind', trim(coalesce(x->>'title', '')), x->>'file', coalesce(x->>'still', ''),
        coalesce((x->>'size')::bigint, 0), coalesce((x->>'w')::int, 0), coalesce((x->>'h')::int, 0), coalesce((x->>'seconds')::numeric, 0), coalesce((x->>'pos')::int, 0)) returning * into f;
    else
      update g.delivery_files set title = coalesce(trim(x->>'title'), title), pos = coalesce((x->>'pos')::int, pos), gone = coalesce((x->>'gone')::boolean, gone) where id = p_id returning * into f;
    end if;
    if not f.gone and f.file = '' then raise exception 'not_now'; end if;  -- its file was taken off the shelf for good
    if f.kind = 'invoice' and not f.gone then update g.delivery_files set gone = true where delivery_id = f.delivery_id and kind = 'invoice' and id <> f.id and not gone; end if;
  exception when check_violation or not_null_violation or invalid_text_representation or numeric_value_out_of_range then raise exception 'bad_call'; end;
end
$$;
-- The files of what was taken off this delivery left the shelf, to make room. What is still shown is never touched.
create function g.delivery_emptied(p_id uuid) returns void language plpgsql security definer set search_path = '' as $$
begin
  if not g.delivers() then raise exception 'not_you'; end if;
  update g.delivery_files set file = '', still = '' where delivery_id = p_id and gone;
end
$$;
-- The shelf asks here: the founder puts files there, and takes away only what no delivery shows any more.
create function g.may_deliver(p_name text, p_take boolean) returns boolean language plpgsql stable security definer set search_path = '' as $$
begin
  if not g.delivers() then return false; end if;
  return not coalesce(p_take, true) or not exists (select 1 from g.delivery_files f where not f.gone and (f.file = p_name or f.still = p_name));
end
$$;

revoke all on function g.delivers(), g.delivery_file_row(g.delivery_files), g.delivery(text), g.delivery_room(), g.deliveries(), g.save_delivery(uuid, jsonb), g.delivery_paid(uuid, boolean), g.save_delivery_file(uuid, jsonb),
  g.delivery_emptied(uuid), g.may_deliver(text, boolean) from public, authenticated, anon;

-- Somebody signed out gets no new door: the one that opens a proposal by its code opens a delivery by its own.
create or replace function public.lead_offer(p_code text, p_hash text default null) returns jsonb language sql stable security definer set search_path = '' as $$
  select case when exists (select 1 from g.deliveries d where d.code = p_code) then g.delivery(p_code) else g.offer(p_code, p_hash) end $$;
create function public.next_deliveries() returns jsonb language sql stable security definer set search_path = '' as $$ select g.deliveries() $$;
create function public.next_delivery_save(p_id uuid, p_data jsonb) returns void language sql security definer set search_path = '' as $$ select g.save_delivery(p_id, p_data) $$;
create function public.next_delivery_paid(p_id uuid, p_done boolean) returns void language sql security definer set search_path = '' as $$ select g.delivery_paid(p_id, p_done) $$;
create function public.next_delivery_file(p_id uuid, p_data jsonb) returns void language sql security definer set search_path = '' as $$ select g.save_delivery_file(p_id, p_data) $$;
create function public.next_delivery_emptied(p_id uuid) returns void language sql security definer set search_path = '' as $$ select g.delivery_emptied(p_id) $$;
create function public.next_may_deliver(p_name text, p_take boolean default false) returns boolean language sql stable security definer set search_path = '' as $$ select g.may_deliver(p_name, p_take) $$;
revoke all on function public.next_deliveries(), public.next_delivery_save(uuid, jsonb), public.next_delivery_paid(uuid, boolean), public.next_delivery_file(uuid, jsonb), public.next_delivery_emptied(uuid),
  public.next_may_deliver(text, boolean) from public, anon, authenticated;
grant execute on function public.next_deliveries(), public.next_delivery_save(uuid, jsonb), public.next_delivery_paid(uuid, boolean), public.next_delivery_file(uuid, jsonb), public.next_delivery_emptied(uuid),
  public.next_may_deliver(text, boolean) to authenticated;

-- The files. A shelf whose addresses can't be guessed or listed, like the proposals' one: they are handed out by g.delivery, to whoever has the
-- code. The final files are never here.
do $do$
begin
  if exists (select 1 from information_schema.tables where table_schema = 'storage' and table_name = 'buckets') then
    insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
      values ('deliveries', 'deliveries', true, 52428800, array['video/mp4', 'video/quicktime', 'video/webm', 'image/jpeg', 'image/png', 'image/webp', 'application/pdf']) on conflict (id) do nothing;
    execute $p$create policy deliveries_insert on storage.objects for insert to authenticated with check (bucket_id = 'deliveries' and public.next_may_deliver(name))$p$;
    execute $p$create policy deliveries_read on storage.objects for select to authenticated using (bucket_id = 'deliveries' and public.next_may_deliver(name))$p$;
    execute $p$create policy deliveries_delete on storage.objects for delete to authenticated using (bucket_id = 'deliveries' and public.next_may_deliver(name, true))$p$;
  end if;
end
$do$;
