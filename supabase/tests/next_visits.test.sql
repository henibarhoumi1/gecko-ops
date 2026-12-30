-- The new Gecko app, visits to a delivery: what is counted, whose isn't, what can't be made up from outside, and who reads it.
begin;
create extension if not exists pgtap with schema extensions;
select extensions.no_plan();

insert into auth.users (id, aud, role, email, encrypted_password, email_confirmed_at, raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
select ('00000000-0000-4000-8000-0000000000' || n)::uuid, 'authenticated', 'authenticated', n || '@next.test', '', now(), '{}', '{}', now(), now()
from unnest(array['b1', 'b2', 'b3', 'b4']) n;
create function pg_temp.as_(n text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', case when n is null then '' else '00000000-0000-4000-8000-0000000000' || n end, true),
         set_config('request.jwt.claims', case when n is null then '' else format('{"sub":"00000000-0000-4000-8000-0000000000%s","role":"authenticated"}', n) end, true);
$$;
create function pg_temp.id(n int) returns uuid language sql immutable as $$ select ('30000000-0000-4000-8000-' || lpad(n::text, 12, '0'))::uuid $$;
insert into g.people (id, user_id, name, side, role) values
  (pg_temp.id(1), '00000000-0000-4000-8000-0000000000b1', 'Founder', 'gecko', 'founder'),
  (pg_temp.id(2), '00000000-0000-4000-8000-0000000000b2', 'Producer', 'gecko', 'producer'),
  (pg_temp.id(3), '00000000-0000-4000-8000-0000000000b3', 'Editor', 'gecko', 'editor'),
  (pg_temp.id(4), '00000000-0000-4000-8000-0000000000b4', 'Client', 'client', null);
create function pg_temp.file(n int, d int, k text) returns void language sql as $$
  select public.next_delivery_file(pg_temp.id(n), jsonb_build_object('delivery', pg_temp.id(d), 'kind', k, 'title', k || ' ' || n, 'file', pg_temp.id(n) || '/x', 'seconds', 24, 'pos', n)) $$;
create function pg_temp.tell(n int, x jsonb, c text default 'maison-test-abcdefgh23') returns boolean language sql as $$ select public.delivery_seen(c, pg_temp.id(n), x) $$;
create function pg_temp.seen(n int default 10) returns jsonb language sql as $$ select x->'seen' from jsonb_array_elements(public.next_deliveries()->'list') x where x->>'id' = pg_temp.id(n)::text $$;
create function pg_temp.all_() returns jsonb language sql as $$ select public.next_delivery_visits(pg_temp.id(10)) $$;
create function pg_temp.of(n int, plays int, sec int default 0, part int default 0, bad boolean default false) returns jsonb language sql as $$
  select jsonb_build_object(pg_temp.id(n)::text, jsonb_build_object('n', plays, 'sec', sec, 'part', part, 'bad', bad)) $$;
grant execute on all functions in schema pg_temp to authenticated, anon;

set local role authenticated;
select pg_temp.as_('b1');
select public.next_delivery_save(pg_temp.id(10), '{"name": "Maison Test", "code": "maison-test-abcdefgh23", "finals": "https://drive.example/f"}');
select public.next_delivery_save(pg_temp.id(11), '{"name": "Other", "code": "other-abcdefgh23", "broll": "https://drive.example/b"}');
select pg_temp.file(21, 10, 'video'); select pg_temp.file(22, 10, 'video'); select pg_temp.file(23, 10, 'video'); select pg_temp.file(31, 10, 'ad'); select pg_temp.file(41, 11, 'video');

-- ---------- nobody yet ----------
select extensions.is(pg_temp.seen(), '{"n": 0, "last": null, "from": null, "watched": 0}'::jsonb, 'a new delivery: nobody came, and it is counted from the start');
select extensions.is(pg_temp.all_()->'list', '[]'::jsonb, 'and there is no visit to read');
reset role; update g.deliveries set at = at - interval '1 day' where id = pg_temp.id(10); set local role authenticated;
select extensions.ok(pg_temp.seen()->>'from' is not null, 'one from before says since when it is counted');

-- ---------- ours don't count ----------
select extensions.ok(not pg_temp.tell(100, '{"stay": 5}'), 'the founder is told no');
select pg_temp.as_('b2'); select extensions.ok(not pg_temp.tell(101, '{"stay": 5}'), 'the producer too');
select pg_temp.as_('b3'); select extensions.ok(not pg_temp.tell(102, '{"stay": 5}'), 'and an editor');
select pg_temp.as_('b1'); select extensions.is((pg_temp.seen()->>'n')::int, 0, 'none of it was written down');

-- ---------- a client comes ----------
set local role anon; select pg_temp.as_(null);
select extensions.ok(pg_temp.tell(50, '{"stay": 0, "nth": 1, "device": {"kind": "phone", "system": "iOS", "browser": "Safari", "model": "", "w": 390, "h": 844}}'), 'opened: it counts');
select extensions.ok(pg_temp.tell(50, jsonb_build_object('stay', 3, 'items', pg_temp.of(21, 1, 12, 50))), 'the same visit goes on');
select extensions.ok(pg_temp.tell(50, jsonb_build_object('stay', 4, 'items', pg_temp.of(21, 2, 30, 100) || pg_temp.of(22, 0, 0, 0, true) || pg_temp.of(31, 1))), 'and on');
select extensions.ok(pg_temp.tell(50, jsonb_build_object('stay', 1, 'items', pg_temp.of(21, 1, 12, 50))), 'an old one that comes late');
select extensions.ok(pg_temp.tell(51, '{"stay": 1, "nth": 2}'), 'opened again');
set local role authenticated; select pg_temp.as_('b4');
select extensions.ok(pg_temp.tell(52, jsonb_build_object('nth', 1, 'items', pg_temp.of(21, 1, 5, 20))), 'a client with a login counts like anybody');
select pg_temp.as_('b1');
select extensions.is((pg_temp.seen()->>'n')::int, 3, 'three visits, not six');
select extensions.is((pg_temp.seen()->>'watched')::int, 1, 'one video played: the one that didn''t start isn''t one, and the ad is no video');
select extensions.is((select x->>'n' || ' ' || (x->>'sec') || ' ' || (x->>'part') from jsonb_array_elements(pg_temp.all_()->'items') x where x->>'item' = pg_temp.id(21)::text), '3 35 100', 'the times add up, the best part stands');
select extensions.is((select x->>'bad' from jsonb_array_elements(pg_temp.all_()->'items') x where x->>'item' = pg_temp.id(22)::text), 'true', 'he sees that one wouldn''t start');
select extensions.is((pg_temp.all_()->>'devices')::int, 2, 'two of them were the first on their device');
select extensions.is((select x->'device' from jsonb_array_elements(pg_temp.all_()->'list') x where x->>'id' = pg_temp.id(50)::text), '{"h": 844, "w": 390, "kind": "phone", "model": "", "system": "iOS", "browser": "Safari"}'::jsonb, 'the device stays, also when it isn''t said again');
select extensions.is((select x->'looks'->0->>'title' from jsonb_array_elements(pg_temp.all_()->'list') x where x->>'id' = pg_temp.id(50)::text), 'video 21', 'and what it was has its name');
select public.next_delivery_file(pg_temp.id(21), '{"gone": true}');
select extensions.is((pg_temp.seen()->>'watched')::int, 0, 'a video that was taken off is no part of the count');
select public.next_delivery_file(pg_temp.id(21), '{"gone": false}');

-- ---------- what can't be made up ----------
set local role anon; select pg_temp.as_(null);
select extensions.ok(not pg_temp.tell(60, '{}', 'maison-test-abcdefgh24'), 'a wrong code counts nothing');
select extensions.ok(not pg_temp.tell(50, '{}', 'other-abcdefgh23'), 'a visit doesn''t move to another delivery');
select extensions.throws_ok($$ select pg_temp.tell(61, '[]') $$, 'P0001', 'bad_call', 'a visit is a visit');
select extensions.throws_ok($$ select pg_temp.tell(61, jsonb_build_object('x', repeat('y', 70000))) $$, 'P0001', 'bad_call', 'and not a book');
select extensions.ok(pg_temp.tell(62, jsonb_build_object('stay', 99999999, 'nth', -4, 'device', jsonb_build_object('kind', 'spaceship', 'browser', '<b>x</b>' || repeat('z', 90), 'city', 'Somewhere'),
  'items', pg_temp.of(41, 1) || pg_temp.of(23, 1, -5, 900) || '{"finals": {"n": 1}, "broll": {"n": 1}, "else": {"n": 1}, "3": 4}'::jsonb)), 'nonsense is held to what is possible');
select extensions.throws_ok($$ select public.next_delivery_visits(pg_temp.id(10)) $$, '42501', null, 'nobody outside reads the visits');
select extensions.throws_ok($$ select g.delivery_visits(pg_temp.id(10)) $$, '42501', null, 'by no door');
set local role authenticated;
select pg_temp.as_('b2'); select extensions.throws_ok($$ select pg_temp.all_() $$, 'P0001', 'not_you', 'a producer neither');
select pg_temp.as_('b4'); select extensions.throws_ok($$ select pg_temp.all_() $$, 'P0001', 'not_you', 'nor a client');
select pg_temp.as_('b1');
select extensions.is((select (x->>'stay')::int from jsonb_array_elements(pg_temp.all_()->'list') x where x->>'id' = pg_temp.id(62)::text), 3600, 'a first word can claim an hour at most');
select extensions.is((select jsonb_agg(l->>'kind') from jsonb_array_elements(pg_temp.all_()->'list') x, jsonb_array_elements(x->'looks') l where x->>'id' = pg_temp.id(62)::text), '["video"]'::jsonb, 'only what is on this delivery, and the final files not before they are open');
select extensions.is((select l->>'sec' || ' ' || (l->>'part') from jsonb_array_elements(pg_temp.all_()->'list') x, jsonb_array_elements(x->'looks') l where x->>'id' = pg_temp.id(62)::text), '0 100', 'in numbers that can be');
select extensions.ok((select x->'device'->>'kind' is null and length(x->'device'->>'browser') = 40 and x->'device'->>'browser' !~ '[<>]' and not x->'device' ? 'city' from jsonb_array_elements(pg_temp.all_()->'list') x where x->>'id' = pg_temp.id(62)::text), 'and nothing is kept that wasn''t asked for');
select extensions.is((select string_agg(column_name, ' ' order by column_name) from information_schema.columns where table_schema = 'g' and table_name in ('delivery_visits', 'delivery_looks')),
  null, 'the tables can''t even be seen');
reset role;
select extensions.is((select string_agg(attname, ' ' order by attname) from pg_attribute where attrelid = 'g.delivery_visits'::regclass and attnum > 0 and not attisdropped), 'at delivery_id device id last_at nth stay', 'a visit has no name and no place');
set local role authenticated; select pg_temp.as_('b1');

-- ---------- paid, and closed ----------
select public.next_delivery_paid(pg_temp.id(10), true);
set local role anon; select pg_temp.as_(null);
select extensions.ok(pg_temp.tell(50, '{"items": {"finals": {"n": 1}}}'), 'the final files, once they are open');
set local role authenticated; select pg_temp.as_('b1');
select extensions.is((select (x->>'n')::int from jsonb_array_elements(pg_temp.all_()->'items') x where x->>'item' = 'finals'), 1, 'he sees that they took them');
select public.next_delivery_save(pg_temp.id(10), '{"closed": true}');
set local role anon; select pg_temp.as_(null);
select extensions.ok(not pg_temp.tell(70, '{"stay": 5}'), 'a closed link counts nothing');
select * from extensions.finish();
rollback;
