-- The new Gecko app: what was set aside comes back, and what the studio sets for itself.
begin;
create extension if not exists pgtap with schema extensions;
select extensions.no_plan();

insert into auth.users (id, aud, role, email, encrypted_password, email_confirmed_at, raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
select ('00000000-0000-4000-8000-0000000000' || n)::uuid, 'authenticated', 'authenticated', n || '@next.test', '', now(), '{}', '{}', now(), now()
from unnest(array['a1', 'a2', 'a3', 'a4', 'a5', 'a6']) n;
insert into public.workspaces (id, name) values ('10000000-0000-4000-8000-0000000000a1', 'Next studio');
insert into public.workspace_members (workspace_id, member_id, user_id, email, display_name, role) values
  ('10000000-0000-4000-8000-0000000000a1', 'founder', '00000000-0000-4000-8000-0000000000a1', 'a1@next.test', 'Founder', 'founder'),
  ('10000000-0000-4000-8000-0000000000a1', 'sales', '00000000-0000-4000-8000-0000000000a2', 'a2@next.test', 'Sales', 'sales');

create function pg_temp.as_(n text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', case when n is null then '' else '00000000-0000-4000-8000-0000000000' || n end, true),
         set_config('request.jwt.claims', case when n is null then '' else format('{"sub":"00000000-0000-4000-8000-0000000000%s","role":"authenticated"}', n) end, true);
$$;
create function pg_temp.id(n int) returns uuid language sql immutable as $$ select ('30000000-0000-4000-8000-' || lpad(n::text, 12, '0'))::uuid $$;
create function pg_temp.hash(t text) returns text language sql immutable as $$ select encode(sha256(convert_to(t, 'UTF8')), 'hex') $$;

insert into g.people (id, user_id, name, side, role) values
  (pg_temp.id(1), '00000000-0000-4000-8000-0000000000a1', 'Founder', 'gecko', 'founder'), (pg_temp.id(2), '00000000-0000-4000-8000-0000000000a2', 'Producer', 'gecko', 'producer');

insert into g.people (id, user_id, name, side, role) values (pg_temp.id(3), '00000000-0000-4000-8000-0000000000a3', 'Editor', 'gecko', 'editor'), (pg_temp.id(4), '00000000-0000-4000-8000-0000000000a4', 'Client', 'client', null);
insert into g.brands (id, name, gone) values (pg_temp.id(10), 'Maison Try', true);
insert into g.seats (person_id, brand_id) values (pg_temp.id(4), pg_temp.id(10));
insert into g.months (id, brand_id, name, gone) values (pg_temp.id(11), pg_temp.id(10), '2027-01', true), (pg_temp.id(12), pg_temp.id(10), '2027-02', false);
insert into g.reels (id, month_id, brand_id, gone) values (pg_temp.id(13), pg_temp.id(12), pg_temp.id(10), true), (pg_temp.id(14), pg_temp.id(12), pg_temp.id(10), true);
insert into g.lines (id, reel_id, kind, text, pos, by_id) values (pg_temp.id(15), pg_temp.id(13), 'title', 'The jar', 'm', pg_temp.id(1));
insert into g.things (id, kind, data, by_id, gone) values (pg_temp.id(16), 'person', '{"name": "Lina"}', pg_temp.id(1), true), (pg_temp.id(17), 'person', '{"name": "Here"}', pg_temp.id(1), false);
insert into g.leads (id, name, gone) values (pg_temp.id(18), 'A bakery', true);
insert into g.days (id, title, day, by_id, gone) values (pg_temp.id(19), 'One morning', '2027-01-10', pg_temp.id(1), true);
insert into g.dates (id, title, day, by_id, gone) values (pg_temp.id(20), 'Call', '2027-01-10', pg_temp.id(1), true);
insert into g.papers (id, brand_id, kind, title, by_id, gone, who) values (pg_temp.id(21), pg_temp.id(10), 'strategy', 'Old plan', pg_temp.id(1), true, 'gecko'), (pg_temp.id(22), pg_temp.id(10), 'strategy', 'New plan', pg_temp.id(1), false, 'gecko'), (pg_temp.id(23), null, 'text', 'My own', pg_temp.id(1), true, 'me');
create function pg_temp.names() returns text language sql as $$ select string_agg((x->>'kind') || ' ' || (x->>'name'), ', ' order by x->>'kind', x->>'name') from jsonb_array_elements(public.next_aside()) x $$;
create function pg_temp.back(n int, i int, k text) returns jsonb language sql as $$ select public.next_press(pg_temp.id(n), 'aside_back', pg_temp.id(i), null, jsonb_build_object('kind', k)) $$;
grant execute on all functions in schema pg_temp to authenticated;

set local role authenticated;
select pg_temp.as_('a3');
select extensions.throws_ok($$select public.next_aside()$$, 'P0001', 'not_you', 'an editor doesn''t see what was set aside');
select extensions.throws_ok($$select pg_temp.back(100, 16, 'person')$$, 'P0001', 'not_you', 'nor brings it back');
select pg_temp.as_('a4');
select extensions.throws_ok($$select public.next_aside()$$, 'P0001', 'not_you', 'nor does a client');
select extensions.is(public.next_home()->'settings', null, 'a client hears nothing of our settings');
select pg_temp.as_('a2');
select extensions.is(pg_temp.names(), 'date Call, day One morning, lead A bakery, month 2027-01, paper Old plan, person Lina, reel The jar', 'the producer sees it all, but not what is the founder''s own');
select extensions.throws_ok($$select pg_temp.back(101, 23, 'paper')$$, 'P0001', 'not_found', 'nor can they bring that back');
select extensions.throws_ok($$select pg_temp.back(102, 17, 'person')$$, 'P0001', 'not_found', 'what is here is here');
select extensions.throws_ok($$select pg_temp.back(103, 16, 'person''; x')$$, 'P0001', 'bad_call', 'a kind is a kind');
select extensions.throws_ok($$select pg_temp.back(104, 14, 'reel')$$, 'P0001', 'not_found', 'a reel without a name was never one');
select extensions.throws_ok($$select pg_temp.back(105, 21, 'paper')$$, 'P0001', 'exists', 'a brand has one strategy');
select extensions.lives_ok($$select pg_temp.back(106, 16, 'person'), pg_temp.back(107, 13, 'reel'), pg_temp.back(108, 18, 'lead'), pg_temp.back(109, 19, 'day'), pg_temp.back(110, 20, 'date')$$, 'the rest comes back');
select extensions.lives_ok($$select pg_temp.back(106, 16, 'person')$$, 'twice is once');
select extensions.lives_ok($$select pg_temp.back(111, 11, 'month')$$, 'a month comes back');
select extensions.is((select count(*)::int from jsonb_array_elements(public.next_home()->'months') m), 2, 'with its brand');
select extensions.is(pg_temp.names(), 'paper Old plan', 'what is left');
select extensions.lives_ok($$select public.next_press(pg_temp.id(112), 'undo', pg_temp.id(106))$$, 'and a press goes back');
select extensions.is(pg_temp.names(), 'paper Old plan, person Lina', 'set aside again');
select extensions.throws_ok($$select public.next_press(pg_temp.id(113), 'undo', pg_temp.id(106))$$, 'P0001', 'nothing_to_undo', 'once');

select extensions.is(public.next_home()->'settings', '{"patience": 2, "edit_days": 3}'::jsonb, 'an answer before anybody set one');
select extensions.throws_ok($$select public.next_press(pg_temp.id(120), 'settings', pg_temp.id(120), null, '{"patience": 5}')$$, 'P0001', 'not_you', 'the founder sets them');
select pg_temp.as_('a1');
select extensions.lives_ok($$select public.next_press(pg_temp.id(121), 'settings', pg_temp.id(121), null, '{"patience": 5}')$$, 'one of them');
select extensions.is(public.next_home()->'settings', '{"patience": 5, "edit_days": 3}'::jsonb, 'the other stays');
select extensions.throws_ok($$select public.next_press(pg_temp.id(122), 'settings', pg_temp.id(122), null, '{"patience": 90}')$$, 'P0001', 'bad_call', 'days, not months');
select extensions.throws_ok($$select public.next_press(pg_temp.id(123), 'settings', pg_temp.id(123), null, '{"file_room": 9}')$$, 'P0001', 'bad_call', 'and nothing else');
select extensions.lives_ok($$select public.next_press(pg_temp.id(124), 'undo', pg_temp.id(121))$$, 'back');
select extensions.is(public.next_home()->'settings', '{"patience": 2, "edit_days": 3}'::jsonb, 'as it was');

select * from extensions.finish();
rollback;
