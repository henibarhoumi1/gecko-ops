-- The new Gecko app: seeing a month exactly as one of its client's people sees it. Reading only.
-- `g.me()` is the one place that says who is asking. While somebody of Gecko looks, it answers with the person they look as, for that one
-- question and no longer. Nothing outside this file sets the mark, and only the doors that read can be opened behind it.
create or replace function g.me() returns g.people language sql stable security definer set search_path = '' as $$
  select p from g.people p where not p.gone and case when coalesce(current_setting('g.looking', true), '') = '' then p.user_id = auth.uid() else p.id = current_setting('g.looking', true)::uuid end
$$;

create function g.look_as(p_person uuid, p_door text, p_id uuid) returns jsonb language plpgsql security definer set search_path = '' as $$
declare me g.people := g.me(); x jsonb;
begin
  if me.id is null then raise exception 'sign_in'; end if;
  if me.side <> 'gecko' or coalesce(me.role, '') not in ('founder', 'producer') then raise exception 'not_you'; end if;
  if coalesce(p_door, '') not in ('next_home', 'next_month', 'next_form', 'next_paper') then raise exception 'bad_call'; end if;
  if not exists (select 1 from g.people p where p.id = p_person and p.side = 'client' and not p.gone) then raise exception 'not_found'; end if;
  perform pg_catalog.set_config('g.looking', p_person::text, true);
  if p_door = 'next_home' then x := g.home();
  elsif p_door = 'next_month' then x := g.month(p_id);
  elsif p_door = 'next_form' then x := g.read_form(p_id);
  else x := g.paper(p_id); end if;
  perform pg_catalog.set_config('g.looking', '', true);
  return x;
end
$$;
revoke all on function g.look_as(uuid, text, uuid) from public, authenticated, anon;

create function public.next_as(p_person uuid, p_door text, p_id uuid default null) returns jsonb language sql security definer set search_path = '' as $$ select g.look_as(p_person, p_door, p_id) $$;
revoke all on function public.next_as(uuid, text, uuid) from public, anon, authenticated;
grant execute on function public.next_as(uuid, text, uuid) to authenticated;
