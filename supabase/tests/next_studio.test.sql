-- The new Gecko app: a page per brand, what the website writes, and tasks.
begin;
create extension if not exists pgtap with schema extensions;
select extensions.no_plan();

insert into auth.users (id, aud, role, email, encrypted_password, email_confirmed_at, raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
select ('00000000-0000-4000-8000-0000000000' || n)::uuid, 'authenticated', 'authenticated', n || '@next.test', '', now(), '{}', '{}', now(), now()
from unnest(array['a1', 'a2', 'a3', 'a5']) n;
insert into public.workspaces (id, name, created_at) values ('10000000-0000-4000-8000-0000000000a1', 'Next studio', '2000-01-01');
insert into public.workspace_members (workspace_id, member_id, user_id, email, display_name, role) values
  ('10000000-0000-4000-8000-0000000000a1', 'founder', '00000000-0000-4000-8000-0000000000a1', 'a1@next.test', 'Founder', 'founder');

create function pg_temp.as_(n text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', case when n is null then '' else '00000000-0000-4000-8000-0000000000' || n end, true),
         set_config('request.jwt.claims', case when n is null then '' else format('{"sub":"00000000-0000-4000-8000-0000000000%s","role":"authenticated"}', n) end, true);
$$;
create function pg_temp.id(n int) returns uuid language sql immutable as $$ select ('30000000-0000-4000-8000-' || lpad(n::text, 12, '0'))::uuid $$;
insert into g.people (id, user_id, name, side, role) values
  (pg_temp.id(1), '00000000-0000-4000-8000-0000000000a1', 'Founder', 'gecko', 'founder'), (pg_temp.id(2), '00000000-0000-4000-8000-0000000000a2', 'Producer', 'gecko', 'producer'), (pg_temp.id(3), '00000000-0000-4000-8000-0000000000a3', 'Editor', 'gecko', 'editor'),
  (pg_temp.id(5), '00000000-0000-4000-8000-0000000000a5', 'Client', 'client', null);
insert into g.brands (id, name) select pg_temp.id(20 + n), 'Maison ' || n from generate_series(0, 1) n;
insert into g.seats (person_id, brand_id) values (pg_temp.id(5), pg_temp.id(20)), (pg_temp.id(3), pg_temp.id(20));
insert into g.months (id, brand_id, name) select pg_temp.id(30 + n), pg_temp.id(20 + n), '2027-01' from generate_series(0, 1) n;
insert into g.leads (id, name, niche, phone, email, ig, who, area, stage, due) values (pg_temp.id(50), 'Maison 0', 'Candles', '+000 20 111 222', '', '@maison0', 'Yasmine', 'La Marsa', 'proposal', g.today() + 5), (pg_temp.id(51), 'Atelier', 'Clay', '', 'hello@atelier.test', '', '', '', 'waiting', g.today() + 9);
insert into g.offers (id, brand_id, code, title, file, price, deposit, by_id, lead_id) values (pg_temp.id(60), pg_temp.id(20), 'maison-0-abcdef', 'Offer', 'x', 100, 50, pg_temp.id(1), pg_temp.id(50));
create function pg_temp.did(press int, what text, data jsonb default '{}', onn int default 700) returns jsonb language sql as $$ select public.next_press(pg_temp.id(press), what, pg_temp.id(onn), null, data) $$;
create function pg_temp.page(n int default 20) returns jsonb language sql as $$ select public.next_list('brand ' || pg_temp.id(n)) $$;
create function pg_temp.tasks() returns jsonb language sql as $$ select coalesce(jsonb_agg(x->>'title' order by x->>'title'), '[]') from jsonb_array_elements(public.next_list('tasks')->'items') x $$;
create function pg_temp.day() returns date language sql security definer as $$ select g.today() $$;
grant execute on all functions in schema pg_temp to authenticated, anon;

-- A brand.
set local role authenticated;
select pg_temp.as_(null); select extensions.throws_ok($$select public.next_list('brands')$$, 'P0001', 'sign_in', 'nobody reads the brands'); select extensions.throws_ok($$select public.next_web()$$, 'P0001', 'sign_in', 'nor the website');
select pg_temp.as_('a5'); select extensions.throws_ok($$select pg_temp.page()$$, 'P0001', 'not_you', 'a client has no page of brands'); select extensions.throws_ok($$select public.next_web()$$, 'P0001', 'not_you', 'and no website');
select pg_temp.as_('a3'); select extensions.throws_ok($$select pg_temp.page()$$, 'P0001', 'not_you', 'nor an editor'); select extensions.throws_ok($$select pg_temp.did(800, 'brand_name', '{"name": "x"}', 20)$$, 'P0001', 'not_you', 'who names nothing');
select extensions.throws_ok($$select pg_temp.did(800, 'item', jsonb_build_object('kind', 'brand', 'brand', pg_temp.id(20), 'voice', 'x'), 20)$$, 'P0001', 'not_you', 'and writes nothing on it');
select pg_temp.as_('a1');
select extensions.is(pg_temp.page()->'facts'->>'phone', '+000 20 111 222', 'the lead said it already'); select extensions.is(pg_temp.page()->'facts'->>'who', 'Yasmine', 'who to ask for, too');
select extensions.throws_ok($$select public.next_list('brand 1')$$, 'P0001', 'bad_call', 'a brand has a whole address');
select extensions.throws_ok($$select pg_temp.did(801, 'item', jsonb_build_object('kind', 'brand', 'brand', pg_temp.id(20), 'voice', 'x'), 701)$$, 'P0001', 'bad_call', 'one page each');
select pg_temp.did(802, 'item', jsonb_build_object('kind', 'brand', 'brand', pg_temp.id(20), 'voice', 'Warm, never loud', 'phone', '+000 20 999 999', 'note', 'pays late'), 20);
select extensions.is(pg_temp.page()->'facts'->>'phone', '+000 20 999 999', 'what is written wins'); select extensions.is(pg_temp.page()->'facts'->>'ig', '@maison0', 'and the rest stays');
select extensions.is(public.next_home()->'reach'->pg_temp.id(20)::text->>'phone', '+000 20 999 999', 'the number to write to');
select pg_temp.did(803, 'brand_name', '{"name": " Maison Zéro "}', 20); select extensions.is(pg_temp.page()->>'name', 'Maison Zéro', 'it has a new name');
select pg_temp.did(840, 'item', jsonb_build_object('kind', 'brand', 'brand', pg_temp.id(21), 'voice', 'One'), 21); select pg_temp.did(841, 'undo', '{}', 840); select pg_temp.did(842, 'item', jsonb_build_object('kind', 'brand', 'brand', pg_temp.id(21), 'voice', 'Two'), 21);
select extensions.is(public.next_list('brand ' || pg_temp.id(21))->'facts'->>'voice', 'Two', 'taken back and written again, it is there');
select extensions.throws_ok($$select pg_temp.did(804, 'brand_name', '{"name": " "}', 20)$$, 'P0001', 'needs_words', 'never none');
select pg_temp.did(805, 'undo', '{}', 803); select extensions.is(pg_temp.page()->>'name', 'Maison 0', 'and its old one back');
select extensions.is(jsonb_array_length(public.next_list('brands')->'items'), 2, 'both are in the list');
select extensions.ok(pg_temp.page()->'log' @> '[{"what": "brand_name"}]', 'and it is written down');
select pg_temp.as_('a3'); select extensions.is(public.next_month(pg_temp.id(30))->'brand'->>'voice', 'Warm, never loud', 'whoever cuts reads the voice'); select extensions.ok(public.next_month(pg_temp.id(30))::text !~ 'pays late|999 999', 'and not what we keep to ourselves');
select pg_temp.as_('a5'); select extensions.ok(public.next_month(pg_temp.id(30))::text !~ 'pays late|999 999', 'nor does the client'); select extensions.is(public.next_home()->'reach', null, 'who has nobody to reach');

-- Tasks.
select extensions.throws_ok($$select public.next_list('tasks')$$, 'P0001', 'not_you', 'a client has none');
select pg_temp.as_('a1');
select extensions.throws_ok($$select pg_temp.did(810, 'item', jsonb_build_object('kind', 'task', 'title', 'Call', 'who', pg_temp.id(5)), 710)$$, 'P0001', 'not_found', 'a task is for somebody at Gecko');
select pg_temp.did(811, 'item', jsonb_build_object('kind', 'task', 'title', 'A', 'who', pg_temp.id(3), 'day', pg_temp.day(), 'month', pg_temp.id(30)), 710); select pg_temp.did(812, 'item', jsonb_build_object('kind', 'task', 'title', 'B', 'who', pg_temp.id(2)), 711); select pg_temp.did(813, 'item', '{"kind": "task", "title": "C", "every": "week"}', 712);
select extensions.is(pg_temp.tasks(), '["A", "B", "C"]', 'the founder sees them all');
select pg_temp.as_('a3'); select extensions.is(pg_temp.tasks(), '["A"]', 'an editor sees their own');
select pg_temp.did(814, 'item', jsonb_build_object('done', pg_temp.day()), 710); select extensions.is(public.next_list('tasks')->'items'->0->>'done', pg_temp.day()::text, 'and does it');
select extensions.throws_ok($$select pg_temp.did(815, 'item', '{"done": "2027-01-01"}', 711)$$, 'P0001', 'not_you', 'not somebody else''s');
select extensions.throws_ok($$select pg_temp.did(815, 'item', '{"done": "2027-01-01"}', 712)$$, 'P0001', 'not_you', 'nor nobody''s');
select extensions.throws_ok($$select pg_temp.did(815, 'item', jsonb_build_object('who', pg_temp.id(2)), 710)$$, 'P0001', 'not_you', 'and hands it to nobody');
select extensions.throws_ok($$select pg_temp.did(815, 'item', '{"kind": "task", "title": "D"}', 713)$$, 'P0001', 'not_you', 'one of their own has their name');
select pg_temp.did(816, 'item', jsonb_build_object('kind', 'task', 'title', 'D', 'who', pg_temp.id(3)), 713); select extensions.is(pg_temp.tasks(), '["A", "D"]', 'then they can write one');
select extensions.throws_ok($$select pg_temp.did(817, 'item', jsonb_build_object('kind', 'task', 'title', 'E', 'who', pg_temp.id(3), 'brand', pg_temp.id(21)), 714)$$, 'P0001', 'not_found', 'on a brand they cut');
select extensions.throws_ok($$select pg_temp.did(817, 'item', '{"kind": "line", "dir": "in", "label": "x", "amount": 1}', 714)$$, 'P0001', 'not_you', 'and nothing else');

-- The website.
reset role;
select extensions.isnt(public.submit_website_lead('{"kind": "contact", "name": "Lina", "brand": "Café Nouveau", "phone": "20 555 666", "email": "", "message": "Hello, how much is a month?", "plan": "Growth", "lang": "fr", "answers": {"who": "A café", "goals": ["sales", "visits"]}}'), null::text, 'the website keeps a message as it always did');
select extensions.isnt(public.submit_website_lead('{"kind": "brief", "name": "Sana", "brand": "Atelier", "phone": "", "email": "Hello@atelier.test", "message": "We are ready"}'), null::text, 'and another');
select public.count_site_event('view', 'fr'), public.count_site_event('view', 'fr');
set local role authenticated; select pg_temp.as_('a1');
select extensions.is((public.next_web()->>'came')::int, 2, 'both come in'); select extensions.is((public.next_web()->>'came')::int, 0, 'once');
select extensions.ok((public.next_web()->>'today')::int >= 2, 'and who looked is counted');
select extensions.is((select x->>'stage' || ' ' || (x->>'source') || ' ' || (x->>'due') from jsonb_array_elements(public.next_leads()->'leads') x where x->>'name' = 'Café Nouveau'), 'answered website ' || pg_temp.day(), 'a new one waits for us today');
select extensions.is((select count(*)::int from jsonb_array_elements(public.next_leads()->'leads') x where x->>'name' = 'Atelier'), 1, 'one we knew isn''t there twice');
select extensions.is(public.next_lead(pg_temp.id(51))->>'stage', 'answered', 'it moved, because they wrote'); select extensions.ok(public.next_lead(pg_temp.id(51))::text ~ 'We are ready', 'with their words');
select extensions.is((public.next_home()->>'due')::int, 2, 'Today counts them');

reset role;
select extensions.is((select count(*)::int from public.leads where channel = 'Website' and stage = 'prospect'), 2, 'the website''s own list is as it was');
select extensions.ok(not has_function_privilege('anon', 'public.next_web()', 'execute') and not has_function_privilege('authenticated', 'g.web_in()', 'execute') and not has_function_privilege('authenticated', 'g.press_money(uuid, text, uuid, text, jsonb)', 'execute'), 'the back doors are shut');
select * from extensions.finish();
rollback;
