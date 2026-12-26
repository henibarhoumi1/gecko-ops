-- The new Gecko app, the day: the calendar, a face for everybody, and a video that finds its script.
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
create function pg_temp.cal(a text default '2027-01-01', b text default '2027-01-31') returns jsonb language sql as $$ select public.next_calendar(a::date, b::date) $$;
create function pg_temp.put(press int, d int, data jsonb) returns jsonb language sql as $$ select public.next_press(pg_temp.id(press), 'date', pg_temp.id(d), null, data) $$;
create function pg_temp.reel(n int) returns jsonb language sql as $$ select x from jsonb_array_elements(public.next_month(pg_temp.id(30))->'reels') x where x->>'id' = pg_temp.id(n)::text $$;
grant execute on all functions in schema pg_temp to authenticated, anon;
insert into g.seats (person_id, brand_id) values (pg_temp.id(3), pg_temp.id(20));
insert into g.months (id, brand_id, name) values (pg_temp.id(30), pg_temp.id(20), '2027-01');
insert into g.shoots (month_id, day, at, place) values (pg_temp.id(30), '2027-01-20', '09:30', 'Studio');
insert into g.money (month_id, dir, label, amount, opens) values (pg_temp.id(30), 'in', 'Deposit', 1500, 'shoot');
insert into g.leads (id, name, due, stage) values (pg_temp.id(40), 'Atelier', '2027-01-12', 'ready'), (pg_temp.id(41), 'Closed', '2027-01-12', 'lost');

-- ---------- the calendar ----------
set local role authenticated; select pg_temp.as_('a5');
select extensions.throws_ok($$select pg_temp.cal()$$, 'P0001', 'not_you', 'a client has no calendar of ours');
select extensions.throws_ok($$select pg_temp.put(100, 50, '{"title": "X", "day": "2027-01-05"}')$$, 'P0001', 'not_you', 'and writes nothing in it');
select pg_temp.as_('a3');
select extensions.throws_ok($$select pg_temp.put(101, 50, '{"title": "X", "day": "2027-01-05"}')$$, 'P0001', 'not_you', 'nor does an editor');
select pg_temp.as_('a2');
select extensions.lives_ok($$select pg_temp.put(102, 50, jsonb_build_object('title', 'Call', 'kind', 'meeting', 'day', '2027-01-05', 'at', '10:00', 'brand', pg_temp.id(20)))$$, 'the producer does');
select extensions.lives_ok($$select pg_temp.put(102, 50, '{"title": "Again", "day": "2027-01-06"}')$$, 'the same press twice');
select extensions.lives_ok($$select pg_temp.put(103, 51, '{"title": "Rent", "day": "2027-01-02"}')$$, 'and a date of no brand');
select extensions.is((select string_agg(concat_ws(' ', x->>'day', x->>'at', x->>'title'), ', ') from jsonb_array_elements(pg_temp.cal()->'dates') x), '2027-01-02 Rent, 2027-01-05 10:00 Call', 'counts once, in order');
select extensions.is(pg_temp.cal()->'shoots'->0->>'at', '09:30', 'with the shoots');
select extensions.is(pg_temp.cal()->'leads'->0->>'name' || jsonb_array_length(pg_temp.cal()->'leads'), 'Atelier1', 'the leads that are still open');
select extensions.is(pg_temp.cal()->'owed'->0->>'amount', '1500.000', 'and what is owed');
select extensions.throws_ok($$select pg_temp.put(104, 52, '{"title": " ", "day": "2027-01-05"}')$$, 'P0001', 'needs_words', 'a date has a name');
select extensions.throws_ok($$select pg_temp.put(105, 52, '{"title": "X", "day": "soon"}')$$, 'P0001', 'bad_call', 'and a day');
select extensions.throws_ok($$select pg_temp.cal('2027-01-01', '2029-01-01')$$, 'P0001', 'bad_call', 'nobody asks for years at once');
select pg_temp.as_('a3');
select extensions.is((select string_agg(x->>'title', ', ') from jsonb_array_elements(pg_temp.cal()->'dates') x), 'Call', 'an editor sees the days of their brands');
select extensions.is(pg_temp.cal() ?| array['leads', 'owed'], false, 'no leads, and no money');
select pg_temp.as_('a2');
select extensions.lives_ok($$select public.next_press(pg_temp.id(106), 'date_done', pg_temp.id(50), null)$$, 'done');
select extensions.is(pg_temp.cal()->'dates'->1->>'done', 'true', 'is done');
select extensions.lives_ok($$select public.next_press(pg_temp.id(107), 'undo', pg_temp.id(106), null)$$, 'or not');
select extensions.is(pg_temp.cal()->'dates'->1->>'done', 'false', 'after all');
select extensions.lives_ok($$select public.next_press(pg_temp.id(108), 'date_drop', pg_temp.id(51), null)$$, 'taken out');
select extensions.is(jsonb_array_length(pg_temp.cal()->'dates'), 1, 'is out');
select extensions.lives_ok($$select public.next_press(pg_temp.id(109), 'undo', pg_temp.id(108), null)$$, 'and back');
select extensions.is(jsonb_array_length(pg_temp.cal()->'dates'), 2, 'again');

-- ---------- a face ----------
select extensions.lives_ok($$select public.next_press(pg_temp.id(120), 'photo', pg_temp.id(2), null, '{"photo": "data:image/jpeg;base64,AAAA"}')$$, 'a photo of oneself');
select extensions.is(public.next_home()->'me'->>'photo', 'data:image/jpeg;base64,AAAA', 'is there');
select extensions.throws_ok($$select public.next_press(pg_temp.id(121), 'photo', pg_temp.id(1), null, '{"photo": "data:image/jpeg;base64,AAAA"}')$$, 'P0001', 'not_you', 'not of the founder');
select extensions.throws_ok($$select public.next_press(pg_temp.id(122), 'photo', pg_temp.id(2), null, '{"photo": "https://elsewhere.test/x.jpg"}')$$, 'P0001', 'bad_call', 'nor an address elsewhere');
select pg_temp.as_('a1');
select extensions.lives_ok($$select public.next_press(pg_temp.id(123), 'photo', pg_temp.id(1), null, '{"photo": "data:image/jpeg;base64,BBBB"}')$$, 'the founder sets his');
select extensions.is((select string_agg(coalesce(x->>'photo', '-'), ' ') from jsonb_array_elements(public.next_home()->'team') x), 'data:image/jpeg;base64,BBBB - data:image/jpeg;base64,AAAA', 'and sees everybody''s');
select pg_temp.as_('a5');
select extensions.is(public.next_home()->'host'->>'photo', 'data:image/jpeg;base64,BBBB', 'a client sees who they work with');
select extensions.is(public.next_home() ? 'team', false, 'and no one else');

-- ---------- a video and its script ----------
reset role;
insert into g.reels (id, month_id, brand_id, step, stand, pos, ok, on_table) values (pg_temp.id(60), pg_temp.id(30), pg_temp.id(20), 'edit', 'making', 'a', '{"idea": 1, "script": 2}', null), (pg_temp.id(61), pg_temp.id(30), pg_temp.id(20), 'edit', 'sent', 'b', '{}', 2), (pg_temp.id(62), pg_temp.id(30), pg_temp.id(20), 'shoot', 'making', 'c', '{}', null);
insert into g.lines (id, reel_id, kind, text, pos, by_id) values (pg_temp.id(70), pg_temp.id(60), 'title', 'The script', 'a', pg_temp.id(1)), (pg_temp.id(71), pg_temp.id(60), 'hook', 'Listen', 'b', pg_temp.id(1)), (pg_temp.id(72), pg_temp.id(61), 'title', 'V01', 'a', pg_temp.id(1)), (pg_temp.id(73), pg_temp.id(62), 'title', 'Not filmed', 'a', pg_temp.id(1));
insert into g.versions (reel_id, what, v, content, side, by_id, given) values (pg_temp.id(61), 'cut', 1, '{"file": "previews/1"}', 'gecko', pg_temp.id(1), true), (pg_temp.id(61), 'cut', 2, '{"file": "previews/2"}', 'gecko', pg_temp.id(1), true);
insert into g.items (id, reel_id, what, v, spot, kind, text, by_id) values (pg_temp.id(80), pg_temp.id(61), 'cut', 2, 3, 'note', 'Louder', pg_temp.id(5));
set local role authenticated; select pg_temp.as_('a3');
select extensions.throws_ok($$select public.next_press(pg_temp.id(130), 'join', pg_temp.id(60), null, jsonb_build_object('video', pg_temp.id(61)))$$, 'P0001', 'not_you', 'an editor doesn''t join them');
select pg_temp.as_('a1');
select extensions.throws_ok($$select public.next_press(pg_temp.id(131), 'join', pg_temp.id(62), null, jsonb_build_object('video', pg_temp.id(61)))$$, 'P0001', 'not_now', 'a reel that wasn''t filmed has no video');
select extensions.throws_ok($$select public.next_press(pg_temp.id(132), 'join', pg_temp.id(61), null, jsonb_build_object('video', pg_temp.id(60)))$$, 'P0001', 'not_now', 'a script isn''t a video');
select extensions.lives_ok($$select public.next_press(pg_temp.id(133), 'join', pg_temp.id(60), null, jsonb_build_object('video', pg_temp.id(61)))$$, 'a video finds its script');
select extensions.is(pg_temp.reel(60)->'cut'->>'v' || ' ' || (pg_temp.reel(60)->>'stand') || ' ' || (pg_temp.reel(60)->'notes'->0->>'text') || ' ' || (pg_temp.reel(60)->>'turn'), '2 sent Louder client', 'with its versions, what was said, and where it stands');
select extensions.is(pg_temp.reel(61), null, 'one reel, not two');
select pg_temp.as_('a5');
select extensions.is(public.next_may_watch('previews/2'), true, 'the client still watches it');
select pg_temp.as_('a1');
select extensions.lives_ok($$select public.next_press(pg_temp.id(134), 'undo', pg_temp.id(133), null)$$, 'taken apart');
select extensions.is(pg_temp.reel(61)->'cut'->>'v' || ' ' || (pg_temp.reel(60)->>'stand') || coalesce(pg_temp.reel(60)->'cut'->>'v', ''), '2 making', 'as they were');
select extensions.lives_ok($$select public.next_press(pg_temp.id(135), 'join', pg_temp.id(60), null, jsonb_build_object('video', pg_temp.id(61)))$$, 'and together again');

select * from extensions.finish();
rollback;
