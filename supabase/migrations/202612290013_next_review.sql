-- The new Gecko app, post-production made whole.
--
-- 1. already: a reel that is filmed goes to the edit, wherever its script stands. Nobody has to have said yes to its words.
-- 2. A client sees a reel once a video of it was given, even if its words never were. Its name is the one it was given with.
-- 3. Every version can be read, not only the last: two of them stand side by side.
-- 4. Two starts (A and B) of one video, and the pictures of a carousel or a photo set: part of a version since the files came.
--    A note stands on a file by that file's id, kept where a line's id would be.

create or replace function g.reels_for(me g.people, p_month uuid) returns jsonb language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'kind', r.kind, 'since', r.since, 'step', r.step, 'stand', r.stand, 'turn', g.turn(r), 'scope', r.scope,
      'title', coalesce(case when me.side = g.pen(r) then (select l.text from g.lines l where l.reel_id = r.id and l.kind = 'title') else coalesce(x.title, y.title) end, ''))
    order by r.pos, r.id), '[]')
  from g.reels r
  left join lateral (select (select e->>'text' from jsonb_array_elements(v.content) e where e->>'kind' = 'title' limit 1) title
    from g.versions v where v.reel_id = r.id and v.what = 'words' and v.given order by v.v desc limit 1) x on true
  left join lateral (select coalesce(v.content->>'title', '') title from g.versions v where v.reel_id = r.id and v.what = 'cut' and v.given order by v.v desc limit 1) y on true
  where r.month_id = p_month and not r.gone and (me.side = 'gecko' or x.title is not null or y.title is not null or g.pen(r) = me.side)
$$;

create or replace function g.cut_for(me g.people, r g.reels) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare cuts jsonb; f g.versions; final jsonb;
begin
  select coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object('b', v.content->'b', 'files', v.content->'files')) || jsonb_build_object('v', v.v, 'at', v.at, 'given', v.given, 'file', v.content->>'file',
      'seconds', v.content->'seconds', 'changed', coalesce(v.content->>'changed', '')) order by v.v desc), '[]') into cuts
    from g.versions v where v.reel_id = r.id and v.what = 'cut' and (me.side = 'gecko' or v.given);
  if r.step in ('ready', 'live') then
    select * into f from g.versions v where v.reel_id = r.id and v.what = 'final' and v.given order by v.v desc limit 1;
    if f.v is not null then
      -- Before the balance, a client knows the files are there, and not where.
      final := case when me.side = 'gecko' or g.gate_open(r.month_id, 'files') then f.content else '{"locked": true}'::jsonb end;
    end if;
  end if;
  return jsonb_build_object('cut', cuts->0, 'cuts', cuts, 'final', final,
    'notes', (select coalesce(jsonb_agg(jsonb_build_object('id', i.id, 'v', i.v, 'spot', i.spot, 'on', i.line_id, 'text', i.text, 'state', i.state, 'who', p.name, 'mine', p.id = me.id, 'at', i.at) order by i.v desc, i.line_id nulls first, i.spot nulls first, i.at, i.id), '[]')
      from g.items i join g.people p on p.id = i.by_id where i.reel_id = r.id and i.what = 'cut' and i.state <> 'withdrawn'));
end
$$;

alter function g.press(uuid, text, uuid, text, jsonb) rename to press_files;
create function g.press(p_id uuid, p_what text, p_on uuid, p_seen text default null, p_data jsonb default '{}') returns jsonb
language plpgsql security definer set search_path = '' as $$
declare me g.people := g.me(); d jsonb := coalesce(p_data, '{}'); r g.reels; j g.events; was jsonb; nw jsonb;
begin
  if p_what is distinct from 'already' then
    -- The last thing that happened to a video may be a plan or a try. That isn't a step to take back.
    if p_what = 'undo' and (select x.was ? 'step' from g.events x where x.reel_id = p_on and not x.undone order by x.n desc limit 1) is false then raise exception 'nothing_to_undo'; end if;
    -- A video whose words were never given goes to the client with its name, as it is today.
    if p_what = 'send' and jsonb_typeof(d->'content') = 'object' and me.side = 'gecko' and exists (select 1 from g.reels x where x.id = p_on and x.step = 'edit' and g.sees(me, x.brand_id))
      and not exists (select 1 from g.versions v where v.reel_id = p_on and v.what = 'words' and v.given) then
      d := d || jsonb_build_object('content', d->'content' || jsonb_build_object('title', coalesce((select l.text from g.lines l where l.reel_id = p_on and l.kind = 'title'), '')));
    end if;
    return g.press_files(p_id, p_what, p_on, p_seen, d);
  end if;
  if me.id is null then raise exception 'sign_in'; end if;
  if p_id is null or p_on is null or jsonb_typeof(d) <> 'object' then raise exception 'bad_call'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_id::text, 0));
  select * into j from g.events where id = p_id;
  if found then if j.person_id <> me.id then raise exception 'bad_call'; end if; return j.now; end if;
  select * into r from g.reels where id = p_on for update;
  if r.id is null or not g.sees(me, r.brand_id) then raise exception 'not_found'; end if;
  if not g.boss(me) then raise exception 'not_you'; end if;
  if r.gone or r.step not in ('idea', 'script', 'shoot') then raise exception 'not_now'; end if;
  was := g.core(r);
  -- The yes its words had, if they had one, stays with it. What they were still reading stays theirs to read.
  update g.reels set step = 'edit', stand = 'making', maker = 'gecko', on_table = null, scope = null, if_done = false, with_id = editor_id, since = clock_timestamp() where id = r.id returning * into r;
  nw := g.core(r);
  insert into g.events (id, person_id, brand_id, month_id, reel_id, what, data, was, now) values (p_id, me.id, r.brand_id, r.month_id, r.id, p_what, d, was, nw);
  return nw;
end
$$;

revoke all on function g.reels_for(g.people, uuid), g.cut_for(g.people, g.reels), g.press(uuid, text, uuid, text, jsonb), g.press_files(uuid, text, uuid, text, jsonb) from public, authenticated, anon;
grant execute on function g.press(uuid, text, uuid, text, jsonb) to authenticated;
