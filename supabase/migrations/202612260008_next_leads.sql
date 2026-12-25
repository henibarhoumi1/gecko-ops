-- The new Gecko app, the way from a name on a list to a client: who we write to, which words are next, what they answered,
-- their proposal, their yes. And the two who work on it beside the founder: the team, and Claude.
--
-- 1. A lead is one row with everything known about it, and the messages written for it, in order. What happened to it is a log.
-- 2. Nothing here sends anything. A person sends, and says so with one press: the next message then knows its day.
-- 3. A proposal made for a lead moves it by itself: sent, yes, deposit.
-- 4. Claude has a key the founder makes and can take back. With it Claude reads and prepares, under its own name in the log.
--    It reaches these leads and the state of the proposals, and nothing else of the studio.

create table g.leads (
  id uuid primary key, name text not null check (length(trim(name)) between 1 and 160), kind text not null default 'brand' check (kind in ('brand', 'partner')),
  niche text not null default '', area text not null default '', phone text not null default '', email text not null default '', ig text not null default '', site text not null default '',
  who text not null default '', why text not null default '', idea text not null default '', offer text not null default '', care text not null default '',   -- care: what to know before writing or calling
  rank text check (rank in ('A', 'B', 'C')), fit int check (fit between 1 and 5),
  stage text not null default 'found' check (stage in ('found', 'ready', 'waiting', 'answered', 'meeting', 'proposal', 'won', 'lost')),
  step int not null default 0 check (step >= 0), due date,
  words jsonb not null default '[]' check (jsonb_typeof(words) = 'array' and length(words::text) <= 60000),  -- the messages: [{fr, tn, en, due, after, attach, note, subject}]
  more jsonb not null default '[]' check (jsonb_typeof(more) = 'array' and length(more::text) <= 120000),     -- other sets of messages for the same lead: [{title, off, words}]
  facts jsonb not null default '[]' check (jsonb_typeof(facts) = 'array' and length(facts::text) <= 20000),   -- [{what, text, link}]
  owner_id uuid references g.people(id), rev int not null default 1, gone boolean not null default false,
  at timestamptz not null default clock_timestamp(), moved_at timestamptz not null default clock_timestamp()
);
create index on g.leads (due) where not gone;
create table g.lead_log (
  id uuid primary key, n bigint generated always as identity, at timestamptz not null default clock_timestamp(), lead_id uuid references g.leads(id),
  person_id uuid not null references g.people(id), claude boolean not null default false, what text not null, text text not null default '' check (length(text) <= 4000), was jsonb, now jsonb, undone boolean not null default false
);
create index on g.lead_log (lead_id, n);
create table g.keys (id uuid primary key, hash text not null unique check (hash ~ '^[0-9a-f]{64}$'), by_id uuid not null references g.people(id), at timestamptz not null default clock_timestamp(), used_at timestamptz, gone boolean not null default false);
alter table g.offers add column lead_id uuid references g.leads(id);
alter table g.leads enable row level security; alter table g.lead_log enable row level security; alter table g.keys enable row level security;
revoke all on table g.leads, g.lead_log, g.keys from public, authenticated, anon;

create function g.today() returns date language sql stable set search_path = '' as $$ select (now() at time zone 'Africa/Tunis')::date $$;
-- Some working days from today. Sunday isn't one.
create function g.in_days(p_days int) returns date language sql stable set search_path = '' as $$
  select max(d) from (select d from (select g.today() + i d from generate_series(1, p_days + 14) i) x where extract(isodow from d) <> 7 order by d limit greatest(p_days, 1)) y
$$;
-- Somebody at a screen of leads hears that something moved.
create function g.ping_leads() returns void language plpgsql security definer set search_path = '' as $$
begin
  if to_regprocedure('realtime.send(jsonb, text, text, boolean)') is not null then
    begin execute 'select realtime.send($1, $2, $3, true)' using jsonb_build_object('n', (extract(epoch from clock_timestamp()) * 1000)::bigint), 'new', 'g:leads:gecko';
    exception when others then raise warning 'live message not sent: %', sqlerrm; end;
  end if;
end
$$;
-- The same function, with one topic more: the live line's policy points at it, so it keeps its place.
create or replace function g.hears(p_topic text) returns boolean language plpgsql stable security definer set search_path = '' as $$
declare me g.people := g.me(); part text[] := string_to_array(p_topic, ':');
begin
  if p_topic = 'g:leads:gecko' then return coalesce(me.role in ('founder', 'producer'), false); end if;
  if me.id is null or cardinality(part) is distinct from 3 or part[1] <> 'g' or part[3] <> me.side then return false; end if;
  if part[2] !~ '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$' then return false; end if;
  return g.sees(me, part[2]::uuid);
end
$$;

-- ---------- reading ----------
create function g.lead_row(l g.leads) returns jsonb language sql stable set search_path = '' as $$
  select jsonb_build_object('id', l.id, 'name', l.name, 'kind', l.kind, 'niche', l.niche, 'area', l.area, 'phone', l.phone, 'email', l.email, 'ig', l.ig, 'offer', l.offer, 'rank', l.rank, 'fit', l.fit,
    'stage', l.stage, 'step', l.step, 'steps', jsonb_array_length(l.words), 'due', l.due, 'owner', l.owner_id, 'moved_at', l.moved_at)
$$;
create function g.lead_all(l g.leads) returns jsonb language sql stable security definer set search_path = '' as $$
  select g.lead_row(l) || jsonb_build_object('site', l.site, 'who', l.who, 'why', l.why, 'idea', l.idea, 'care', l.care, 'words', l.words, 'more', l.more, 'facts', l.facts, 'rev', l.rev,
    'offers', (select coalesce(jsonb_agg(jsonb_build_object('id', o.id, 'code', o.code, 'title', o.title, 'price', o.price, 'seen', o.seen, 'yes_at', o.yes_at, 'paid_at', o.paid_at) order by o.at desc), '[]') from g.offers o where o.lead_id = l.id and not o.gone),
    'log', (select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'at', x.at, 'what', x.what, 'text', x.text, 'who', case when x.claude then 'Claude' else p.name end, 'claude', x.claude, 'undone', x.undone) order by x.n desc), '[]') from g.lead_log x join g.people p on p.id = x.person_id where x.lead_id = l.id))
$$;
create function g.sells(me g.people) returns void language plpgsql stable set search_path = '' as $$
begin if me.id is null then raise exception 'sign_in'; end if; if coalesce(me.role, '') not in ('founder', 'producer') then raise exception 'not_you'; end if; end
$$;
create function g.leads_list() returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare me g.people := g.me();
begin
  perform g.sells(me);
  return jsonb_build_object('today', g.today(), 'leads', (select coalesce(jsonb_agg(g.lead_row(l) order by l.due nulls last, l.rank nulls last, l.fit desc nulls last, lower(l.name)), '[]') from g.leads l where not l.gone),
    'claude', case when me.role = 'founder' then (select jsonb_build_object('id', k.id, 'at', k.at, 'used_at', k.used_at) from g.keys k where not k.gone order by k.at desc limit 1) end);
end
$$;
create function g.lead_read(p_lead uuid) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare l g.leads;
begin
  perform g.sells(g.me()); select * into l from g.leads where id = p_lead and not gone;
  if l.id is null then raise exception 'not_found'; end if;
  return g.lead_all(l);
end
$$;

-- ---------- changing ----------
-- What is known about a lead. A field that isn't named stays as it is. The same name or the same number is the same lead.
create function g.lead_put(p_lead uuid, d jsonb) returns g.leads language plpgsql set search_path = '' as $$
declare l g.leads; nr text := right(regexp_replace(coalesce(d->>'phone', ''), '\D', '', 'g'), 8);
begin
  if jsonb_typeof(d) is distinct from 'object' then raise exception 'bad_call'; end if;
  select * into l from g.leads where id = p_lead for update;
  if l.id is null then
    select * into l from g.leads x where not x.gone and (lower(trim(x.name)) = lower(trim(coalesce(d->>'name', ''))) or (length(nr) = 8 and right(regexp_replace(x.phone, '\D', '', 'g'), 8) = nr)) order by x.at limit 1 for update;
    -- Found by its name in a list: somebody who is being talked to keeps their messages and their day.
    if l.id is not null and (l.step > 0 or l.stage not in ('found', 'ready')) then d := d - 'words' - 'more' - 'step' - 'due'; end if;
  end if;
  begin
    if l.id is null then
      if trim(coalesce(d->>'name', '')) = '' then raise exception 'needs_words'; end if;
      insert into g.leads (id, name) values (p_lead, trim(d->>'name')) returning * into l;
    end if;
    update g.leads x set name = coalesce(nullif(trim(d->>'name'), ''), x.name), kind = coalesce(d->>'kind', x.kind), niche = coalesce(d->>'niche', x.niche), area = coalesce(d->>'area', x.area), phone = coalesce(d->>'phone', x.phone), email = coalesce(d->>'email', x.email),
      ig = coalesce(d->>'ig', x.ig), site = coalesce(d->>'site', x.site), who = coalesce(d->>'who', x.who), why = coalesce(d->>'why', x.why), idea = coalesce(d->>'idea', x.idea), offer = coalesce(d->>'offer', x.offer), care = coalesce(d->>'care', x.care),
      rank = case when d ? 'rank' then nullif(d->>'rank', '') else x.rank end, fit = case when d ? 'fit' then (d->>'fit')::int else x.fit end, due = case when d ? 'due' then nullif(d->>'due', '')::date else x.due end,
      step = coalesce((d->>'step')::int, x.step), words = coalesce(d->'words', x.words), more = coalesce(d->'more', x.more), facts = coalesce(d->'facts', x.facts), owner_id = case when d ? 'owner' then nullif(d->>'owner', '')::uuid else x.owner_id end,
      -- Words make a lead ready. Everything after that is moved by what happens, not by writing about it.
      stage = case when x.stage in ('found', 'ready') then case when d->>'stage' in ('found', 'ready', 'waiting', 'answered', 'meeting', 'lost') then d->>'stage' when jsonb_array_length(coalesce(d->'words', x.words)) > 0 then 'ready' else 'found' end else x.stage end,
      rev = x.rev + 1 where x.id = l.id returning * into l;
  exception when check_violation or invalid_text_representation or datetime_field_overflow or invalid_datetime_format or numeric_value_out_of_range or foreign_key_violation then raise exception 'bad_call'; end;
  return l;
end
$$;
create function g.lead_state(l g.leads) returns jsonb language sql immutable set search_path = '' as $$ select jsonb_build_object('stage', l.stage, 'step', l.step, 'due', l.due, 'gone', l.gone) $$;

-- how: sent (the next message went out), answered, meeting (with its day), back (try again on a day), note, no, again (a no that isn't one any more).
create function g.lead_did(p_id uuid, me g.people, p_claude boolean, p_lead uuid, d jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare l g.leads; was jsonb; how text := coalesce(d->>'how', ''); txt text := left(trim(coalesce(d->>'text', '')), 4000); nxt jsonb; day date;
begin
  select * into l from g.leads where id = p_lead and not gone for update;
  if l.id is null then raise exception 'not_found'; end if;
  if how not in ('sent', 'answered', 'meeting', 'back', 'note', 'no', 'again') then raise exception 'bad_call'; end if;
  begin day := nullif(d->>'due', '')::date; exception when others then raise exception 'bad_call'; end;
  if how = 'note' and txt = '' then raise exception 'needs_words'; end if;
  if l.stage = 'won' and how <> 'note' then raise exception 'not_now'; end if;
  was := g.lead_state(l);
  if how = 'sent' then
    l.step := least(l.step + 1, greatest(jsonb_array_length(l.words), l.step + 1)); nxt := l.words->l.step;
    if l.stage in ('found', 'ready', 'lost') then l.stage := 'waiting'; end if;
    -- The next message keeps the day it was written for, if that leaves them time to answer.
    begin l.due := case when nxt is null then day else greatest(coalesce(day, nullif(nxt->>'due', '')::date, g.in_days(coalesce((nxt->>'after')::int, 3))), g.in_days(2)) end;
    exception when others then l.due := g.in_days(3); end;
  elsif how = 'answered' then l.stage := case when l.stage in ('meeting', 'proposal') then l.stage else 'answered' end; l.due := coalesce(day, g.today());
  elsif how = 'meeting' then l.stage := case when l.stage = 'proposal' then l.stage else 'meeting' end; l.due := day;
  elsif how = 'back' then if day is null then raise exception 'bad_call'; end if; l.due := day; if l.stage = 'lost' then l.stage := 'waiting'; end if;
  elsif how = 'no' then l.stage := 'lost'; l.due := null;
  elsif how = 'again' then if l.stage <> 'lost' then raise exception 'not_now'; end if; l.stage := case when l.step > 0 then 'waiting' when jsonb_array_length(l.words) > 0 then 'ready' else 'found' end; l.due := coalesce(day, g.today());
  end if;
  update g.leads set stage = l.stage, step = l.step, due = l.due, moved_at = case when how = 'note' then moved_at else clock_timestamp() end where id = l.id;
  insert into g.lead_log (id, lead_id, person_id, claude, what, text, was, now) values (p_id, l.id, me.id, p_claude, how, txt, was, g.lead_state(l));
  perform g.ping_leads();
  return g.lead_state(l);
end
$$;
create function g.lead_save(p_id uuid, me g.people, p_claude boolean, p_leads jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare x jsonb; l g.leads; had boolean; new_n int := 0; old_n int := 0; ids jsonb := '[]'; one uuid;
begin
  if jsonb_typeof(p_leads) is distinct from 'array' or jsonb_array_length(p_leads) not between 1 and 400 then raise exception 'bad_call'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('g.leads', 5));
  for x in select e from jsonb_array_elements(p_leads) e loop
    begin one := coalesce((x->>'id')::uuid, gen_random_uuid()); exception when others then raise exception 'bad_call'; end;
    l := g.lead_put(one, x); had := l.rev > 2; ids := ids || to_jsonb(l.id);
    if had then old_n := old_n + 1; else new_n := new_n + 1; end if;
  end loop;
  insert into g.lead_log (id, lead_id, person_id, claude, what, now) values (p_id, case when jsonb_array_length(p_leads) = 1 then l.id end, me.id, p_claude, case when jsonb_array_length(p_leads) = 1 then 'saved' else 'loaded' end, jsonb_build_object('new', new_n, 'known', old_n, 'ids', ids));
  perform g.ping_leads();
  return jsonb_build_object('new', new_n, 'known', old_n, 'ids', ids);
end
$$;

-- A proposal moves its lead by itself.
create function g.on_offer() returns trigger language plpgsql security definer set search_path = '' as $$
declare to_stage text; l g.leads;
begin
  if new.lead_id is null then return null; end if;
  to_stage := case when new.paid_at is not null then 'won' when new.gone and tg_op = 'UPDATE' then 'answered' else 'proposal' end;
  select * into l from g.leads where id = new.lead_id for update;
  if l.id is not null and l.stage <> to_stage then
    update g.leads set stage = to_stage, due = case when to_stage = 'proposal' then g.in_days(3) end, moved_at = clock_timestamp() where id = l.id;
    insert into g.lead_log (id, lead_id, person_id, what, text) values (gen_random_uuid(), l.id, new.by_id, case to_stage when 'won' then 'won' when 'proposal' then 'offered' else 'unoffered' end, new.title);
  elsif tg_op = 'UPDATE' and old.yes_at is null and new.yes_at is not null then
    update g.leads set due = g.today(), moved_at = clock_timestamp() where id = l.id;
    insert into g.lead_log (id, lead_id, person_id, what, text) values (gen_random_uuid(), l.id, new.yes_person, 'agreed', new.title);
  end if;
  perform g.ping_leads(); return null;
end
$$;
create trigger moves_lead after insert or update on g.offers for each row execute function g.on_offer();

-- ---------- the presses ----------
-- lead_save (on the lead: what is known), leads (a whole list), lead_did, lead_drop, key and key_off (Claude's way in), teammate (somebody who works here, and their link).
alter function g.press(uuid, text, uuid, text, jsonb) rename to press_bring;
create function g.press(p_id uuid, p_what text, p_on uuid, p_seen text default null, p_data jsonb default '{}') returns jsonb
language plpgsql security definer set search_path = '' as $$
declare me g.people := g.me(); e g.lead_log; old g.lead_log; l g.leads; d jsonb := coalesce(p_data, '{}'); nw jsonb; pe g.people; b uuid;
begin
  if p_what = 'undo' then select * into old from g.lead_log where id = p_on; end if;
  if p_what is null or (p_what not in ('lead_save', 'leads', 'lead_did', 'lead_drop', 'key', 'key_off', 'teammate', 'teammate_out') and old.id is null) then
    nw := g.press_bring(p_id, p_what, p_on, p_seen, p_data);
    -- A proposal made for a lead carries its name.
    if p_what = 'offer' and d->>'lead' is not null then update g.offers set lead_id = (d->>'lead')::uuid where id = p_on and lead_id is null and exists (select 1 from g.leads x where x.id = (d->>'lead')::uuid); end if;
    return nw;
  end if;
  if me.id is null then raise exception 'sign_in'; end if;
  if p_id is null or p_on is null or jsonb_typeof(d) <> 'object' then raise exception 'bad_call'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_id::text, 0));
  select * into e from g.lead_log where id = p_id;
  if found then if e.person_id <> me.id then raise exception 'bad_call'; end if; return e.now; end if;
  perform g.sells(me);
  if p_what in ('key', 'key_off', 'teammate', 'teammate_out') and me.role <> 'founder' then raise exception 'not_you'; end if;

  if p_what = 'leads' then return g.lead_save(p_id, me, false, d->'leads');
  elsif p_what = 'lead_save' then return g.lead_save(p_id, me, false, jsonb_build_array(d || jsonb_build_object('id', p_on)));
  elsif p_what = 'lead_did' then return g.lead_did(p_id, me, false, p_on, d);
  elsif p_what = 'lead_drop' then
    select * into l from g.leads where id = p_on and not gone for update; if l.id is null then raise exception 'not_found'; end if;
    update g.leads set gone = true where id = l.id; l.gone := true; nw := g.lead_state(l);
    insert into g.lead_log (id, lead_id, person_id, what, was, now) values (p_id, l.id, me.id, 'dropped', nw || '{"gone": false}', nw);
    perform g.ping_leads(); return nw;
  elsif p_what = 'undo' then
    if old.person_id <> me.id or old.undone or old.claude or old.was is null or old.at < clock_timestamp() - interval '10 minutes' or exists (select 1 from g.lead_log x where x.lead_id = old.lead_id and x.n > old.n and x.what <> 'note') then raise exception 'nothing_to_undo'; end if;
    update g.leads set stage = old.was->>'stage', step = (old.was->>'step')::int, due = (old.was->>'due')::date, gone = (old.was->>'gone')::boolean where id = old.lead_id;
    update g.lead_log set undone = true where id = old.id; nw := jsonb_build_object('undone', old.id);
    insert into g.lead_log (id, person_id, what, now) values (p_id, me.id, 'undo', nw); perform g.ping_leads(); return nw;
  elsif p_what in ('key', 'key_off') then
    update g.keys set gone = true where not gone;
    if p_what = 'key' then begin insert into g.keys (id, hash, by_id) values (p_on, d->>'hash', me.id); exception when others then raise exception 'bad_call'; end; end if;
  else
    select * into pe from g.people where id = p_on for update;
    if pe.id is not null and (pe.side <> 'gecko' or pe.role = 'founder') then raise exception 'not_you'; end if;
    if p_what = 'teammate_out' then
      if pe.id is null then raise exception 'not_found'; end if;
      -- Their login has no place here any more. What they did keeps their name.
      update g.people set gone = true, user_id = null where id = pe.id; update g.invites set gone = true where person_id = pe.id;
    else
      if pe.id is null then
        if d->>'role' not in ('producer', 'editor') or length(trim(coalesce(d->>'name', ''))) not between 1 and 120 then raise exception 'needs_words'; end if;
        insert into g.people (id, name, side, role, by_link) values (p_on, trim(d->>'name'), 'gecko', d->>'role', true) returning * into pe;
      elsif pe.gone or not pe.by_link then raise exception 'not_now'; end if;
      for b in select (y#>>'{}')::uuid from jsonb_array_elements(coalesce(d->'brands', '[]')) y loop
        insert into g.seats (person_id, brand_id) select pe.id, x.id from g.brands x where x.id = b on conflict do nothing; end loop;
      update g.invites set gone = true where person_id = pe.id and opened_at is null;
      begin insert into g.invites (id, person_id, hash, by_id) values ((d->>'invite')::uuid, pe.id, d->>'hash', me.id); exception when others then raise exception 'bad_call'; end;
    end if;
  end if;
  nw := jsonb_build_object('on', p_on);
  insert into g.lead_log (id, person_id, what, text, now) values (p_id, me.id, p_what, coalesce(pe.name, ''), nw);
  return nw;
end
$$;

-- Who works here, for the founder.
alter function g.home() rename to home_offers;
create function g.home() returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare x jsonb := g.home_offers();
begin
  if x->'me'->>'role' in ('founder', 'producer') then x := x || jsonb_build_object('due', (select count(*) from g.leads l where not l.gone and l.due <= g.today() and l.stage not in ('won', 'lost'))); end if;
  if x->'me'->>'role' = 'founder' then x := x || jsonb_build_object('team', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'name', p.name, 'role', p.role, 'in', p.user_id is not null,
      'link', (select jsonb_build_object('until', i.until) from g.invites i where i.person_id = p.id and not i.gone and i.opened_at is null order by i.at desc limit 1)) order by p.role <> 'founder', lower(p.name)), '[]') from g.people p where p.side = 'gecko' and not p.gone)); end if;
  return x;
end
$$;

-- ---------- Claude's way in ----------
-- One door, for whoever holds the key. What Claude writes is Claude's in the log. It can't mark a proposal, open a month, read a client's page or make another key.
create function g.claude(p_key text, p_what text, p_args jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare k g.keys; me g.people; a jsonb := coalesce(p_args, '{}'); q text; l g.leads; lim int;
begin
  if length(coalesce(p_key, '')) not between 40 and 100 or jsonb_typeof(a) <> 'object' then raise exception 'not_found'; end if;
  select * into k from g.keys where hash = encode(sha256(convert_to(p_key, 'UTF8')), 'hex') and not gone;
  select * into me from g.people where id = k.by_id and not gone;
  if me.id is null or me.role <> 'founder' then raise exception 'not_found'; end if;
  update g.keys set used_at = clock_timestamp() where id = k.id;
  if p_what = 'today' then
    return jsonb_build_object('today', g.today(),
      'due', (select coalesce(jsonb_agg(g.lead_row(x) || jsonb_build_object('next', x.words->x.step, 'why', x.why, 'care', x.care) order by x.stage not in ('answered', 'meeting', 'proposal'), x.due, x.rank nulls last), '[]') from (select * from g.leads y where not y.gone and y.due <= g.today() and y.stage not in ('won', 'lost') order by y.stage not in ('answered', 'meeting', 'proposal'), y.due, y.rank nulls last limit 40) x),
      'count', (select jsonb_object_agg(s, n) from (select y.stage s, count(*) n from g.leads y where not y.gone group by 1) z),
      'coming', (select coalesce(jsonb_object_agg(d, n), '{}') from (select y.due d, count(*) n from g.leads y where not y.gone and y.due > g.today() and y.due <= g.today() + 14 and y.stage not in ('won', 'lost') group by 1) z),
      'proposals', (select coalesce(jsonb_agg(jsonb_build_object('brand', b.name, 'title', o.title, 'price', o.price, 'sent', o.at::date, 'opened', o.seen, 'last_opened', o.seen_at, 'said_yes', o.yes_at, 'deposit', o.paid_at, 'closed', o.closed) order by o.at desc), '[]') from g.offers o join g.brands b on b.id = o.brand_id where not o.gone));
  elsif p_what = 'find' then
    q := '%' || replace(replace(lower(trim(coalesce(a->>'text', ''))), '%', ''), '_', '') || '%'; lim := least(greatest(coalesce((a->>'limit')::int, 30), 1), 100);
    return jsonb_build_object('leads', (select coalesce(jsonb_agg(g.lead_row(x)), '[]') from (select * from g.leads y where not y.gone and (a->>'stage' is null or y.stage = a->>'stage') and (a->>'niche' is null or lower(y.niche) = lower(a->>'niche')) and (a->>'kind' is null or y.kind = a->>'kind')
      and lower(concat_ws(' ', y.name, y.niche, y.area, y.offer, y.phone, y.ig, y.who, y.why)) like q order by y.rank nulls last, y.fit desc nulls last, lower(y.name) limit lim) x));
  elsif p_what = 'read' then
    select * into l from g.leads where id = (a->>'id')::uuid and not gone; if l.id is null then raise exception 'not_found'; end if;
    return g.lead_all(l);
  elsif p_what = 'save' then
    return g.lead_save(gen_random_uuid(), me, true, (select coalesce(jsonb_agg(x - 'stage' - 'owner' - 'step'), '[]') from jsonb_array_elements(case when jsonb_typeof(a->'leads') = 'array' then a->'leads' else '[]' end) x));
  elsif p_what = 'log' then
    return g.lead_did(gen_random_uuid(), me, true, (a->>'id')::uuid, a);
  end if;
  raise exception 'bad_call';
end
$$;

revoke all on function g.today(), g.in_days(int), g.ping_leads(), g.lead_row(g.leads), g.lead_all(g.leads), g.sells(g.people), g.leads_list(), g.lead_read(uuid), g.lead_put(uuid, jsonb), g.lead_state(g.leads),
  g.lead_did(uuid, g.people, boolean, uuid, jsonb), g.lead_save(uuid, g.people, boolean, jsonb), g.on_offer(), g.press(uuid, text, uuid, text, jsonb), g.press_bring(uuid, text, uuid, text, jsonb), g.home(), g.home_offers(), g.claude(text, text, jsonb) from public, authenticated, anon;
grant execute on function g.press(uuid, text, uuid, text, jsonb), g.home() to authenticated;

create function public.next_leads() returns jsonb language sql stable security definer set search_path = '' as $$ select g.leads_list() $$;
create function public.next_lead(p_lead uuid) returns jsonb language sql stable security definer set search_path = '' as $$ select g.lead_read(p_lead) $$;
create function public.claude_door(p_key text, p_what text, p_args jsonb default '{}') returns jsonb language sql security definer set search_path = '' as $$ select g.claude(p_key, p_what, p_args) $$;
revoke all on function public.next_leads(), public.next_lead(uuid), public.claude_door(text, text, jsonb) from public, anon, authenticated;
grant execute on function public.next_leads(), public.next_lead(uuid) to authenticated;
grant execute on function public.claude_door(text, text, jsonb) to anon, authenticated;
