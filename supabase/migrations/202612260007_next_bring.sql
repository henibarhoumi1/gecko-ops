-- The new Gecko app: bringing a campaign over from the live app, whole, with one press.
--
-- 1. It only reads the live app's tables. Nothing in them is changed, and the live app goes on as it was.
-- 2. What the client agreed stays agreed, with its day. What they were reading, they are still reading. What was private stays private.
-- 3. Whatever has no place of its own here (a comment on a line, a goal, who was on set) becomes a private line beside it, so nothing is lost.
-- 4. Only the founder, and only from a studio where they are the founder. The same campaign comes once.

create table g.brought (month_id uuid primary key references g.months(id), workspace_id uuid not null, client_id text not null, project_id text not null, at timestamptz not null default clock_timestamp());
alter table g.brought enable row level security;
revoke all on table g.brought from public, authenticated, anon;

create function g.may_bring(p_workspace uuid) returns boolean language plpgsql stable security definer set search_path = '' as $$
begin
  return coalesce((g.me()).role = 'founder', false) and exists (select 1 from public.workspace_members w where w.workspace_id = p_workspace and w.user_id = auth.uid() and w.role = 'founder');
end
$$;

-- What there is to bring: one row a campaign, with its scripts and its videos by name.
create function g.old() returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  if coalesce((g.me()).role, '') <> 'founder' then raise exception 'not_you'; end if;
  return (select coalesce(jsonb_agg(x.j order by x.brand, x.at desc), '[]') from (
    select c.brand, p.created_at at, jsonb_build_object('workspace', p.workspace_id, 'client', p.client_id, 'project', p.id, 'brand', c.brand, 'name', p.name,
      'ideas', (select count(*) from public.concepts k where k.workspace_id = p.workspace_id and k.project_id = p.id),
      'scripts', (select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'title', s.title) order by s.position, s.created_at), '[]') from public.scripts s where s.workspace_id = p.workspace_id and s.project_id = p.id),
      'videos', (select coalesce(jsonb_agg(jsonb_build_object('id', v.id, 'title', v.title) order by v.position, v.title), '[]') from public.cuts v where v.workspace_id = p.workspace_id and v.project_id = p.id),
      'people', (select count(*) from public.client_accounts a where a.workspace_id = p.workspace_id and a.client_id = p.client_id and a.revoked_at is null),
      'brought', (select b.month_id from g.brought b join g.months m on m.id = b.month_id where b.workspace_id = p.workspace_id and b.project_id = p.id and not m.gone limit 1)) j
    from public.projects p join public.clients c on c.workspace_id = p.workspace_id and c.id = p.client_id
    where g.may_bring(p.workspace_id) and p.status <> 'archived' and c.removed_at is null) x);
end
$$;

-- One line, if there are words on it. Gives back its id.
create function g.bring_line(p_reel uuid, p_kind text, p_text text, p_pos text, me uuid, p_about jsonb default '{}') returns uuid language plpgsql set search_path = '' as $$
declare l uuid := gen_random_uuid();
begin
  if p_kind <> 'title' and trim(coalesce(p_text, '')) = '' then return null; end if;
  insert into g.lines (id, reel_id, kind, text, about, pos, by_id) values (l, p_reel, p_kind, trim(coalesce(p_text, '')), p_about, p_pos, me);
  return l;
end
$$;
-- A line of the live app is up to three things at once: what we see, what we hear, what's on the screen. Here each is a line.
create function g.bring_beat(p_reel uuid, p_kind text, p jsonb, p_pos text, me uuid, p_about jsonb default '{}') returns uuid language plpgsql set search_path = '' as $$
declare see text := trim(coalesce(p->>'see', '')); hear text := trim(coalesce(p->>'hear', '')); shown text := trim(coalesce(p->>'text', '')); main uuid; a uuid; b uuid; c uuid;
begin
  if p_kind = 'hook' then
    -- The hook is its words. Without any, it is its picture.
    main := g.bring_line(p_reel, 'hook', coalesce(nullif(hear, ''), nullif(shown, ''), see), p_pos || 'a', me);
    if hear <> '' or shown <> '' then a := g.bring_line(p_reel, 'see', see, p_pos || 'b', me, p_about); end if;
    if hear <> '' then c := g.bring_line(p_reel, 'screen', shown, p_pos || 'c', me); end if;
    return main;
  end if;
  a := g.bring_line(p_reel, 'see', see, p_pos || 'a', me, p_about); b := g.bring_line(p_reel, 'say', hear, p_pos || 'b', me); c := g.bring_line(p_reel, 'screen', shown, p_pos || 'c', me);
  return coalesce(b, a, c);
end
$$;

create function g.bring(me g.people, p_month uuid, d jsonb) returns void language plpgsql security definer set search_path = '' as $$
declare
  ws uuid := (d->>'workspace')::uuid; cl text := d->>'client'; pr text := d->>'project'; brand uuid; month uuid := p_month; nm text; cta jsonb;
  c record; k record; s record; v record; n record; a record; x jsonb; r uuid; l uuid; who uuid; i int; reel_n int := 0; agreed jsonb; st text; sd text; v1 int; tbl int; picks jsonb; said uuid; note_at text; words text; ln jsonb; kd text; client uuid; done jsonb := '{}'; mine uuid;
begin
  select * into c from public.clients where workspace_id = ws and id = cl; select m.brand_id into brand from g.months m where m.id = month;

  -- ---------- the people ----------
  for a in select * from public.client_accounts y where y.workspace_id = ws and y.client_id = cl and y.revoked_at is null order by y.created_at loop
    nm := left(coalesce(nullif(trim(a.display_name), ''), split_part(a.email, '@', 1)), 120);
    select p.id into who from g.people p join g.seats t on t.person_id = p.id where t.brand_id = brand and p.side = 'client' and not p.gone and lower(p.name) = lower(nm) limit 1;
    if who is null then
      insert into g.people (name, side, by_link) values (nm, 'client', true) returning id into who;
      insert into g.seats (person_id, brand_id, decides, money) values (who, brand, a.role in ('owner', 'approver'), a.role in ('owner', 'finance'));
    end if;
    done := done || jsonb_build_object(lower(nm), who); client := coalesce(client, who);
  end loop;

  -- ---------- the ideas and the scripts ----------
  -- An idea and its script are one reel. An idea without a script is a reel too. In the order of the live app.
  for s in
    select q.* from (
      select 0 as o, y.position, y.created_at, y.id as script, y.concept_id as concept from public.scripts y where y.workspace_id = ws and y.project_id = pr
      union all
      select 1, z.position, z.created_at, null, z.id from public.concepts z where z.workspace_id = ws and z.project_id = pr and not exists (select 1 from public.scripts y where y.concept_id = z.id and y.project_id = pr)
    ) q order by q.o, q.position, q.created_at
  loop
    reel_n := reel_n + 1; r := gen_random_uuid(); agreed := '{}'; tbl := null; sd := null; ln := '{}'; i := 0;
    select * into k from public.concepts z where z.id = s.concept;
    select * into v from public.scripts y where y.id = s.script;
    kd := case when s.script is null then case k.format when 'carousel' then 'carousel' when 'static' then 'photos' else 'reel' end else 'reel' end;
    insert into g.reels (id, month_id, brand_id, kind, pos, seconds) values (r, month, brand, kd, 'm' || lpad(reel_n::text, 3, '0'), v.seconds);
    perform g.bring_line(r, 'title', coalesce(v.title, k.title), 'm', me.id);
    ln := ln || jsonb_build_object('goal', g.bring_line(r, 'idea', coalesce(nullif(trim(k.body), ''), case when s.script is not null then k.title end), 'm00', me.id));
    if s.script is null then perform g.bring_line(r, 'hook', k.hook, 'm01', me.id); end if;
    perform g.bring_line(r, 'note', case when trim(coalesce(k.refs, '')) <> '' then 'References: ' || trim(k.refs) end, 'm00n', me.id);
    if k.from_client then perform g.bring_line(r, 'note', 'An idea from ' || coalesce(nullif(k.author_name, ''), 'the client'), 'm00o', me.id); end if;

    if s.script is not null then
      for x in select e from jsonb_array_elements(v.hooks) with ordinality q(e, o) order by q.o loop
        ln := ln || jsonb_build_object('hook-' || i, g.bring_beat(r, 'hook', x, 'm1' || i, me.id)); i := i + 1; end loop;
      i := 0;
      for x in select e from jsonb_array_elements(v.beats) with ordinality q(e, o) order by q.o loop
        ln := ln || jsonb_build_object('beat-' || i, g.bring_beat(r, 'beat', x, 'm2' || lpad(i::text, 2, '0'), me.id, case when i = 0 or x->>'part' is distinct from v.beats->(i - 1)->>'part' then case x->>'part' when 'lead' then '{"beat": "Lead"}' when 'body' then '{"beat": "Body"}' else '{}' end else '{}' end::jsonb));
        i := i + 1; end loop;
      -- The last words are plain, or a line of their own kept as text.
      begin cta := case when trim(v.cta) like '{%' then trim(v.cta)::jsonb else jsonb_build_object('hear', v.cta) end; exception when others then cta := jsonb_build_object('hear', v.cta); end;
      ln := ln || jsonb_build_object('cta', g.bring_beat(r, 'beat', cta, 'm3', me.id, '{"beat": "End"}'));
      -- What stood around the script: private lines at the end of the page.
      perform g.bring_line(r, 'note', case when trim(v.goal) <> '' then 'Goal: ' || trim(v.goal) end, 'm40', me.id);
      select string_agg(o.name, ', ' order by o.kind desc, o.name) into words from public.production_options o where o.workspace_id = ws and o.client_id = cl
        and o.id::text in (select jsonb_array_elements_text(coalesce(v.shoot->'talent', '[]') || coalesce(v.shoot->'sets', '[]') || coalesce(v.shoot->'props', '[]')) union select v.shoot->>'set');
      words := concat_ws(', ', words, nullif(trim(coalesce(v.shoot->>'extraProps', '')), ''));
      perform g.bring_line(r, 'note', case when words <> '' then 'On set: ' || words end, 'm41', me.id);
      for x in select jsonb_build_object('k', y.key, 't', y.value) from jsonb_each_text(v.treatment) y where trim(y.value) <> '' loop
        perform g.bring_line(r, 'note', initcap(x->>'k') || ': ' || (x->>'t'), 'm42' || left(x->>'k', 2), me.id); end loop;
      for a in select y.* from public.shoot_day_reels y where y.script_id = s.script and y.removed_at is null loop
        perform g.bring_line(r, 'note', case when trim(a.note) <> '' then 'From the shoot: ' || trim(a.note) end, 'm43', me.id);
        for x in select jsonb_build_object('k', y.key, 't', y.value) from jsonb_each_text(a.line_changes) y where trim(y.value) <> '' loop
          select g2.pos into note_at from g.lines g2 where g2.id = (ln->>split_part(x->>'k', ':', 1))::uuid;
          perform g.bring_line(r, 'note', 'Changed on the shoot: ' || (x->>'t'), coalesce(note_at || 'y', 'm44'), me.id); end loop;
      end loop;
    end if;

    -- ---------- where it stands ----------
    st := coalesce(v.status, case k.status when 'idea' then 'draft' else k.status end);
    -- A script the client rewrote waits for Gecko. The words are theirs, on Gecko's page: read it, and send it for a yes.
    mine := null;
    if s.script is not null and v.written_by = 'client' and st = 'review' then
      perform g.bring_line(r, 'note', 'The last words are from ' || coalesce(nullif(v.author_name, ''), 'the client') || ' (version ' || v.version || '). Read them, then send them back for a yes.', 'm00a', me.id);
      st := 'theirs';
    end if;
    if s.script is null then
      if st = 'approved' then
        v1 := g.put(r, 'words', 'idea', g.page(r, 'idea'), me, false); agreed := jsonb_build_object('idea', v1);
        update g.reels set ok = agreed, step = (select b.step from g.road q join g.road b on b.kind = q.kind and b.pos = q.pos + 1 where q.kind = kd and q.step = 'idea') where id = r;
      elsif st in ('review', 'changes') then
        v1 := g.put(r, 'words', 'idea', g.page(r, 'idea'), me, false); update g.reels set stand = 'sent', on_table = v1, scope = 'idea' where id = r; tbl := v1;
      end if;
    else
      if st = 'approved' then
        v1 := g.put(r, 'words', 'all', g.page(r, 'all'), me, false);
        picks := (select coalesce(jsonb_agg(ln->('hook-' || q)), '[]') from generate_series(0, 2) q where ln->>('hook-' || q) is not null and (v.hook is null or v.hook = q));
        agreed := jsonb_build_object('idea', v1, 'script', v1, 'hooks', picks);
        update g.reels set ok = agreed, step = case when exists (select 1 from public.shoot_day_reels y where y.script_id = s.script and y.removed_at is null and y.status = 'done') then 'edit' else 'shoot' end where id = r;
      elsif st in ('review', 'changes', 'theirs') then
        v1 := g.put(r, 'words', 'all', g.page(r, 'all'), me, false);
        update g.reels set step = 'script', stand = case st when 'theirs' then 'making' else 'sent' end, on_table = case when st <> 'theirs' then v1 end, scope = case when st <> 'theirs' then 'all' end where id = r;
        tbl := case when st <> 'theirs' then v1 end;
      elsif k.status = 'approved' then
        v1 := g.put(r, 'words', 'idea', g.page(r, 'idea'), me, false); update g.reels set step = 'script', ok = jsonb_build_object('idea', v1) where id = r;
      end if;
    end if;
    if agreed <> '{}' then
      said := coalesce((done->>lower(coalesce(v.approved_by, k.approved_by, '')))::uuid, me.id);
      insert into g.events (id, at, person_id, brand_id, month_id, reel_id, what, was, now) values (gen_random_uuid(), coalesce(v.approved_at, k.approved_at, clock_timestamp()), said, brand, month, r, 'yes', '{"ok": {}}', jsonb_build_object('ok', agreed));
    end if;

    -- ---------- what was said about it ----------
    -- An answer that Gecko still has to handle is asked again, on its line. Everything else is kept beside the line it was about.
    for n in
      select q.* from (
        select y.kind, y.line, y.from_client, y.author_name, y.body, y.version, y.created_at from public.script_notes y where y.script_id = s.script
        union all select z.kind, 'goal', z.from_client, z.author_name, z.body, z.version, z.created_at from public.concept_notes z where z.concept_id = s.concept) q
      where trim(q.body) <> '' order by q.created_at
    loop
      who := coalesce((done->>lower(n.author_name))::uuid, case when n.from_client then client end, me.id); l := (ln->>coalesce(n.line, ''))::uuid;
      if st = 'changes' and n.from_client and n.version = coalesce(v.version, k.version) and (s.script is null) = (n.line is not distinct from 'goal') then
        insert into g.items (id, reel_id, what, v, line_id, kind, text, by_id, at) values (gen_random_uuid(), r, 'words', tbl, l, 'note', trim(n.body), who, n.created_at); sd := 'change';
      else
        select g2.pos into note_at from g.lines g2 where g2.id = l;
        perform g.bring_line(r, 'note', coalesce(nullif(n.author_name, ''), 'Somebody') || ', ' || to_char(n.created_at, 'DD/MM') || ': ' || trim(n.body), case when note_at is null then 'm45' else note_at || 'z' end, me.id);
      end if;
      note_at := null;
    end loop;
    if sd = 'change' then update g.reels set stand = 'change' where id = r; end if;
    if s.script is not null then done := done || jsonb_build_object(s.script::text, r); end if;
  end loop;

  -- ---------- the videos ----------
  -- A video goes to the script it was made from, if the founder said which. If not, it is a reel by itself, under its own name.
  for v in select * from public.cuts y where y.workspace_id = ws and y.project_id = pr order by y.position, y.title loop
    r := (done->>coalesce(d->'join'->>(v.id::text), ''))::uuid;
    if r is null or exists (select 1 from g.versions g2 where g2.reel_id = r and g2.what = 'cut') then
      r := gen_random_uuid(); reel_n := reel_n + 1;
      insert into g.reels (id, month_id, brand_id, kind, pos) values (r, month, brand, 'reel', 'm' || lpad(reel_n::text, 3, '0'));
      perform g.bring_line(r, 'title', v.title, 'm', me.id);
    end if;
    select g2.ok into agreed from g.reels g2 where g2.id = r;
    if not agreed ? 'script' then v1 := g.put(r, 'words', 'all', g.page(r, 'all'), me, false); agreed := agreed || jsonb_build_object('idea', v1, 'script', v1); end if;
    for x in select to_jsonb(y) from public.cut_versions y where y.cut_id = v.id order by y.version loop
      insert into g.versions (reel_id, what, v, content, side, by_id, at, given) values (r, 'cut', (x->>'version')::int, jsonb_build_object('file', 'previews/' || (x->>'path'), 'seconds', x->'seconds', 'changed', x->>'what_changed'), 'gecko', me.id, (x->>'created_at')::timestamptz,
        v.status <> 'draft' or (x->>'version')::int < v.version);
    end loop;
    for n in select * from public.cut_notes y where y.cut_id = v.id and trim(y.body) <> '' order by y.created_at loop
      insert into g.items (id, reel_id, what, v, spot, kind, text, by_id, at, state) values (gen_random_uuid(), r, 'cut', n.version, n.at_seconds, 'note', trim(n.body), coalesce((done->>lower(n.author_name))::uuid, case when n.from_client then client end, me.id), n.created_at,
        case when n.from_client and not n.done and n.version = v.version and v.status in ('review', 'changes') then 'open' else 'taken' end);
    end loop;
    tbl := case when v.status in ('review', 'changes') then v.version end; st := 'edit'; sd := case v.status when 'review' then 'sent' when 'changes' then 'change' else 'making' end;
    if v.status = 'approved' then
      st := 'ready'; agreed := agreed || jsonb_build_object('edit', v.approved_version);
      insert into g.events (id, at, person_id, brand_id, month_id, reel_id, what, was, now) values (gen_random_uuid(), coalesce(v.approved_at, clock_timestamp()), coalesce((done->>lower(coalesce(v.approved_by, '')))::uuid, me.id), brand, month, r, 'yes', jsonb_build_object('ok', agreed - 'edit'), jsonb_build_object('ok', agreed));
      if v.final_link is not null then
        insert into g.versions (reel_id, what, v, content, side, by_id, at, given) values (r, 'final', 1, jsonb_build_object('link', v.final_link, 'note', v.final_note), 'gecko', me.id, coalesce(v.delivered_at, clock_timestamp()), true); tbl := 1; sd := 'sent';
      end if;
      if exists (select 1 from public.posts y where y.cut_id = v.id) then st := 'live'; tbl := null; sd := 'making'; end if;
    end if;
    update g.reels set step = st, stand = sd, on_table = tbl, scope = null, if_done = false, ok = agreed where id = r;
  end loop;

  -- ---------- the day and the money ----------
  select * into a from public.shoot_days y where y.workspace_id = ws and y.project_id = pr and y.removed_at is null order by y.day desc limit 1;
  if a.id is not null then perform g.put_shoot(month, jsonb_build_object('day', a.day, 'at', to_char(a.call_time, 'HH24:MI'), 'place', a.place)); end if;
  select * into a from public.client_portals y where y.workspace_id = ws and y.client_id = cl;
  -- The price stands on the client, so it comes with their first campaign and not again with the next.
  if a.price > 0 and not exists (select 1 from g.brought b join g.months m on m.id = b.month_id join g.money q on q.month_id = m.id where b.workspace_id = ws and b.client_id = cl and not m.gone) then
    update g.months set price = a.price where id = month;
    insert into g.money (month_id, dir, label, amount, opens, paid_on) values
      (month, 'in', 'deposit', round(a.price / 2, 3), 'shoot', case when a.deposit_status = 'paid' then coalesce((select max(y.paid_on) from public.invoices y where y.workspace_id = ws and y.client_id = cl and y.kind = 'deposit' and y.status = 'paid'), current_date) end),
      (month, 'in', 'balance', a.price - round(a.price / 2, 3), 'files', case when a.balance_status = 'paid' then coalesce((select max(y.paid_on) from public.invoices y where y.workspace_id = ws and y.client_id = cl and y.kind = 'balance' and y.status = 'paid'), current_date) end);
  end if;
  insert into g.brought (month_id, workspace_id, client_id, project_id) values (month, ws, cl, pr);
end
$$;

-- The press: bring, on the month it will be. Undo while nobody has touched it.
alter function g.press(uuid, text, uuid, text, jsonb) rename to press_offer;
create function g.press(p_id uuid, p_what text, p_on uuid, p_seen text default null, p_data jsonb default '{}') returns jsonb
language plpgsql security definer set search_path = '' as $$
declare me g.people := g.me(); e g.events; old g.events; b g.brands; d jsonb := coalesce(p_data, '{}'); was jsonb := '{}'; nw jsonb; nm text; c record;
begin
  if p_what = 'undo' then select * into old from g.events where id = p_on and what = 'bring'; end if;
  if p_what is distinct from 'bring' and old.id is null then return g.press_offer(p_id, p_what, p_on, p_seen, p_data); end if;

  if me.id is null then raise exception 'sign_in'; end if;
  if p_id is null or p_on is null or jsonb_typeof(d) <> 'object' then raise exception 'bad_call'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_id::text, 0));
  select * into e from g.events where id = p_id;
  if found then if e.person_id <> me.id then raise exception 'bad_call'; end if; return e.now; end if;

  if p_what = 'bring' then
    if not g.may_bring((d->>'workspace')::uuid) then raise exception 'not_you'; end if;
    nm := trim(coalesce(d->>'name', ''));
    if length(nm) not between 1 and 80 then raise exception 'needs_words'; end if;
    perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(d->>'client', 4));
    select k.* into c from public.clients k join public.projects p on p.workspace_id = k.workspace_id and p.client_id = k.id
      where p.workspace_id = (d->>'workspace')::uuid and p.client_id = d->>'client' and p.id = d->>'project' and k.removed_at is null;
    if c.id is null then raise exception 'not_found'; end if;
    if exists (select 1 from g.months m where m.id = p_on) then raise exception 'bad_call'; end if;
    if exists (select 1 from g.brought x join g.months m on m.id = x.month_id where x.workspace_id = c.workspace_id and x.project_id = d->>'project' and not m.gone) then raise exception 'month_exists'; end if;
    select * into b from g.brands x where lower(x.name) = lower(trim(c.brand)) and not x.gone limit 1;
    if b.id is null then insert into g.brands (name) values (trim(c.brand)) returning * into b; was := '{"new_brand": true}'; end if;
    if exists (select 1 from g.months m where m.brand_id = b.id and m.name = nm and not m.gone) then raise exception 'month_exists'; end if;
    insert into g.months (id, brand_id, name) values (p_on, b.id, nm);
    perform g.bring(me, p_on, d);
    nw := jsonb_build_object('month', p_on, 'reels', (select count(*) from g.reels r where r.month_id = p_on)); d := jsonb_build_object('name', nm);
    insert into g.events (id, person_id, brand_id, month_id, what, data, was, now) values (p_id, me.id, b.id, p_on, 'bring', d, was, nw);
  else
    if old.person_id <> me.id or old.undone or old.at < clock_timestamp() - interval '10 minutes' or exists (select 1 from g.events x where x.brand_id = old.brand_id and x.n > old.n)
      or exists (select 1 from g.lines y join g.reels r on r.id = y.reel_id where r.month_id = old.month_id and y.rev > 1) then raise exception 'nothing_to_undo'; end if;
    update g.months set gone = true where id = old.month_id;
    if old.was ? 'new_brand' then update g.brands set gone = true where id = old.brand_id; end if;
    update g.events set undone = true where id = old.id;
    nw := jsonb_build_object('undone', old.id);
    insert into g.events (id, person_id, brand_id, month_id, what, data, now) values (p_id, me.id, old.brand_id, old.month_id, 'undo', jsonb_build_object('of', old.id, 'what', 'bring'), nw);
  end if;
  return nw;
end
$$;

revoke all on function g.may_bring(uuid), g.old(), g.bring_line(uuid, text, text, text, uuid, jsonb), g.bring_beat(uuid, text, jsonb, text, uuid, jsonb), g.bring(g.people, uuid, jsonb),
  g.press(uuid, text, uuid, text, jsonb), g.press_offer(uuid, text, uuid, text, jsonb) from public, authenticated, anon;
grant execute on function g.press(uuid, text, uuid, text, jsonb) to authenticated;
create function public.next_old() returns jsonb language sql stable security definer set search_path = '' as $$ select g.old() $$;
revoke all on function public.next_old() from public, anon, authenticated;
grant execute on function public.next_old() to authenticated;
