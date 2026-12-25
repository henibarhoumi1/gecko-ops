-- The new Gecko app, part 1 of 2: the rules.
-- A new schema, g, beside everything the live app uses. It only adds. Nothing in public changes.
-- The same rules are written a second time in supabase/tests/next/test_rules.py, and the two must agree on every press.

-- GECKO, the rules of the new system, second version. 22 December 2026.
-- Written as a specification that runs, and applied as it is.
--
-- 1. A reel is one row from idea to result. Its idea and its script are lines on the same page.
-- 2. A line has its own id. Notes, changes, shots and history hang on that id, never on a line number.
-- 3. Typing (g.write) never moves a reel. Only a press (g.act) does, and it leaves one line in the log.
-- 4. The other side sees what was given to them, exactly as it was given, and nothing else.
-- 5. It is always exactly one side's move. Nobody types whose: it follows from the row.
-- 6. A month is a box of reels with its own price, payments and gates.
-- 7. The same press, or the same typing, sent twice changes nothing the second time.

create schema g;

-- ---------- who ----------
create table g.people (
  id uuid primary key default gen_random_uuid(), user_id uuid unique,
  name text not null check (length(trim(name)) between 1 and 120),
  side text not null check (side in ('gecko', 'client')),
  role text check (role in ('founder', 'producer', 'editor')),
  check ((side = 'gecko') = (role is not null))
);
create table g.brands (id uuid primary key default gen_random_uuid(), name text not null check (length(trim(name)) between 1 and 160));
-- A client's chair at a brand: may they decide, may they see money. An editor's chair gives them the brand to cut.
create table g.seats (person_id uuid not null references g.people(id), brand_id uuid not null references g.brands(id),
  decides boolean not null default true, money boolean not null default true, primary key (person_id, brand_id));

-- ---------- the month, its money, its gates ----------
create table g.months (
  id uuid primary key default gen_random_uuid(), brand_id uuid not null references g.brands(id), name text not null,
  price numeric(12, 3) not null default 0 check (price >= 0),
  hooks int not null default 2 check (hooks between 1 and 3),    -- how many hooks of each reel get filmed
  rounds int not null default 1 check (rounds between 0 and 9),
  writer text not null default 'gecko' check (writer in ('gecko', 'client'))  -- some clients write their own scripts
);
create table g.money (
  id uuid primary key default gen_random_uuid(), month_id uuid not null references g.months(id),
  dir text not null check (dir in ('in', 'out')), label text not null, amount numeric(12, 3) not null check (amount >= 0),
  opens text check (opens in ('shoot', 'files')),   -- what this payment opens, for this month only
  paid_on date, opened_anyway text, check (opens is null or dir = 'in')
);
create function g.gate_open(p_month uuid, p_gate text) returns boolean language sql stable set search_path = '' as $$
  select not exists (select 1 from g.money m where m.month_id = p_month and m.opens = p_gate and m.paid_on is null and m.opened_anyway is null)
$$;

-- ---------- the reel ----------
create table g.road (kind text, pos int, step text, primary key (kind, pos), unique (kind, step));
insert into g.road values
  ('reel', 1, 'idea'), ('reel', 2, 'script'), ('reel', 3, 'shoot'), ('reel', 4, 'edit'), ('reel', 5, 'ready'), ('reel', 6, 'live'),
  ('carousel', 1, 'idea'), ('carousel', 2, 'script'), ('carousel', 3, 'edit'), ('carousel', 4, 'ready'), ('carousel', 5, 'live'),
  ('photos', 1, 'idea'), ('photos', 2, 'shoot'), ('photos', 3, 'edit'), ('photos', 4, 'ready'), ('photos', 5, 'live');
create table g.reels (
  id uuid primary key, month_id uuid not null references g.months(id), brand_id uuid not null references g.brands(id),
  kind text not null default 'reel' check (kind in ('reel', 'carousel', 'photos')),
  pos text collate "C" not null default 'm',                -- its place in the month
  format text, seconds int check (seconds between 1 and 600), job text, code text,  -- the format it started from (or none), its length, what it's for, its WhatsApp word
  step text not null default 'idea', stand text not null default 'making' check (stand in ('making', 'sent', 'change')),
  maker text not null default 'gecko' check (maker in ('gecko', 'client')),
  on_table int,                                             -- the version the other side is reading, or has answered
  scope text check (scope in ('idea', 'all')),              -- only the idea, or the idea with its script
  if_done boolean not null default false,                   -- they said "yes, with my changes"
  ok jsonb not null default '{}',                           -- the version each yes covers
  rounds_used int not null default 0,
  editor_id uuid references g.people(id), with_id uuid references g.people(id),  -- inside Gecko: whose hands it's in
  gone boolean not null default false, since timestamptz not null default now(),
  foreign key (kind, step) references g.road(kind, step)
);
-- The page. Plain text, one row a line. What surrounds the words sits beside them, never inside: the beat, the shot
-- (size, lens, camera, light, seconds, nice to have, a still), who, where, what to bring. That part is Gecko's alone. Changing it is never a change of words.
create table g.lines (
  id uuid primary key, reel_id uuid not null references g.reels(id),
  kind text not null check (kind in ('title', 'idea', 'hook', 'see', 'say', 'sound', 'screen', 'slide', 'caption', 'note')),
  text text not null default '' check (length(text) <= 20000), about jsonb not null default '{}' check (jsonb_typeof(about) = 'object' and length(about::text) <= 6000),
  pos text collate "C" not null default 'm', gone boolean not null default false,
  rev int not null default 1, text_rev int not null default 1,  -- text_rev: when the words last changed
  by_id uuid not null references g.people(id), at timestamptz not null default clock_timestamp()
);
create unique index on g.lines (reel_id) where kind = 'title';
create index on g.lines (reel_id, pos);
-- Words that were replaced. clash: two people changed the same line at once, and this is the other one's, waiting to be looked at.
create table g.line_log (n bigint generated always as identity primary key, line_id uuid not null references g.lines(id), text text not null,
  by_id uuid not null references g.people(id), at timestamptz not null, clash boolean not null default false, looked boolean not null default false);
create index on g.line_log (line_id, n);
create table g.writes (id uuid primary key, person_id uuid not null references g.people(id), at timestamptz not null default clock_timestamp());

-- What was given to the other side. words: the page. cut: a video. final: the files.
create table g.versions (
  reel_id uuid not null references g.reels(id), what text not null check (what in ('words', 'cut', 'final')), v int not null,
  scope text, content jsonb not null, side text not null, by_id uuid not null references g.people(id), at timestamptz not null default clock_timestamp(),
  given boolean not null default false,   -- the other side may open it. Taking it back makes this false again
  kept_yes boolean not null default false,-- changed after a yes, and somebody at Gecko kept that yes. The client sees it
  primary key (reel_id, what, v)
);
-- One thing asked: other words for a line, or a note on a line, on a second of a cut, or on the whole.
create table g.items (
  id uuid primary key, reel_id uuid not null references g.reels(id), what text not null, v int not null,
  line_id uuid, spot numeric, kind text not null check (kind in ('words', 'note')), text text not null check (length(trim(text)) > 0),
  by_id uuid not null references g.people(id), at timestamptz not null default clock_timestamp(),
  state text not null default 'open' check (state in ('open', 'taken', 'left', 'withdrawn')), reply text
);
create index on g.items (reel_id, what, v);

create function g.turn(r g.reels) returns text language sql immutable set search_path = '' as $$
  select case when r.gone or r.step = 'live' then 'nobody'
              when r.stand = 'sent' then case r.maker when 'gecko' then 'client' else 'gecko' end else r.maker end
$$;
create function g.what(p_step text) returns text language sql immutable set search_path = '' as $$
  select case when p_step in ('idea', 'script') then 'words' when p_step = 'edit' then 'cut' when p_step = 'ready' then 'final' end
$$;
-- Who holds the pen: the side that writes, until there's a yes. Then Gecko.
create function g.pen(r g.reels) returns text language sql immutable set search_path = '' as $$
  select case when r.step in ('idea', 'script') then r.maker else 'gecko' end
$$;
create function g.has_step(p_kind text, p_step text) returns boolean language sql stable set search_path = '' as $$
  select exists (select 1 from g.road where kind = p_kind and step = p_step)
$$;

-- The page as the other side would get it now: never our notes, never an empty line.
create function g.page(p_reel uuid, p_scope text) returns jsonb language sql stable set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', l.id, 'kind', l.kind, 'text', l.text) order by l.kind <> 'title', l.pos, l.id), '[]')
  from g.lines l where l.reel_id = p_reel and not l.gone and l.kind <> 'note' and trim(l.text) <> ''
    and (p_scope = 'all' or l.kind in ('title', 'idea', 'hook'))
$$;
-- A fingerprint of a page. The device sends the one it is looking at, so nobody ever sends words they didn't see.
create function g.mark(p jsonb) returns text language sql immutable set search_path = '' as $$
  select md5(coalesce(string_agg((e->>'kind') || ':' || (e->>'text'), E'\n' order by o), '')) from jsonb_array_elements(p) with ordinality q(e, o)
$$;
-- How many lines differ between two pages, by line id, leaving out the ones somebody asked about. Moving counts once.
create function g.differs(a jsonb, b jsonb, p_asked uuid[]) returns int language sql immutable set search_path = '' as $$
  with x as (select (e->>'id')::uuid id, e->>'kind' k, e->>'text' t, o from jsonb_array_elements(a) with ordinality q(e, o)),
       y as (select (e->>'id')::uuid id, e->>'kind' k, e->>'text' t, o from jsonb_array_elements(b) with ordinality q(e, o))
  select ((select count(*) from x full join y using (id) where (x.t is null or y.t is null or x.t <> y.t or x.k <> y.k) and not (id = any (p_asked)))
    + case when (select array_agg(id order by o) from x where id in (select id from y)) is distinct from
                (select array_agg(id order by o) from y where id in (select id from x)) then 1 else 0 end)::int
$$;

-- ---------- the log ----------
create table g.events (
  id uuid primary key, n bigint generated always as identity, at timestamptz not null default clock_timestamp(),
  person_id uuid not null references g.people(id), brand_id uuid not null, month_id uuid, reel_id uuid,
  what text not null, data jsonb not null default '{}', was jsonb, now jsonb, undone boolean not null default false
);
create index on g.events (reel_id, n);

-- ---------- the rules, as a table a person can read ----------
-- who: maker (the side that made it), other (the side it was made for), boss (founder or producer), team (an editor too), founder, client, anyone.
-- goes: same, next, a named step, scope (idea or script, by what is being sent), words (back to the last step that has words).
create table g.rules (what text, step text, stand text, who text not null, needs text[] not null default '{}', goes text not null, then_stand text not null, then_maker text not null,
  primary key (what, step, stand));
insert into g.rules (what, step, stand, who, needs, goes, then_stand, then_maker)
select r.what, s.step, t.stand, r.who, r.needs::text[], r.goes, coalesce(r.then_stand, t.stand), r.then_maker from (values
  ('send',      '{idea,script}',            '{making,change,sent}', 'maker',   '{page,new_or_reply}',      'scope', 'sent',   'same'),
  ('send',      '{edit}',                   '{making,change,sent}', 'maker',   '{files,new_or_reply}',     'same',  'sent',   'same'),
  ('take_back', '{idea,script,edit}',       '{sent}',               'maker',   '{}',                       'same',  'making', 'same'),
  ('yes',       '{idea,script,edit}',       '{sent}',               'other',   '{saw_latest,picks}',       'next',  'making', 'default'),
  ('answer',    '{idea,script,edit}',       '{sent}',               'other',   '{saw_latest,items}',       'same',  'change', 'same'),
  ('handle',    '{idea,script,edit}',       '{change}',             'team',    '{item}',                   'same',  'change', 'same'),
  ('close',     '{idea,script}',            '{change}',             'maker',   '{all_in,page}',            'next',  'making', 'default'),
  ('close',     '{edit}',                   '{change}',             'maker',   '{all_in,files}',           'next',  'making', 'default'),
  ('noted_yes', '{idea,script,edit}',       '{sent}',               'founder', '{their_turn,words,picks}', 'next',  'making', 'default'),
  ('fix',       '{shoot,edit,ready}',       '{making,change,sent}', 'boss',    '{page,new}',               'same',  null,     'same'),
  ('ask_again', '{shoot,edit}',             '{making}',             'boss',    '{before_film,page,new_or_reply}', 'scope', 'sent', 'gecko'),
  ('reopen',    '{shoot,edit}',             '{making}',             'client',  '{before_film,items}',      'words', 'change', 'gecko'),
  ('filmed',    '{shoot}',                  '{making}',             'boss',    '{shoot_open}',             'next',  'making', 'gecko'),
  ('refilm',    '{edit}',                   '{making,change}',      'boss',    '{has_shoot}',              'shoot', 'making', 'gecko'),
  ('deliver',   '{ready}',                  '{making}',             'boss',    '{files}',                  'same',  'sent',   'gecko'),
  ('posted',    '{ready}',                  '{sent}',               'anyone',  '{files_open}',             'next',  'making', 'gecko'),
  ('hand',      '{idea,script,shoot,edit,ready}', '{making,change}', 'team',   '{our_turn,person}',        'same',  null,     'same')
) as r(what, steps, stands, who, needs, goes, then_stand, then_maker)
cross join lateral unnest(r.steps::text[]) as s(step) cross join lateral unnest(r.stands::text[]) as t(stand);

-- ---------- who sees what ----------
create function g.me() returns g.people language sql stable security definer set search_path = '' as $$ select p from g.people p where p.user_id = auth.uid() $$;
create function g.sees(p g.people, p_brand uuid) returns boolean language sql stable security definer set search_path = '' as $$
  select coalesce(p.role in ('founder', 'producer'), false) or exists (select 1 from g.seats s where s.person_id = p.id and s.brand_id = p_brand)
$$;
create function g.decides(p g.people, p_brand uuid) returns boolean language sql stable security definer set search_path = '' as $$
  select coalesce(p.role in ('founder', 'producer'), false) or (p.side = 'client' and exists (select 1 from g.seats s where s.person_id = p.id and s.brand_id = p_brand and s.decides))
$$;
create function g.core(r g.reels) returns jsonb language sql stable set search_path = '' as $$
  select jsonb_build_object('step', r.step, 'stand', r.stand, 'maker', r.maker, 'table', r.on_table, 'scope', r.scope, 'if_done', r.if_done, 'ok', r.ok,
    'rounds', r.rounds_used, 'gone', r.gone, 'with', r.with_id, 'turn', g.turn(r))
$$;

-- ---------- typing ----------
-- p_ops: [{line, reel, base, text?, kind?, pos?, about?, gone?}, or {reel, month, kind, pos, format, seconds, job, code} for a new reel or what surrounds it].
-- about is merged key by key, so one person can set the light while another sets the lens. A key sent as null goes away.
-- base is the revision the device had when the person started on that line. Two people, two lines: both land.
-- Two people, the same line: the last to arrive stays on the page, the other one is kept under it. Nothing typed is ever lost.
create function g.write(p_id uuid, p_ops jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare me g.people := g.me(); o jsonb; r g.reels; l g.lines; m g.months; base int; txt text; revs jsonb := '{}'; clashes int := 0; br uuid;
begin
  if me.id is null then raise exception 'sign_in'; end if;
  if p_id is null or jsonb_typeof(p_ops) is distinct from 'array' or jsonb_array_length(p_ops) not between 1 and 500 then raise exception 'bad_call'; end if;
  insert into g.writes (id, person_id) values (p_id, me.id) on conflict do nothing;
  if not found then
    if (select person_id from g.writes where id = p_id) <> me.id then raise exception 'bad_call'; end if;
    return jsonb_build_object('again', true);
  end if;
  -- One writer at a time per brand (it takes about a millisecond), then the reels it touches: nobody can wait for each other in a circle.
  select coalesce((select x.brand_id from g.reels x where x.id = (p_ops->0->>'reel')::uuid), (select x.brand_id from g.months x where x.id = (p_ops->0->>'month')::uuid)) into br;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(coalesce(br::text, ''), 1));
  perform 1 from g.reels x where x.id in (select (e->>'reel')::uuid from jsonb_array_elements(p_ops) e union select y.reel_id from g.lines y where y.id in (select (e->>'line')::uuid from jsonb_array_elements(p_ops) e)) order by x.id for update;
  for o in select e from jsonb_array_elements(p_ops) e loop
    select * into r from g.reels where id = (o->>'reel')::uuid;
    if o->>'line' is null then
      if r.id is null then
        select * into m from g.months where id = (o->>'month')::uuid;
        if m.id is null or not g.sees(me, m.brand_id) then raise exception 'not_found'; end if;
        if not g.decides(me, m.brand_id) then raise exception 'not_you'; end if;
        insert into g.reels (id, month_id, brand_id, kind, pos, maker, format, seconds, job, code) values ((o->>'reel')::uuid, m.id, m.brand_id, coalesce(o->>'kind', 'reel'), coalesce(o->>'pos', 'm'), me.side,
          o->>'format', (o->>'seconds')::int, o->>'job', o->>'code') on conflict do nothing;
      else
        if not g.sees(me, r.brand_id) then raise exception 'not_found'; end if;
        if not g.decides(me, r.brand_id) or me.side <> 'gecko' then raise exception 'not_you'; end if;
        update g.reels set pos = coalesce(o->>'pos', pos), format = case when o ? 'format' then o->>'format' else format end, seconds = case when o ? 'seconds' then (o->>'seconds')::int else seconds end,
          job = case when o ? 'job' then o->>'job' else job end, code = case when o ? 'code' then o->>'code' else code end where id = r.id;
      end if;
      continue;
    end if;
    select * into l from g.lines where id = (o->>'line')::uuid;
    -- Somebody moved this line to another reel while I was typing on it: my words follow the line.
    if l.id is not null and l.reel_id <> (o->>'reel')::uuid and (o->>'moves')::boolean is not true then select * into r from g.reels where id = l.reel_id; end if;
    if r.id is null or r.brand_id is distinct from br or not g.sees(me, r.brand_id) then raise exception 'not_found'; end if;
    if not g.decides(me, r.brand_id) or me.side <> g.pen(r) then raise exception 'not_you'; end if;
    if o ? 'about' and (me.side <> 'gecko' or jsonb_typeof(o->'about') <> 'object') then raise exception 'not_you'; end if;
    base := coalesce((o->>'base')::int, 0); txt := o->>'text';
    if l.id is null then
      insert into g.lines (id, reel_id, kind, text, about, pos, by_id) values ((o->>'line')::uuid, r.id, coalesce(o->>'kind', 'say'), coalesce(txt, ''),
        jsonb_strip_nulls(coalesce(o->'about', '{}')), coalesce(o->>'pos', 'm'), me.id);
      revs := revs || jsonb_build_object(o->>'line', 1); continue;
    end if;
    -- A line can move to another reel, if the same hands may write on both.
    if l.reel_id <> r.id then
      if not exists (select 1 from g.reels x where x.id = l.reel_id and x.brand_id = r.brand_id and g.pen(x) = me.side) or l.kind = 'title' then raise exception 'not_found'; end if;
    end if;
    if txt is not null and txt <> l.text then
      if l.text_rev > base and l.by_id <> me.id then
        insert into g.line_log (line_id, text, by_id, at, clash) values (l.id, l.text, l.by_id, l.at, true); clashes := clashes + 1;
      elsif trim(l.text) <> '' then
        -- One person's own typing, minute after minute, is one entry. Everything else is kept.
        if l.by_id <> me.id or l.at < clock_timestamp() - interval '2 minutes' or l.text_rev > base then
          insert into g.line_log (line_id, text, by_id, at) values (l.id, l.text, l.by_id, l.at);
        end if;
      end if;
      update g.lines set text = txt, text_rev = rev + 1, by_id = me.id, at = clock_timestamp(), gone = false where id = l.id;
    end if;
    update g.lines set kind = case when kind = 'title' then kind else coalesce(nullif(o->>'kind', 'title'), kind) end, pos = coalesce(o->>'pos', pos), reel_id = r.id,
      about = case when o ? 'about' then jsonb_strip_nulls(about || (o->'about')) else about end,
      -- Somebody wrote on it since: writing wins over deleting.
      gone = case when kind = 'title' then false when (o->>'gone')::boolean and text_rev <= base then true when (o->>'gone')::boolean is false then false else gone end, rev = rev + 1
    where id = l.id;
    -- What this device may now say it has seen. Changing a lens is not reading the words: if somebody else's words came in between, it stays where it was.
    revs := revs || jsonb_build_object(l.id, case when txt is not null or l.text_rev <= base then (select x.rev from g.lines x where x.id = l.id) else base end);
  end loop;
  return jsonb_build_object('clashes', clashes, 'lines', revs);
end
$$;

-- ---------- the one door for presses ----------
create function g.put(p_reel uuid, p_what text, p_scope text, p_content jsonb, me g.people, p_kept boolean) returns int language plpgsql set search_path = '' as $$
declare x g.versions;
begin
  select * into x from g.versions where reel_id = p_reel and what = p_what order by v desc limit 1;
  if x.v is not null and x.content = p_content and x.scope is not distinct from p_scope and not x.given then
    update g.versions set given = true, kept_yes = p_kept, by_id = me.id, at = clock_timestamp() where reel_id = p_reel and what = p_what and v = x.v; return x.v;
  end if;
  insert into g.versions (reel_id, what, v, scope, content, side, by_id, given, kept_yes) values (p_reel, p_what, coalesce(x.v, 0) + 1, p_scope, p_content, me.side, me.id, true, p_kept);
  return coalesce(x.v, 0) + 1;
end
$$;
create function g.act(p_id uuid, p_what text, p_on uuid, p_seen text default null, p_data jsonb default '{}') returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  me g.people := g.me(); r g.reels; e g.events; k g.rules; m g.months; last g.events; c g.money; tv g.versions; it g.items; ln g.lines;
  was jsonb; touch jsonb := '{}'; may boolean; target text; need text; pg jsonb; sc text; w text; v2 int; asked uuid[]; hooks uuid[]; picks uuid[]; closing boolean := false; kept boolean; it2 jsonb;
begin
  if me.id is null then raise exception 'sign_in'; end if;
  if p_id is null or p_what is null then raise exception 'bad_call'; end if;
  -- The same press twice (a double tap, a lost connection that tries again) is answered, not repeated.
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_id::text, 0));
  select * into e from g.events where id = p_id;
  if found then if e.person_id <> me.id then raise exception 'bad_call'; end if; return e.now; end if;

  if p_what in ('paid', 'unpaid', 'open_anyway') then
    select * into c from g.money where id = p_on for update;
    if not found or me.side <> 'gecko' or me.role = 'editor' then raise exception 'not_found'; end if;
    if p_what = 'open_anyway' and me.role <> 'founder' then raise exception 'not_you'; end if;
    if p_what = 'open_anyway' and length(trim(coalesce(p_data->>'text', ''))) = 0 then raise exception 'needs_words'; end if;
    if (p_what = 'paid') = (c.paid_on is not null) and p_what <> 'open_anyway' then raise exception 'not_now'; end if;
    update g.money set paid_on = case p_what when 'paid' then current_date when 'unpaid' then null else paid_on end,
      opened_anyway = case p_what when 'open_anyway' then p_data->>'text' else opened_anyway end where id = c.id;
    insert into g.events (id, person_id, brand_id, month_id, what, data, was, now)
    select p_id, me.id, mo.brand_id, mo.id, p_what, p_data || jsonb_build_object('money', c.id), jsonb_build_object('paid', c.paid_on is not null, 'opened_anyway', c.opened_anyway),
      jsonb_build_object('shoot', g.gate_open(mo.id, 'shoot'), 'files', g.gate_open(mo.id, 'files')) from g.months mo where mo.id = c.month_id;
    return (select x.now from g.events x where x.id = p_id);
  end if;

  select * into r from g.reels where id = p_on for update;
  -- "Not yours" and "doesn't exist" get the same answer.
  if not found or not g.sees(me, r.brand_id) then raise exception 'not_found'; end if;
  select * into m from g.months where id = r.month_id;
  was := g.core(r); may := g.decides(me, r.brand_id); w := g.what(r.step);

  if p_what in ('drop', 'restore') then
    if me.role is distinct from 'founder' and me.role is distinct from 'producer' then raise exception 'not_you'; end if;
    if r.gone = (p_what = 'drop') then raise exception 'not_now'; end if;
    r.gone := p_what = 'drop';
  elsif p_what = 'undo' then
    -- Only your own last press, within ten minutes, and only if nobody pressed anything since.
    select * into last from g.events x where x.reel_id = r.id and not x.undone order by x.n desc limit 1;
    if last.id is null or last.person_id <> me.id or last.what = 'undo' or last.at < clock_timestamp() - interval '10 minutes' then raise exception 'nothing_to_undo'; end if;
    update g.events set undone = true where id = last.id;
    r.step := last.was->>'step'; r.stand := last.was->>'stand'; r.maker := last.was->>'maker'; r.on_table := (last.was->>'table')::int; r.scope := last.was->>'scope';
    r.if_done := (last.was->>'if_done')::boolean; r.ok := last.was->'ok'; r.rounds_used := (last.was->>'rounds')::int; r.gone := (last.was->>'gone')::boolean; r.with_id := (last.was->>'with')::uuid;
    for it2 in select x from jsonb_array_elements(coalesce(last.was->'touch'->'given', '[]')) x loop
      update g.versions set given = (it2->>'was')::boolean where reel_id = r.id and what = it2->>'what' and v = (it2->>'v')::int; end loop;
    update g.items set state = 'withdrawn' where id in (select (x#>>'{}')::uuid from jsonb_array_elements(coalesce(last.was->'touch'->'new_items', '[]')) x);
    if last.was->'touch' ? 'item' then update g.items set state = last.was->'touch'->'item'->>'state' where id = (last.was->'touch'->'item'->>'id')::uuid; end if;
    if last.was->'touch' ? 'line' then  -- her words that were taken: put mine back, unless somebody has written on the line since
      update g.lines set text = last.was->'touch'->'line'->>'text', gone = (last.was->'touch'->'line'->>'gone')::boolean, rev = rev + 1, text_rev = rev + 1, by_id = me.id, at = clock_timestamp()
      where id = (last.was->'touch'->'line'->>'id')::uuid and text_rev = (last.was->'touch'->'line'->>'rev')::int;
    end if;
  else
    if r.gone then raise exception 'not_now'; end if;
    select * into k from g.rules where what = p_what and step = r.step and stand = r.stand;
    if not found then raise exception 'not_now'; end if;
    -- An editor cuts, marks notes as done and hands over. Nothing reaches a client except through the founder or the producer.
    -- Anything unknown counts as no.
    if not coalesce((case k.who when 'team' then (me.side = r.maker and may) or (me.role = 'editor' and r.step = 'edit' and me.id in (r.editor_id, r.with_id))
                      when 'maker' then may and me.side = r.maker when 'other' then may and me.side <> r.maker
                      when 'boss' then may and me.side = 'gecko' when 'client' then may and me.side = 'client'
                      when 'founder' then coalesce(me.role = 'founder', false) else may end), false) then raise exception 'not_you'; end if;
    if p_what = 'hand' and me.side <> 'gecko' then raise exception 'not_you'; end if;

    if r.on_table is not null then select * into tv from g.versions where reel_id = r.id and what = w and v = r.on_table; end if;
    foreach need in array k.needs loop
      if need = 'page' then
        sc := case when p_what in ('close') then r.scope when p_what = 'fix' then case when g.has_step(r.kind, 'script') then 'all' else 'idea' end else coalesce(p_data->>'scope', 'idea') end;
        if sc not in ('idea', 'all') then raise exception 'bad_call'; end if;
        pg := g.page(r.id, sc);
        if not exists (select 1 from jsonb_array_elements(pg) x where x->>'kind' = 'title') or jsonb_array_length(pg) < 2
          or (sc = 'all' and (not g.has_step(r.kind, 'script') or not exists (select 1 from jsonb_array_elements(pg) x where x->>'kind' in ('see', 'say', 'screen', 'slide')))) then raise exception 'needs_content'; end if;
        if p_seen is distinct from g.mark(pg) then raise exception 'changed_since'; end if;
      elsif need = 'files' then
        if coalesce(p_data->'content', 'null') in ('null', '{}', '""') then raise exception 'needs_content'; end if; pg := p_data->'content'; sc := null;
      elsif need = 'new_or_reply' then
        if length(trim(coalesce(p_data->>'text', ''))) = 0 and exists (select 1 from (select y.* from g.versions y where y.reel_id = r.id and y.what = case when p_what = 'ask_again' then 'words' else w end
          and y.scope is not distinct from sc and y.given order by y.v desc limit 1) z where z.content = pg) then raise exception 'nothing_new'; end if;
      elsif need = 'new' then
        if (select y.content = pg from g.versions y where y.reel_id = r.id and y.what = 'words' and y.v = coalesce(r.ok->>'script', r.ok->>'idea')::int) then raise exception 'nothing_new'; end if;
      elsif need = 'saw_latest' then if p_seen is distinct from r.on_table::text then raise exception 'changed_since'; end if;
      elsif need = 'picks' then
        if r.step = 'script' and r.kind = 'reel' then
          hooks := array(select (x->>'id')::uuid from jsonb_array_elements(tv.content) x where x->>'kind' = 'hook');
          picks := array(select distinct (x#>>'{}')::uuid from jsonb_array_elements(coalesce(p_data->'picks', '[]')) x);
          if cardinality(hooks) > m.hooks and (cardinality(picks) <> m.hooks or not picks <@ hooks) then raise exception 'needs_picks'; end if;
          if cardinality(hooks) <= m.hooks then picks := hooks; end if;
        end if;
      elsif need = 'items' then
        if jsonb_typeof(p_data->'items') is distinct from 'array' or jsonb_array_length(p_data->'items') not between 1 and 200 then raise exception 'needs_items'; end if;
        if p_what = 'reopen' then select * into tv from g.versions y where y.reel_id = r.id and y.what = 'words' and y.v = coalesce(r.ok->>'script', r.ok->>'idea')::int; end if;
        for it2 in select x from jsonb_array_elements(p_data->'items') x loop
          if coalesce(it2->>'kind', '') not in ('words', 'note') or length(trim(coalesce(it2->>'text', ''))) = 0 then raise exception 'needs_items'; end if;
          if tv.what = 'words' and it2->>'line' is not null and not exists (select 1 from jsonb_array_elements(tv.content) y where y->>'id' = it2->>'line') then raise exception 'needs_items'; end if;
          if it2->>'kind' = 'words' and (tv.what <> 'words' or it2->>'line' is null) then raise exception 'needs_items'; end if;
        end loop;
      elsif need = 'item' then
        select * into it from g.items where id = (p_data->>'item')::uuid and reel_id = r.id and what = w and v = r.on_table and state <> 'withdrawn';
        if it.id is null or coalesce(p_data->>'how', '') not in ('taken', 'left', 'open') then raise exception 'not_found'; end if;
        if it.state = p_data->>'how' then raise exception 'not_now'; end if;
      elsif need = 'all_in' then
        if not r.if_done or exists (select 1 from g.items x where x.reel_id = r.id and x.what = w and x.v = r.on_table and x.state in ('open', 'left')) then raise exception 'not_now'; end if;
      elsif need = 'words' then if length(trim(coalesce(p_data->>'text', ''))) = 0 then raise exception 'needs_words'; end if;
      elsif need = 'their_turn' then if g.turn(r) <> 'client' then raise exception 'not_now'; end if;
      elsif need = 'our_turn' then if g.turn(r) <> 'gecko' then raise exception 'not_now'; end if;
      elsif need = 'before_film' then if r.step = 'edit' and (g.has_step(r.kind, 'shoot') or exists (select 1 from g.versions y where y.reel_id = r.id and y.what = 'cut' and y.given)) then raise exception 'not_now'; end if;
      elsif need = 'has_shoot' then if not g.has_step(r.kind, 'shoot') then raise exception 'not_now'; end if;
      elsif need = 'person' then if not exists (select 1 from g.people p where p.id = (p_data->>'to')::uuid and p.side = 'gecko' and g.sees(p, r.brand_id)) then raise exception 'not_found'; end if;
      elsif need = 'shoot_open' then if not g.gate_open(r.month_id, 'shoot') then raise exception 'deposit_first'; end if;
      elsif need = 'files_open' then if not g.gate_open(r.month_id, 'files') then raise exception 'balance_first'; end if;
      end if;
    end loop;

    -- What it writes down.
    if p_what in ('send', 'ask_again', 'close', 'fix', 'deliver') then
      w := case when p_what in ('ask_again', 'fix') then 'words' else w end;
      -- Something else changed besides what they asked for: it can still go, but it is marked, and they see it.
      kept := p_what = 'fix';
      if p_what = 'close' and w = 'words' then
        asked := array(select x.line_id from g.items x where x.reel_id = r.id and x.what = 'words' and x.v = r.on_table and x.state = 'taken');
        kept := not exists (select 1 from unnest(asked) x where x is null) and g.differs(tv.content, pg, asked) > 0;
      end if;
      v2 := g.put(r.id, w, sc, pg, me, kept);
      touch := jsonb_build_object('given', jsonb_build_array(jsonb_build_object('what', w, 'v', v2, 'was', false)));
      if p_what in ('send', 'ask_again', 'deliver') then r.on_table := v2; r.scope := sc; r.if_done := false; end if;
      if p_what = 'fix' then r.ok := r.ok || jsonb_build_object(case when r.ok ? 'script' then 'script' else 'idea' end, v2); end if;
      if p_what = 'close' then r.on_table := v2; closing := true; end if;
    elsif p_what = 'take_back' then
      update g.versions set given = false where reel_id = r.id and what = w and v = r.on_table; touch := jsonb_build_object('given', jsonb_build_array(jsonb_build_object('what', w, 'v', r.on_table, 'was', true)));
      r.on_table := null; r.scope := null;
    elsif p_what in ('answer', 'reopen') then
      if p_what = 'reopen' then r.on_table := tv.v; r.scope := tv.scope; w := 'words'; r.ok := r.ok - 'script' - 'hooks' - case when tv.scope = 'idea' then 'idea' else '' end; end if;
      if p_what = 'answer' and r.step = 'edit' then r.rounds_used := r.rounds_used + 1; end if;
      r.if_done := coalesce((p_data->>'if_done')::boolean, false);
      with x as (insert into g.items (id, reel_id, what, v, line_id, spot, kind, text, by_id) select coalesce((y->>'id')::uuid, gen_random_uuid()), r.id, w, r.on_table, (y->>'line')::uuid, (y->>'spot')::numeric, y->>'kind', y->>'text', me.id
        from jsonb_array_elements(p_data->'items') y returning id) select jsonb_build_object('new_items', jsonb_agg(id)) into touch from x;
    elsif p_what = 'handle' then
      touch := jsonb_build_object('item', jsonb_build_object('id', it.id, 'state', it.state));
      update g.items set state = p_data->>'how', reply = coalesce(p_data->>'text', reply) where id = it.id;
      if it.kind = 'words' and p_data->>'how' = 'taken' then
        select * into ln from g.lines where id = it.line_id;
        if ln.text <> it.text or ln.gone then
          if trim(ln.text) <> '' and ln.text <> it.text then insert into g.line_log (line_id, text, by_id, at) values (ln.id, ln.text, ln.by_id, ln.at); end if;
          update g.lines set text = it.text, gone = false, rev = rev + 1, text_rev = rev + 1, by_id = me.id, at = clock_timestamp() where id = ln.id;
          touch := touch || jsonb_build_object('line', jsonb_build_object('id', ln.id, 'text', ln.text, 'gone', ln.gone, 'rev', ln.rev + 1));
        end if;
      end if;
      -- They said yes if it's done. It's done, and nothing else changed: agreed, with nobody pressing twice.
      if w = 'words' and me.side = r.maker and may and r.if_done and not exists (select 1 from g.items x where x.reel_id = r.id and x.what = 'words' and x.v = r.on_table and x.state in ('open', 'left')) then
        pg := g.page(r.id, r.scope); asked := array(select x.line_id from g.items x where x.reel_id = r.id and x.what = 'words' and x.v = r.on_table and x.state = 'taken');
        if (exists (select 1 from unnest(asked) x where x is null) or g.differs(tv.content, pg, asked) = 0) and exists (select 1 from jsonb_array_elements(pg) x where x->>'kind' = 'title') and jsonb_array_length(pg) > 1
          and (r.scope = 'idea' or exists (select 1 from jsonb_array_elements(pg) x where x->>'kind' in ('see', 'say', 'screen', 'slide'))) then
          v2 := g.put(r.id, 'words', r.scope, pg, me, false); touch := touch || jsonb_build_object('given', jsonb_build_array(jsonb_build_object('what', 'words', 'v', v2, 'was', false)));
          r.on_table := v2; closing := true;
        end if;
      end if;
    elsif p_what = 'hand' then r.with_id := (p_data->>'to')::uuid;
    end if;

    if p_what in ('yes', 'noted_yes') or closing then
      r.ok := r.ok || jsonb_build_object(r.step, r.on_table) || case when r.step = 'script' then jsonb_build_object('idea', r.on_table) else '{}' end || case when picks is not null then jsonb_build_object('hooks', to_jsonb(picks)) else '{}' end;
      if closing and r.step = 'script' and r.kind = 'reel' then r.ok := r.ok || jsonb_build_object('hooks', coalesce(p_data->'picks', (select coalesce(jsonb_agg(x->'id'), '[]') from jsonb_array_elements(pg) x where x->>'kind' = 'hook'))); end if;
    end if;

    -- Where it goes.
    target := case when closing or k.goes = 'next' then (select b.step from g.road a join g.road b on b.kind = a.kind and b.pos = a.pos + 1 where a.kind = r.kind and a.step = r.step)
      when k.goes = 'same' then r.step when k.goes = 'scope' then case sc when 'all' then 'script' else 'idea' end when k.goes = 'words' then case when g.has_step(r.kind, 'script') then 'script' else 'idea' end else k.goes end;
    if p_what in ('send', 'ask_again') and w = 'words' then r.ok := r.ok - 'script' - 'hooks' - case when sc = 'idea' then 'idea' else '' end; end if;
    r.stand := case when closing then 'making' else k.then_stand end;
    r.maker := case when closing or k.then_maker = 'default' then case when target = 'script' then m.writer else 'gecko' end when k.then_maker = 'gecko' then 'gecko' else r.maker end;
    if target <> r.step then
      if p_what not in ('send', 'ask_again', 'reopen') then r.on_table := null; r.scope := null; r.if_done := false; end if;
      r.step := target; r.with_id := case when target = 'edit' then r.editor_id end;
    elsif p_what <> 'hand' and r.stand <> 'making' and r.stand <> 'change' then r.with_id := null; end if;
  end if;

  update g.reels set step = r.step, stand = r.stand, maker = r.maker, on_table = r.on_table, scope = r.scope, if_done = r.if_done, ok = r.ok, rounds_used = r.rounds_used, gone = r.gone, with_id = r.with_id,
    since = case when g.turn(r) = was->>'turn' then since else now() end where id = r.id;
  insert into g.events (id, person_id, brand_id, month_id, reel_id, what, data, was, now) values (p_id, me.id, r.brand_id, r.month_id, r.id, p_what, p_data - 'content', was || jsonb_build_object('touch', touch), g.core(r));
  return g.core(r);
end
$$;

-- ---------- reading ----------
-- The live page belongs to whoever holds the pen. The other side only opens what was given.
create function g.read_page(p_reel uuid) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare me g.people := g.me(); r g.reels;
begin
  select * into r from g.reels where id = p_reel;
  if me.id is null or not found or not g.sees(me, r.brand_id) or me.side <> g.pen(r) then raise exception 'not_found'; end if;
  return (select coalesce(jsonb_agg(jsonb_build_object('id', l.id, 'kind', l.kind, 'text', l.text, 'rev', l.rev, 'pos', l.pos, 'about', case when me.side = 'gecko' then l.about else '{}' end,
    'also', (select jsonb_agg(jsonb_build_object('n', x.n, 'text', x.text)) from g.line_log x where x.line_id = l.id and x.clash and not x.looked)) order by l.kind <> 'title', l.pos, l.id), '[]') from g.lines l where l.reel_id = p_reel and not l.gone);
end
$$;
create function g.read_version(p_reel uuid, p_what text, p_v int) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare me g.people := g.me(); r g.reels; x g.versions;
begin
  select * into r from g.reels where id = p_reel;
  if me.id is null or not found or not g.sees(me, r.brand_id) then raise exception 'not_found'; end if;
  select * into x from g.versions where reel_id = p_reel and what = p_what and v = p_v;
  if x.v is null or (x.side <> me.side and not x.given) then raise exception 'not_found'; end if;
  if p_what = 'final' and me.side = 'client' and not g.gate_open(r.month_id, 'files') then raise exception 'balance_first'; end if;
  return x.content;
end
$$;

-- No table is reachable from a browser. Only the functions are.
revoke all on schema g from public; grant usage on schema g to authenticated;
revoke all on all tables in schema g from public, authenticated, anon; revoke all on all functions in schema g from public, authenticated, anon;
grant execute on function g.act(uuid, text, uuid, text, jsonb), g.write(uuid, jsonb), g.read_version(uuid, text, int), g.read_page(uuid) to authenticated;
