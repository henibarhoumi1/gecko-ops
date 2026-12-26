-- The new Gecko app, after the shoot: whose hands a video is in, by when, and a look inside Gecko before the client's.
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
create function pg_temp.card(n int) returns jsonb language sql as $$ select x from jsonb_array_elements(public.next_board()->'reels') x where x->>'id' = pg_temp.id(n)::text $$;
create function pg_temp.did(press int, what text, data jsonb default '{}', reel int default 60) returns jsonb language sql as $$ select public.next_press(pg_temp.id(press), what, pg_temp.id(reel), null, data) $$;
create function pg_temp.film(f text, reel int default 60) returns jsonb language sql as $$ select jsonb_build_object('content', jsonb_build_object('file', 'cuts/' || pg_temp.id(reel) || '/' || f, 'seconds', 20, 'changed', '')) $$;
grant execute on all functions in schema pg_temp to authenticated, anon;
insert into g.people (id, user_id, name, side, role) values (pg_temp.id(4), '00000000-0000-4000-8000-0000000000a4', 'Second editor', 'gecko', 'editor');
insert into g.months (id, brand_id, name) values (pg_temp.id(30), pg_temp.id(20), '2027-01');
insert into g.reels (id, month_id, brand_id, step, stand, pos) values (pg_temp.id(60), pg_temp.id(30), pg_temp.id(20), 'edit', 'making', 'a'), (pg_temp.id(61), pg_temp.id(30), pg_temp.id(20), 'script', 'making', 'b');
insert into g.lines (id, reel_id, kind, text, pos, by_id) values (pg_temp.id(70), pg_temp.id(60), 'title', 'The first', 'a', pg_temp.id(1)), (pg_temp.id(71), pg_temp.id(61), 'title', 'Not filmed', 'a', pg_temp.id(1));

set local role authenticated; select pg_temp.as_('a5');
select extensions.throws_ok($$select public.next_board()$$, 'P0001', 'not_you', 'a client sees no board');
select extensions.throws_ok($$select pg_temp.did(100, 'cut_start')$$, 'P0001', 'not_you', 'and starts nothing');
select pg_temp.as_('a3');
select extensions.is(jsonb_array_length(public.next_board()->'reels'), 0, 'an editor sees the brands given to them: none yet');
select extensions.throws_ok($$select pg_temp.did(101, 'cut_start')$$, 'P0001', 'not_found', 'and nothing of the others');
select pg_temp.as_('a2');
select extensions.is(jsonb_array_length(public.next_board()->'reels'), 1, 'the board begins after the shoot');
select extensions.is(pg_temp.did(102, 'cut_plan', jsonb_build_object('editor', pg_temp.id(3), 'due', '2027-01-20'))->>'seat', 'true', 'the producer gives it to an editor, who now sees the brand');
select extensions.is(pg_temp.did(102, 'cut_plan', jsonb_build_object('editor', pg_temp.id(3), 'due', '2027-01-20'))->>'seat', 'true', 'the same press twice says the same');
select extensions.throws_ok($$select pg_temp.did(103, 'cut_plan', jsonb_build_object('editor', pg_temp.id(5)))$$, 'P0001', 'not_found', 'not to a client');
select extensions.throws_ok($$select pg_temp.did(104, 'cut_plan', '{"due": "soon"}')$$, 'P0001', 'bad_call', 'and by a real day');
select extensions.is(public.next_calendar('2027-01-01', '2027-01-31')->'cuts'->0->>'title', 'The first', 'the day is in the calendar');
select extensions.is(pg_temp.did(105, 'cut_plan', '{"due": "2027-01-21"}')->>'editor', pg_temp.id(3)::text, 'another day, the same editor');

select pg_temp.as_('a3');
select extensions.is(pg_temp.card(60)->>'mine', 'true', 'it is theirs');
select extensions.throws_ok($$select pg_temp.did(110, 'cut_plan', '{"due": "2027-02-21"}')$$, 'P0001', 'not_you', 'an editor doesn''t move the day');
select extensions.lives_ok($$select pg_temp.did(111, 'cut_start')$$, 'they start');
select extensions.is(pg_temp.card(60)->>'started' is not null, true, 'and it shows');
select extensions.is(public.next_may_try(pg_temp.id(60) || '/a.mp4'), true, 'they may put its video on the shelf');
select extensions.is(public.next_may_try(pg_temp.id(61) || '/a.mp4'), false, 'not one of a reel that wasn''t filmed');
select extensions.is(public.next_may_try('../a.mp4'), false, 'nor anywhere else');
select extensions.throws_ok($$select pg_temp.did(112, 'cut_try', pg_temp.film('a.mp4', 61))$$, 'P0001', 'needs_files', 'a try is a video of this reel');
select extensions.lives_ok($$select pg_temp.did(113, 'cut_try', pg_temp.film('a.mp4'))$$, 'a first try');
select extensions.is(pg_temp.card(60)->'try'->>'n', '1', 'is on the board');
select extensions.throws_ok($$select pg_temp.did(114, 'cut_back', jsonb_build_object('try', pg_temp.id(113), 'text', 'Good'))$$, 'P0001', 'not_you', 'nobody checks their own work');
select extensions.throws_ok($$select public.next_press(pg_temp.id(115), 'send', pg_temp.id(60), null, pg_temp.film('a.mp4'))$$, 'P0001', 'not_you', 'nor sends it to a client');

reset role; insert into g.seats (person_id, brand_id) values (pg_temp.id(4), pg_temp.id(20));
set local role authenticated; select pg_temp.as_('a4');
select extensions.throws_ok($$select pg_temp.did(116, 'cut_try', pg_temp.film('b.mp4'))$$, 'P0001', 'not_you', 'another editor leaves it alone');
select pg_temp.as_('a5');
select extensions.is(public.next_may_watch('cuts/' || pg_temp.id(60) || '/a.mp4'), false, 'the client can''t watch a try');
select extensions.is(public.next_month(pg_temp.id(30))::text like '%a.mp4%', false, 'nor read that there is one');
select pg_temp.as_('a1');
select extensions.is(public.next_may_watch('cuts/' || pg_temp.id(60) || '/a.mp4'), true, 'the founder can');
select extensions.throws_ok($$select pg_temp.did(120, 'cut_back', jsonb_build_object('try', pg_temp.id(113), 'text', ' '))$$, 'P0001', 'needs_words', 'not yet has a reason');
select extensions.lives_ok($$select pg_temp.did(121, 'cut_back', jsonb_build_object('try', pg_temp.id(113), 'text', 'Shorter start'))$$, 'not yet');
select extensions.is(pg_temp.card(60)->'try'->>'back', 'Shorter start', 'and why');
select extensions.throws_ok($$select pg_temp.did(122, 'cut_back', jsonb_build_object('try', pg_temp.id(113), 'text', 'Again'))$$, 'P0001', 'not_now', 'once');
select pg_temp.as_('a3');
select extensions.lives_ok($$select pg_temp.did(123, 'cut_try', pg_temp.film('c.mp4'))$$, 'a second try');
select pg_temp.as_('a1');
select extensions.lives_ok($$select public.next_press(pg_temp.id(124), 'send', pg_temp.id(60), null, pg_temp.film('c.mp4'))$$, 'the founder sends it');
select extensions.is(pg_temp.card(60)->>'stand' || ' ' || (pg_temp.card(60)->>'v') || coalesce(pg_temp.card(60)->>'try', ''), 'sent 1', 'the client gets version 1, whatever it took');
select extensions.throws_ok($$select pg_temp.did(125, 'cut_start')$$, 'P0001', 'not_now', 'nobody cuts what the client is watching');
select pg_temp.as_('a5');
select extensions.is(public.next_may_watch('cuts/' || pg_temp.id(60) || '/c.mp4'), true, 'and the client watches it');
select extensions.is(public.next_month(pg_temp.id(30))::text ~ 'Shorter start|cut_try|cut_plan|cut_back', false, 'without a word of what was said inside');

select * from extensions.finish();
rollback;
