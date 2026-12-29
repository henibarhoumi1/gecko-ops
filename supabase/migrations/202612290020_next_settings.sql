-- The new Gecko app: what was set aside, in one place, with a way back. And the few numbers the studio sets for itself.
--
-- 1. Nothing is destroyed: whatever somebody set aside can come back, from wherever it was, by the founder or the producer.
-- 2. What came back can be set aside again within ten minutes, like every press.
-- 3. Settings have an answer when nobody set them. Only the founder changes them.

create function g.aside() returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare me g.people := g.me();
begin
  if me.id is null then raise exception 'sign_in'; end if;
  if not g.boss(me) then raise exception 'not_you'; end if;
  return (select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'kind', x.kind, 'name', x.name, 'brand', b.name, 'at', x.at) order by x.at desc nulls last, x.name), '[]') from (
    select t.id, t.kind, coalesce(t.data->>'name', t.data->>'title', t.data->>'label', '') as name, t.brand_id, t.changed_at as at from g.things t where t.gone and not exists (select 1 from g.came c where c.to_id = t.id and c.month_id is not null and not c.gone) and t.kind in ('person', 'place', 'gear', 'line', 'doc', 'task', 'format', 'plan', 'rate')
    union all select r.id, 'reel', l.text, r.brand_id, r.since from g.reels r join g.months m on m.id = r.month_id and not m.gone join g.lines l on l.reel_id = r.id and l.kind = 'title' where r.gone and trim(l.text) <> ''
    union all select m.id, 'month', m.name, m.brand_id, m.at from g.months m where m.gone
    union all select l.id, 'lead', l.name, null, l.moved_at from g.leads l where l.gone
    union all select o.id, 'offer', o.title, o.brand_id, o.at from g.offers o where o.gone
    union all select d.id, 'day', coalesce(nullif(d.title, ''), to_char(d.day, 'YYYY-MM-DD')), null, d.made_at from g.days d where d.gone
    union all select d.id, 'date', d.title, d.brand_id, d.made_at from g.dates d where d.gone
    union all select p.id, 'paper', p.title, p.brand_id, p.changed_at from g.papers p where p.gone and (p.who <> 'me' or p.by_id = me.id)
    union all select f.id, 'ref', left(coalesce(nullif(f.text, ''), f.url), 120), m.brand_id, f.at from g.refs f join g.months m on m.id = f.month_id and not m.gone where f.gone and f.side = 'gecko'
    order by at desc nulls last limit 400) x left join g.brands b on b.id = x.brand_id);
end
$$;
create function g.settings_now() returns jsonb language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('patience', g.setting('patience', '2'), 'edit_days', g.setting('edit_days', '3'))
$$;

-- aside_back: with {kind}. aside_again is its undo. settings: {patience, edit_days}.
alter function g.press(uuid, text, uuid, text, jsonb) rename to press_moving;
create function g.press(p_id uuid, p_what text, p_on uuid, p_seen text default null, p_data jsonb default '{}') returns jsonb
language plpgsql security definer set search_path = '' as $$
declare me g.people := g.me(); d jsonb := coalesce(p_data, '{}'); o g.moves; k text; away boolean := false; n int; brand uuid; was jsonb := '{}'; x record; v int;
begin
  if p_what = 'undo' then select * into o from g.moves where id = p_on and what in ('back', 'settings'); end if;
  if p_what is null or (p_what not in ('aside_back', 'settings') and o.id is null) then return g.press_moving(p_id, p_what, p_on, p_seen, p_data); end if;
  if me.id is null then raise exception 'sign_in'; end if;
  if not g.boss(me) then raise exception 'not_you'; end if;
  if p_id is null or p_on is null or jsonb_typeof(d) <> 'object' then raise exception 'bad_call'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('g.moves', 19));
  if exists (select 1 from g.moves y where y.id = p_id) then return '{}'; end if;

  if p_what = 'settings' or o.what = 'settings' then
    if me.role <> 'founder' then raise exception 'not_you'; end if;
    if o.id is not null then
      if o.person_id <> me.id or o.undone or o.at < clock_timestamp() - interval '10 minutes' then raise exception 'nothing_to_undo'; end if;
      d := o.was;
    end if;
    was := g.settings_now();
    for x in select key, value from jsonb_each(d) loop
      if x.key not in ('patience', 'edit_days') then raise exception 'bad_call'; end if;
      begin v := (x.value#>>'{}')::int; exception when others then raise exception 'bad_call'; end;
      if v is null or v not between 1 and 30 then raise exception 'bad_call'; end if;
      insert into g.settings (what, value, by_id) values (x.key, to_jsonb(v), me.id) on conflict (what) do update set value = excluded.value, by_id = excluded.by_id, at = clock_timestamp();
    end loop;
    if o.id is not null then update g.moves set undone = true where id = o.id; end if;
    insert into g.moves (id, person_id, what, was) values (p_id, me.id, case when o.id is null then 'settings' else 'undo' end, was);
    perform g.ping_leads(); return '{}';
  end if;

  if o.id is not null then
    if o.person_id <> me.id or o.undone or o.at < clock_timestamp() - interval '10 minutes' then raise exception 'nothing_to_undo'; end if;
    k := o.was->>'kind'; p_on := (o.was->>'id')::uuid; away := true;
  else k := d->>'kind'; end if;
  if k = 'month' then
    select m.brand_id into brand from g.months m where m.id = p_on;
    if not away and exists (select 1 from g.months a join g.months b on b.brand_id = a.brand_id and b.name = a.name and b.id <> a.id and not b.gone where a.id = p_on) then raise exception 'month_exists'; end if;
    update g.months set gone = away where id = p_on and gone <> away; get diagnostics n = row_count;
    if n = 1 and not away then update g.brands set gone = false where id = brand and gone; end if;
  elsif k = 'reel' then
    update g.reels r set gone = away where r.id = p_on and r.gone <> away and exists (select 1 from g.lines l where l.reel_id = r.id and l.kind = 'title'); get diagnostics n = row_count;
    select r.brand_id into brand from g.reels r where r.id = p_on;
  elsif k = 'lead' then update g.leads set gone = away where id = p_on and gone <> away; get diagnostics n = row_count;
  elsif k = 'offer' then update g.offers set gone = away where id = p_on and gone <> away returning brand_id into brand; get diagnostics n = row_count; if not away then update g.brands set gone = false where id = brand and gone; end if;
  elsif k = 'day' then update g.days set gone = away where id = p_on and gone <> away; get diagnostics n = row_count;
  elsif k = 'date' then update g.dates set gone = away where id = p_on and gone <> away returning brand_id into brand; get diagnostics n = row_count;
  elsif k = 'paper' then
    begin update g.papers p set gone = away, changed_at = clock_timestamp() where p.id = p_on and p.gone <> away and (p.who <> 'me' or p.by_id = me.id) returning p.brand_id into brand; get diagnostics n = row_count;
    exception when unique_violation then raise exception 'exists'; end;
  elsif k = 'ref' then update g.refs set gone = away where id = p_on and gone <> away and side = 'gecko'; get diagnostics n = row_count;
  elsif k in ('person', 'place', 'gear', 'line', 'doc', 'task', 'format', 'plan', 'rate') then
    update g.things set gone = away, changed_at = clock_timestamp() where id = p_on and kind = k and gone <> away returning brand_id into brand; get diagnostics n = row_count;
  else raise exception 'bad_call'; end if;
  if n <> 1 then raise exception 'not_found'; end if;
  if away then update g.moves set undone = true where id = o.id; end if;
  insert into g.moves (id, person_id, what, was) values (p_id, me.id, case when away then 'undo' else 'back' end, jsonb_build_object('kind', k, 'id', p_on));
  if brand is not null then perform g.ping(brand, array['gecko', 'client']); end if; perform g.ping_leads();
  return '{}';
end
$$;

alter function g.home() rename to home_studio;
create function g.home() returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare x jsonb := g.home_studio();
begin
  if (g.me()).side = 'gecko' then x := x || jsonb_build_object('settings', g.settings_now()); end if;
  -- Brands whose client still reads in the old portal, so their page there is one press away.
  if g.boss(g.me()) then x := x || jsonb_build_object('old', (select coalesce(jsonb_agg(distinct jsonb_build_object('brand', m.brand_id, 'client', b.client_id)), '[]') from g.brought b join g.months m on m.id = b.month_id where not m.gone)); end if;
  return x;
end
$$;

revoke all on function g.aside(), g.settings_now(), g.home(), g.home_studio(), g.press(uuid, text, uuid, text, jsonb), g.press_moving(uuid, text, uuid, text, jsonb) from public, authenticated, anon;
grant execute on function g.press(uuid, text, uuid, text, jsonb), g.home() to authenticated;
create function public.next_aside() returns jsonb language sql stable security definer set search_path = '' as $$ select g.aside() $$;
revoke all on function public.next_aside() from public, anon, authenticated;
grant execute on function public.next_aside() to authenticated;
