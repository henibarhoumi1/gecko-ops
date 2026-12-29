-- The new Gecko app: what a reel did, the report a client reads, formats of our own.
begin;
create extension if not exists pgtap with schema extensions;
select extensions.no_plan();
insert into auth.users (id, aud, role, email, encrypted_password, email_confirmed_at, raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
select ('00000000-0000-4000-8000-0000000000' || n)::uuid, 'authenticated', 'authenticated', n || '@next.test', '', now(), '{}', '{}', now(), now() from unnest(array['a1', 'a3', 'a5']) n;
create function pg_temp.as_(n text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', case when n is null then '' else '00000000-0000-4000-8000-0000000000' || n end, true),
         set_config('request.jwt.claims', case when n is null then '' else format('{"sub":"00000000-0000-4000-8000-0000000000%s","role":"authenticated"}', n) end, true);
$$;
create function pg_temp.id(n int) returns uuid language sql immutable as $$ select ('30000000-0000-4000-8000-' || lpad(n::text, 12, '0'))::uuid $$;
insert into g.people (id, user_id, name, side, role) values (pg_temp.id(1), '00000000-0000-4000-8000-0000000000a1', 'Founder', 'gecko', 'founder'), (pg_temp.id(3), '00000000-0000-4000-8000-0000000000a3', 'Editor', 'gecko', 'editor'), (pg_temp.id(5), '00000000-0000-4000-8000-0000000000a5', 'Client', 'client', null);
insert into g.brands (id, name) values (pg_temp.id(20), 'Maison 0');
insert into g.seats (person_id, brand_id) values (pg_temp.id(5), pg_temp.id(20)), (pg_temp.id(3), pg_temp.id(20));
insert into g.months (id, brand_id, name) values (pg_temp.id(30), pg_temp.id(20), '2027-01');
insert into g.reels (id, month_id, brand_id, format, step) values (pg_temp.id(40), pg_temp.id(30), pg_temp.id(20), 'one-take', 'live'), (pg_temp.id(41), pg_temp.id(30), pg_temp.id(20), 'one-take', 'live'), (pg_temp.id(42), pg_temp.id(30), pg_temp.id(20), null, 'edit');
insert into g.lines (id, reel_id, kind, text, by_id) values (pg_temp.id(50), pg_temp.id(40), 'title', 'The jar', pg_temp.id(1)), (pg_temp.id(51), pg_temp.id(40), 'hook', 'Nobody opens it like this.', pg_temp.id(1));
insert into g.shoots (month_id, day) values (pg_temp.id(30), '2027-01-10');
insert into g.days (id, day, address, map, by_id) values (pg_temp.id(60), '2027-01-10', 'Behind the port', 'https://maps.test/a', pg_temp.id(1));
insert into g.day_reels (day_id, reel_id, pos) values (pg_temp.id(60), pg_temp.id(40), 1);
create function pg_temp.did(press int, what text, data jsonb default '{}', onn int default 700) returns jsonb language sql as $$ select public.next_press(pg_temp.id(press), what, pg_temp.id(onn), null, data) $$;
create function pg_temp.res(reel int, data jsonb) returns jsonb language sql as $$ select jsonb_build_object('kind', 'result', 'reel', pg_temp.id(reel)) || data $$;
create function pg_temp.page() returns jsonb language sql as $$ select public.next_month(pg_temp.id(30)) $$;
grant execute on all functions in schema pg_temp to authenticated, anon;

set local role authenticated;
select pg_temp.as_(null); select extensions.throws_ok($$select public.next_list('results')$$, 'P0001', 'sign_in', 'nobody reads the results'); select extensions.throws_ok($$select public.next_list('formats')$$, 'P0001', 'sign_in', 'nor the formats');
select pg_temp.as_('a3'); select extensions.throws_ok($$select public.next_list('results')$$, 'P0001', 'not_you', 'an editor has no results'); select extensions.throws_ok($$select pg_temp.did(800, 'item', pg_temp.res(40, '{"at": "7", "views": 5}'))$$, 'P0001', 'not_you', 'and writes none');
select pg_temp.as_('a1');
select extensions.throws_ok($$select pg_temp.did(801, 'item', pg_temp.res(42, '{"at": "7", "views": 5}'))$$, 'P0001', 'not_now', 'a reel that is not online did nothing yet');
select extensions.throws_ok($$select pg_temp.did(802, 'item', pg_temp.res(40, '{"at": "9", "views": 5}'))$$, 'P0001', 'bad_call', 'seven days or thirty');
select pg_temp.did(803, 'item', pg_temp.res(40, '{"at": "30", "views": 1200, "note": "boosted"}'));
select extensions.throws_ok($$select pg_temp.did(804, 'item', pg_temp.res(40, '{"at": "30", "views": 9}'), 701)$$, 'P0001', 'exists', 'one set for each age');
select pg_temp.did(805, 'item', pg_temp.res(40, '{"at": "30", "views": 1900, "hook": "b"}'), 701); select pg_temp.did(806, 'item', pg_temp.res(41, '{"at": "7", "views": 300}'), 702);
select extensions.is(jsonb_array_length(public.next_list('results')->'reels'), 2, 'every reel that is online'); select extensions.is(public.next_list('results')->'reels' @> '[{"title": "The jar", "hooks": ["Nobody opens it like this."]}]', true, 'with its first lines');
select extensions.is(public.next_list('formats')->'did'->'one-take', '[300, 1900]', 'a format remembers each reel once, by its best');
select pg_temp.as_('a5'); select extensions.is(pg_temp.page()->'results', null, 'a client reads nothing before the report'); select extensions.is(pg_temp.page()->'report', null, 'and knows of none');
select extensions.is(pg_temp.page()->'shoot'->>'address', 'Behind the port', 'they read where the shoot is'); select extensions.is(pg_temp.page()->'with'->0->>'name', 'Client', 'and who else can enter');
select pg_temp.as_('a1');
select extensions.throws_ok($$select pg_temp.did(807, 'item', jsonb_build_object('kind', 'report', 'month', pg_temp.id(30)), 703)$$, 'P0001', 'bad_call', 'one report for each month');
select pg_temp.did(808, 'item', jsonb_build_object('kind', 'report', 'month', pg_temp.id(30), 'words', 'A good month'), 30);
select pg_temp.as_('a5'); select extensions.is(pg_temp.page()->'report', null, 'written is not given');
select pg_temp.as_('a1'); select pg_temp.did(809, 'item', '{"given": "2027-02-10"}', 30);
select pg_temp.as_('a5'); select extensions.is(pg_temp.page()->'report'->>'words', 'A good month', 'given, they read it'); select extensions.is(jsonb_array_length(pg_temp.page()->'results'), 3, 'with every number'); select extensions.ok(pg_temp.page()::text !~ 'boosted', 'and not what we keep to ourselves');
select pg_temp.as_('a3'); select extensions.is(pg_temp.page()->'results', null, 'an editor reads none');
select pg_temp.as_('a1');
select extensions.throws_ok($$select pg_temp.did(810, 'item', '{"kind": "format", "name": "Ours", "lines": [{"kind": "title", "text": "x"}]}', 710)$$, 'P0001', 'bad_call', 'a format has lines we know');
select extensions.throws_ok($$select pg_temp.did(811, 'item', '{"kind": "format", "name": "Ours"}', 710)$$, 'P0001', 'needs_words', 'and at least one');
select pg_temp.did(812, 'item', '{"kind": "format", "name": "Ours", "seconds": 20, "lines": [{"kind": "hook", "text": "", "about": {"dir": "Say how long"}}]}', 710);
select extensions.is(public.next_list('formats')->'items'->0->>'name', 'Ours', 'and it is there for everybody who writes');
reset role;
select * from extensions.finish();
rollback;
