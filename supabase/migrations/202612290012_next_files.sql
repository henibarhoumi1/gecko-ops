-- The new Gecko app, the files: previews, final files, covers, receipts, photos, stills.
--
-- A file lives on R2 (through our worker, in parts that carry on where they stopped) or, until that bucket exists, on a private
-- shelf here. This table knows each one: whose it is, which parts have landed, and who may open it. The worker and the shelf ask
-- these functions every time, with the login of the person who wants the file. They decide nothing themselves.
-- In a version, a file is written "files/<id>".

-- What the studio sets for itself. Each part that needs a setting reads it here, with its own answer when nothing was set.
create table g.settings (what text primary key check (what ~ '^[a-z][a-z0-9_]{1,40}$'), value jsonb not null, by_id uuid references g.people(id), at timestamptz not null default clock_timestamp());
create table g.files (
  id uuid primary key, kind text not null check (kind in ('preview', 'final', 'cover', 'receipt', 'photo', 'still')),
  on_id uuid not null, reel_id uuid references g.reels(id), brand_id uuid references g.brands(id),
  name text not null check (length(trim(name)) between 1 and 200), type text not null check (length(type) between 3 and 120), size bigint not null check (size > 0),
  mark text not null default '',          -- tells a file from another one of the same name, so the same one carries on
  store text not null check (store in ('r2', 'shelf')), key text not null unique, upload text,
  by_id uuid not null references g.people(id), at timestamptz not null default clock_timestamp(), done_at timestamptz, gone boolean not null default false
);
create index on g.files (reel_id); create index on g.files (kind, on_id);
create table g.file_parts (file_id uuid not null references g.files(id), n int not null check (n between 1 and 10000), etag text not null check (length(etag) between 1 and 200), primary key (file_id, n));
alter table g.settings enable row level security; alter table g.files enable row level security; alter table g.file_parts enable row level security;
revoke all on table g.settings, g.files, g.file_parts from public, authenticated, anon;

create function g.setting(p_what text, p_else jsonb) returns jsonb language sql stable security definer set search_path = '' as $$ select coalesce((select value from g.settings where what = p_what), p_else) $$;
create function g.boss(me g.people) returns boolean language sql immutable set search_path = '' as $$ select me.id is not null and not me.gone and coalesce(me.role in ('founder', 'producer'), false) $$;

-- ---------- room ----------
-- How much is taken on each side, and how much there is. On R2, what is still on its way counts too.
create function g.room(p_store text) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare used bigint := 0; lim numeric;
begin
  if p_store = 'r2' then
    select coalesce(sum(size), 0) into used from g.files where store = 'r2' and (done_at is not null or at > now() - interval '7 days');
    lim := (g.setting('room_r2_gb', '10')#>>'{}')::numeric;
  else
    -- Everything on the shelves, the live app's files too: they share one room.
    if exists (select 1 from information_schema.columns where table_schema = 'storage' and table_name = 'objects' and column_name = 'metadata') then
      execute $q$select coalesce(sum((metadata->>'size')::bigint), 0) from storage.objects$q$ into used;
    else select coalesce(sum(size), 0) into used from g.files where store = 'shelf' and done_at is not null; end if;
    lim := (g.setting('room_shelf_gb', '1')#>>'{}')::numeric;
  end if;
  return jsonb_build_object('used', used, 'all', (lim * 1073741824)::bigint);
end
$$;
create function g.space() returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  if not g.boss(g.me()) then raise exception 'not_you'; end if;
  return jsonb_build_object('r2', g.room('r2'), 'shelf', g.room('shelf'),
    'files', (select coalesce(jsonb_agg(jsonb_build_object('month', x.month, 'name', x.name, 'brand', x.brand, 'size', x.size, 'n', x.n) order by x.size desc), '[]') from (
      select r.month_id as month, max(m.name) as name, max(b.name) as brand, sum(f.size) as size, count(*) as n from g.files f left join g.reels r on r.id = f.reel_id left join g.months m on m.id = r.month_id left join g.brands b on b.id = f.brand_id
      where f.done_at is not null group by 1) x));
end
$$;

-- ---------- who ----------
create function g.may_put(me g.people, p_kind text, p_on uuid) returns boolean language plpgsql stable security definer set search_path = '' as $$
declare r g.reels;
begin
  if me.id is null or me.gone or me.side <> 'gecko' then return false; end if;
  if p_kind in ('preview', 'final', 'cover', 'still') then
    select * into r from g.reels where id = p_on;
    if r.id is null or r.gone or not g.sees(me, r.brand_id) then return false; end if;
    return g.boss(me) or p_kind = 'still' or g.cuts_it(me, r);
  end if;
  return g.boss(me);
end
$$;
-- 'yes', 'balance_first', or 'not_found'. What isn't yours and what doesn't exist get the same answer.
create function g.file_right(me g.people, f g.files) returns text language plpgsql stable security definer set search_path = '' as $$
declare r g.reels; inside text := '%' || f.id || '%';
begin
  if me.id is null or me.gone or f.id is null or f.gone or f.done_at is null then return 'not_found'; end if;
  if g.boss(me) then return 'yes'; end if;
  if f.reel_id is null then return case when me.side = 'gecko' and f.kind = 'photo' then 'yes' else 'not_found' end; end if;
  select * into r from g.reels where id = f.reel_id;
  if r.gone or not g.sees(me, r.brand_id) then return 'not_found'; end if;
  if me.side = 'gecko' then return 'yes'; end if;
  if f.kind = 'preview' and exists (select 1 from g.versions v where v.reel_id = r.id and v.what = 'cut' and v.given and v.content::text like inside) then return 'yes'; end if;
  if f.kind in ('final', 'cover') and r.step in ('ready', 'live') and exists (select 1 from g.versions v where v.reel_id = r.id and v.what = 'final' and v.given and v.content::text like inside) then
    return case when g.gate_open(r.month_id, 'files') then 'yes' else 'balance_first' end;
  end if;
  return 'not_found';
end
$$;

-- ---------- a file goes up ----------
-- Asked again with the same file, by the same person: the same upload, with the parts that have landed.
create function g.file_start(p_id uuid, p_kind text, p_on uuid, p_store text, p_data jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare me g.people := g.me(); f g.files; r g.reels; sz bigint; room jsonb; nm text; ty text;
begin
  if me.id is null then raise exception 'sign_in'; end if;
  if p_id is null or p_on is null or jsonb_typeof(p_data) is distinct from 'object' or coalesce(p_store, '') not in ('r2', 'shelf') then raise exception 'bad_call'; end if;
  if not g.may_put(me, p_kind, p_on) then raise exception 'not_you'; end if;
  nm := left(trim(regexp_replace(coalesce(p_data->>'name', ''), '[[:cntrl:]/\\]+', ' ', 'g')), 200); ty := lower(coalesce(p_data->>'type', ''));
  begin sz := (p_data->>'size')::bigint; exception when others then raise exception 'bad_call'; end;
  if nm = '' or coalesce(sz, 0) <= 0 then raise exception 'bad_call'; end if;
  if ty !~ '^[a-z0-9.+-]+/[a-z0-9.+-]+$' then ty := 'application/octet-stream'; end if;
  if (p_kind = 'preview' and ty !~ '^(video/(mp4|quicktime|webm)|image/(jpeg|png|webp))$') or (p_kind in ('cover', 'photo', 'still') and ty !~ '^image/(jpeg|png|webp)$')
    or (p_kind = 'receipt' and ty !~ '^(image/(jpeg|png|webp)|application/pdf)$') then raise exception 'wrong_kind'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('g.files', 12));
  select * into f from g.files where id = p_id;
  if f.id is not null and (f.by_id <> me.id or f.kind <> p_kind or f.on_id <> p_on) then raise exception 'bad_call'; end if;
  if f.id is null then
    select * into f from g.files x where x.by_id = me.id and x.kind = p_kind and x.on_id = p_on and x.name = nm and x.size = sz and x.mark = left(coalesce(p_data->>'mark', ''), 100) and x.store = p_store
      and x.done_at is null and not x.gone and x.at > now() - interval '6 days' order by x.at desc limit 1;
  end if;
  if f.id is null then
    if sz > (case p_store when 'r2' then 5368709120 else 52428800 end) then raise exception 'too_big'; end if;
    room := g.room(p_store);
    if (room->>'used')::bigint + sz > (room->>'all')::bigint then raise exception 'no_room'; end if;
    if p_kind in ('preview', 'final', 'cover', 'still') then select * into r from g.reels where id = p_on; end if;
    insert into g.files (id, kind, on_id, reel_id, brand_id, name, type, size, mark, store, key, by_id)
      values (p_id, p_kind, p_on, r.id, r.brand_id, nm, ty, sz, left(coalesce(p_data->>'mark', ''), 100), p_store, case p_store when 'r2' then 'next/' else '' end || p_kind || '/' || p_id, me.id) returning * into f;
  end if;
  return jsonb_build_object('id', f.id, 'store', f.store, 'key', f.key, 'type', f.type, 'name', f.name, 'size', f.size, 'upload', f.upload, 'done', f.done_at is not null,
    'parts', (select coalesce(jsonb_agg(p.n order by p.n), '[]') from g.file_parts p where p.file_id = f.id));
end
$$;
create function g.my_file(p_id uuid) returns g.files language plpgsql security definer set search_path = '' as $$
declare me g.people := g.me(); f g.files;
begin
  if me.id is null then raise exception 'sign_in'; end if;
  select * into f from g.files where id = p_id and by_id = me.id and not gone for update;
  if f.id is null then raise exception 'not_found'; end if;
  return f;
end
$$;
-- The worker writes down the upload it opened, and each part that landed. The first upload wins if two were opened at once.
create function g.file_part(p_id uuid, p_data jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare f g.files := g.my_file(p_id);
begin
  if f.done_at is null then
    if p_data ? 'upload' then update g.files set upload = coalesce(upload, p_data->>'upload') where id = f.id returning * into f; end if;
    if p_data ? 'n' then
      insert into g.file_parts (file_id, n, etag) values (f.id, (p_data->>'n')::int, p_data->>'etag') on conflict (file_id, n) do update set etag = excluded.etag;
    end if;
  end if;
  return jsonb_build_object('id', f.id, 'store', f.store, 'key', f.key, 'size', f.size, 'upload', f.upload, 'done', f.done_at is not null,
    'parts', (select coalesce(jsonb_agg(jsonb_build_object('partNumber', p.n, 'etag', p.etag) order by p.n), '[]') from g.file_parts p where p.file_id = f.id));
end
$$;
create function g.file_done(p_id uuid) returns jsonb language plpgsql security definer set search_path = '' as $$
declare f g.files := g.my_file(p_id); here boolean := true;
begin
  if f.done_at is null then
    -- On the shelf, it has to be there before anybody is told that it is.
    if f.store = 'shelf' and exists (select 1 from information_schema.tables where table_schema = 'storage' and table_name = 'objects') then
      execute 'select exists (select 1 from storage.objects where bucket_id = $1 and name = $2)' into here using 'files', f.key;
    end if;
    if not here then raise exception 'not_now'; end if;
    update g.files set done_at = clock_timestamp() where id = f.id;
  end if;
  return jsonb_build_object('id', f.id, 'name', f.name, 'size', f.size, 'type', f.type);
end
$$;

-- ---------- a file is opened ----------
create function g.file_open(p_id uuid) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare me g.people := g.me(); f g.files; x text;
begin
  if me.id is null then raise exception 'sign_in'; end if;
  select * into f from g.files where id = p_id; x := g.file_right(me, f);
  if x <> 'yes' then raise exception '%', x; end if;
  return jsonb_build_object('store', f.store, 'key', f.key, 'name', f.name, 'type', f.type, 'size', f.size);
end
$$;
-- For the shelf: may this person put, or read, what is kept under this name?
create function g.may_shelf(p_name text, p_put boolean) returns boolean language plpgsql stable security definer set search_path = '' as $$
declare me g.people := g.me(); f g.files;
begin
  select * into f from g.files where key = p_name and store = 'shelf';
  if f.id is null or me.id is null then return false; end if;
  return case when p_put then f.by_id = me.id and f.done_at is null and not f.gone and g.may_put(me, f.kind, f.on_id) else g.file_right(me, f) = 'yes' end;
end
$$;

-- ---------- the presses that carry files ----------
-- A file named in a press has to be this reel's, and all there. What is written down about it comes from here, never from the press.
create function g.reel_file(p_reel uuid, p_id text, p_kinds text[]) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare f g.files;
begin
  begin select * into f from g.files where id = p_id::uuid; exception when invalid_text_representation then raise exception 'needs_files'; end;
  if f.id is null or f.reel_id is distinct from p_reel or f.done_at is null or f.gone or not f.kind = any (p_kinds) then raise exception 'needs_files'; end if;
  return jsonb_build_object('id', f.id, 'name', f.name, 'size', f.size, 'type', f.type);
end
$$;
create function g.final_content(p_reel uuid, c jsonb) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare fs jsonb := '[]'; x jsonb; link text := trim(coalesce(c->>'link', ''));
begin
  if jsonb_typeof(c) is distinct from 'object' then raise exception 'needs_content'; end if;
  if jsonb_typeof(c->'files') = 'array' then for x in select e from jsonb_array_elements(c->'files') e loop fs := fs || g.reel_file(p_reel, coalesce(x->>'id', x#>>'{}'), array['final']); end loop; end if;
  if link <> '' and link !~ '^https://[^\s]+\.[^\s]+$' then raise exception 'bad_call'; end if;
  if jsonb_array_length(fs) = 0 and link = '' then raise exception 'needs_content'; end if;
  return jsonb_strip_nulls(jsonb_build_object('link', nullif(link, ''), 'files', case when jsonb_array_length(fs) > 0 then fs end, 'caption', nullif(left(trim(coalesce(c->>'caption', '')), 4000), ''),
    'title', nullif(left(trim(coalesce(c->>'title', '')), 200), ''), 'cover', case when c->>'cover' is not null then g.reel_file(p_reel, coalesce(c->'cover'->>'id', c->>'cover'), array['cover']) end));
end
$$;

-- A version somebody watches: {file, seconds, changed}, with a second start of the same video in b, or the pictures of a
-- carousel or a photo set, in their order: {files: [...], changed}.
create function g.cut_content(p_reel uuid, c jsonb) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare fs jsonb := '[]'; x jsonb; one jsonb; b jsonb := '{}'; r_kind text;
begin
  if jsonb_typeof(c->'title') = 'string' then b := jsonb_build_object('title', left(c->>'title', 300)); end if;
  if jsonb_typeof(c->'files') = 'array' then
    select kind into r_kind from g.reels where id = p_reel;
    if r_kind = 'reel' then raise exception 'wrong_kind'; end if;
    if jsonb_array_length(c->'files') not between 1 and 60 then raise exception 'needs_files'; end if;
    for x in select e from jsonb_array_elements(c->'files') e loop
      one := g.reel_file(p_reel, coalesce(x->>'id', x#>>'{}'), array['preview']);
      if one->>'type' not like 'image/%' then raise exception 'wrong_kind'; end if;
      fs := fs || one;
    end loop;
    return jsonb_build_object('files', fs, 'changed', left(coalesce(c->>'changed', ''), 500)) || b;
  end if;
  -- A video from before this storage has another address. It was checked where it went up.
  if c->>'file' like 'files/%' then perform g.reel_file(p_reel, substr(c->>'file', 7), array['preview']);
  elsif coalesce(c->>'file', '') !~ '^(cuts|previews)/' then raise exception 'needs_files'; end if;
  if jsonb_typeof(c->'b') = 'object' then
    if coalesce(c->'b'->>'file', '') not like 'files/%' or c->'b'->>'file' = c->>'file' then raise exception 'needs_files'; end if;
    perform g.reel_file(p_reel, substr(c->'b'->>'file', 7), array['preview']);
    b := b || jsonb_build_object('b', jsonb_build_object('file', c->'b'->>'file', 'seconds', case when jsonb_typeof(c->'b'->'seconds') = 'number' then c->'b'->'seconds' end));
  end if;
  return jsonb_build_object('file', c->>'file', 'seconds', case when jsonb_typeof(c->'seconds') = 'number' then c->'seconds' end, 'changed', left(coalesce(c->>'changed', ''), 500)) || b;
end
$$;
alter table g.tries drop constraint tries_content_check, add constraint tries_content_check check (jsonb_typeof(content) = 'object' and length(content::text) <= 40000);

-- What was handed over can be handed over again: a file was missing, or the wrong one. The client keeps the latest.
insert into g.rules (what, step, stand, who, needs, goes, then_stand, then_maker) values ('deliver', 'ready', 'sent', 'boss', '{files}', 'same', 'sent', 'gecko');

alter function g.press(uuid, text, uuid, text, jsonb) rename to press_post;
create function g.press(p_id uuid, p_what text, p_on uuid, p_seen text default null, p_data jsonb default '{}') returns jsonb
language plpgsql security definer set search_path = '' as $$
declare me g.people := g.me(); d jsonb := coalesce(p_data, '{}'); c jsonb; ours boolean := false; r g.reels; t g.tries; j g.events; nw jsonb;
begin
  c := case when jsonb_typeof(d->'content') = 'object' then d->'content' end;
  if p_what in ('send', 'cut_try', 'deliver') and c is not null and me.side = 'gecko' and not exists (select 1 from g.events x where x.id = p_id) then
    if p_what = 'deliver' then d := d || jsonb_build_object('content', g.final_content(p_on, c));
    elsif c->>'file' like 'files/%' or c ? 'files' or c ? 'b' then c := g.cut_content(p_on, c); d := d || jsonb_build_object('content', c); ours := true; end if;
  end if;
  if p_what is distinct from 'cut_try' or not ours then return g.press_post(p_id, p_what, p_on, p_seen, d); end if;

  -- cut_try, as before, with a file from here.
  if me.id is null then raise exception 'sign_in'; end if;
  if p_id is null or p_on is null then raise exception 'bad_call'; end if;
  if me.side <> 'gecko' or me.gone then raise exception 'not_you'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_id::text, 0));
  select * into j from g.events where id = p_id;
  if found then if j.person_id <> me.id then raise exception 'bad_call'; end if; return j.now; end if;
  select * into r from g.reels where id = p_on for update;
  if r.id is null or r.gone or not g.sees(me, r.brand_id) then raise exception 'not_found'; end if;
  if r.step <> 'edit' or r.stand = 'sent' then raise exception 'not_now'; end if;
  if not g.cuts_it(me, r) then raise exception 'not_you'; end if;
  insert into g.tries (id, reel_id, n, content, by_id) values (p_id, r.id, 1 + coalesce((select max(y.n) from g.tries y where y.reel_id = r.id), 0),
    c, me.id) returning * into t;
  update g.reels set cut_on = coalesce(cut_on, clock_timestamp()), editor_id = coalesce(editor_id, me.id) where id = r.id;
  nw := jsonb_build_object('on', r.id, 'n', t.n);
  insert into g.events (id, person_id, brand_id, month_id, reel_id, what, data, was, now) values (p_id, me.id, r.brand_id, r.month_id, r.id, p_what, d, '{}', nw);
  perform g.ping(r.brand_id, array['gecko']);
  return nw;
end
$$;

revoke all on function g.setting(text, jsonb), g.boss(g.people), g.room(text), g.space(), g.may_put(g.people, text, uuid), g.file_right(g.people, g.files), g.file_start(uuid, text, uuid, text, jsonb), g.my_file(uuid), g.file_part(uuid, jsonb), g.file_done(uuid),
  g.file_open(uuid), g.may_shelf(text, boolean), g.reel_file(uuid, text, text[]), g.final_content(uuid, jsonb), g.cut_content(uuid, jsonb), g.press(uuid, text, uuid, text, jsonb), g.press_post(uuid, text, uuid, text, jsonb) from public, authenticated, anon;
grant execute on function g.press(uuid, text, uuid, text, jsonb) to authenticated;

create function public.next_file_start(p_id uuid, p_kind text, p_on uuid, p_store text, p_data jsonb) returns jsonb language sql security definer set search_path = '' as $$ select g.file_start(p_id, p_kind, p_on, p_store, p_data) $$;
create function public.next_file_part(p_id uuid, p_data jsonb) returns jsonb language sql security definer set search_path = '' as $$ select g.file_part(p_id, p_data) $$;
create function public.next_file_done(p_id uuid) returns jsonb language sql security definer set search_path = '' as $$ select g.file_done(p_id) $$;
create function public.next_file_open(p_id uuid) returns jsonb language sql stable security definer set search_path = '' as $$ select g.file_open(p_id) $$;
create function public.next_may_shelf(p_name text, p_put boolean) returns boolean language sql stable security definer set search_path = '' as $$ select g.may_shelf(p_name, p_put) $$;
create function public.next_space() returns jsonb language sql stable security definer set search_path = '' as $$ select g.space() $$;
revoke all on function public.next_file_start(uuid, text, uuid, text, jsonb), public.next_file_part(uuid, jsonb), public.next_file_done(uuid), public.next_file_open(uuid), public.next_may_shelf(text, boolean), public.next_space() from public, anon, authenticated;
grant execute on function public.next_file_start(uuid, text, uuid, text, jsonb), public.next_file_part(uuid, jsonb), public.next_file_done(uuid), public.next_file_open(uuid), public.next_may_shelf(text, boolean), public.next_space() to authenticated;

-- The shelf for the time before R2. Private: an address is asked for each time, and stops after an hour.
do $do$
begin
  if exists (select 1 from information_schema.tables where table_schema = 'storage' and table_name = 'buckets') then
    insert into storage.buckets (id, name, public, file_size_limit) values ('files', 'files', false, 52428800) on conflict (id) do nothing;
    execute $p$create policy next_files_insert on storage.objects for insert to authenticated with check (bucket_id = 'files' and public.next_may_shelf(name, true))$p$;
    execute $p$create policy next_files_read on storage.objects for select to authenticated using (bucket_id = 'files' and public.next_may_shelf(name, false))$p$;
  end if;
end
$do$;
