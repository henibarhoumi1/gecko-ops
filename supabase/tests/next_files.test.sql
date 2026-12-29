-- The new Gecko app, the files: who puts one up, how it carries on, who opens it, and when it is full.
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
  (pg_temp.id(1), '00000000-0000-4000-8000-0000000000a1', 'Founder', 'gecko', 'founder'), (pg_temp.id(2), '00000000-0000-4000-8000-0000000000a2', 'Producer', 'gecko', 'producer'), (pg_temp.id(3), '00000000-0000-4000-8000-0000000000a3', 'Editor', 'gecko', 'editor'),
  (pg_temp.id(5), '00000000-0000-4000-8000-0000000000a5', 'Somebody', 'client', null);
insert into g.brands (id, name) values (pg_temp.id(20), 'Maison Test'); insert into g.seats (person_id, brand_id) values (pg_temp.id(5), pg_temp.id(20));

create function pg_temp.did(press int, what text, data jsonb default '{}', reel int default 60) returns jsonb language sql as $$ select public.next_press(pg_temp.id(press), what, pg_temp.id(reel), null, data) $$;
create function pg_temp.up(n int, kind text, onn int, size bigint default 300000000, type text default 'video/mp4', store text default 'r2', name text default 'A film.mp4') returns jsonb language sql as $$
  select public.next_file_start(pg_temp.id(n), kind, pg_temp.id(onn), store, jsonb_build_object('name', name, 'type', type, 'size', size, 'mark', '1')) $$;
grant execute on all functions in schema pg_temp to authenticated, anon;
insert into g.people (id, user_id, name, side, role) values (pg_temp.id(4), '00000000-0000-4000-8000-0000000000a4', 'Second editor', 'gecko', 'editor'), (pg_temp.id(6), '00000000-0000-4000-8000-0000000000a6', 'Another client', 'client', null);
insert into g.brands (id, name) values (pg_temp.id(21), 'Maison Autre'); insert into g.seats (person_id, brand_id) values (pg_temp.id(6), pg_temp.id(21)), (pg_temp.id(3), pg_temp.id(20)), (pg_temp.id(4), pg_temp.id(20));
insert into g.months (id, brand_id, name) values (pg_temp.id(30), pg_temp.id(20), '2027-01');
insert into g.money (id, month_id, dir, label, amount, opens) values (pg_temp.id(40), pg_temp.id(30), 'in', 'balance', 100, 'files');
insert into g.reels (id, month_id, brand_id, step, stand, pos, editor_id) values (pg_temp.id(60), pg_temp.id(30), pg_temp.id(20), 'edit', 'making', 'a', pg_temp.id(3)), (pg_temp.id(61), pg_temp.id(30), pg_temp.id(20), 'edit', 'making', 'b', null);
insert into g.lines (id, reel_id, kind, text, pos, by_id) values (pg_temp.id(70), pg_temp.id(60), 'title', 'The first', 'a', pg_temp.id(1));
insert into g.versions (reel_id, what, v, scope, content, side, by_id, given) values (pg_temp.id(60), 'words', 1, 'all', '[{"kind": "title", "text": "The first"}]', 'gecko', pg_temp.id(1), true);

-- Going up, in parts.
set local role authenticated; select pg_temp.as_('a5');
select extensions.throws_ok($$select pg_temp.up(200, 'preview', 60)$$, 'P0001', 'not_you', 'a client puts nothing up');
select extensions.throws_ok($$select public.next_space()$$, 'P0001', 'not_you', 'nor reads how full it is');
select pg_temp.as_('a4');
select extensions.throws_ok($$select pg_temp.up(200, 'preview', 60)$$, 'P0001', 'not_you', 'nor an editor for somebody else''s video');
select extensions.throws_ok($$select pg_temp.up(200, 'receipt', 60)$$, 'P0001', 'not_you', 'nor a receipt');
select pg_temp.as_('a3');
select extensions.is(pg_temp.up(200, 'preview', 60)->>'parts', '[]', 'the editor starts a 300 MB file');
select extensions.is(public.next_file_part(pg_temp.id(200), '{"upload": "u1"}')->>'upload', 'u1', 'the worker opens an upload');
select extensions.is(public.next_file_part(pg_temp.id(200), '{"upload": "u2"}')->>'upload', 'u1', 'a second one doesn''t replace it');
select public.next_file_part(pg_temp.id(200), '{"n": 1, "etag": "a"}'); select public.next_file_part(pg_temp.id(200), '{"n": 2, "etag": "b"}'); select public.next_file_part(pg_temp.id(200), '{"n": 2, "etag": "b2"}');
select extensions.is(pg_temp.up(201, 'preview', 60)->>'id', pg_temp.id(200)::text, 'the same file, picked again after the page closed, is the same upload');
select extensions.is(pg_temp.up(201, 'preview', 60)->>'parts', '[1, 2]', 'and knows what has landed');
select extensions.is(public.next_file_part(pg_temp.id(200), '{}')->'parts'->1->>'etag', 'b2', 'a part sent twice is one part');
select extensions.throws_ok($$select pg_temp.up(201, 'preview', 60, 10, 'text/html')$$, 'P0001', 'wrong_kind', 'a page is not a video');
select extensions.throws_ok($$select pg_temp.up(201, 'preview', 60, 60000000, 'video/mp4', 'shelf')$$, 'P0001', 'too_big', 'the shelf takes 50 MB');
select extensions.throws_ok($$select pg_temp.up(201, 'final', 60, 6000000000)$$, 'P0001', 'too_big', 'R2 takes 5 GB');
select extensions.throws_ok($$select pg_temp.did(100, 'cut_try', jsonb_build_object('content', jsonb_build_object('file', 'files/' || pg_temp.id(200))))$$, 'P0001', 'needs_files', 'nobody is shown half a file');
select pg_temp.as_('a4');
select extensions.throws_ok($$select public.next_file_part(pg_temp.id(200), '{"n": 3, "etag": "x"}')$$, 'P0001', 'not_found', 'another person can''t add to it');
select extensions.throws_ok($$select public.next_file_done(pg_temp.id(200))$$, 'P0001', 'not_found', 'nor end it');
select pg_temp.as_('a1');
select extensions.throws_ok($$select public.next_file_open(pg_temp.id(200))$$, 'P0001', 'not_found', 'nor can anybody open it yet');
select pg_temp.as_('a3');
select extensions.lives_ok($$select public.next_file_done(pg_temp.id(200))$$, 'it is all there');
select extensions.lives_ok($$select public.next_file_done(pg_temp.id(200))$$, 'said twice');
select extensions.throws_ok($$select pg_temp.did(101, 'cut_try', jsonb_build_object('content', jsonb_build_object('file', 'files/' || pg_temp.id(200))), 61)$$, 'P0001', 'needs_files', 'it goes with its own reel');
select extensions.is(pg_temp.did(102, 'cut_try', jsonb_build_object('content', jsonb_build_object('file', 'files/' || pg_temp.id(200), 'seconds', 21)))->>'n', '1', 'and is shown inside Gecko');
select extensions.is(pg_temp.did(102, 'cut_try', jsonb_build_object('content', jsonb_build_object('file', 'files/' || pg_temp.id(200), 'seconds', 21)))->>'n', '1', 'once');
select extensions.is(public.next_file_open(pg_temp.id(200))->>'store', 'r2', 'they can watch it');

-- What a client can open.
select pg_temp.as_('a5');
select extensions.throws_ok($$select public.next_file_open(pg_temp.id(200))$$, 'P0001', 'not_found', 'the client can''t: nobody gave it to them');
select pg_temp.as_('a1');
select extensions.lives_ok($$select pg_temp.did(110, 'send', jsonb_build_object('content', jsonb_build_object('file', 'files/' || pg_temp.id(200), 'seconds', 21, 'changed', '')))$$, 'the founder sends it');
select pg_temp.as_('a5');
select extensions.is(public.next_file_open(pg_temp.id(200))->>'name', 'A film.mp4', 'now they can');
select pg_temp.as_('a6');
select extensions.throws_ok($$select public.next_file_open(pg_temp.id(200))$$, 'P0001', 'not_found', 'another client can''t');
select pg_temp.as_('a5');
select extensions.lives_ok($$select public.next_press(pg_temp.id(111), 'yes', pg_temp.id(60), '1')$$, 'they say yes');
select pg_temp.as_('a1');
select pg_temp.up(210, 'final', 60, 400000000, 'video/mp4', 'r2', 'Maison Test, The first.mp4'); select public.next_file_done(pg_temp.id(210));
select extensions.throws_ok($$select pg_temp.did(112, 'deliver', jsonb_build_object('content', jsonb_build_object('files', jsonb_build_array(pg_temp.id(200)))))$$, 'P0001', 'needs_files', 'a preview is not a clean file');
select extensions.throws_ok($$select pg_temp.did(112, 'deliver', '{"content": {"caption": "Only words"}}')$$, 'P0001', 'needs_content', 'something has to be handed over');
select extensions.lives_ok($$select pg_temp.did(113, 'deliver', jsonb_build_object('content', jsonb_build_object('files', jsonb_build_array(pg_temp.id(210)), 'caption', 'Soft light')))$$, 'handed over');
select pg_temp.as_('a5');
select extensions.throws_ok($$select public.next_file_open(pg_temp.id(210))$$, 'P0001', 'balance_first', 'the clean file waits for the balance');
select extensions.is(public.next_month(pg_temp.id(30))::text like '%Soft light%', false, 'and nothing of it is said');
select pg_temp.as_('a1');
select extensions.lives_ok($$select public.next_press(pg_temp.id(114), 'paid', pg_temp.id(40))$$, 'the balance is in');
select pg_temp.as_('a5');
select extensions.is(public.next_file_open(pg_temp.id(210))->>'size', '400000000', 'and it opens');
select extensions.is(public.next_month(pg_temp.id(30))->'reels'->0->'final'->'files'->0->>'name', 'Maison Test, The first.mp4', 'under its name');
select pg_temp.as_('a6');
select extensions.throws_ok($$select public.next_file_open(pg_temp.id(210))$$, 'P0001', 'not_found', 'for them alone');

-- How full it is.
select pg_temp.as_('a1');
select extensions.is(public.next_space()->'r2'->>'used', '700000000', 'the founder sees what is taken');
select extensions.is(public.next_space()->'r2'->>'all', '10737418240', 'of 10 GB');
reset role; insert into g.settings (what, value) values ('room_r2_gb', '1');
set local role authenticated; select pg_temp.as_('a1');
select extensions.throws_ok($$select pg_temp.up(220, 'final', 60, 400000000, 'video/mp4', 'r2', 'Too much.mp4')$$, 'P0001', 'no_room', 'and nothing goes in when it is full');
select pg_temp.up(221, 'photo', 60, 1000, 'image/jpeg', 'shelf', 'Face.jpg');
select extensions.is(public.next_may_shelf('photo/' || pg_temp.id(221), true), true, 'whoever started it puts it on the shelf');
select pg_temp.as_('a5');
select extensions.is(public.next_may_shelf('photo/' || pg_temp.id(221), true), false, 'nobody else');
select pg_temp.as_('a1'); select public.next_file_done(pg_temp.id(221));
select extensions.is(public.next_may_shelf('photo/' || pg_temp.id(221), true), false, 'and it can''t be swapped afterwards');
select extensions.is(public.next_may_shelf('photo/' || pg_temp.id(221), false), true, 'only read');
reset role; set local role anon; select pg_temp.as_(null);
select extensions.throws_ok($$select public.next_file_open(pg_temp.id(210))$$, '42501', null, 'nobody signed out asks for a file');
reset role;
select * from extensions.finish(); rollback;
