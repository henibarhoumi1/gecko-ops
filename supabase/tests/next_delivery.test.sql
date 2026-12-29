-- The new Gecko app, a delivery as a link: who makes one, what its code opens, and the final files that stay shut until the money is here.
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
create function pg_temp.path(n int, what text default 'v.mp4') returns text language sql immutable as $$ select pg_temp.id(n) || '/' || what $$;
create function pg_temp.file(n int, more jsonb default '{}') returns void language sql as $$
  select public.next_delivery_file(pg_temp.id(n), jsonb_build_object('delivery', pg_temp.id(10), 'kind', 'video', 'title', 'Video ' || n, 'file', pg_temp.path(n), 'still', pg_temp.path(n, 'p.jpg'), 'size', 15000000, 'w', 720, 'h', 1280, 'seconds', 24.5, 'pos', n) || more) $$;
create function pg_temp.mine() returns jsonb language sql as $$ select public.next_deliveries()->'list'->0 $$;
create function pg_temp.theirs() returns jsonb language sql as $$ select public.lead_delivery('maison-test-abcdefgh23') $$;
grant execute on all functions in schema pg_temp to authenticated, anon;

-- ---------- who reaches what ----------
select extensions.ok(not has_table_privilege('anon', 'g.deliveries', 'select') and not has_table_privilege('authenticated', 'g.deliveries', 'select') and not has_table_privilege('authenticated', 'g.delivery_files', 'select'), 'the tables are no door');
set local role authenticated;
select pg_temp.as_('b2');
select extensions.throws_ok($$ select public.next_deliveries() $$, 'P0001', 'not_you', 'a producer has no part in it');
select extensions.throws_ok($$ select public.next_delivery_save(pg_temp.id(10), '{"name": "X", "code": "x-abcdefgh23"}') $$, 'P0001', 'not_you', 'nor makes one');
select extensions.throws_ok($$ select public.next_delivery_paid(pg_temp.id(10), true) $$, 'P0001', 'not_you', 'nor says it is paid');
select extensions.ok(not public.next_may_deliver(pg_temp.path(20)), 'nor puts a file on its shelf');
select pg_temp.as_('b3');
select extensions.throws_ok($$ select public.next_deliveries() $$, 'P0001', 'not_you', 'nor an editor');
select pg_temp.as_('b4');
select extensions.throws_ok($$ select public.next_deliveries() $$, 'P0001', 'not_you', 'nor a client');
select extensions.throws_ok($$ select public.next_delivery_file(pg_temp.id(20), '{}') $$, 'P0001', 'not_you', 'in any way');

-- ---------- the founder makes one ----------
select pg_temp.as_('b1');
select extensions.throws_ok($$ select public.next_delivery_save(pg_temp.id(10), '{"name": " ", "code": "maison-test-abcdefgh23"}') $$, 'P0001', 'needs_words', 'it is for somebody');
select extensions.throws_ok($$ select public.next_delivery_save(pg_temp.id(10), '{"name": "Maison Test", "code": "maison-test-abc234"}') $$, 'P0001', 'bad_call', 'its code is a long one');
select public.next_delivery_save(pg_temp.id(10), '{"name": "Maison Test", "code": "maison-test-abcdefgh23", "lang": "en", "due": 750, "had": 750, "had_on": "2026-11-26"}');
select public.next_delivery_save(pg_temp.id(10), '{"broll": "https://drive.example/broll", "finals": "https://drive.example/the-secret"}');
select extensions.throws_ok($$ select public.next_delivery_save(pg_temp.id(10), '{"finals": "javascript:alert(1)"}') $$, 'P0001', 'bad_call', 'a link is a page on the web');
select extensions.is(pg_temp.mine()->>'finals', 'https://drive.example/the-secret', 'the founder reads what he wrote');
select extensions.is(pg_temp.mine()->>'due', '750.000', 'and the money stayed where it was');
select pg_temp.file(22); select pg_temp.file(21); select pg_temp.file(30, '{"kind": "ad", "title": ""}');
select pg_temp.file(40, '{"kind": "invoice", "title": ""}'); select pg_temp.file(41, '{"kind": "invoice", "title": ""}');
select extensions.throws_ok($$ select pg_temp.file(50, '{"file": "../else"}') $$, 'P0001', 'bad_call', 'a file lies under an address of its own');
select extensions.is(jsonb_array_length(pg_temp.mine()->'files'), 5, 'everything is there for him');

-- ---------- the client's link, before the money ----------
set local role anon;
select pg_temp.as_(null);
select extensions.throws_ok($$ select public.lead_delivery('maison-test-abcdefgh24') $$, 'P0001', 'not_found', 'one letter off is nothing');
select extensions.throws_ok($$ select public.next_deliveries() $$, '42501', null, 'and the inside has no door out here');
select extensions.is((select string_agg(x->>'title', ', ') from jsonb_array_elements(pg_temp.theirs()->'files') x where x->>'kind' = 'video'), 'Video 21, Video 22', 'the videos, in their order');
select extensions.is((select count(*)::int from jsonb_array_elements(pg_temp.theirs()->'files') x where x->>'kind' = 'invoice'), 1, 'one invoice: the last one');
select extensions.is(pg_temp.theirs()->>'broll', 'https://drive.example/broll', 'the raw clips');
select extensions.is(pg_temp.theirs()->>'paid', 'false', 'it isn''t paid');
select extensions.ok(not pg_temp.theirs() ? 'finals' and pg_temp.theirs()::text !~ 'secret', 'and nothing in the answer carries the final files, or says there is a link');
select extensions.ok(not (pg_temp.theirs()->'files'->0) ? 'size' and not pg_temp.theirs() ? 'id', 'nor what is only ours');

-- ---------- paid, and not after all ----------
set local role authenticated;
select pg_temp.as_('b1');
select public.next_delivery_paid(pg_temp.id(10), true);
set local role anon;
select pg_temp.as_(null);
select extensions.is(pg_temp.theirs()->>'finals', 'https://drive.example/the-secret', 'paid: the final files open');
set local role authenticated;
select pg_temp.as_('b1');
select public.next_delivery_paid(pg_temp.id(10), false);
set local role anon;
select pg_temp.as_(null);
select extensions.ok(pg_temp.theirs()::text !~ 'secret', 'taken back: they are a secret again');

-- ---------- what is taken off, and the room ----------
set local role authenticated;
select pg_temp.as_('b1');
select extensions.ok(not public.next_may_deliver(pg_temp.path(21), true), 'what is shown can''t leave the shelf');
select public.next_delivery_file(pg_temp.id(21), '{"gone": true}');
select extensions.ok(public.next_may_deliver(pg_temp.path(21), true), 'what was taken off can');
select extensions.is((select count(*)::int from jsonb_array_elements(public.lead_delivery('maison-test-abcdefgh23')->'files') x where x->>'title' = 'Video 21'), 0, 'and the client no longer sees it');
select public.next_delivery_file(pg_temp.id(21), '{"gone": false, "title": "The first one"}');
select extensions.is((select x->>'title' from jsonb_array_elements(pg_temp.theirs()->'files') x limit 1), 'The first one', 'it comes back, under another title');
select public.next_delivery_file(pg_temp.id(21), '{"gone": true}');
select public.next_delivery_emptied(pg_temp.id(10));
select extensions.throws_ok($$ select public.next_delivery_file(pg_temp.id(21), '{"gone": false}') $$, 'P0001', 'not_now', 'once its file left, it doesn''t');
select extensions.is(jsonb_array_length(pg_temp.mine()->'files'), 3, 'the others are still there');

select public.next_delivery_save(pg_temp.id(10), '{"closed": true}');
select extensions.throws_ok($$ select pg_temp.theirs() $$, 'P0001', 'not_found', 'a closed link opens nothing');

select * from extensions.finish();
rollback;
