-- The new Gecko app, the questions for a brand whose month is already open. A brand that said yes on WhatsApp never pressed yes on
-- a proposal, so the questions of 202612260011 could not reach it. Here Gecko asks them inside the month, and the client answers there.
--
-- 1. Nothing is asked by itself: the founder or the producer asks, month by month, and may take the asking back.
-- 2. Every answer is optional and is kept as it is typed. "Sent" is one press, and tells Gecko once. They may still change an answer after.
-- 3. Whoever sees the brand on the client's side reads the answers, whoever decides writes them. An editor sees neither.

create table g.forms (
  month_id uuid primary key references g.months(id), kind text not null default 'brand' check (kind in ('brand', 'kitchen')),
  data jsonb not null default '{}' check (jsonb_typeof(data) = 'object'),
  by_id uuid not null references g.people(id), at timestamptz not null default clock_timestamp(),
  changed_at timestamptz, sent_at timestamptz, gone boolean not null default false
);
alter table g.forms enable row level security;
revoke all on table g.forms from public, authenticated, anon;

create function g.form_row(f g.forms) returns jsonb language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('month', f.month_id, 'kind', f.kind, 'form', f.data, 'form_at', f.changed_at, 'form_done', f.sent_at)
$$;
-- May this person see the questions of that month? An editor cuts, and has no part in them.
create function g.form_of(p_month uuid) returns g.forms language sql stable security definer set search_path = '' as $$
  select f from g.forms f join g.months m on m.id = f.month_id join g.brands b on b.id = m.brand_id, g.me() me
    where f.month_id = p_month and not f.gone and not m.gone and not b.gone and not me.gone and g.sees(me, m.brand_id) and (me.side = 'client' or me.role in ('founder', 'producer'))
$$;

create function g.ask_form(p_month uuid, p_kind text) returns void language plpgsql security definer set search_path = '' as $$
declare me g.people := g.me(); br uuid;
begin
  if me.id is null or me.gone then raise exception 'sign_in'; end if;
  if coalesce(me.role, '') not in ('founder', 'producer') then raise exception 'not_you'; end if;
  if p_kind is not null and p_kind not in ('brand', 'kitchen') then raise exception 'bad_call'; end if;
  select m.brand_id into br from g.months m join g.brands b on b.id = m.brand_id where m.id = p_month and not m.gone and not b.gone;
  if br is null then raise exception 'not_found'; end if;
  if p_kind is null then
    update g.forms set gone = true where month_id = p_month and data = '{}';
    if not found then raise exception 'not_now'; end if;  -- answered already: their words stay
  else
    insert into g.forms as f (month_id, kind, by_id) values (p_month, p_kind, me.id) on conflict (month_id) do update set gone = false, kind = case when f.data = '{}' then excluded.kind else f.kind end;
  end if;
  perform g.ping(br, array['gecko', 'client']);
end
$$;

create function g.read_form(p_month uuid) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare f g.forms := g.form_of(p_month);
begin
  if f.month_id is null then raise exception 'not_found'; end if;
  return g.form_row(f);
end
$$;

create function g.save_form(p_month uuid, p_data jsonb, p_done boolean) returns void language plpgsql security definer set search_path = '' as $$
declare me g.people := g.me(); f g.forms := g.form_of(p_month); br uuid; first boolean;
begin
  if me.id is null then raise exception 'sign_in'; end if;
  if not coalesce(g.fair_form(p_data), false) then raise exception 'bad_call'; end if;
  if f.month_id is null then raise exception 'not_found'; end if;
  select brand_id into br from g.months where id = p_month;
  if me.side <> 'client' or not g.decides(me, br) then raise exception 'not_you'; end if;  -- their words are theirs: Gecko reads them
  select * into f from g.forms where month_id = p_month for update;
  first := coalesce(p_done, false) and f.sent_at is null;
  if not first and f.data = p_data then return; end if;
  update g.forms set data = p_data, changed_at = case when data = p_data then changed_at else clock_timestamp() end, sent_at = case when first then clock_timestamp() else sent_at end where month_id = p_month;
  if first then insert into g.events (id, person_id, brand_id, month_id, what, data) values (gen_random_uuid(), me.id, br, p_month, 'brand_form', '{}'); end if;
end
$$;

-- The first screen says which months have questions, and how far they are.
alter function g.home() rename to home_day;
create function g.home() returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare x jsonb := g.home_day(); me g.people := g.me();
begin
  if me.id is null or me.gone or (me.side = 'gecko' and coalesce(me.role, '') not in ('founder', 'producer')) then return x; end if;
  return x || jsonb_build_object('forms', (select coalesce(jsonb_agg(g.form_row(f) order by f.at desc), '[]') from g.forms f where (g.form_of(f.month_id)).month_id is not null));
end
$$;

revoke all on function g.form_row(g.forms), g.form_of(uuid), g.ask_form(uuid, text), g.read_form(uuid), g.save_form(uuid, jsonb, boolean), g.home(), g.home_day() from public, authenticated, anon;
grant execute on function g.home() to authenticated;

create function public.next_form(p_month uuid) returns jsonb language sql stable security definer set search_path = '' as $$ select g.read_form(p_month) $$;
create function public.next_form_ask(p_month uuid, p_kind text default null) returns void language sql security definer set search_path = '' as $$ select g.ask_form(p_month, p_kind) $$;
create function public.next_form_save(p_month uuid, p_data jsonb, p_done boolean default false) returns void language sql security definer set search_path = '' as $$ select g.save_form(p_month, p_data, p_done) $$;
revoke all on function public.next_form(uuid), public.next_form_ask(uuid, text), public.next_form_save(uuid, jsonb, boolean) from public, anon, authenticated;
grant execute on function public.next_form(uuid), public.next_form_ask(uuid, text), public.next_form_save(uuid, jsonb, boolean) to authenticated;
