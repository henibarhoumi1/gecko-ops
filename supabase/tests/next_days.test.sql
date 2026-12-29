-- The new Gecko app, shoots: a day of three brands, two phones, a wrap, the crew's link, and who sees what.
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
insert into g.brands (id, name) select pg_temp.id(20 + n), 'Maison ' || n from generate_series(0, 2) n;
insert into g.seats (person_id, brand_id) values (pg_temp.id(5), pg_temp.id(20)), (pg_temp.id(3), pg_temp.id(20));
insert into g.months (id, brand_id, name) select pg_temp.id(30 + n), pg_temp.id(20 + n), '2027-01' from generate_series(0, 2) n;
insert into g.money (id, month_id, dir, label, amount, opens) values (pg_temp.id(40), pg_temp.id(31), 'in', 'deposit', 100, 'shoot');
insert into g.reels (id, month_id, brand_id, kind, step, stand, pos) values (pg_temp.id(60), pg_temp.id(30), pg_temp.id(20), 'reel', 'shoot', 'making', 'a'), (pg_temp.id(61), pg_temp.id(31), pg_temp.id(21), 'reel', 'shoot', 'making', 'a'),
  (pg_temp.id(62), pg_temp.id(32), pg_temp.id(22), 'photos', 'idea', 'making', 'a'), (pg_temp.id(63), pg_temp.id(30), pg_temp.id(20), 'carousel', 'idea', 'making', 'b'), (pg_temp.id(64), pg_temp.id(30), pg_temp.id(20), 'reel', 'edit', 'making', 'c');
insert into g.lines (id, reel_id, kind, text, pos, by_id) select pg_temp.id(100 + n), pg_temp.id(n), 'title', 'Name ' || n, 'a', pg_temp.id(1) from generate_series(60, 64) n;
insert into g.lines (id, reel_id, kind, text, pos, about, by_id) values (pg_temp.id(170), pg_temp.id(60), 'see', 'The jar', 'b', '{"where": "Kitchen", "alts": ["x"]}', pg_temp.id(1)), (pg_temp.id(171), pg_temp.id(60), 'say', 'Four.', 'c', '{}', pg_temp.id(1)),
  (pg_temp.id(172), pg_temp.id(60), 'note', 'She is hard to please', 'd', '{}', pg_temp.id(1)), (pg_temp.id(173), pg_temp.id(61), 'see', 'A chair', 'b', '{}', pg_temp.id(1));
create function pg_temp.did(press int, what text, data jsonb default '{}', onn int default 300) returns jsonb language sql as $$ select public.next_press(pg_temp.id(press), what, pg_temp.id(onn), null, data) $$;
create function pg_temp.d() returns jsonb language sql as $$ select public.next_day(pg_temp.id(300)) $$;
create function pg_temp.mark(n int) returns jsonb language sql as $$ select x - 'at' - 'shot' from jsonb_array_elements(public.next_day(pg_temp.id(300))->'marks') x where x->>'shot' = pg_temp.id(n)::text $$;
create function pg_temp.reels(variadic n int[]) returns jsonb language sql as $$ select jsonb_build_object('reels', jsonb_agg(pg_temp.id(x) order by o)) from unnest(n) with ordinality y(x, o) $$;
create function pg_temp.min(n int) returns text language sql as $$ select (now() - make_interval(mins => n))::text $$;
grant execute on all functions in schema pg_temp to authenticated, anon;

-- Whose it is.
set local role authenticated;
select pg_temp.as_(null); select extensions.throws_ok($$select pg_temp.did(400, 'day', '{"day": "2027-01-10"}')$$, 'P0001', 'sign_in', 'nobody plans a day');
select pg_temp.as_('a5'); select extensions.throws_ok($$select pg_temp.did(400, 'day', '{"day": "2027-01-10"}')$$, 'P0001', 'not_you', 'nor a client');
select pg_temp.as_('a3'); select extensions.throws_ok($$select pg_temp.did(400, 'day', '{"day": "2027-01-10"}')$$, 'P0001', 'not_you', 'nor an editor');
select pg_temp.as_('a2');
select extensions.throws_ok($$select pg_temp.did(400, 'day', '{"title": "x"}')$$, 'P0001', 'bad_call', 'a shoot has a day');
select extensions.throws_ok($$select pg_temp.did(400, 'day', '{"day": "2027-01-10", "map": "javascript:alert(1)"}')$$, 'P0001', 'bad_call', 'a map is an address on the web');
select extensions.throws_ok($$select pg_temp.did(400, 'day', '{"day": "tomorrow"}')$$, 'P0001', 'bad_call', 'and a real day');
select extensions.throws_ok($$select pg_temp.did(400, 'day_reels', pg_temp.reels(60))$$, 'P0001', 'not_found', 'a day that isn''t there');
select extensions.is(pg_temp.did(401, 'day', '{"day": "2027-01-10", "at": "08:00", "until": "17:00", "place": "Studio Bleu"}')->>'at', '08:00', 'a day is planned');
select pg_temp.did(401, 'day', '{"day": "2027-01-10", "at": "09:00"}');
select extensions.is(pg_temp.d()->>'at', '08:00', 'the same press twice is one press');
select pg_temp.did(402, 'day', '{"place": "Studio Vert"}');
select extensions.is(pg_temp.d()->>'at', '08:00', 'one thing changes, the rest stays');
select pg_temp.did(403, 'undo', '{}', 402);
select extensions.is(pg_temp.d()->>'place', 'Studio Bleu', 'and it can be undone');
select extensions.throws_ok($$select pg_temp.did(404, 'undo', '{}', 402)$$, 'P0001', 'nothing_to_undo', 'once');

-- Its reels, from three brands.
select extensions.throws_ok($$select pg_temp.did(410, 'day_reels', pg_temp.reels(60, 63))$$, 'P0001', 'not_found', 'a carousel isn''t filmed');
select pg_temp.did(411, 'day_reels', pg_temp.reels(60, 61, 62));
select extensions.is(pg_temp.d()->'brands', to_jsonb(array[pg_temp.id(20), pg_temp.id(21), pg_temp.id(22)]), 'three brands, in their order');
select pg_temp.did(412, 'day_reels', pg_temp.reels(61)); select extensions.is(pg_temp.d()->>'reels', '1', 'only one');
select pg_temp.did(413, 'undo', '{}', 412); select extensions.is(pg_temp.d()->>'reels', '3', 'and three again');
select extensions.is(jsonb_array_length(pg_temp.d()->'script'->0->'lines'), 3, 'with their lines, and not the note');
select extensions.is(pg_temp.d()->'told'->1->>'open', 'false', 'it says whose deposit isn''t in');
select extensions.is((select count(*)::int from jsonb_array_elements(public.next_home()->'days')), 1, 'the day is on the first screen');

-- Who, what to bring, more shots, what it costs.
select pg_temp.did(420, 'day_thing', jsonb_build_object('id', pg_temp.id(500), 'kind', 'who', 'name', 'Camera', 'phone', '00 000 001', 'at', '07:30'));
select pg_temp.did(421, 'day_thing', jsonb_build_object('id', pg_temp.id(501), 'kind', 'who', 'name', 'Contact', 'phone', '00 000 002', 'show', true));
select pg_temp.did(422, 'day_thing', jsonb_build_object('id', pg_temp.id(502), 'kind', 'cost', 'label', 'Studio', 'amount', 300, 'secret', 'x'));
select pg_temp.did(423, 'day_thing', jsonb_build_object('id', pg_temp.id(503), 'kind', 'shot', 'what', 'broll', 'text', 'Hands', 'brand', pg_temp.id(20)));
select pg_temp.did(424, 'day_thing', jsonb_build_object('id', pg_temp.id(504), 'kind', 'gear', 'text', 'Tripod'));
select extensions.is((select x->>'secret' from jsonb_array_elements(pg_temp.d()->'things') x where x->>'kind' = 'cost'), null, 'only what belongs in a thing is kept');
select extensions.throws_ok($$select pg_temp.did(425, 'day_thing', jsonb_build_object('id', pg_temp.id(505), 'kind', 'cost', 'label', 'x', 'amount', -1))$$, 'P0001', 'bad_call', 'no cost below nothing');
select extensions.throws_ok($$select pg_temp.did(425, 'day_thing', jsonb_build_object('id', pg_temp.id(505), 'kind', 'cost', 'label', 'x'))$$, 'P0001', 'bad_call', 'nor without its amount');
select extensions.throws_ok($$select pg_temp.did(425, 'day_thing', jsonb_build_object('id', pg_temp.id(504), 'kind', 'cost', 'label', 'x', 'amount', 1))$$, 'P0001', 'bad_call', 'a thing stays what it is');
select pg_temp.did(426, 'day_thing', jsonb_build_object('id', pg_temp.id(504), 'kind', 'gear', 'gone', true));
select extensions.is(jsonb_array_length(pg_temp.d()->'things'), 4, 'one set aside'); select pg_temp.did(427, 'undo', '{}', 426);
select extensions.is(jsonb_array_length(pg_temp.d()->'things'), 5, 'and back');

-- On set. Two phones on one shot, one of them late.
select pg_temp.did(430, 'shot', jsonb_build_object('shot', pg_temp.id(170), 'state', 'again', 'at_time', pg_temp.min(50)));
select extensions.is(pg_temp.d()->>'state', 'on', 'the first shot starts the day');
select pg_temp.as_('a1'); select pg_temp.did(431, 'shot', jsonb_build_object('shot', pg_temp.id(170), 'state', 'got', 'at_time', pg_temp.min(10)));
select pg_temp.as_('a2'); select pg_temp.did(432, 'shot', jsonb_build_object('shot', pg_temp.id(170), 'state', 'again', 'at_time', pg_temp.min(30)));
select extensions.is(pg_temp.mark(170), '{"state": "got", "takes": 3, "who": "Founder"}', 'the later press counts, and every take is counted');
select pg_temp.did(432, 'shot', jsonb_build_object('shot', pg_temp.id(170), 'state', 'again', 'at_time', pg_temp.min(30)));
select extensions.is(pg_temp.mark(170)->>'takes', '3', 'sent twice, counted once');
select extensions.throws_ok($$select pg_temp.did(433, 'shot', jsonb_build_object('shot', pg_temp.id(999), 'state', 'got'))$$, 'P0001', 'not_found', 'a shot is something');
select pg_temp.did(434, 'shot', jsonb_build_object('shot', pg_temp.id(62), 'state', 'got')); select extensions.is(pg_temp.mark(62)->>'state', 'got', 'a reel without lines is a shot');
select pg_temp.did(435, 'undo', '{}', 434); select extensions.is(pg_temp.mark(62)->>'state', '', 'and can be taken back');
select pg_temp.did(436, 'shot', jsonb_build_object('shot', pg_temp.id(503), 'state', 'got')); select extensions.is(pg_temp.mark(503)->>'state', 'got', 'so is a shot added to the day');
select pg_temp.did(437, 'day_reels', pg_temp.reels(61, 62)); select pg_temp.did(438, 'shot', jsonb_build_object('shot', pg_temp.id(170), 'state', 'got'));
select extensions.is(pg_temp.mark(170)->>'takes', '4', 'filmed after the reel left the plan: filmed all the same'); select pg_temp.did(439, 'day_reels', pg_temp.reels(60, 61, 62));
select pg_temp.did(440, 'shot_note', jsonb_build_object('shot', pg_temp.id(170), 'text', 'Take two, the steam')); select pg_temp.did(441, 'shot_note', jsonb_build_object('shot', pg_temp.id(170), 'text', 'Oops')); select pg_temp.did(442, 'undo', '{}', 441);
select extensions.is(jsonb_array_length(pg_temp.d()->'notes'), 1, 'one note stays');
select pg_temp.did(443, 'shot_note', jsonb_build_object('shot', pg_temp.id(170), 'id', pg_temp.id(440), 'gone', true)); select extensions.is(jsonb_array_length(pg_temp.d()->'notes'), 0, 'a note can be taken away');
select extensions.throws_ok($$select pg_temp.did(444, 'shot_note', jsonb_build_object('shot', pg_temp.id(170), 'id', pg_temp.id(440), 'gone', true))$$, 'P0001', 'not_found', 'once');
select pg_temp.did(445, 'undo', '{}', 443); select extensions.is(pg_temp.d()->'notes'->0->>'text', 'Take two, the steam', 'and come back');
select pg_temp.did(446, 'shot', jsonb_build_object('shot', pg_temp.id(170), 'state', 'again', 'takes', 3)); select extensions.is(pg_temp.mark(170)->>'state' || (pg_temp.mark(170)->>'takes'), 'again3', 'a press taken back, long after, is one try less');
select pg_temp.did(447, 'shot', jsonb_build_object('shot', pg_temp.id(170), 'state', 'got', 'takes', 99)); select extensions.is(pg_temp.mark(170)->>'takes', '3', 'and never one more');
select pg_temp.as_('a3'); select extensions.is((select x->'set'->0->>'text' from jsonb_array_elements(public.next_month(pg_temp.id(30))->'reels') x where x->>'id' = pg_temp.id(60)::text), 'Take two, the steam', 'the editor finds it beside the video');
select extensions.throws_ok($$select pg_temp.d()$$, 'P0001', 'not_you', 'and not the day'); select extensions.is(public.next_home()->'days', null, 'nor the days');
select pg_temp.as_('a5'); select extensions.throws_ok($$select pg_temp.d()$$, 'P0001', 'not_you', 'a client reads no plan'); select extensions.unalike(public.next_month(pg_temp.id(30))::text, '%the steam%', 'nor what was said on set');
select extensions.is(public.next_home()->'days', null, 'nor the days');

-- The crew's link.
select pg_temp.as_('a2');
select extensions.throws_ok($$select pg_temp.did(450, 'day_link', '{"code": "short"}')$$, 'P0001', 'bad_call', 'a link nobody can guess');
select pg_temp.did(451, 'day_link', '{"code": "abcdefghjkmnpqrstuvwx234"}');
reset role; set local role anon; select pg_temp.as_(null);
select extensions.is(public.crew_day('abcdefghjkmnpqrstuvwx234')->>'place', 'Studio Bleu', 'the crew reads the day, with no account');
select extensions.unalike(public.crew_day('abcdefghjkmnpqrstuvwx234')::text, '%00 000 001%', 'without the phones');
select extensions.alike(public.crew_day('abcdefghjkmnpqrstuvwx234')::text, '%00 000 002%', 'but the one to call');
select extensions.unalike(public.crew_day('abcdefghjkmnpqrstuvwx234')::text, '%amount%', 'without the money');
select extensions.unalike(public.crew_day('abcdefghjkmnpqrstuvwx234')::text, '%the steam%', 'without what is said for the edit');
select extensions.unalike(public.crew_day('abcdefghjkmnpqrstuvwx234')::text, '%hard to please%', 'nor the notes on a script');
select extensions.is(public.crew_day('abcdefghjkmnpqrstuvwx235'), null, 'another link opens nothing');
select extensions.throws_ok($$select public.next_day(pg_temp.id(300))$$, '42501', null, 'and the door of the office is shut');
reset role; update g.days set day = g.today() - 3 where id = pg_temp.id(300); set local role anon;
select extensions.is(public.crew_day('abcdefghjkmnpqrstuvwx234'), null, 'three days later it is over');
reset role; update g.days set day = '2027-01-10' where id = pg_temp.id(300); set local role authenticated;

-- The calendar says it once.
select pg_temp.as_('a2'); select pg_temp.did(455, 'shoot', '{"day": "2027-01-10", "at": "10:00"}', 30); select pg_temp.did(456, 'shoot', '{"day": "2027-01-11"}', 31);
select extensions.is(jsonb_array_length(public.next_calendar('2027-01-01', '2027-01-31')->'days'), 1, 'the day is there');
select extensions.is(public.next_calendar('2027-01-01', '2027-01-31')->'shoots'->0->>'day', '2027-01-11', 'a client''s date that is the same day is behind it, another one is not');
select extensions.is(jsonb_array_length(public.next_calendar('2027-01-01', '2027-01-31')->'shoots'), 1, 'and only that');
select pg_temp.as_('a3'); select extensions.is(jsonb_array_length(public.next_calendar('2027-01-01', '2027-01-31')->'shoots'), 1, 'an editor sees the date of their brand'); select extensions.is(public.next_calendar('2027-01-01', '2027-01-31')->'days', null, 'and no plan');

-- The wrap.
select pg_temp.as_('a2');
select pg_temp.did(460, 'day_state', jsonb_build_object('state', 'wrapped') || jsonb_build_object('filmed', pg_temp.reels(60, 61, 62, 64)->'reels'));
select extensions.is(pg_temp.d()->>'state', 'wrapped', 'the day is wrapped');
select extensions.is((select array_agg(x->>'step') from jsonb_array_elements(pg_temp.d()->'script') x), array['edit', 'edit', 'edit'], 'what was filmed is with the edit, whatever its deposit');
select pg_temp.did(460, 'day_state', '{"state": "wrapped"}');
reset role; select extensions.is((select count(*)::int from g.events where data->>'day' = pg_temp.id(300)::text), 3, 'each of them once, and not the one that was there already');
set local role authenticated; select pg_temp.did(461, 'cut_start', '{}', 61);
select pg_temp.did(462, 'undo', '{}', 460);
select extensions.is((select array_agg(x->>'step') from jsonb_array_elements(pg_temp.d()->'script') x), array['shoot', 'edit', 'idea'], 'undone, but for the one somebody went on with');
select extensions.is(pg_temp.d()->>'state', 'on', 'and the day is running again');
select extensions.lives_ok($$select pg_temp.did(463, 'filmed', '{}', 60)$$, 'the reel goes on from there as before');

-- Set aside, and back.
select pg_temp.did(470, 'day_drop'); select extensions.throws_ok($$select pg_temp.d()$$, 'P0001', 'not_found', 'a day set aside');
select pg_temp.did(471, 'undo', '{}', 470); select extensions.is(pg_temp.d()->>'place', 'Studio Bleu', 'comes back whole');
reset role;
select extensions.is((select count(*)::int from pg_tables where schemaname = 'g' and tablename like 'day%' and not rowsecurity), 0, 'every table is shut');
select * from extensions.finish();
rollback;
