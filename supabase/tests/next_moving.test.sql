-- The new Gecko app, moving in: people, places, gear, money, tasks, and the latest of a campaign that was copied before.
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
  (pg_temp.id(1), '00000000-0000-4000-8000-0000000000a1', 'Founder', 'gecko', 'founder'), (pg_temp.id(2), '00000000-0000-4000-8000-0000000000a2', 'Producer', 'gecko', 'producer');

create function pg_temp.ws() returns uuid language sql immutable as $$ select '10000000-0000-4000-8000-0000000000a1'::uuid $$;
create function pg_temp.old_file(cut int, v int) returns text language sql immutable as $$ select pg_temp.ws() || '/c-old/' || pg_temp.id(cut) || '/v' || v || '.mp4' $$;
set local session_replication_role = replica;  -- the live app's own guards ask who is there; this only sets the stage
insert into public.clients (workspace_id, id, brand) values (pg_temp.ws(), 'c-old', 'Maison Old'), (pg_temp.ws(), 'c-other', 'Maison Other');
insert into public.projects (workspace_id, id, client_id, name) values (pg_temp.ws(), 'p-old', 'c-old', 'Winter');
insert into public.client_accounts (workspace_id, client_id, email, display_name, role, invited_by) values (pg_temp.ws(), 'c-old', 'sara@next.test', 'Sara', 'owner', '00000000-0000-4000-8000-0000000000a1');
insert into public.client_portals (workspace_id, client_id, price, deposit_status, balance_status) values (pg_temp.ws(), 'c-old', 1500, 'paid', 'due') on conflict (workspace_id, client_id) do update set price = 1500, deposit_status = 'paid', balance_status = 'due';
insert into public.scripts (id, workspace_id, client_id, project_id, title, seconds, hooks, beats, cta, status, version, approved_version, approved_at, approved_by, position, author_name) values
  (pg_temp.id(500), pg_temp.ws(), 'c-old', 'p-old', 'A Voice Note', 25, '[{"hear": "Listen."}]', '[{"hear": "Words"}]', '', 'approved', 1, 1, '2026-11-25 10:00+01', 'Sara', 1, 'Founder'), (pg_temp.id(501), pg_temp.ws(), 'c-old', 'p-old', 'The Tank', 25, '[{"hear": "Look."}]', '[{"hear": "Words"}]', '', 'approved', 1, 1, '2026-11-25 10:00+01', 'Sara', 2, 'Founder');
insert into public.cuts (id, workspace_id, client_id, project_id, title, position, status, version) values (pg_temp.id(600), pg_temp.ws(), 'c-old', 'p-old', 'V01 The Tank', 1, 'review', 1);
insert into public.cut_versions (cut_id, workspace_id, client_id, version, path, size, seconds) values (pg_temp.id(600), pg_temp.ws(), 'c-old', 1, pg_temp.old_file(600, 1), 1000, 30.5);
insert into public.studio_roster (id, workspace_id, kind, name, role, city, phone, instagram, link, photo_url, rate, rate_note, tags, notes, rating, email, gear, busy_on, hidden) values
  (pg_temp.id(700), pg_temp.ws(), 'talent', 'Lina', 'Actor', 'Tunis', '111', '@lina', 'https://example.test/lina', 'https://example.test/lina.jpg', 250, 'per day', '{calm}', 'Better before noon.', 5, 'lina@next.test', '[]', array[g.today() + 1, g.today() + 2, g.today() + 5, g.today() - 9], false),
  (pg_temp.id(701), pg_temp.ws(), 'creator', 'Rania', 'Faceless', '', '', '', 'http://example.test/r', '', 90, 'par reel', '{}', '', null, '', '[]', '{}', true),
  (pg_temp.id(702), pg_temp.ws(), 'location', 'The Port', 'Café', 'Bizerte', '', '', '', '', null, '', '{}', '', null, '', '[]', '{}', false),
  (pg_temp.id(703), pg_temp.ws(), 'studio', 'Blue House', 'Rental house', 'Tunis', '222', '', '', '', null, '', '{}', '', null, 'house@next.test', '[{"name": "A big light", "rate": 40, "unit": "a day"}, {"name": "", "rate": null, "unit": ""}, {"name": "Tripod", "rate": null, "unit": "ask"}]', '{}', false),
  (pg_temp.id(704), pg_temp.ws(), 'talent', 'Known Already', 'Model', '', '', '', '', '', null, '', '{}', '', null, '', '[]', '{}', false);
insert into public.production_options (id, workspace_id, client_id, kind, name, role, details, cost, private_notes, photos) values
  (pg_temp.id(300), pg_temp.ws(), 'c-old', 'talent', ' lina ', 'main', '', 0, '', '{}'), (pg_temp.id(301), pg_temp.ws(), 'c-old', 'talent', 'Nour', 'main', 'Plays the mother', 120, 'Call after six', array['a/b/nour.jpg']), (pg_temp.id(302), pg_temp.ws(), 'c-old', 'location', 'A flat', 'La Marsa', '', 0, '', '{}'), (pg_temp.id(303), pg_temp.ws(), 'c-old', 'prop', 'A jar', '', '', 0, '', '{}');
insert into public.shoot_days (id, workspace_id, client_id, project_id, day) values (pg_temp.id(310), pg_temp.ws(), 'c-old', 'p-old', '2026-12-06');
insert into public.shoot_day_people (day_id, workspace_id, client_id, name, role, side, phone) values (pg_temp.id(310), pg_temp.ws(), 'c-old', 'Karim', 'Camera', 'crew', '333'), (pg_temp.id(310), pg_temp.ws(), 'c-old', 'Karim', 'Camera', 'crew', ''), (pg_temp.id(310), pg_temp.ws(), 'c-old', 'Founder', '', 'gecko', ''), (pg_temp.id(310), pg_temp.ws(), 'c-old', 'Lina', '', 'talent', '');
insert into public.invoices (id, workspace_id, client_id, project_id, kind, status, number, lang, title, issue_date, due_date, bill_to, seller, lines, taxes, subtotal, tax_total, total, paid_on) values
  (pg_temp.id(800), pg_temp.ws(), 'c-old', 'p-old', 'deposit', 'paid', 'GK-2026-001', 'fr', '', '2026-11-20', '2026-11-27', '{"name": "Maison Old"}', '{"legalName": "Gecko", "payment": "By transfer"}', '[{"label": "Acompte", "qty": 1, "unit": 750, "taxed": false}]', '[]', 750, 0, 750, '2026-11-22'),
  (pg_temp.id(801), pg_temp.ws(), 'c-other', null, 'extra', 'sent', 'GK-2026-002', 'fr', 'Photos', '2026-12-01', '2026-12-08', '{"name": "Maison Other", "taxId": "X"}', '{}', '[{"label": "Photos", "qty": 2, "unit": 100}]', '[{"label": "TVA 19 %", "kind": "rate", "value": 19, "amount": 38}]', 200, 38, 238, null);
insert into public.finance_entries (id, workspace_id, kind, status, title, category, counterparty, client_id, amount, vat_rate, method, reference, due_on, done_on, note) values
  (pg_temp.id(810), pg_temp.ws(), 'in', 'done', 'Deposit', 'deposit', '', 'c-old', 750, 0, 'transfer', 'GK-2026-001', null, '2026-11-22', ''),
  (pg_temp.id(811), pg_temp.ws(), 'in', 'done', 'Second half', 'client', '', 'c-old', 750, 0, 'cash', '', null, '2026-12-20', ''),
  (pg_temp.id(812), pg_temp.ws(), 'out', 'done', 'Lunch', 'food', 'The café', null, 83.5, 19, 'd17', '', null, '2026-12-06', ''),
  (pg_temp.id(813), pg_temp.ws(), 'out', 'planned', 'Accountant', 'taxes', '', null, 60, 0, '', '', '2027-01-10', null, 'Every quarter'),
  (pg_temp.id(814), pg_temp.ws(), 'in', 'planned', 'Extra photos', 'client', '', 'c-other', 100, 0, '', '', '2027-01-12', null, '');
insert into public.invoice_settings (workspace_id, legal_name, address, payment, due_days) values (pg_temp.ws(), 'Gecko', 'Tunis', 'By transfer', 10);
insert into public.tasks (id, workspace_id, client_id, title, assignee_name, due, done_at) values (pg_temp.id(820), pg_temp.ws(), 'c-old', 'Send the sounds', 'Producer', '2027-01-05', null), (pg_temp.id(821), pg_temp.ws(), null, 'Call the printer', 'Somebody', null, null), (pg_temp.id(822), pg_temp.ws(), null, 'Done long ago', '', null, now());
insert into public.studio_events (id, workspace_id, day, at_time, kind, title) values (pg_temp.id(830), pg_temp.ws(), g.today() + 3, '15:00', 'meeting', 'Meet the baker'), (pg_temp.id(831), pg_temp.ws(), g.today() - 3, '', 'event', 'Over');
insert into public.studio_pages (id, workspace_id, title, blocks) values (pg_temp.id(840), pg_temp.ws(), 'How we film', '[{"type": "p", "text": "Slowly"}]');
set local session_replication_role = origin;
insert into g.things (id, kind, data, by_id) values (pg_temp.id(20), 'person', '{"name": "Known  already", "is": ["model"]}', pg_temp.id(1));

create function pg_temp.day(n int) returns date language sql stable as $$ select (now() at time zone 'Africa/Tunis')::date + n $$;
create function pg_temp.move(n int, what text) returns jsonb language sql as $$ select public.next_press(pg_temp.id(n), 'move_in', pg_temp.id(n), null, jsonb_build_object('what', what)) $$;
create function pg_temp.one(list text, t text) returns jsonb language sql as $$ select x - 'id' - 'made' from jsonb_array_elements(public.next_list(list)->'items') x where coalesce(x->>'name', x->>'title', x->>'label') = t $$;
create function pg_temp.pays() returns text language sql as $$ select string_agg((m->>'label') || ' ' || coalesce(m->>'paid_on', 'waits'), ', ' order by m->>'label') from jsonb_array_elements(public.next_month(pg_temp.id(10))->'money') m $$;
create function pg_temp.reel(t text) returns jsonb language sql as $$ select x from jsonb_array_elements(public.next_month(pg_temp.id(10))->'reels') x where x->>'title' = t $$;
create function pg_temp.at(t text) returns text language sql as $$ select concat_ws(' ', r->>'step', r->>'stand', r->'cut'->>'v') from pg_temp.reel(t) r $$;
create function pg_temp.pairs(p jsonb, n int) returns jsonb language sql as $$ select public.next_press(pg_temp.id(n), 'latest', pg_temp.id(10), null, jsonb_build_object('pairs', p)) $$;
create function pg_temp.old_app() returns text language plpgsql security definer as $$
declare t text; h text := ''; k text;
begin
  foreach t in array array['studio_roster', 'production_options', 'shoot_day_people', 'invoices', 'finance_entries', 'invoice_settings', 'tasks', 'studio_events', 'studio_pages', 'cuts', 'cut_versions', 'cut_notes', 'client_portals'] loop execute format('select md5(coalesce(string_agg(x::text, '''' order by x::text), '''')) from public.%I x', t) into k; h := h || k; end loop;
  return md5(h);
end $$;
-- What the live app does while the new one is there.
create function pg_temp.live(p text) returns void language plpgsql security definer as $$ begin set local session_replication_role = replica; execute p; set local session_replication_role = origin; end $$;
create table pg_temp.before as select pg_temp.old_app() h; grant select on pg_temp.before to authenticated;
grant execute on all functions in schema pg_temp to authenticated;

-- ---------- who may ----------
set local role authenticated;
select pg_temp.as_('a2');
select extensions.throws_ok($$select public.next_moving()$$, 'P0001', 'not_you', 'a producer moves nothing');
select extensions.throws_ok($$select pg_temp.move(100, 'people')$$, 'P0001', 'not_you', 'nor presses it');
select extensions.throws_ok($$select public.next_old_pages()$$, 'P0001', 'not_you', 'nor reads the old pages');
select pg_temp.as_('a6');
select extensions.throws_ok($$select public.next_moving()$$, 'P0001', 'not_you', 'nor does a stranger');
select pg_temp.as_('a1');
select extensions.is(public.next_moving()->'people', '{"there": 13, "here": 0}'::jsonb, 'how many there are');
select extensions.throws_ok($$select pg_temp.move(101, 'everything')$$, 'P0001', 'bad_call', 'only what has a name');

-- ---------- people, places, gear ----------
select extensions.is(pg_temp.move(110, 'people'), '{"new": 9, "known": 3, "left": []}'::jsonb, 'one press');
select extensions.is(pg_temp.move(110, 'people'), '{"new": 9, "known": 3, "left": []}'::jsonb, 'twice is once');
select extensions.is(pg_temp.move(111, 'people'), '{"new": 0, "known": 0, "left": []}'::jsonb, 'and a second press finds nothing new');
select extensions.is(pg_temp.one('book', 'Lina') - 'brand' - 'month' - 'reel' - 'day' - 'taken', jsonb_build_object('kind', 'person', 'is', '["actor"]'::jsonb, 'city', 'Tunis', 'phone', '111', 'ig', '@lina', 'email', 'lina@next.test', 'name', 'Lina', 'price', 250, 'per', 'day', 'rating', 5, 'tags', '["calm"]'::jsonb, 'pic', 'https://example.test/lina.jpg', 'works', '["https://example.test/lina"]'::jsonb,
  'note', e'Better before noon.\nper day', 'busy', jsonb_build_array(jsonb_build_object('from', pg_temp.day(1), 'to', pg_temp.day(2)), jsonb_build_object('from', pg_temp.day(5), 'to', pg_temp.day(5)))), 'somebody, with everything that was written, and no gender');
select extensions.is((select jsonb_build_array(x->'is', x->'role', x->'per', x->'stand', x->'note') from pg_temp.one('book', 'Rania') x), '[["ugc"], "Faceless", "item", "no", "par reel\nhttp://example.test/r"]'::jsonb, 'a creator, hidden there, not called here');
select extensions.is((select x->>'type' from pg_temp.one('book', 'The Port') x) || ' ' || (select x->>'type' from pg_temp.one('book', 'Blue House') x) || ' ' || (select x->>'type' from pg_temp.one('book', 'A flat') x), 'cafe rental other', 'places, by what they are');
select extensions.is((select jsonb_build_array(x->'price', x->'per', x ? 'house') from pg_temp.one('book', 'A big light') x), '[40, "day", true]'::jsonb, 'gear, from its house');
select extensions.is((select jsonb_build_array(x->'price', x->'note', x->'old') from pg_temp.one('book', 'Nour') x), '[120, "Plays the mother\nCall after six", ["photo:a/b/nour.jpg"]]'::jsonb, 'a face that was proposed once');
select extensions.is((select jsonb_build_array(x->'is', x->'phone', x->'role') from pg_temp.one('book', 'Karim') x), '[["crew"], "333", "Camera"]'::jsonb, 'who worked on a shoot, with their number');
select extensions.is((select count(*)::int from jsonb_array_elements(public.next_list('book')->'items') x where lower(x->>'name') in ('lina', 'known  already', 'known already')), 2, 'a name that is here isn''t added again');
select extensions.is(public.next_moving()->'people', '{"there": 13, "here": 12}'::jsonb, 'they came');
select extensions.is((select count(*)::int from jsonb_array_elements(public.next_moving()->'photos') p), 2, 'two photos are still over there');

-- ---------- a campaign, then its money: once ----------
select extensions.lives_ok($$select public.next_press(pg_temp.id(120), 'bring', pg_temp.id(10), null, jsonb_build_object('workspace', pg_temp.ws(), 'client', 'c-old', 'project', 'p-old', 'name', 'Winter', 'join', jsonb_build_object(pg_temp.id(600), pg_temp.id(501))))$$, 'the campaign');
select extensions.is(pg_temp.pays(), 'balance waits, deposit 2026-11-22', 'the second half was still to come');
select extensions.is(pg_temp.move(121, 'money'), '{"new": 6, "known": 2, "left": []}'::jsonb, 'two invoices, three lines, and our details');
select extensions.is(pg_temp.pays(), 'balance 2026-12-20, deposit 2026-11-22', 'the second half that came is on its month');
select extensions.is((select count(*)::int from jsonb_array_elements(public.next_list('money')->'items') x where x->>'kind' = 'line' and (x->>'amount')::numeric = 750), 0, 'and nowhere else');
select extensions.is((select jsonb_build_array(x->'number', x->'state', x->'paid', x ? 'money', x->'title', x->'month') from pg_temp.one('money', 'Acompte') x), jsonb_build_array('GK-2026-001', 'paid', '2026-11-22', true, 'Acompte', pg_temp.id(10)), 'an invoice stands on the payment it was for');
select extensions.is((select jsonb_build_array(x->'more', x->'to', x->'address', x->>'brand') from pg_temp.one('money', 'Photos') x), '[[{"label": "TVA 19 %", "amount": 38}], "Maison Other", "X", null]'::jsonb, 'what was added to it is there as it was');
select extensions.is((select jsonb_build_array(x->'cat', x->'how', x->'who', x->'old', x->'note', x->'paid') from pg_temp.one('money', 'Lunch') x), '["food", "other", "The café", ["TVA 19 %"], "D17", "2026-12-06"]'::jsonb, 'money out');
select extensions.is((select jsonb_build_array(x->'cat', x ? 'paid', x->'day', x->'note') from pg_temp.one('money', 'Accountant') x), '["other", false, "2027-01-10", "Every quarter\nTaxes"]'::jsonb, 'and what is still to pay');
select extensions.is((select x->>'who' from pg_temp.one('money', 'Extra photos') x), 'Maison Other', 'a client who isn''t here has their name on it');
select extensions.is((select jsonb_build_array(x->'seller', x->'terms', x->'days') from jsonb_array_elements(public.next_list('money')->'items') x where x->>'kind' = 'studio'), '["Gecko\nTunis", "By transfer", 10]'::jsonb, 'what stands on our invoices');
select extensions.is(public.next_list('money')->'next'->>'invoice', 'GK-2026-003', 'and the next number follows');
select extensions.is(pg_temp.move(122, 'money'), '{"new": 0, "known": 0, "left": []}'::jsonb, 'once');

-- ---------- tasks and dates, and taking them back ----------
select extensions.is(pg_temp.move(130, 'tasks'), '{"new": 3, "known": 0, "left": []}'::jsonb, 'what is open and what is to come');
select extensions.is((select jsonb_build_array(x->'day', x->'who') from pg_temp.one('tasks', 'Send the sounds') x), jsonb_build_array('2027-01-05', pg_temp.id(2)), 'on its day, with whoever had it');
select extensions.is((select x->>'note' from pg_temp.one('tasks', 'Call the printer') x), 'Somebody', 'a name we don''t know stays as a word');
select extensions.is((select x->>'at' from pg_temp.one('tasks', 'Meet the baker') x), '15:00', 'a meeting has its hour');
select extensions.lives_ok($$select public.next_press(pg_temp.id(131), 'undo', pg_temp.id(130))$$, 'taken back');
select extensions.is(pg_temp.one('tasks', 'Meet the baker'), null, 'it is gone');
select extensions.throws_ok($$select public.next_press(pg_temp.id(132), 'undo', pg_temp.id(130))$$, 'P0001', 'nothing_to_undo', 'once');
select extensions.is(pg_temp.move(133, 'tasks')->>'new', '3', 'and can come again');
select extensions.is(public.next_moving()->'tasks', '{"there": 3, "here": 3}'::jsonb, 'all of it');

-- ---------- the latest of the campaign ----------
select extensions.is(pg_temp.at('The Tank'), 'edit sent 1', 'the first version is with the client');
select extensions.is((select v->>'reel' from jsonb_array_elements(public.next_latest(pg_temp.id(10))->'videos') v), pg_temp.reel('The Tank')->>'id', 'it knows where that video went');
select extensions.is(pg_temp.old_app(), (select h from pg_temp.before), 'the live app is as it was');
select pg_temp.live($$insert into public.cuts (id, workspace_id, client_id, project_id, title, position, status, version, approved_version, approved_at, approved_by) values (pg_temp.id(601), pg_temp.ws(), 'c-old', 'p-old', 'V13 A Message', 2, 'approved', 1, 1, '2026-12-28 10:00+01', 'Sara'), (pg_temp.id(602), pg_temp.ws(), 'c-old', 'p-old', 'V01 hook 2', 3, 'draft', 1, null, null, null)$$);
select pg_temp.live($$insert into public.cut_versions (cut_id, workspace_id, client_id, version, path, size, seconds, what_changed) values (pg_temp.id(600), pg_temp.ws(), 'c-old', 2, pg_temp.old_file(600, 2), 1, 29, 'Shorter'), (pg_temp.id(601), pg_temp.ws(), 'c-old', 1, pg_temp.old_file(601, 1), 1, 20, ''), (pg_temp.id(602), pg_temp.ws(), 'c-old', 1, pg_temp.old_file(602, 1), 1, 20, '')$$);
select pg_temp.live($$insert into public.cut_notes (cut_id, workspace_id, client_id, version, at_seconds, kind, from_client, author_name, body, created_at) values (pg_temp.id(600), pg_temp.ws(), 'c-old', 1, 12.4, 'changes', true, 'Sara', 'The logo is small', '2026-12-27 10:00+01'), (pg_temp.id(600), pg_temp.ws(), 'c-old', 2, 3, 'changes', true, 'Sara', 'Cut this', '2026-12-28 10:00+01')$$);
select pg_temp.live($$update public.cuts set status = 'changes', version = 2 where id = pg_temp.id(600)$$);
select extensions.is((public.next_moving()->'months'->0->>'news')::int, 3, 'three videos have news');
select extensions.throws_ok($$select pg_temp.pairs(jsonb_build_object(pg_temp.id(601), 'nonsense'), 140)$$, 'P0001', 'bad_call', 'a pair is a reel');
select extensions.throws_ok($$select pg_temp.pairs(jsonb_build_object(pg_temp.id(601), gen_random_uuid()), 141)$$, 'P0001', 'not_found', 'of this month');
create temporary table go as select jsonb_build_object(pg_temp.id(600), 'new', pg_temp.id(601), pg_temp.reel('A Voice Note')->>'id', pg_temp.id(602), 'new') p;
select extensions.is(pg_temp.pairs((select p from go), 142), '{"videos": 3, "versions": 3, "notes": 2, "left": []}'::jsonb, 'the founder said which is which');
select extensions.is(pg_temp.at('The Tank'), 'edit change 2', 'the second version, and what they asked');
select extensions.is((select string_agg((n->>'text') || ' ' || (n->>'spot') || ' ' || (n->>'state') || ' ' || (n->>'who'), ', ' order by n->>'at') from jsonb_array_elements(pg_temp.reel('The Tank')->'notes') n), 'The logo is small 12.40 taken Sara, Cut this 3.00 open Sara', 'every note with its second, and who said it');
select extensions.is(pg_temp.at('A Voice Note'), 'ready making 1', 'a yes is a yes');
select extensions.is(pg_temp.at('V01 hook 2') || ' ' || (pg_temp.reel('V01 hook 2')->'cut'->>'given'), 'edit making 1 false', 'one without a script is a reel of its own, and what wasn''t sent isn''t');
select extensions.is((public.next_moving()->'months'->0->>'news')::int, 0, 'nothing new is left');
select extensions.is(pg_temp.pairs((select p from go), 143), '{"videos": 3, "versions": 0, "notes": 0, "left": []}'::jsonb, 'again adds nothing');
select extensions.is((select count(*)::int from jsonb_array_elements(public.next_month(pg_temp.id(10))->'reels')), 3, 'no reel twice');
select extensions.lives_ok($$select public.next_press(pg_temp.id(144), 'undo', pg_temp.id(143))$$, 'the second press goes back');
select extensions.lives_ok($$select public.next_press(pg_temp.id(145), 'undo', pg_temp.id(142))$$, 'and the first');
select extensions.is(pg_temp.at('The Tank') || ', ' || pg_temp.at('A Voice Note') || ', ' || (pg_temp.reel('V01 hook 2') is null), 'edit sent 1, shoot making, true', 'as it was before');
select extensions.is(jsonb_array_length(coalesce(pg_temp.reel('The Tank')->'notes', '[]')), 0, 'without the notes');
select extensions.is((select count(*)::int from jsonb_array_elements(public.next_month(pg_temp.id(10))->'log') y where y->>'what' = 'yes' and y->>'reel' = pg_temp.reel('A Voice Note')->>'id'), 0, 'nor their yes');
select extensions.is(pg_temp.pairs(jsonb_build_object(pg_temp.id(601), 'new'), 146)->>'videos', '1', 'and paired another way');
select extensions.is(pg_temp.at('V13 A Message') || ', ' || pg_temp.at('A Voice Note'), 'ready making 1, shoot making', 'on a reel of its own');

-- ---------- taken back and brought again: the same ones, and none twice ----------
select extensions.is((select count(*)::int from jsonb_array_elements(public.next_list('tasks')->'items') x where x->>'title' = 'Meet the baker'), 1, 'one baker');
select public.next_press(pg_temp.id(147), 'undo', pg_temp.id(146)); select public.next_press(pg_temp.id(148), 'undo', pg_temp.id(122));
select extensions.lives_ok($$select public.next_press(pg_temp.id(150), 'undo', pg_temp.id(121))$$, 'the money goes back');
select extensions.is(pg_temp.one('money', 'Lunch'), null, 'all of it');
select extensions.is(pg_temp.pays(), 'balance waits, deposit 2026-11-22', 'and its payment waits again');
select extensions.is(pg_temp.move(152, 'money')->>'left', '[]', 'and comes again');
select extensions.is((select jsonb_build_array(x->'terms', x->'days') from jsonb_array_elements(public.next_list('money')->'items') x where x->>'kind' = 'studio'), '["By transfer", 10]'::jsonb, 'our details are there again');
select extensions.is((select count(*)::int from jsonb_array_elements(public.next_list('money')->'items') x where x->>'label' = 'Lunch'), 1, 'one lunch, always');
select extensions.is(pg_temp.pays(), 'balance 2026-12-20, deposit 2026-11-22', 'and the payment came');
select extensions.is((select count(*)::int from public.next_aside() a, jsonb_array_elements(a) x where x->>'name' = 'Lunch'), 0, 'nothing double was set aside');

-- ---------- the money first, then its campaign: counted once ----------
select pg_temp.live($$insert into public.clients (workspace_id, id, brand) values (pg_temp.ws(), 'c-two', 'Maison Two')$$);
select pg_temp.live($$insert into public.projects (workspace_id, id, client_id, name) values (pg_temp.ws(), 'p-two', 'c-two', 'Spring')$$);
select pg_temp.live($$insert into public.client_portals (workspace_id, client_id, price, deposit_status, balance_status) values (pg_temp.ws(), 'c-two', 900, 'due', 'due') on conflict (workspace_id, client_id) do update set price = 900$$);
select pg_temp.live($$insert into public.scripts (id, workspace_id, client_id, project_id, title, seconds, hooks, beats, cta, status, version, position, author_name) values (pg_temp.id(510), pg_temp.ws(), 'c-two', 'p-two', 'The Door', 25, '[{"hear": "Knock."}]', '[{"hear": "Words"}]', '', 'draft', 1, 1, 'Founder')$$);
select pg_temp.live($$insert into public.invoices (id, workspace_id, client_id, project_id, kind, status, number, lang, title, issue_date, due_date, bill_to, seller, lines, taxes, subtotal, tax_total, total, paid_on) values (pg_temp.id(805), pg_temp.ws(), 'c-two', 'p-two', 'deposit', 'paid', 'GK-2026-009', 'fr', '', '2026-12-02', '2026-12-09', '{"name": "Maison Two"}', '{}', '[{"label": "Acompte", "qty": 1, "unit": 450}]', '[]', 450, 0, 450, '2026-12-03')$$);
select pg_temp.live($$insert into public.finance_entries (id, workspace_id, kind, status, title, category, counterparty, client_id, amount, vat_rate, method, reference, due_on, done_on, note) values (pg_temp.id(815), pg_temp.ws(), 'in', 'done', 'First half', 'deposit', '', 'c-two', 450, 0, 'cash', '', null, '2026-12-03', '')$$);
create function pg_temp.sums() returns text language sql as $$ select concat_ws(', ', (select count(*) from jsonb_array_elements(l->'items') x where x->>'kind' = 'line' and (x->>'amount')::numeric = 450), (select count(*) from jsonb_array_elements(l->'items') x where x->>'number' = 'GK-2026-009' and not x ? 'money')) from public.next_list('money') l $$;
create function pg_temp.two(n int) returns jsonb language sql as $$ select public.next_press(pg_temp.id(n), 'bring', pg_temp.id(n + 100), null, jsonb_build_object('workspace', pg_temp.ws(), 'client', 'c-two', 'project', 'p-two', 'name', 'Spring', 'join', '{}'::jsonb)) $$;
create function pg_temp.half(n int) returns text language sql as $$ select string_agg((m->>'label') || ' ' || coalesce(m->>'paid_on', 'waits'), ', ' order by m->>'label') from jsonb_array_elements(public.next_month(pg_temp.id(n + 100))->'money') m $$;
select extensions.is(pg_temp.move(160, 'money')->>'new', '2', 'its invoice and its line came first');
select extensions.is(pg_temp.sums(), '1, 1', 'by themselves');
select extensions.lives_ok($$select pg_temp.two(161)$$, 'then the campaign');
select extensions.is(pg_temp.sums() || ' ' || pg_temp.half(161), '0, 0 balance waits, deposit 2026-12-03', 'what was for its payment is its payment, with its day');
select extensions.is((select count(*)::int from public.next_aside() a, jsonb_array_elements(a) x where x::text like '%First half%'), 0, 'and it isn''t among the things somebody set aside');
select extensions.lives_ok($$select public.next_press(pg_temp.id(162), 'undo', pg_temp.id(161))$$, 'the campaign goes back');
select extensions.is(pg_temp.sums(), '1, 1', 'they stand by themselves again');
select extensions.lives_ok($$select pg_temp.two(163)$$, 'and it comes once more');
select extensions.is(pg_temp.sums() || ' ' || pg_temp.half(163), '0, 0 balance waits, deposit 2026-12-03', 'once is once');
select extensions.is(public.next_old_pages()->0->>'title', 'How we film', 'the pages somebody wrote can be taken along');

-- ---------- what a delivery says is still to pay isn't copied as paid ----------
select pg_temp.live($$insert into public.clients (workspace_id, id, brand) values (pg_temp.ws(), 'c-owes', 'Maison Owes')$$);
select pg_temp.live($$insert into public.projects (workspace_id, id, client_id, name) values (pg_temp.ws(), 'p-owes', 'c-owes', 'Autumn')$$);
select pg_temp.live($$insert into public.client_portals (workspace_id, client_id, price, deposit_status, balance_status) values (pg_temp.ws(), 'c-owes', 1500, 'paid', 'paid') on conflict (workspace_id, client_id) do update set price = 1500, deposit_status = 'paid', balance_status = 'paid'$$);
select pg_temp.live($$insert into public.scripts (id, workspace_id, client_id, project_id, title, seconds, hooks, beats, cta, status, version, position, author_name) values (pg_temp.id(520), pg_temp.ws(), 'c-owes', 'p-owes', 'The Stair', 25, '[{"hear": "Up."}]', '[{"hear": "Words"}]', '', 'draft', 1, 1, 'Founder')$$);
select pg_temp.live($$insert into public.invoices (id, workspace_id, client_id, project_id, kind, status, number, lang, title, issue_date, due_date, bill_to, seller, lines, taxes, subtotal, tax_total, total, paid_on) values (pg_temp.id(806), pg_temp.ws(), 'c-owes', 'p-owes', 'balance', 'paid', 'GK-2026-011', 'fr', '', '2026-12-10', '2026-12-20', '{"name": "Maison Owes"}', '{}', '[{"label": "Solde", "qty": 1, "unit": 750}]', '[]', 750, 0, 750, '2026-12-20')$$);
select pg_temp.live($$insert into public.finance_entries (id, workspace_id, kind, status, title, category, counterparty, client_id, amount, vat_rate, method, reference, due_on, done_on, note) values
  (pg_temp.id(816), pg_temp.ws(), 'in', 'done', 'The first half', 'client', '', 'c-owes', 750, 0, 'cash', '', null, '2026-11-26', ''), (pg_temp.id(817), pg_temp.ws(), 'in', 'done', 'The other half', 'client', '', 'c-owes', 750, 0, 'cash', '', null, '2026-12-20', '')$$);
select extensions.lives_ok($$select public.next_delivery_save(pg_temp.id(170), '{"name": "maison owes ", "code": "maison-owes-abcdefgh23", "due": 750, "had": 750, "had_on": "2026-11-26"}')$$, 'a delivery: half came, half is still to pay');
select extensions.lives_ok($$select public.next_press(pg_temp.id(171), 'bring', pg_temp.id(271), null, jsonb_build_object('workspace', pg_temp.ws(), 'client', 'c-owes', 'project', 'p-owes', 'name', 'Autumn', 'join', '{}'::jsonb))$$, 'its campaign comes');
select extensions.is(pg_temp.half(171), 'balance waits, deposit 2026-11-26', 'the half that is still to pay waits, whatever the old page says');
select extensions.is(pg_temp.move(172, 'money')->'left', '[]'::jsonb, 'then the money');
select extensions.is(pg_temp.half(171), 'balance waits, deposit 2026-11-26', 'and it still waits');
select extensions.is((select jsonb_build_array(x->'state', x ? 'paid') from jsonb_array_elements(public.next_list('money')->'items') x where x->>'number' = 'GK-2026-011'), '["sent", false]'::jsonb, 'its invoice went out, and isn''t paid');
select extensions.is((select count(*)::int from jsonb_array_elements(public.next_list('money')->'items') x where x->>'kind' = 'line' and x->>'label' = 'The other half' and x ? 'paid'), 0, 'nor is it counted as money that came');

select * from extensions.finish();
rollback;
