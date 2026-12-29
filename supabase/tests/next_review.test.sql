-- The new Gecko app, post-production made whole: already filmed, no script, two starts, pictures, versions side by side.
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
insert into g.brands (id, name) values (pg_temp.id(21), 'Maison Autre'); insert into g.seats (person_id, brand_id) values (pg_temp.id(3), pg_temp.id(20));
insert into g.months (id, brand_id, name) values (pg_temp.id(30), pg_temp.id(20), '2027-01');
insert into g.money (id, month_id, dir, label, amount, opens) values (pg_temp.id(40), pg_temp.id(30), 'in', 'deposit', 100, 'shoot');
insert into g.reels (id, month_id, brand_id, kind, step, stand, pos) values (pg_temp.id(60), pg_temp.id(30), pg_temp.id(20), 'reel', 'idea', 'making', 'a'), (pg_temp.id(61), pg_temp.id(30), pg_temp.id(20), 'reel', 'script', 'sent', 'b'),
  (pg_temp.id(62), pg_temp.id(30), pg_temp.id(20), 'reel', 'shoot', 'making', 'c'), (pg_temp.id(63), pg_temp.id(30), pg_temp.id(20), 'carousel', 'idea', 'making', 'd'), (pg_temp.id(64), pg_temp.id(30), pg_temp.id(20), 'photos', 'idea', 'making', 'e');
insert into g.lines (id, reel_id, kind, text, pos, by_id) select pg_temp.id(10 + n), pg_temp.id(n), 'title', 'Name ' || n, 'a', pg_temp.id(1) from generate_series(60, 64) n;
insert into g.versions (reel_id, what, v, scope, content, side, by_id, given) values (pg_temp.id(61), 'words', 1, 'all', '[{"kind": "title", "text": "Given name"}]', 'gecko', pg_temp.id(1), true);
update g.reels set on_table = 1, scope = 'all' where id = pg_temp.id(61);
insert into g.files (id, kind, on_id, reel_id, brand_id, name, type, size, store, key, by_id, done_at)
  select pg_temp.id(n), 'preview', pg_temp.id(reel), pg_temp.id(reel), pg_temp.id(20), 'f' || n, type, 10, 'shelf', 'k' || n, pg_temp.id(1), now() from (values (200, 60, 'video/mp4'), (201, 60, 'video/mp4'), (202, 61, 'video/mp4'), (203, 63, 'image/png'), (204, 63, 'image/png'), (205, 63, 'video/mp4')) x(n, reel, type);
create function pg_temp.film(n int) returns text language sql as $$ select 'files/' || pg_temp.id(n) $$;
create function pg_temp.of(reel int) returns jsonb language sql as $$ select x from jsonb_array_elements(public.next_month(pg_temp.id(30))->'reels') x where x->>'id' = pg_temp.id(reel)::text $$;
grant execute on all functions in schema pg_temp to authenticated, anon;

-- Already filmed, whatever the script says and whatever the deposit does.
set local role authenticated; select pg_temp.as_('a5');
select extensions.throws_ok($$select pg_temp.did(100, 'already', '{}', 61)$$, 'P0001', 'not_you', 'a client doesn''t say what is filmed');
select extensions.throws_ok($$select pg_temp.did(100, 'already', '{}', 60)$$, 'P0001', 'not_you', 'on any reel');
select pg_temp.as_('a3');
select extensions.throws_ok($$select pg_temp.did(100, 'already', '{}', 60)$$, 'P0001', 'not_you', 'nor an editor');
select pg_temp.as_(null);
select extensions.throws_ok($$select pg_temp.did(100, 'already', '{}', 60)$$, 'P0001', 'sign_in', 'nor nobody');
select pg_temp.as_('a2');
select extensions.throws_ok($$select pg_temp.did(100, 'already', '{}', 99)$$, 'P0001', 'not_found', 'a reel that isn''t there');
select extensions.is(pg_temp.did(101, 'already', '{}', 60)->>'step', 'edit', 'an idea nobody has read goes to the edit');
select extensions.is(pg_temp.did(101, 'already', '{}', 60)->>'step', 'edit', 'the same press twice is one press');
select extensions.throws_ok($$select pg_temp.did(102, 'already', '{}', 60)$$, 'P0001', 'not_now', 'it is filmed once');
select extensions.is(pg_temp.did(103, 'already', '{}', 61) - 'with' - 'ok' - 'rounds', '{"step": "edit", "stand": "making", "maker": "gecko", "table": null, "scope": null, "if_done": false, "gone": false, "turn": "gecko"}', 'so does a script the client is still reading');
select extensions.is((pg_temp.did(104, 'undo', '{}', 61))->>'stand', 'sent', 'and it can go back to them');
select extensions.is(pg_temp.did(105, 'already', '{}', 61)->>'step', 'edit', 'and come again');
select extensions.is(pg_temp.did(106, 'already', '{}', 62)->>'step', 'edit', 'and a shoot whose deposit is late');
select extensions.is(pg_temp.did(107, 'already', '{}', 63)->>'step', 'edit', 'and a carousel'); select pg_temp.did(108, 'already', '{}', 64);
select extensions.is(pg_temp.did(109, 'cut_start', '{}', 62)->>'on', pg_temp.id(62)::text, 'somebody is on it');
select extensions.throws_ok($$select pg_temp.did(110, 'undo', '{}', 62)$$, 'P0001', 'nothing_to_undo', 'after that there is no step to take back');

-- A video whose words were never given.
select pg_temp.as_('a5');
select extensions.is(pg_temp.of(60), null, 'the client knows nothing of it yet');
select extensions.is(pg_temp.of(61)->>'title', 'Given name', 'what they were reading keeps the name they read');
select pg_temp.as_('a1');
select extensions.throws_ok($$select pg_temp.did(120, 'send', jsonb_build_object('content', jsonb_build_object('file', pg_temp.film(200), 'b', jsonb_build_object('file', pg_temp.film(200)))))$$, 'P0001', 'needs_files', 'two starts are two files');
select extensions.throws_ok($$select pg_temp.did(120, 'send', jsonb_build_object('content', jsonb_build_object('file', pg_temp.film(200), 'b', jsonb_build_object('file', pg_temp.film(202)))))$$, 'P0001', 'needs_files', 'both of this reel');
select extensions.throws_ok($$select pg_temp.did(120, 'send', jsonb_build_object('content', jsonb_build_object('files', jsonb_build_array(pg_temp.id(200)))))$$, 'P0001', 'wrong_kind', 'a reel is not a set of pictures');
select extensions.is(pg_temp.did(121, 'send', jsonb_build_object('content', jsonb_build_object('file', pg_temp.film(200), 'seconds', 12.5, 'extra', 'x', 'b', jsonb_build_object('file', pg_temp.film(201), 'seconds', 11))))->>'stand', 'sent', 'two starts of one video go to the client');
select pg_temp.as_('a5');
select extensions.is(pg_temp.of(60)->>'title', 'Name 60', 'now they see it, by its name');
select extensions.is(pg_temp.of(60)->'given', 'null', 'and none of its words');
select extensions.is(pg_temp.of(60)->'cut'->'b', jsonb_build_object('file', pg_temp.film(201), 'seconds', 11), 'with its second start');
select extensions.is(pg_temp.of(60)->'cut' ? 'extra', false, 'and nothing else that was slipped in');
select extensions.is(public.next_file_open(pg_temp.id(201))->>'key', 'k201', 'both can be watched');
select extensions.is(public.next_press(pg_temp.id(122), 'answer', pg_temp.id(60), '1', jsonb_build_object('if_done', false, 'items', jsonb_build_array(jsonb_build_object('id', pg_temp.id(300), 'kind', 'note', 'text', 'Slower', 'line', pg_temp.id(201), 'spot', 3))))->>'stand', 'change', 'a note on the second start');
select extensions.is(pg_temp.of(60)->'notes'->0->>'on', pg_temp.id(201)::text, 'stands on it');
select pg_temp.as_('a1');
select public.next_type(pg_temp.id(123), jsonb_build_array(jsonb_build_object('reel', pg_temp.id(60), 'line', pg_temp.id(70), 'text', 'Another name', 'base', 1)));
select pg_temp.as_('a5');
select extensions.is(pg_temp.of(60)->>'title', 'Name 60', 'a name typed since is not theirs yet');
select pg_temp.as_('a1');
select extensions.is(pg_temp.did(124, 'send', jsonb_build_object('content', jsonb_build_object('file', pg_temp.film(201), 'changed', 'Slower')))->>'stand', 'sent', 'the next version');
select extensions.is(jsonb_array_length(pg_temp.of(60)->'cuts'), 2, 'every version is there to compare');
select extensions.is(pg_temp.of(60)->'cuts'->1->>'file', pg_temp.film(200), 'the first one last');
select pg_temp.as_('a5');
select extensions.is(pg_temp.of(60)->>'title', 'Another name', 'the client gets the name it has now');
select extensions.is(jsonb_array_length(pg_temp.of(60)->'cuts'), 2, 'and may look at both');
select pg_temp.as_('a1'); select pg_temp.did(125, 'take_back');
select pg_temp.as_('a5');
select extensions.is(jsonb_array_length(pg_temp.of(60)->'cuts'), 1, 'but not at one that was taken back');

-- Pictures.
select pg_temp.as_('a3');
select extensions.throws_ok($$select pg_temp.did(130, 'cut_try', jsonb_build_object('content', jsonb_build_object('files', '[]'::jsonb)), 63)$$, 'P0001', 'needs_files', 'a set has a picture in it');
select extensions.throws_ok($$select pg_temp.did(130, 'cut_try', jsonb_build_object('content', jsonb_build_object('files', jsonb_build_array(pg_temp.id(205)))), 63)$$, 'P0001', 'wrong_kind', 'and only pictures');
select extensions.is(pg_temp.did(131, 'cut_try', jsonb_build_object('content', jsonb_build_object('files', jsonb_build_array(pg_temp.id(204), pg_temp.id(203)))), 63)->>'n', '1', 'an editor shows a carousel to the team');
select pg_temp.as_('a5');
select extensions.is(pg_temp.of(63), null, 'the client hears nothing of a try');
select extensions.throws_ok($$select public.next_file_open(pg_temp.id(203))$$, 'P0001', 'not_found', 'nor sees a picture of it');
select pg_temp.as_('a1');
select pg_temp.did(132, 'send', jsonb_build_object('content', x->'try'->'content'), 63) from jsonb_array_elements(public.next_board()->'reels') x where x->>'id' = pg_temp.id(63)::text;
select pg_temp.as_('a5');
select extensions.is((select string_agg(x->>'name', ' ') from jsonb_array_elements(pg_temp.of(63)->'cut'->'files') x), 'f204 f203', 'then they do, in their order');
select extensions.is(public.next_press(pg_temp.id(133), 'yes', pg_temp.id(63), '1', '{}')->>'step', 'ready', 'and they say yes');
reset role;
select * from extensions.finish();
rollback;
