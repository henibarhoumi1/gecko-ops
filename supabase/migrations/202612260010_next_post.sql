-- The new Gecko app, after the shoot: whose hands each video is in, by when, and a look inside Gecko before a client sees it.
--
-- Where a video stands is still read off its reel (part 1). What this adds is Gecko's alone: the editor, the day, "I'm on it",
-- and the tries: versions shown to the founder or the producer first. A try becomes a version when somebody sends it.
-- The press learns cut_plan, cut_start, cut_try and cut_back; whatever isn't one of these goes to the one before.

alter table g.reels add column cut_due date, add column cut_on timestamptz;
create table g.tries (
  id uuid primary key, reel_id uuid not null references g.reels(id), n int not null, content jsonb not null check (jsonb_typeof(content) = 'object' and length(content::text) <= 4000),
  by_id uuid not null references g.people(id), at timestamptz not null default clock_timestamp(), back text check (length(trim(back)) between 1 and 4000), back_by uuid references g.people(id), back_at timestamptz,
  unique (reel_id, n)
);
create index on g.tries ((content->>'file'));
alter table g.tries enable row level security;
revoke all on table g.tries from public, authenticated, anon;

-- Who works on this video: whoever runs the studio, and an editor of its brand, unless it was given to somebody else.
create function g.cuts_it(me g.people, r g.reels) returns boolean language sql stable security definer set search_path = '' as $$
  select me.side = 'gecko' and not me.gone and not r.gone and (me.role in ('founder', 'producer') or (me.role = 'editor' and g.sees(me, r.brand_id) and coalesce(r.editor_id, me.id) = me.id))
$$;
create or replace function g.may_watch(p_file text) returns boolean language plpgsql stable security definer set search_path = '' as $$
declare me g.people := g.me();
begin
  if me.id is null or me.gone then return false; end if;
  return exists (select 1 from g.versions v join g.reels r on r.id = v.reel_id
    where v.what = 'cut' and v.content->>'file' = p_file and not r.gone and g.sees(me, r.brand_id) and (me.side = 'gecko' or v.given))
    or (me.side = 'gecko' and exists (select 1 from g.tries t join g.reels r on r.id = t.reel_id where t.content->>'file' = p_file and not r.gone and g.sees(me, r.brand_id)));
end
$$;

-- ---------- reading ----------
-- Every video from the shoot to online. What went online stays on the board for a month and a half.
create function g.board() returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare me g.people := g.me();
begin
  if me.id is null then raise exception 'sign_in'; end if;
  if me.side <> 'gecko' then raise exception 'not_you'; end if;
  return jsonb_build_object('today', g.today(),
    'people', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'name', p.name, 'role', p.role, 'photo', p.photo) order by array_position(array['founder', 'producer', 'editor'], p.role), lower(p.name)), '[]') from g.people p where p.side = 'gecko' and not p.gone),
    'reels', (select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'month', r.month_id, 'brand', r.brand_id, 'month_name', m.name, 'kind', r.kind, 'step', r.step, 'stand', r.stand, 'since', r.since,
        'title', coalesce((select l.text from g.lines l where l.reel_id = r.id and l.kind = 'title' limit 1), ''), 'due', r.cut_due, 'editor', r.editor_id, 'started', r.cut_on, 'mine', g.cuts_it(me, r),
        'v', c.v, 'seconds', coalesce(case when t.id is not null and x.sent is null then t.content->'seconds' end, c.content->'seconds'),
        'notes', (select count(*) from g.items i where i.reel_id = r.id and i.what = 'cut' and i.state = 'open'),
        'final', exists (select 1 from g.versions f where f.reel_id = r.id and f.what = 'final' and f.given),
        'try', case when t.id is not null and x.sent is null then jsonb_build_object('id', t.id, 'n', t.n, 'at', t.at, 'by', t.by_id, 'content', t.content, 'back', t.back) end)
        order by r.cut_due nulls last, r.since, r.id), '[]')
      from g.reels r join g.months m on m.id = r.month_id join g.brands b on b.id = r.brand_id
      left join lateral (select v.v, v.content, v.at from g.versions v where v.reel_id = r.id and v.what = 'cut' and v.given order by v.v desc limit 1) c on true
      left join lateral (select y.* from g.tries y where y.reel_id = r.id order by y.n desc limit 1) t on true
      left join lateral (select 1 as sent where c.at > t.at) x on true
      where not r.gone and not m.gone and not b.gone and g.sees(me, r.brand_id) and (r.step in ('edit', 'ready') or (r.step = 'live' and r.since > now() - interval '45 days'))));
end
$$;

alter function g.calendar(date, date) rename to calendar_dates;
create function g.calendar(p_from date, p_to date) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare x jsonb := g.calendar_dates(p_from, p_to); me g.people := g.me();  -- the first one asks who is there, and refuses
begin
  return x || jsonb_build_object('cuts', (select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'month', r.month_id, 'brand', r.brand_id, 'day', r.cut_due, 'mine', r.editor_id is not distinct from me.id,
      'title', coalesce((select l.text from g.lines l where l.reel_id = r.id and l.kind = 'title' limit 1), '')) order by r.cut_due, r.id), '[]')
    from g.reels r join g.months m on m.id = r.month_id where not r.gone and not m.gone and g.sees(me, r.brand_id) and r.step = 'edit' and r.stand <> 'sent' and r.cut_due between p_from and p_to));
end
$$;

-- ---------- changing ----------
alter function g.press(uuid, text, uuid, text, jsonb) rename to press_dates;
create function g.press(p_id uuid, p_what text, p_on uuid, p_seen text default null, p_data jsonb default '{}') returns jsonb
language plpgsql security definer set search_path = '' as $$
declare me g.people := g.me(); d jsonb := coalesce(p_data, '{}'); r g.reels; e g.people; t g.tries; j g.events; was jsonb := '{}'; nw jsonb; seat boolean := false;
begin
  if p_what is null or p_what not in ('cut_plan', 'cut_start', 'cut_try', 'cut_back') then
    if p_what = 'undo' and exists (select 1 from g.events y where y.id = p_on and y.what in ('cut_plan', 'cut_start', 'cut_try', 'cut_back')) then raise exception 'nothing_to_undo'; end if;
    return g.press_dates(p_id, p_what, p_on, p_seen, p_data);
  end if;
  if me.id is null then raise exception 'sign_in'; end if;
  if p_id is null or p_on is null or jsonb_typeof(d) <> 'object' then raise exception 'bad_call'; end if;
  if me.side <> 'gecko' or me.gone then raise exception 'not_you'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_id::text, 0));
  select * into j from g.events where id = p_id;
  if found then if j.person_id <> me.id then raise exception 'bad_call'; end if; return j.now; end if;
  select * into r from g.reels where id = p_on for update;
  if r.id is null or r.gone or not g.sees(me, r.brand_id) then raise exception 'not_found'; end if;

  if p_what = 'cut_plan' then
    if me.role not in ('founder', 'producer') then raise exception 'not_you'; end if;
    if r.step in ('ready', 'live') then raise exception 'not_now'; end if;
    was := jsonb_build_object('editor', r.editor_id, 'due', r.cut_due);
    begin
      if d ? 'editor' then
        r.editor_id := nullif(d->>'editor', '')::uuid;
        if r.editor_id is not null then
          select * into e from g.people where id = r.editor_id and side = 'gecko' and not gone;
          if e.id is null then raise exception 'not_found'; end if;
          -- Somebody who cuts a video has to see its brand.
          if not g.sees(e, r.brand_id) then insert into g.seats (person_id, brand_id) values (e.id, r.brand_id) on conflict do nothing; seat := true; end if;
        end if;
      end if;
      if d ? 'due' then r.cut_due := nullif(d->>'due', '')::date; end if;
    exception when invalid_text_representation or invalid_datetime_format or datetime_field_overflow then raise exception 'bad_call'; end;
    update g.reels set editor_id = r.editor_id, cut_due = r.cut_due, with_id = case when step = 'edit' and stand <> 'sent' then r.editor_id else with_id end where id = r.id;
    nw := jsonb_build_object('on', r.id, 'editor', r.editor_id, 'due', r.cut_due, 'seat', seat);
  else
    if r.step <> 'edit' or r.stand = 'sent' then raise exception 'not_now'; end if;
    if p_what = 'cut_start' then
      if not g.cuts_it(me, r) then raise exception 'not_you'; end if;
      was := jsonb_build_object('started', r.cut_on, 'editor', r.editor_id);
      if coalesce((d->>'on')::boolean, true) then
        -- Whoever starts a video nobody had takes it.
        update g.reels set cut_on = coalesce(cut_on, clock_timestamp()), editor_id = coalesce(editor_id, me.id), with_id = coalesce(with_id, me.id) where id = r.id returning * into r;
      else update g.reels set cut_on = null where id = r.id returning * into r; end if;
      nw := jsonb_build_object('on', r.id, 'started', r.cut_on, 'editor', r.editor_id);
    elsif p_what = 'cut_try' then
      if not g.cuts_it(me, r) then raise exception 'not_you'; end if;
      if coalesce(d->'content'->>'file', '') not like 'cuts/' || r.id || '/%' then raise exception 'needs_files'; end if;
      insert into g.tries (id, reel_id, n, content, by_id) values (p_id, r.id, 1 + coalesce((select max(y.n) from g.tries y where y.reel_id = r.id), 0),
        jsonb_build_object('file', d->'content'->>'file', 'seconds', case when jsonb_typeof(d->'content'->'seconds') = 'number' then d->'content'->'seconds' end, 'changed', left(coalesce(d->'content'->>'changed', ''), 500)), me.id) returning * into t;
      update g.reels set cut_on = coalesce(cut_on, clock_timestamp()), editor_id = coalesce(editor_id, me.id) where id = r.id;
      nw := jsonb_build_object('on', r.id, 'n', t.n);
    else
      if me.role not in ('founder', 'producer') then raise exception 'not_you'; end if;
      if trim(coalesce(d->>'text', '')) = '' then raise exception 'needs_words'; end if;
      select * into t from g.tries y where y.reel_id = r.id order by y.n desc limit 1 for update;
      if t.id is null or t.id::text is distinct from d->>'try' or t.back is not null then raise exception 'not_now'; end if;
      update g.tries set back = left(trim(d->>'text'), 4000), back_by = me.id, back_at = clock_timestamp() where id = t.id;
      nw := jsonb_build_object('on', r.id, 'n', t.n);
    end if;
  end if;
  -- Gecko's alone: the client's side hears nothing, and their log says nothing.
  insert into g.events (id, person_id, brand_id, month_id, reel_id, what, data, was, now) values (p_id, me.id, r.brand_id, r.month_id, r.id, p_what, d, was, nw);
  perform g.ping(r.brand_id, array['gecko']);
  return nw;
end
$$;

-- An editor puts a video on the shelf only for a reel they are cutting.
create function g.may_try(p_name text) returns boolean language plpgsql stable security definer set search_path = '' as $$
declare me g.people := g.me(); r g.reels;
begin
  if me.id is null or p_name !~ '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}/[^/]+$' then return false; end if;
  select * into r from g.reels where id = split_part(p_name, '/', 1)::uuid;
  return r.id is not null and r.step = 'edit' and r.stand <> 'sent' and g.cuts_it(me, r);
end
$$;

revoke all on function g.cuts_it(g.people, g.reels), g.may_watch(text), g.board(), g.calendar(date, date), g.calendar_dates(date, date), g.may_try(text), g.press(uuid, text, uuid, text, jsonb), g.press_dates(uuid, text, uuid, text, jsonb) from public, authenticated, anon;
grant execute on function g.press(uuid, text, uuid, text, jsonb) to authenticated;
create function public.next_board() returns jsonb language sql stable security definer set search_path = '' as $$ select g.board() $$;
create function public.next_may_try(p_name text) returns boolean language sql stable security definer set search_path = '' as $$ select g.may_try(p_name) $$;
revoke all on function public.next_board(), public.next_may_try(text) from public, anon, authenticated;
grant execute on function public.next_board(), public.next_may_try(text) to authenticated;
do $do$
begin
  if exists (select 1 from information_schema.tables where table_schema = 'storage' and table_name = 'buckets') then
    execute $p$create policy cuts_try on storage.objects for insert to authenticated with check (bucket_id = 'cuts' and public.next_may_try(name))$p$;
  end if;
end
$do$;
