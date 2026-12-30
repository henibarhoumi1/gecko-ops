-- The new Gecko app, finance: lines, papers with a number, the price of a month, and who may read any of it.
begin;
create extension if not exists pgtap with schema extensions;
select extensions.no_plan();

insert into auth.users (id, aud, role, email, encrypted_password, email_confirmed_at, raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
select ('00000000-0000-4000-8000-0000000000' || n)::uuid, 'authenticated', 'authenticated', n || '@next.test', '', now(), '{}', '{}', now(), now()
from unnest(array['a1', 'a2', 'a3', 'a5', 'a6']) n;
insert into public.workspaces (id, name) values ('10000000-0000-4000-8000-0000000000a1', 'Next studio');
insert into public.workspace_members (workspace_id, member_id, user_id, email, display_name, role) values
  ('10000000-0000-4000-8000-0000000000a1', 'founder', '00000000-0000-4000-8000-0000000000a1', 'a1@next.test', 'Founder', 'founder');
insert into public.clients (id, workspace_id, brand) values ('maison-0', '10000000-0000-4000-8000-0000000000a1', 'Maison 0');
insert into public.invoices (id, workspace_id, client_id, kind, status, number, issue_date, due_date) values
  ('90000000-0000-4000-8000-000000000001', '10000000-0000-4000-8000-0000000000a1', 'maison-0', 'extra', 'sent', 'GK-2027-006', '2027-01-04', '2027-01-14');

create function pg_temp.as_(n text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', case when n is null then '' else '00000000-0000-4000-8000-0000000000' || n end, true),
         set_config('request.jwt.claims', case when n is null then '' else format('{"sub":"00000000-0000-4000-8000-0000000000%s","role":"authenticated"}', n) end, true);
$$;
create function pg_temp.id(n int) returns uuid language sql immutable as $$ select ('30000000-0000-4000-8000-' || lpad(n::text, 12, '0'))::uuid $$;
insert into g.people (id, user_id, name, side, role) values
  (pg_temp.id(1), '00000000-0000-4000-8000-0000000000a1', 'Founder', 'gecko', 'founder'), (pg_temp.id(2), '00000000-0000-4000-8000-0000000000a2', 'Producer', 'gecko', 'producer'), (pg_temp.id(3), '00000000-0000-4000-8000-0000000000a3', 'Editor', 'gecko', 'editor'),
  (pg_temp.id(5), '00000000-0000-4000-8000-0000000000a5', 'Pays', 'client', null), (pg_temp.id(6), '00000000-0000-4000-8000-0000000000a6', 'Reads', 'client', null);
insert into g.brands (id, name) select pg_temp.id(20 + n), 'Maison ' || n from generate_series(0, 1) n;
insert into g.seats (person_id, brand_id, money) values (pg_temp.id(5), pg_temp.id(20), true), (pg_temp.id(6), pg_temp.id(20), false), (pg_temp.id(3), pg_temp.id(20), false);
insert into g.months (id, brand_id, name, price) select pg_temp.id(30 + n), pg_temp.id(20 + n), '2027-01', 1000 from generate_series(0, 1) n;
insert into g.money (id, month_id, dir, label, amount, opens) values (pg_temp.id(40), pg_temp.id(30), 'in', 'deposit', 500, 'shoot'), (pg_temp.id(41), pg_temp.id(30), 'in', 'balance', 500, 'files');
insert into g.files (id, kind, on_id, by_id, name, type, size, store, key, done_at) values (pg_temp.id(90), 'receipt', pg_temp.id(700), pg_temp.id(1), 'r.jpg', 'image/jpeg', 10, 'shelf', 'x/r.jpg', now());
create function pg_temp.did(press int, what text, data jsonb default '{}', onn int default 700) returns jsonb language sql as $$ select public.next_press(pg_temp.id(press), what, pg_temp.id(onn), null, data) $$;
create function pg_temp.row(n int) returns jsonb language sql as $$ select x from jsonb_array_elements(public.next_list('money')->'items') x where x->>'id' = pg_temp.id(n)::text $$;
create function pg_temp.pays() returns jsonb language sql as $$ select coalesce(jsonb_object_agg(x->>'label', (x->>'amount')::numeric), '{}') from jsonb_array_elements(public.next_month(pg_temp.id(30))->'money') x $$;
create function pg_temp.docs() returns jsonb language sql as $$ select public.next_month(pg_temp.id(30))->'docs' $$;
grant execute on all functions in schema pg_temp to authenticated, anon;

-- Who may.
set local role authenticated;
select pg_temp.as_(null); select extensions.throws_ok($$select public.next_list('money')$$, 'P0001', 'sign_in', 'nobody reads the money');
select pg_temp.as_('a5'); select extensions.throws_ok($$select public.next_list('money')$$, 'P0001', 'not_you', 'not a client'); select extensions.throws_ok($$select pg_temp.did(800, 'month_price', '{"price": 1}', 30)$$, 'P0001', 'not_you', 'who sets no price either');
select pg_temp.as_('a3'); select extensions.throws_ok($$select public.next_list('money')$$, 'P0001', 'not_you', 'not an editor'); select extensions.throws_ok($$select pg_temp.did(800, 'item', '{"kind": "line", "dir": "out", "label": "x", "amount": 1}')$$, 'P0001', 'not_you', 'who writes no line');
select extensions.throws_ok($$select pg_temp.did(800, 'doc_number')$$, 'P0001', 'not_you', 'and numbers nothing');
select pg_temp.as_('a1');

-- A line.
select extensions.throws_ok($$select pg_temp.did(801, 'item', '{"kind": "line", "dir": "out", "label": "Taxi"}')$$, 'P0001', 'needs_words', 'a line has an amount');
select extensions.throws_ok($$select pg_temp.did(801, 'item', '{"kind": "line", "dir": "sideways", "label": "Taxi", "amount": 5}')$$, 'P0001', 'bad_call', 'it comes in or goes out');
select pg_temp.did(801, 'item', jsonb_build_object('kind', 'line', 'dir', 'out', 'label', 'Taxi', 'amount', 12.5, 'day', '2027-01-05', 'month', pg_temp.id(30), 'receipt', pg_temp.id(90)));
select extensions.is(pg_temp.row(700)->>'brand', pg_temp.id(20)::text, 'a line on a month is on its brand'); select extensions.is(pg_temp.row(700)->>'receipt', pg_temp.id(90)::text, 'with its receipt');
select extensions.throws_ok($$select pg_temp.did(802, 'item', jsonb_build_object('kind', 'line', 'dir', 'out', 'label', 'Other', 'amount', 1, 'receipt', pg_temp.id(90)), 701)$$, 'P0001', 'needs_files', 'a receipt is its own');
select pg_temp.did(803, 'item', '{"paid": "2027-01-06"}'); select extensions.is(pg_temp.row(700)->>'paid', '2027-01-06', 'it was paid');
select pg_temp.did(804, 'undo', '{}', 803); select extensions.is(pg_temp.row(700)->>'paid', null, 'taken back');

-- Prices the studio starts with, and changes.
select extensions.is((select count(*)::int from jsonb_array_elements(public.next_list('money')->'items') x where x->>'kind' = 'plan'), 6, 'six ways to work with us');
select public.next_press(pg_temp.id(805), 'item', '00000000-0000-4000-9000-000000000003', null, '{"kind": "plan", "name": "Growth", "price": 3900, "reels": 15}');
select extensions.is((select jsonb_agg(x->'price') from jsonb_array_elements(public.next_list('money')->'items') x where x->>'name' = 'Growth'), '[3900]', 'a price is changed once, not twice there');

-- A paper: a draft, then a number for good.
select pg_temp.did(810, 'item', jsonb_build_object('kind', 'doc', 'type', 'invoice', 'lang', 'fr', 'title', 'Janvier', 'to', 'Maison 0', 'month', pg_temp.id(30), 'money', pg_temp.id(40), 'note', 'for us only'), 710);
select extensions.throws_ok($$select pg_temp.did(811, 'doc_number', '{}', 710)$$, 'P0001', 'needs_content', 'an empty paper has no number');
select extensions.throws_ok($$select pg_temp.did(811, 'item', '{"number": "GK-2027-001"}', 710)$$, 'P0001', 'bad_call', 'nobody types a number');
select extensions.throws_ok($$select pg_temp.did(811, 'item', '{"state": "paid"}', 710)$$, 'P0001', 'bad_call', 'a draft is not paid');
select extensions.throws_ok($$select pg_temp.did(811, 'item', '{"lines": [{"label": "", "unit": 5}]}', 710)$$, 'P0001', 'needs_words', 'a line says what it is');
select pg_temp.did(812, 'item', '{"day": "2027-01-10", "lines": [{"label": "Dix reels", "qty": 2, "unit": 250.5, "secret": 1}, {"label": "Un tournage", "unit": 10}], "less": 1, "more": [{"label": "Timbre", "amount": 1}]}', 710);
select extensions.is(pg_temp.docs(), '[]', 'a draft is on no month'); select extensions.is(pg_temp.row(710)->'lines'->0, '{"label": "Dix reels", "qty": 2, "unit": 250.5}', 'a line holds what belongs in it');
select extensions.is(pg_temp.did(813, 'doc_number', '{}', 710)->>'number', 'GK-2027-007', 'it goes on from the live app');
select extensions.is(pg_temp.did(813, 'doc_number', '{}', 710)->>'number', 'GK-2027-007', 'the same press twice is one number');
select extensions.is((pg_temp.docs()->0->>'total')::numeric, 511.000, 'it adds up'); select extensions.is(pg_temp.docs()->0->>'note', null, 'and keeps our words to ourselves');
select extensions.throws_ok($$select pg_temp.did(814, 'doc_number', '{}', 710)$$, 'P0001', 'not_now', 'one number each');
select extensions.throws_ok($$select pg_temp.did(814, 'item', '{"title": "Other"}', 710)$$, 'P0001', 'not_now', 'and nothing in it changes');
select extensions.throws_ok($$select pg_temp.did(814, 'item_drop', '{}', 710)$$, 'P0001', 'not_now', 'nor is it set aside');
select pg_temp.did(815, 'undo', '{}', 813); select extensions.is(pg_temp.row(710)->>'number', null, 'taken back at once, it is a draft');
select extensions.is(pg_temp.did(816, 'doc_number', '{}', 710)->>'number', 'GK-2027-007', 'the same number again: no hole');
select pg_temp.did(817, 'item', '{"kind": "doc", "type": "invoice", "lang": "en", "title": "Second", "to": "Somebody", "day": "2027-01-11", "lines": [{"label": "A reel", "unit": 100}]}', 711);
select extensions.is(pg_temp.did(818, 'doc_number', '{}', 711)->>'number', 'GK-2027-008', 'the next one follows');
select extensions.throws_ok($$select pg_temp.did(819, 'undo', '{}', 816)$$, 'P0001', 'nothing_to_undo', 'a number with one after it stays');
select pg_temp.did(820, 'item', '{"kind": "doc", "type": "quote", "lang": "en", "title": "Quote", "to": "Somebody", "day": "2027-01-11", "lines": [{"label": "A reel", "unit": 100}]}', 712);
select extensions.is(pg_temp.did(821, 'doc_number', '{}', 712)->>'number', 'GK-D-2027-001', 'quotes count on their own');
select pg_temp.did(822, 'item', '{"state": "void"}', 711); select extensions.is(pg_temp.did(823, 'item', '{"kind": "doc", "type": "invoice", "lang": "en", "title": "Third", "to": "Somebody", "day": "2027-01-12", "lines": [{"label": "A reel", "unit": 100}]}', 713)->>'item', pg_temp.id(713)::text, 'a third');
select extensions.is(pg_temp.did(824, 'doc_number', '{}', 713)->>'number', 'GK-2027-009', 'a cancelled number is never used again');
select extensions.throws_ok($$select pg_temp.did(825, 'item', jsonb_build_object('kind', 'doc', 'type', 'invoice', 'lang', 'en', 'title', 'x', 'to', 'y', 'month', pg_temp.id(31), 'money', pg_temp.id(40)), 714)$$, 'P0001', 'not_found', 'a payment is of its own month');

-- What a client reads.
select pg_temp.as_('a5'); select extensions.is(pg_temp.docs()->0->>'number', 'GK-2027-007', 'who pays reads the paper'); select extensions.is(pg_temp.docs()->0->>'paid', null, 'not paid yet');
select pg_temp.as_('a6'); select extensions.is(pg_temp.docs(), 'null', 'who may not see money sees none');
select pg_temp.as_('a3'); select extensions.is(pg_temp.docs(), 'null', 'nor does an editor');
select pg_temp.as_('a1'); select pg_temp.did(830, 'paid', '{}', 40);
select extensions.is(pg_temp.docs()->0->>'paid', (now() at time zone 'Africa/Tunis')::date::text, 'the payment arrived, so the paper is paid');

-- The price of a month.
select extensions.throws_ok($$select pg_temp.did(831, 'month_price', '{"price": 1200, "deposit": 600}', 30)$$, 'P0001', 'paid_already', 'what arrived is not changed');
select extensions.throws_ok($$select pg_temp.did(831, 'month_price', '{"price": 100, "deposit": 600}', 30)$$, 'P0001', 'bad_call', 'the first half is not more than the whole');
select pg_temp.did(832, 'month_price', '{"price": 1200, "deposit": 500}', 30); select extensions.is(pg_temp.pays(), '{"deposit": 500, "balance": 700}', 'the rest is more');
select pg_temp.did(833, 'undo', '{}', 832); select extensions.is(pg_temp.pays(), '{"deposit": 500, "balance": 500}', 'taken back');
select pg_temp.did(834, 'month_price', '{"price": 490}', 31); select extensions.is((select jsonb_agg(jsonb_build_array(y->>'label', y->'amount')) from jsonb_array_elements(public.next_month(pg_temp.id(31))->'money') y), '[["full", 490.000]]', 'a small one is paid at once');
select pg_temp.did(835, 'month_price', '{"price": 2999, "deposit": 1499.5}', 31); select extensions.is((select sum((y->>'amount')::numeric) from jsonb_array_elements(public.next_month(pg_temp.id(31))->'money') y), 2999.000, 'or in two');
select extensions.is(jsonb_array_length(public.next_list('money')->'payments'), 4, 'a payment of nothing is no payment');
select pg_temp.did(836, 'month_price', '{"price": 0}', 31); select extensions.is((select count(*)::int from jsonb_array_elements(public.next_month(pg_temp.id(31))->'money') y where y->>'opens' is not null), 0, 'a month for nothing waits for no money');

reset role;
select extensions.ok(not has_function_privilege('anon', 'g.press(uuid, text, uuid, text, jsonb)', 'execute') and not has_function_privilege('authenticated', 'g.list_money()', 'execute') and not has_function_privilege('authenticated', 'g.press_things(uuid, text, uuid, text, jsonb)', 'execute'), 'the back doors are shut');
select * from extensions.finish();
rollback;
