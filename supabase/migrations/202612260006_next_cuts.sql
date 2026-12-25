-- The new Gecko app, the video: its versions, the notes on its seconds, the yes, the clean files at the end, and the payment that opens them.
--
-- The rules were there from the first day (part 1: send, answer, yes on step edit; deliver on step ready). Here is what a
-- screen needs around them: where a preview is kept, who may watch it, and what each side reads of it.
-- A version of a video is {"file": "<shelf>/<path>", "seconds": 38.2, "changed": "..."}. The clean files are {"link": "https://..."}.

-- A video that was given can be watched by whoever sees its brand. One that wasn't, only by Gecko.
create function g.may_watch(p_file text) returns boolean language plpgsql stable security definer set search_path = '' as $$
declare me g.people := g.me();
begin
  if me.id is null or me.gone then return false; end if;
  return exists (select 1 from g.versions v join g.reels r on r.id = v.reel_id
    where v.what = 'cut' and v.content->>'file' = p_file and not r.gone and g.sees(me, r.brand_id) and (me.side = 'gecko' or v.given));
end
$$;
create index on g.versions ((content->>'file')) where what = 'cut';

-- What a reel's page shows of its video, for this person.
create function g.cut_for(me g.people, r g.reels) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare c g.versions; f g.versions; final jsonb;
begin
  select * into c from g.versions v where v.reel_id = r.id and v.what = 'cut' and (me.side = 'gecko' or v.given) order by v.v desc limit 1;
  if r.step in ('ready', 'live') then
    select * into f from g.versions v where v.reel_id = r.id and v.what = 'final' and v.given order by v.v desc limit 1;
    if f.v is not null then
      -- Before the balance, a client knows the files are there, and not where.
      final := case when me.side = 'gecko' or g.gate_open(r.month_id, 'files') then f.content else '{"locked": true}'::jsonb end;
    end if;
  end if;
  return jsonb_build_object('cut', case when c.v is not null then jsonb_build_object('v', c.v, 'at', c.at, 'given', c.given, 'file', c.content->>'file', 'seconds', c.content->'seconds', 'changed', coalesce(c.content->>'changed', '')) end,
    'final', final,
    'notes', (select coalesce(jsonb_agg(jsonb_build_object('id', i.id, 'v', i.v, 'spot', i.spot, 'text', i.text, 'state', i.state, 'who', p.name, 'mine', p.id = me.id, 'at', i.at) order by i.v desc, i.spot nulls first, i.at, i.id), '[]')
      from g.items i join g.people p on p.id = i.by_id where i.reel_id = r.id and i.what = 'cut' and i.state <> 'withdrawn'));
end
$$;

-- The month's payments, for whoever may see money: the founder, the producer, and a client whose chair says so.
create function g.money_for(me g.people, p_month uuid) returns jsonb language sql stable security definer set search_path = '' as $$
  select case when me.role in ('founder', 'producer') or exists (select 1 from g.seats s join g.months m on m.brand_id = s.brand_id where m.id = p_month and s.person_id = me.id and s.money and me.side = 'client') then
    (select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'label', x.label, 'amount', x.amount, 'paid_on', x.paid_on, 'opens', x.opens) order by x.opens desc nulls last, x.label), '[]') from g.money x where x.month_id = p_month and x.dir = 'in') end
$$;

alter function g.month(uuid) rename to month_shoot;
create function g.month(p_month uuid) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare x jsonb := g.month_shoot(p_month); me g.people := g.me();  -- the first one asks who is there, and refuses
begin
  return x || jsonb_build_object('money', g.money_for(me, p_month), 'reels', (select coalesce(jsonb_agg(e || g.cut_for(me, r) order by o), '[]') from jsonb_array_elements(x->'reels') with ordinality y(e, o) join g.reels r on r.id = (e->>'id')::uuid));
end
$$;

revoke all on function g.may_watch(text), g.cut_for(g.people, g.reels), g.money_for(g.people, uuid), g.month(uuid), g.month_shoot(uuid) from public, authenticated, anon;
grant execute on function g.month(uuid) to authenticated;

create function public.next_may_watch(p_file text) returns boolean language sql stable security definer set search_path = '' as $$ select g.may_watch(p_file) $$;
revoke all on function public.next_may_watch(text) from public, anon, authenticated;
grant execute on function public.next_may_watch(text) to authenticated;

-- The previews. Nothing on this shelf has an address: each time somebody watches, they get one that stops after an hour.
do $do$
begin
  if exists (select 1 from information_schema.tables where table_schema = 'storage' and table_name = 'buckets') then
    insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
      values ('cuts', 'cuts', false, 52428800, array['video/mp4', 'video/quicktime', 'video/webm']) on conflict (id) do nothing;
    execute $p$create policy cuts_insert on storage.objects for insert to authenticated with check (bucket_id = 'cuts' and public.next_may_file())$p$;
    -- 'previews' is the live app's shelf: a video that was brought over stays where it is, and is watched from here too.
    execute $p$create policy cuts_read on storage.objects for select to authenticated using (bucket_id in ('cuts', 'previews') and public.next_may_watch(bucket_id || '/' || name))$p$;
  end if;
end
$do$;
