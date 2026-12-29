-- The new Gecko app, the studio's book: people, places and gear, the days they are taken, and what a client is asked about them.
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
create function pg_temp.did(press int, what text, data jsonb default '{}', onn int default 700) returns jsonb language sql as $$ select public.next_press(pg_temp.id(press), what, pg_temp.id(onn), null, data) $$;
create function pg_temp.row(n int) returns jsonb language sql as $$ select x from jsonb_array_elements(public.next_list('book')->'items') x where x->>'id' = pg_temp.id(n)::text $$;
create function pg_temp.asked() returns jsonb language sql as $$ select public.next_month(pg_temp.id(30))->'asks' $$;
grant execute on all functions in schema pg_temp to authenticated, anon;

-- Who may write in it.
set local role authenticated;
select pg_temp.as_(null); select extensions.throws_ok($$select pg_temp.did(800, 'item', '{"kind": "person", "name": "Lina"}')$$, 'P0001', 'sign_in', 'nobody writes here');
select pg_temp.as_('a5'); select extensions.throws_ok($$select pg_temp.did(800, 'item', '{"kind": "person", "name": "Lina"}')$$, 'P0001', 'not_you', 'nor a client');
select pg_temp.as_('a3'); select extensions.throws_ok($$select pg_temp.did(800, 'item', '{"kind": "person", "name": "Lina"}')$$, 'P0001', 'not_you', 'nor an editor');
select extensions.throws_ok($$select public.next_list('book')$$, 'P0001', 'not_you', 'who reads nothing of it either');
select pg_temp.as_('a2');
select extensions.throws_ok($$select pg_temp.did(800, 'item', '{"kind": "castle", "name": "x"}')$$, 'P0001', 'bad_call', 'a thing is of a kind we know');
select extensions.throws_ok($$select pg_temp.did(800, 'item', '{"kind": "person", "phone": "1"}')$$, 'P0001', 'needs_words', 'somebody has a name');
select extensions.throws_ok($$select pg_temp.did(800, 'item', '{"kind": "person", "name": "Lina", "link": "javascript:alert(1)"}')$$, 'P0001', 'bad_call', 'a link is an address on the web');
select extensions.throws_ok($$select pg_temp.did(800, 'item', '{"kind": "person", "name": "Lina", "photo": "data:text/html;base64,AAAA"}')$$, 'P0001', 'bad_call', 'a photo is a picture');
select extensions.throws_ok($$select pg_temp.did(800, 'item', '{"kind": "person", "name": "Lina", "price": -5}')$$, 'P0001', 'bad_call', 'no price below nothing');
select extensions.throws_ok($$select pg_temp.did(800, 'item', '{"kind": "person", "name": "Lina", "rating": 6}')$$, 'P0001', 'bad_call', 'five at the most');
select extensions.throws_ok($$select pg_temp.did(800, 'item', '{"kind": "person", "name": "Lina", "busy": [{"from": "2027-02-02", "to": "2027-02-01"}]}')$$, 'P0001', 'bad_call', 'a stay ends after it starts');
select extensions.throws_ok($$select pg_temp.did(800, 'item', jsonb_build_object('kind', 'person', 'name', 'Lina', 'photos', jsonb_build_array(pg_temp.id(1))))$$, 'P0001', 'needs_files', 'and its pictures are its own');

select extensions.throws_ok($$select pg_temp.did(800, 'item', '{"kind": "person", "name": "Lina", "gender": "maybe"}')$$, 'P0001', 'bad_call', 'a word we know');
select extensions.throws_ok($$select pg_temp.did(800, 'item', '{"kind": "person", "name": "Lina", "is": ["model", "king"]}')$$, 'P0001', 'bad_call', 'each of them');
select extensions.throws_ok($$select pg_temp.did(800, 'item', '{"kind": "person", "name": "Lina", "works": ["http://x.test"]}')$$, 'P0001', 'bad_call', 'and links that are links');
select pg_temp.did(799, 'item', '{"kind": "person", "name": "Sana", "is": ["ugc", "model", "ugc"], "gender": "woman", "age": "25", "speaks": ["french"], "works": ["https://x.test/a"]}', 799);
select extensions.is(pg_temp.row(799)->'is', '["ugc", "model"]', 'more than one thing at once'); select pg_temp.did(798, 'item_drop', '{}', 799);

-- Written, changed, taken back.
select pg_temp.did(801, 'item', '{"kind": "person", "name": " Lina ", "role": "Actress", "phone": "00 000 001", "price": 250.5, "per": "day", "rating": 5, "note": "Always early", "secret": "x", "busy": [{"from": "2027-02-01"}], "photo": "data:image/jpeg;base64,AAAA"}');
select extensions.is(pg_temp.row(700)->>'name', 'Lina', 'she is in the book'); select extensions.is(pg_temp.row(700)->>'secret', null, 'and only what belongs there');
select extensions.is(pg_temp.row(700)->'busy', '[{"from": "2027-02-01", "to": "2027-02-01"}]', 'one day is a stay of one day');
select pg_temp.did(801, 'item', '{"kind": "person", "name": "Twice"}'); select extensions.is(pg_temp.row(700)->>'name', 'Lina', 'the same press twice is one press');
select pg_temp.did(802, 'item', '{"price": 300}'); select extensions.is(pg_temp.row(700)->>'phone', '00 000 001', 'one field changes, the rest stays');
select pg_temp.did(803, 'item', '{"rating": null}'); select extensions.is(pg_temp.row(700)->>'rating', null, 'and one can be emptied');
select extensions.throws_ok($$select pg_temp.did(804, 'undo', '{}', 802)$$, 'P0001', 'nothing_to_undo', 'not what somebody went on from');
select pg_temp.did(805, 'undo', '{}', 803); select extensions.is(pg_temp.row(700)->>'rating', '5', 'taken back');
select pg_temp.did(806, 'undo', '{}', 802); select extensions.is(pg_temp.row(700)->>'price', '250.500', 'and the one before it');
select extensions.throws_ok($$select pg_temp.did(807, 'item', '{"name": ""}')$$, 'P0001', 'needs_words', 'a name can''t be emptied');
select extensions.throws_ok($$select pg_temp.did(807, 'item', '{"kind": "place"}')$$, 'P0001', 'bad_call', 'a person stays a person');
select pg_temp.did(808, 'item_drop'); select extensions.is(pg_temp.row(700), null, 'set aside'); select pg_temp.did(809, 'item_back'); select extensions.is(pg_temp.row(700)->>'name', 'Lina', 'and back');
select pg_temp.did(810, 'item', '{"kind": "place", "name": "Studio Bleu", "price": 400, "address": "Behind the port"}', 701);
select extensions.is(jsonb_array_length(public.next_home()->'book'), 2, 'the first screen knows their names'); select extensions.unalike((public.next_home()->'book')::text, '%00 000 001%', 'and no more than that');

-- A day they are on is a day they are taken.
reset role; insert into g.days (id, day, place, by_id) values (pg_temp.id(300), g.today() + 5, 'studio bleu', pg_temp.id(2)); set local role authenticated;
select pg_temp.did(821, 'day_thing', jsonb_build_object('id', pg_temp.id(500), 'kind', 'who', 'name', 'Lina', 'book', pg_temp.id(700)), 300);
select extensions.is((select jsonb_agg(x->>'who' order by x->>'who') from jsonb_array_elements(public.next_list('book')->'shoots') x), jsonb_build_array(pg_temp.id(700), pg_temp.id(701)), 'she and the place are taken that day');

-- A client says yes to a person and a place, and reads what is meant for them.
select extensions.throws_ok($$select pg_temp.did(830, 'item', jsonb_build_object('kind', 'ask', 'who', pg_temp.id(700)), 710)$$, 'P0001', 'not_found', 'a question belongs to a month');
select extensions.throws_ok($$select pg_temp.did(830, 'item', jsonb_build_object('kind', 'ask', 'who', pg_temp.id(999), 'month', pg_temp.id(30)), 710)$$, 'P0001', 'not_found', 'and is about somebody');
select pg_temp.did(831, 'item', jsonb_build_object('kind', 'ask', 'who', pg_temp.id(700), 'month', pg_temp.id(30), 'words', 'For the morning reel', 'state', 'yes'), 710);
select extensions.is(pg_temp.asked()->0->>'state', null, 'nobody answers for the client');
select extensions.throws_ok($$select pg_temp.did(832, 'ask_answer', '{"state": "yes"}', 710)$$, 'P0001', 'not_you', 'not even with their own press');
select pg_temp.as_('a5');
select extensions.is(pg_temp.asked()->0->>'name', 'Lina', 'the client reads who'); select extensions.is(pg_temp.asked()->0->>'photo', 'data:image/jpeg;base64,AAAA', 'and sees her');
select extensions.unalike(public.next_month(pg_temp.id(30))::text, '%00 000 001%', 'without her phone'); select extensions.unalike(public.next_month(pg_temp.id(30))::text, '%250%', 'her price'); select extensions.unalike(public.next_month(pg_temp.id(30))::text, '%Always early%', 'or our notes');
select extensions.is(jsonb_array_length(public.next_home()->'asks'), 1, 'it waits on their first screen'); select extensions.is(public.next_home()->'book', null, 'which has no book');
select extensions.throws_ok($$select pg_temp.did(833, 'ask_answer', '{"state": "perhaps"}', 710)$$, 'P0001', 'bad_call', 'yes or no');
select pg_temp.did(834, 'ask_answer', '{"state": "no", "answer": "Somebody older"}', 710); select extensions.is(pg_temp.asked()->0->>'answer', 'Somebody older', 'they answer');
select pg_temp.did(835, 'undo', '{}', 834); select extensions.is(pg_temp.asked()->0->>'state', null, 'and can take it back');
select pg_temp.did(836, 'ask_answer', '{"state": "yes"}', 710);
select extensions.throws_ok($$select pg_temp.did(837, 'item', '{"words": "x"}', 710)$$, 'P0001', 'not_you', 'they never write the question');
reset role; insert into g.things (id, kind, brand_id, month_id, data, by_id) values (pg_temp.id(711), 'ask', pg_temp.id(21), pg_temp.id(31), jsonb_build_object('who', pg_temp.id(700)), pg_temp.id(1)); set local role authenticated;
select extensions.throws_ok($$select pg_temp.did(838, 'ask_answer', '{"state": "yes"}', 711)$$, 'P0001', 'not_found', 'nor answer another brand''s');
select pg_temp.as_('a2'); select extensions.is(public.next_home()->'asks'->0->>'by', 'Somebody', 'Gecko reads who said it');
select pg_temp.did(839, 'item', '{"words": "And for the evening?"}', 710); select extensions.is(pg_temp.asked()->0->>'state', null, 'asked in other words, it is open again');
select pg_temp.as_('a3'); select extensions.is(pg_temp.asked(), '[]', 'an editor reads none of it');
-- Her photo, once she is asked about, and not before.
reset role; insert into g.files (id, kind, on_id, name, type, size, store, key, by_id, done_at) values (pg_temp.id(900), 'photo', pg_temp.id(700), 'a.jpg', 'image/jpeg', 5, 'shelf', 'photo/a', pg_temp.id(1), now()), (pg_temp.id(901), 'photo', pg_temp.id(701), 'b.jpg', 'image/jpeg', 5, 'shelf', 'photo/b', pg_temp.id(1), now()); set local role authenticated;
select pg_temp.as_('a5'); select extensions.is(public.next_file_open(pg_temp.id(900))->>'key', 'photo/a', 'the client opens her photo'); select extensions.throws_ok($$select public.next_file_open(pg_temp.id(901))$$, 'P0001', 'not_found', 'and not one of a place nobody asked them about');

reset role; set local role anon; select pg_temp.as_(null); select extensions.throws_ok($$select public.next_list('book')$$, '42501', null, 'the door is shut to whoever isn''t signed in');
select * from extensions.finish();
rollback;
