-- The new Gecko app, the writing space: what a month's screen needs to write on, send, read and answer.
-- It adds reading only. Every change still goes through g.type and g.press, by the rules of part 1.
--
-- 1. Whoever holds the pen gets the live lines. The other side gets what was given to it, exactly as it was given.
-- 2. What surrounds the words (the shot, who, where) is Gecko's: a client's answer doesn't contain it.

-- One reel, as this person may read it.
create function g.reel_for(me g.people, r g.reels) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare gecko boolean := me.side = 'gecko'; now_v g.versions; ok_v g.versions; out jsonb := '{}';
begin
  if r.on_table is not null and g.what(r.step) = 'words' then select * into now_v from g.versions v where v.reel_id = r.id and v.what = 'words' and v.v = r.on_table; end if;
  select * into ok_v from g.versions v where v.reel_id = r.id and v.what = 'words' and v.v = coalesce(r.ok->>'script', r.ok->>'idea')::int;
  if now_v.side is distinct from me.side and now_v.given is not true then now_v := null; end if;
  if ok_v.side is distinct from me.side and ok_v.given is not true then ok_v := null; end if;
  out := jsonb_build_object('table', r.on_table, 'if_done', r.if_done, 'given', now_v.content, 'agreed', ok_v.content,
    'fixed', (select count(*) from g.versions v where v.reel_id = r.id and v.what = 'words' and v.kept_yes and v.given and v.v <= coalesce(ok_v.v, 0)),
    'items', (select coalesce(jsonb_agg(jsonb_build_object('id', i.id, 'line', i.line_id, 'kind', i.kind, 'text', i.text, 'state', i.state) order by i.at, i.id), '[]')
      from g.items i where i.reel_id = r.id and i.what = g.what(r.step) and i.v = r.on_table and i.state <> 'withdrawn'),
    'lines', case when me.side = g.pen(r) then g.read_page(r.id) end);
  if gecko then
    out := out || jsonb_build_object('pos', r.pos, 'format', r.format, 'seconds', r.seconds, 'job', r.job, 'code', r.code);
  end if;
  return out;
end
$$;

create or replace function g.month(p_month uuid) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare me g.people := g.me(); m g.months; b g.brands; boss boolean; mine jsonb;
begin
  if auth.uid() is null then raise exception 'sign_in'; end if;
  select * into m from g.months where id = p_month; select * into b from g.brands where id = m.brand_id;
  if me.id is null or me.gone or m.id is null or m.gone or b.gone or not g.sees(me, m.brand_id) then raise exception 'not_found'; end if;
  boss := coalesce(me.role in ('founder', 'producer'), false);
  select coalesce(jsonb_agg(x.e || g.reel_for(me, r) order by x.o), '[]') into mine
    from jsonb_array_elements(g.reels_for(me, m.id)) with ordinality x(e, o) join g.reels r on r.id = (x.e->>'id')::uuid;
  return jsonb_build_object('id', m.id, 'name', m.name, 'brand', jsonb_build_object('id', b.id, 'name', b.name), 'n', g.pulse_for(me, b.id), 'reels', mine,
    'hooks', m.hooks, 'may', g.decides(me, m.brand_id),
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

-- Everything a reel has been: what was given, and the words that were replaced. Gecko's people only.
create function g.past(p_reel uuid) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare me g.people := g.me(); r g.reels;
begin
  select * into r from g.reels where id = p_reel;
  if me.id is null or r.id is null or me.side <> 'gecko' or not g.sees(me, r.brand_id) or g.pen(r) <> 'gecko' then raise exception 'not_found'; end if;
  return jsonb_build_object(
    'versions', (select coalesce(jsonb_agg(jsonb_build_object('v', v.v, 'at', v.at, 'who', p.name, 'content', v.content, 'given', v.given, 'kept', v.kept_yes) order by v.v desc), '[]')
      from g.versions v join g.people p on p.id = v.by_id where v.reel_id = r.id and v.what = 'words'),
    'lines', (select coalesce(jsonb_agg(x.j order by x.n desc), '[]') from (select k.n, jsonb_build_object('n', k.n, 'line', k.line_id, 'text', k.text, 'at', k.at, 'who', p.name) j
      from g.line_log k join g.lines l on l.id = k.line_id join g.people p on p.id = k.by_id where l.reel_id = r.id order by k.n desc limit 100) x));
end
$$;
-- Two people wrote on one line, and somebody has looked at the words underneath.
create function g.looked(p_n bigint) returns void language plpgsql security definer set search_path = '' as $$
declare me g.people := g.me(); r g.reels;
begin
  select x.* into r from g.line_log k join g.lines l on l.id = k.line_id join g.reels x on x.id = l.reel_id where k.n = p_n;
  if me.id is null or r.id is null or not g.sees(me, r.brand_id) then raise exception 'not_found'; end if;
  if not g.decides(me, r.brand_id) or me.side <> g.pen(r) then raise exception 'not_you'; end if;
  update g.line_log set looked = true where n = p_n;
end
$$;

revoke all on function g.reel_for(g.people, g.reels), g.month(uuid), g.past(uuid), g.looked(bigint) from public, anon, authenticated;
grant execute on function g.month(uuid) to authenticated;
-- The two new doors run as their owner, so nobody signed in can reach g.past or g.looked by themselves. Both ask who is there first.
create function public.next_past(p_reel uuid) returns jsonb language sql stable security definer set search_path = '' as $$ select g.past(p_reel) $$;
create function public.next_looked(p_n bigint) returns void language sql security definer set search_path = '' as $$ select g.looked(p_n) $$;
revoke all on function public.next_past(uuid), public.next_looked(bigint) from public, anon, authenticated;
grant execute on function public.next_past(uuid), public.next_looked(bigint) to authenticated;
