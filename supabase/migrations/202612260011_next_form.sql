-- The new Gecko app, a proposal that goes on after the yes: the questions about their brand, on the same page.
--
-- 1. Only the device that said yes reads and writes the answers. The code alone, which may have been passed around, shows none of it.
-- 2. Every answer is optional and is kept as it is typed. "Sent" is one press, and tells Gecko once. They may still change an answer after.
-- 3. The founder and the producer read the answers with the proposal, before and after the month opens.

alter table g.offers add column form jsonb not null default '{}' check (jsonb_typeof(form) = 'object'),
  add column form_at timestamptz,       -- the last time an answer changed
  add column form_done timestamptz;     -- when they sent it

-- An answer is a text, or a few picked words.
create function g.fair_form(d jsonb) returns boolean language sql immutable security definer set search_path = '' as $$
  select jsonb_typeof(d) is not distinct from 'object' and length(d::text) <= 60000 and (select count(*) from jsonb_object_keys(d)) <= 60 and not exists (
    select 1 from jsonb_each(case when jsonb_typeof(d) = 'object' then d else '{}' end) x where x.key !~ '^[a-z_]{1,30}$'
      or not case jsonb_typeof(x.value) when 'string' then length(x.value #>> '{}') <= 6000
        when 'array' then jsonb_array_length(x.value) <= 20 and not exists (select 1 from jsonb_array_elements(x.value) y where jsonb_typeof(y) <> 'string' or length(y #>> '{}') > 60) else false end)
$$;

create or replace function g.offers_for(me g.people) returns jsonb language sql stable security definer set search_path = '' as $$
  select case when me.role in ('founder', 'producer') then (select coalesce(jsonb_agg(jsonb_build_object('id', o.id, 'brand', o.brand_id, 'name', b.name, 'code', o.code, 'title', o.title, 'lang', o.lang,
      'price', o.price, 'deposit', o.deposit, 'pay', o.pay, 'at', o.at, 'seen', o.seen, 'seen_at', o.seen_at, 'yes_at', o.yes_at, 'contact', o.contact, 'paid_at', o.paid_at, 'month', o.month_id, 'closed', o.closed,
      'form', o.form, 'form_at', o.form_at, 'form_done', o.form_done) order by o.at desc), '[]')
    from g.offers o join g.brands b on b.id = o.brand_id where not o.gone and not b.gone) end
$$;

create or replace function g.offer(p_code text, p_hash text) returns jsonb language plpgsql security definer set search_path = '' as $$
declare o g.offers; b g.brands; me g.people := g.me(); mine boolean;
begin
  select * into o from g.offers where code = p_code and not gone;
  select * into b from g.brands where id = o.brand_id;
  if o.id is null or b.gone then raise exception 'not_found'; end if;
  if o.closed and o.yes_at is null then return jsonb_build_object('closed', true, 'name', b.name, 'lang', o.lang); end if;
  mine := o.yes_hash is not null and o.yes_hash is not distinct from p_hash;
  return jsonb_build_object('name', b.name, 'title', o.title, 'lang', o.lang, 'file', o.file, 'pages', o.pages, 'price', o.price, 'deposit', o.deposit,
    'yes', o.yes_at is not null, 'mine', mine, 'who', case when mine then o.contact->>'name' end, 'pay', case when mine then o.pay end, 'paid', o.paid_at is not null, 'gecko', me.side is not distinct from 'gecko',
    'form', case when mine then o.form end, 'form_done', case when mine then o.form_done is not null end);
end
$$;

create function g.offer_form(p_code text, p_hash text, p_data jsonb, p_done boolean) returns void language plpgsql security definer set search_path = '' as $$
declare o g.offers; first boolean;
begin
  if not coalesce(g.fair_form(p_data), false) then raise exception 'bad_call'; end if;
  select * into o from g.offers where code = p_code and not gone for update;
  -- A wrong key hears the same as a wrong address.
  if o.id is null or o.yes_hash is null or o.yes_hash is distinct from p_hash or exists (select 1 from g.brands b where b.id = o.brand_id and b.gone) then raise exception 'not_found'; end if;
  first := coalesce(p_done, false) and o.form_done is null;
  if not first and o.form = p_data then return; end if;
  update g.offers set form = p_data, form_at = case when o.form = p_data then form_at else clock_timestamp() end, form_done = case when first then clock_timestamp() else form_done end where id = o.id;
  if first then insert into g.events (id, person_id, brand_id, what, data) values (gen_random_uuid(), o.yes_person, o.brand_id, 'offer_form', jsonb_build_object('offer', o.id, 'name', o.title)); end if;
end
$$;

revoke all on function g.fair_form(jsonb), g.offers_for(g.people), g.offer(text, text), g.offer_form(text, text, jsonb, boolean) from public, authenticated, anon;
create function public.lead_form(p_code text, p_hash text, p_data jsonb, p_done boolean default false) returns void language sql security definer set search_path = '' as $$ select g.offer_form(p_code, p_hash, p_data, p_done) $$;
revoke all on function public.lead_form(text, text, jsonb, boolean) from public;
grant execute on function public.lead_form(text, text, jsonb, boolean) to anon, authenticated;
