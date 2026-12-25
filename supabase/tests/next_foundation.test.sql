-- The new Gecko app (schema g): the way in, the doors, who hears what. The reel's own rules have their test in next/test_rules.py.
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

-- ---------- a browser's reach ----------
select extensions.is((select count(*)::int from pg_class c where c.relnamespace = 'g'::regnamespace and c.relkind = 'r' and (has_table_privilege('authenticated', c.oid, 'select, insert, update, delete') or has_table_privilege('anon', c.oid, 'select, insert, update, delete'))), 0, 'no table of g can be reached from a browser');
select extensions.is((select count(*)::int from pg_proc p join pg_namespace n on n.oid = p.pronamespace where (n.nspname = 'g' or p.proname like 'next\_%') and has_function_privilege('anon', p.oid, 'execute')), 0, 'somebody signed out can call nothing');
select extensions.is((select string_agg(p.proname, ' ' order by p.proname) from pg_proc p where p.pronamespace = 'g'::regnamespace and has_function_privilege('authenticated', p.oid, 'execute')),
  'begin hears home looked month past press problem problems_seen read_page read_version type', 'a signed-in person can call these doors and no other');
select extensions.is((select count(*)::int from pg_proc p join pg_namespace n on n.oid = p.pronamespace where n.nspname = 'g' and p.prosecdef and not coalesce('search_path=""' = any (p.proconfig), false)), 0, 'every function that runs as the owner has an empty search path');

set local role authenticated;
-- ---------- the founder's first time ----------
select pg_temp.as_('a2');
select extensions.is(public.next_home()->>'may_begin', 'false', 'only the founder may begin');
select extensions.throws_ok($$select public.next_begin('Sales')$$, 'P0001', 'not_you', 'and nobody else can press it');
select extensions.throws_ok($$select public.next_press(pg_temp.id(1), 'month', pg_temp.id(10), null, jsonb_build_object('brand', pg_temp.id(20), 'brand_name', 'X', 'name', '2027-01'))$$, 'P0001', 'sign_in', 'somebody who is nobody here can press nothing');
select pg_temp.as_('a1');
select extensions.is(public.next_home()->>'may_begin', 'true', 'the founder of the live app may begin');
select extensions.throws_ok($$select public.next_begin('  ')$$, 'P0001', 'needs_words', 'with a name');
select extensions.lives_ok($$select public.next_begin('Founder')$$, 'begins');
select extensions.lives_ok($$select public.next_begin('Founder')$$, 'pressed twice: nothing more');
select extensions.is(public.next_home()->'me'->>'role', 'founder', 'and is the founder');

-- ---------- a month ----------
select extensions.throws_ok($$select public.next_press(pg_temp.id(1), 'month', pg_temp.id(10), null, jsonb_build_object('brand', pg_temp.id(20), 'name', '2027-01'))$$, 'P0001', 'needs_words', 'a new brand needs a name');
select extensions.is(public.next_press(pg_temp.id(1), 'month', pg_temp.id(10), null, jsonb_build_object('brand', pg_temp.id(20), 'brand_name', ' Maison Test ', 'name', '2027-01'))->>'month', pg_temp.id(10)::text, 'a month opens with its brand');
select extensions.is(public.next_press(pg_temp.id(1), 'month', pg_temp.id(10), null, jsonb_build_object('brand', pg_temp.id(20), 'brand_name', 'Maison Test', 'name', '2027-01'))->>'month', pg_temp.id(10)::text, 'the same press twice gets the same answer');
select extensions.is(jsonb_array_length(public.next_home()->'months'), 1, 'and opens one month');
select extensions.throws_ok($$select public.next_press(pg_temp.id(2), 'month', pg_temp.id(11), null, jsonb_build_object('brand', pg_temp.id(20), 'name', '2027-01'))$$, 'P0001', 'month_exists', 'not the same month of the same brand twice');
select extensions.is(public.next_month(pg_temp.id(10))->'reels', '[]', 'the month is empty');
select extensions.is(public.next_month(pg_temp.id(10))->'brand'->>'name', 'Maison Test', 'with the brand''s name, trimmed');

-- ---------- a link ----------
select extensions.throws_ok($$select public.next_press(pg_temp.id(3), 'invite', pg_temp.id(20), null, jsonb_build_object('person', pg_temp.id(30), 'name', '', 'invite', pg_temp.id(40), 'hash', pg_temp.hash('one')))$$, 'P0001', 'needs_words', 'a person has a name');
select extensions.throws_ok($$select public.next_press(pg_temp.id(3), 'invite', pg_temp.id(20), null, jsonb_build_object('person', pg_temp.id(30), 'name', 'Yasmine', 'invite', pg_temp.id(40), 'hash', 'one'))$$, 'P0001', 'bad_call', 'the secret itself is refused: only its fingerprint');
select extensions.lives_ok($$select public.next_press(pg_temp.id(3), 'invite', pg_temp.id(20), null, jsonb_build_object('person', pg_temp.id(30), 'name', 'Yasmine', 'invite', pg_temp.id(40), 'hash', pg_temp.hash('one')))$$, 'an invite');
select extensions.is(public.next_month(pg_temp.id(10))->'people'->0->>'in', 'false', 'she isn''t in yet');
select extensions.throws_ok($$select public.next_open_link(pg_temp.hash('one'), pg_temp.hash('phone'))$$, '42501', null, 'a browser can''t open a link by itself: only the worker');
reset role;
select extensions.is((select count(*)::int from g.events where data::text like '%' || pg_temp.hash('one') || '%'), 0, 'the log never holds the fingerprint');
set local role service_role;
select extensions.throws_ok($$select public.next_open_link(pg_temp.hash('two'), pg_temp.hash('phone'))$$, 'P0001', 'link_unknown', 'a wrong link opens nothing');
select extensions.is(public.next_open_link(pg_temp.hash('one'), pg_temp.hash('phone'))->>'name', 'Yasmine', 'the right one opens');
select extensions.is(public.next_open_link(pg_temp.hash('one'), pg_temp.hash('phone'))->>'name', 'Yasmine', 'the same phone may ask again if the answer got lost');
select extensions.throws_ok($$select public.next_open_link(pg_temp.hash('one'), pg_temp.hash('other phone'))$$, 'P0001', 'link_used', 'another phone can''t use it again');
select extensions.throws_ok($$select public.next_opened(pg_temp.hash('one'), pg_temp.hash('other phone'), '00000000-0000-4000-8000-0000000000a4')$$, 'P0001', 'link_unknown', 'nor take the seat');
select extensions.lives_ok($$select public.next_opened(pg_temp.hash('one'), pg_temp.hash('phone'), '00000000-0000-4000-8000-0000000000a3')$$, 'she has a login');
select extensions.lives_ok($$select public.next_opened(pg_temp.hash('one'), pg_temp.hash('phone'), '00000000-0000-4000-8000-0000000000a3')$$, 'said twice: nothing more');
select extensions.throws_ok($$select public.next_opened(pg_temp.hash('one'), pg_temp.hash('phone'), '00000000-0000-4000-8000-0000000000a4')$$, 'P0001', 'bad_call', 'and it can''t be swapped for another login');
set local role authenticated;

-- ---------- the client ----------
select pg_temp.as_('a3');
select extensions.is(public.next_home()->'me'->>'side', 'client', 'she is a client');
select extensions.is(jsonb_array_length(public.next_home()->'months'), 1, 'and sees her month');
select extensions.is(public.next_month(pg_temp.id(10))->'people', 'null', 'but not who else has a link');
select extensions.is(public.next_month(pg_temp.id(10))->'log', 'null', 'nor Gecko''s log');
select extensions.throws_ok($$select public.next_press(pg_temp.id(5), 'month', pg_temp.id(12), null, jsonb_build_object('brand', pg_temp.id(20), 'name', '2027-02'))$$, 'P0001', 'not_you', 'she can''t open a month');
select extensions.throws_ok($$select public.next_press(pg_temp.id(5), 'invite', pg_temp.id(20), null, jsonb_build_object('person', pg_temp.id(31), 'name', 'A friend', 'invite', pg_temp.id(41), 'hash', pg_temp.hash('three')))$$, 'P0001', 'not_you', 'nor invite');
select extensions.throws_ok($$select public.next_press(pg_temp.id(5), 'link', pg_temp.id(30), null, jsonb_build_object('invite', pg_temp.id(41), 'hash', pg_temp.hash('three')))$$, 'P0001', 'not_you', 'nor make herself a link');
select extensions.throws_ok($$select public.next_problems()$$, 'P0001', 'not_you', 'nor read what broke');
select extensions.ok(g.hears('g:' || pg_temp.id(20) || ':client'), 'she hears her side of her brand');
select extensions.ok(not g.hears('g:' || pg_temp.id(20) || ':gecko'), 'never Gecko''s side');
select extensions.ok(not g.hears('g:' || pg_temp.id(21) || ':client'), 'never another brand');
select extensions.ok(not g.hears(x), 'a strange topic: ' || coalesce(x, 'null')) from unnest(array['', 'g', 'g::client', 'g:x:client', 'x:' || pg_temp.id(20) || ':client', 'g:' || pg_temp.id(20) || ':client:gecko', null]) x;

-- A reel in the month: she sees that there is one, and nothing about it until it is given.
select pg_temp.as_('a1');
select extensions.lives_ok($$select public.next_type(pg_temp.id(6), jsonb_build_array(jsonb_build_object('reel', pg_temp.id(50), 'month', pg_temp.id(10)), jsonb_build_object('line', pg_temp.id(51), 'reel', pg_temp.id(50), 'kind', 'title', 'text', 'A working name', 'pos', 'a'), jsonb_build_object('line', pg_temp.id(52), 'reel', pg_temp.id(50), 'kind', 'idea', 'text', 'The idea', 'pos', 'b')))$$, 'Gecko writes a reel');
select extensions.is(public.next_month(pg_temp.id(10))->'reels'->0->>'title', 'A working name', 'Gecko sees its name');
create temp table heard as select (public.next_month(pg_temp.id(10))->>'n')::int gecko, 0 client;
grant all on heard to authenticated;
select pg_temp.as_('a3');
update heard set client = (public.next_month(pg_temp.id(10))->>'n')::int;
select extensions.is(public.next_month(pg_temp.id(10))->'reels', '[]', 'she doesn''t see it');
select extensions.is(public.next_month(pg_temp.id(10))->>'more', '1', 'only that there is one more');
select extensions.is(jsonb_array_length(public.next_home()->'months'->0->'reels'), 0, 'on her first screen too');
select pg_temp.as_('a1');
select public.next_type(pg_temp.id(7), jsonb_build_array(jsonb_build_object('line', pg_temp.id(52), 'reel', pg_temp.id(50), 'text', 'The idea, better', 'base', 1)));
select extensions.ok((public.next_month(pg_temp.id(10))->>'n')::int > (select gecko from heard), 'typing tells Gecko''s other screens');
select pg_temp.as_('a3');
select extensions.is((public.next_month(pg_temp.id(10))->>'n')::int, (select client from heard), 'and never hers');

-- ---------- a new link, and undo ----------
select pg_temp.as_('a1');
select extensions.throws_ok($$select public.next_press(pg_temp.id(60), 'undo', pg_temp.id(3))$$, 'P0001', 'nothing_to_undo', 'an invite that was opened can''t be taken back');
select extensions.throws_ok($$select public.next_press(pg_temp.id(60), 'undo', pg_temp.id(1))$$, 'P0001', 'nothing_to_undo', 'nor a month with something in it');
select extensions.lives_ok($$select public.next_press(pg_temp.id(61), 'invite', pg_temp.id(20), null, jsonb_build_object('person', pg_temp.id(32), 'name', 'Karim', 'invite', pg_temp.id(42), 'hash', pg_temp.hash('four'), 'decides', false, 'money', false))$$, 'somebody who only reads');
select extensions.is((select x->>'decides' from jsonb_array_elements(public.next_month(pg_temp.id(10))->'people') x where x->>'name' = 'Karim'), 'false', 'is written down as that');
select extensions.lives_ok($$select public.next_press(pg_temp.id(62), 'link', pg_temp.id(32), null, jsonb_build_object('invite', pg_temp.id(43), 'hash', pg_temp.hash('five')))$$, 'a new link');
reset role; set local role service_role;
select extensions.throws_ok($$select public.next_open_link(pg_temp.hash('four'), pg_temp.hash('phone 2'))$$, 'P0001', 'link_replaced', 'closes the one before');
reset role; set local role authenticated;
select extensions.lives_ok($$select public.next_press(pg_temp.id(63), 'undo', pg_temp.id(62))$$, 'taking the new link back');
select extensions.throws_ok($$select public.next_press(pg_temp.id(64), 'undo', pg_temp.id(62))$$, 'P0001', 'nothing_to_undo', 'once');
reset role; set local role service_role;
select extensions.throws_ok($$select public.next_open_link(pg_temp.hash('five'), pg_temp.hash('phone 2'))$$, 'P0001', 'link_replaced', 'closes it');
select extensions.is(public.next_open_link(pg_temp.hash('four'), pg_temp.hash('phone 2'))->>'name', 'Karim', 'and opens the one before again');
reset role;
update g.invites set opened_at = null, opener = null, until = now() - interval '1 minute' where id = pg_temp.id(42);
set local role service_role;
select extensions.throws_ok($$select public.next_open_link(pg_temp.hash('four'), pg_temp.hash('phone 2'))$$, 'P0001', 'link_old', 'after 14 days a link is closed');
reset role; set local role authenticated;
select extensions.lives_ok($$select public.next_press(pg_temp.id(65), 'undo', pg_temp.id(61))$$, 'an invite nobody opened can be taken back');
select extensions.is(jsonb_array_length(public.next_month(pg_temp.id(10))->'people'), 1, 'and the person is gone from the list');
select extensions.lives_ok($$select public.next_press(pg_temp.id(66), 'month', pg_temp.id(13), null, jsonb_build_object('brand', pg_temp.id(22), 'brand_name', 'By mistake', 'name', '2027-02'))$$, 'a month by mistake');
select extensions.lives_ok($$select public.next_press(pg_temp.id(67), 'undo', pg_temp.id(66))$$, 'is taken back');
select extensions.is(jsonb_array_length(public.next_home()->'brands'), 1, 'with its brand');
select extensions.throws_ok($$select public.next_month(pg_temp.id(13))$$, 'P0001', 'not_found', 'and can''t be opened any more');

-- ---------- what broke ----------
select extensions.lives_ok($$select public.next_problem(pg_temp.id(70), '{"page": "/next/", "what": "Error: x", "presses": [{"what": "month"}]}')$$, 'a page can say that it broke');
select extensions.is(public.next_problems()->0->>'what', 'Error: x', 'and the founder reads it');
select extensions.is(public.next_home()->>'problems', '1', 'with a count on his first screen');

select pg_temp.as_(null);
select extensions.throws_ok($$select public.next_home()$$, 'P0001', 'sign_in', 'signed out: nothing');
reset role;
select * from extensions.finish();
rollback;
