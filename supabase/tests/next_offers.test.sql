-- The new Gecko app, a proposal as a link: who may make one, what its code opens, the yes, the deposit, and the month after it.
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

-- A founder, an editor, and a client of another brand.
insert into g.people (id, user_id, name, side, role) values
  (pg_temp.id(1), '00000000-0000-4000-8000-0000000000a1', 'Founder', 'gecko', 'founder'),
  (pg_temp.id(2), '00000000-0000-4000-8000-0000000000a2', 'Editor', 'gecko', 'editor'),
  (pg_temp.id(5), '00000000-0000-4000-8000-0000000000a5', 'Somebody else', 'client', null);
insert into g.brands (id, name) values (pg_temp.id(20), 'Maison Test'), (pg_temp.id(21), 'Another');
insert into g.seats (person_id, brand_id) values (pg_temp.id(5), pg_temp.id(21));

create function pg_temp.make(press int, offer int, brand int, code text, more jsonb default '{}') returns jsonb language sql as $$
  select public.next_press(pg_temp.id(press), 'offer', pg_temp.id(offer), null, jsonb_build_object('brand', pg_temp.id(brand), 'brand_name', 'New brand', 'code', code, 'title', 'Our proposal', 'lang', 'fr', 'file', 'shelf', 'pages', '[{"w": 1600, "h": 900}]'::jsonb, 'price', 2999, 'deposit', 1500, 'pay', 'By transfer') || more) $$;
create function pg_temp.mine(offer int) returns jsonb language sql as $$ select x from jsonb_array_elements(public.next_home()->'offers') x where x->>'id' = pg_temp.id(offer)::text $$;
create function pg_temp.count(what text) returns bigint language plpgsql security definer as $$ declare n bigint; begin execute 'select count(*) from ' || what into n; return n; end $$;
create function pg_temp.later() returns void language sql security definer as $$ update g.offers set seen_at = seen_at - interval '2 hours' $$;
grant execute on all functions in schema pg_temp to authenticated, anon;

-- ---------- who reaches what ----------
select extensions.is((select string_agg(p.proname, ' ' order by p.proname) from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname ~ '^(lead|form)_' and has_function_privilege('anon', p.oid, 'execute')), 'form_read form_save lead_delivery lead_offer lead_seen lead_yes', 'somebody signed out has six doors, and each asks for a code');
select extensions.ok(not has_table_privilege('anon', 'g.offers', 'select') and not has_table_privilege('authenticated', 'g.offers', 'select'), 'and the list of proposals is no door');

-- ---------- making one ----------
set local role authenticated;
select pg_temp.as_('a2');
select extensions.throws_ok($$select pg_temp.make(100, 60, 20, 'maison-test-abc234')$$, 'P0001', 'not_you', 'an editor sells nothing');
select extensions.is(public.next_home()->'offers', null, 'and sees no proposal');
select extensions.is(public.next_may_file(), false, 'nor puts a file on the shelf');
select pg_temp.as_('a5');
select extensions.throws_ok($$select pg_temp.make(101, 60, 20, 'maison-test-abc234')$$, 'P0001', 'not_you', 'nor does a client');
select extensions.is(public.next_home()->'offers', null, 'who sees none either');
select extensions.is(public.next_may_file(), false, 'and files nothing');

select pg_temp.as_('a1');
select extensions.is(public.next_may_file(), true, 'the founder may put a document on the shelf');
select extensions.lives_ok($$select pg_temp.make(102, 60, 20, 'maison-test-abc234')$$, 'and make a proposal');
select extensions.lives_ok($$select pg_temp.make(102, 60, 20, 'maison-test-abc234')$$, 'the same press twice');
select extensions.is(jsonb_array_length(public.next_home()->'offers'), 1, 'is one proposal');
select extensions.is(pg_temp.mine(60)->>'name', 'Maison Test', 'with its brand');
select extensions.throws_ok($$select pg_temp.make(103, 61, 20, 'maison-test-abc234')$$, 'P0001', 'bad_call', 'two proposals never share an address');
select extensions.throws_ok($$select pg_temp.make(104, 61, 20, 'Maison Test')$$, 'P0001', 'bad_call', 'an address is letters, numbers and dashes');
select extensions.throws_ok($$select pg_temp.make(105, 61, 20, 'maison-test-abc235', '{"deposit": 3000}')$$, 'P0001', 'bad_call', 'booking never costs more than the price');
select extensions.throws_ok($$select pg_temp.make(106, 61, 20, 'maison-test-abc235', '{"title": " "}')$$, 'P0001', 'needs_words', 'it has a name');
select extensions.lives_ok($$select pg_temp.make(107, 62, 22, 'new-brand-abc234')$$, 'a proposal brings its own brand');
select extensions.is(pg_temp.mine(62)->>'name', 'New brand', 'by its name');
select extensions.lives_ok($$select public.next_press(pg_temp.id(108), 'undo', pg_temp.id(107), null)$$, 'taken back');
select extensions.is(pg_temp.mine(62), null, 'it is gone');
select extensions.is((select count(*)::int from jsonb_array_elements(public.next_home()->'brands') b where b->>'name' = 'New brand'), 0, 'and its brand with it');

-- ---------- the lead reads ----------
set local role anon;
select pg_temp.as_(null);
select extensions.throws_ok($$select public.lead_offer('maison-test-abc235')$$, 'P0001', 'not_found', 'a wrong code says nothing');
select extensions.throws_ok($$select public.lead_offer('new-brand-abc234')$$, 'P0001', 'not_found', 'nor does one that was taken back');
select extensions.throws_ok($$select public.lead_offer(null)$$, 'P0001', 'not_found', 'nor none');
select extensions.is(public.lead_offer('maison-test-abc234') - 'pages', '{"name": "Maison Test", "title": "Our proposal", "lang": "fr", "file": "shelf", "price": 2999, "deposit": 1500, "yes": false, "mine": false, "who": null, "pay": null, "paid": false, "gecko": false}'::jsonb, 'the right one shows the document and the price, and not yet how to pay');
select extensions.lives_ok($$select public.lead_seen('maison-test-abc234')$$, 'opening it is counted');
select extensions.lives_ok($$select public.lead_seen('maison-test-abc234')$$, 'opening it again right away');
set local role authenticated;
select pg_temp.as_('a1');
select extensions.lives_ok($$select public.lead_seen('maison-test-abc234')$$, 'and Gecko looking at it');
select extensions.is(pg_temp.mine(60)->>'seen', '1', 'is still one');
select pg_temp.later();
select extensions.lives_ok($$select public.lead_seen('maison-test-abc234')$$, 'Gecko again, later');
select extensions.is(pg_temp.mine(60)->>'seen', '1', 'never counts');
set local role anon;
select pg_temp.as_(null);
select extensions.lives_ok($$select public.lead_seen('maison-test-abc234')$$, 'the lead, later');
set local role authenticated;
select pg_temp.as_('a1');
select extensions.is(pg_temp.mine(60)->>'seen', '2', 'does');
select extensions.throws_ok($$select public.next_press(pg_temp.id(109), 'undo', pg_temp.id(102), null)$$, 'P0001', 'nothing_to_undo', 'once it was read, it can be closed, not taken back');

-- ---------- closed, and open again ----------
select extensions.lives_ok($$select public.next_press(pg_temp.id(110), 'offer_shut', pg_temp.id(60), null)$$, 'closed');
set local role anon;
select pg_temp.as_(null);
select extensions.is(public.lead_offer('maison-test-abc234'), '{"closed": true, "name": "Maison Test", "lang": "fr"}'::jsonb, 'the page says so, and shows no price');
select extensions.throws_ok($$select public.lead_yes('maison-test-abc234', pg_temp.id(120), pg_temp.hash('phone'), '{"name": "Yasmine", "phone": "20 000 000"}')$$, 'P0001', 'not_now', 'nobody says yes to it');
set local role authenticated;
select pg_temp.as_('a1');
select extensions.lives_ok($$select public.next_press(pg_temp.id(111), 'offer_open', pg_temp.id(60), null)$$, 'open again');
select extensions.throws_ok($$select public.next_press(pg_temp.id(112), 'offer_paid', pg_temp.id(60), null, jsonb_build_object('month', pg_temp.id(10), 'name', '2027-01', 'invite', pg_temp.id(70)))$$, 'P0001', 'not_now', 'no deposit before a yes');

-- ---------- the yes ----------
set local role anon;
select pg_temp.as_(null);
select extensions.throws_ok($$select public.lead_yes('maison-test-abc234', pg_temp.id(121), pg_temp.hash('phone'), '{"name": " ", "phone": "20 000 000"}')$$, 'P0001', 'needs_words', 'a yes has a name');
select extensions.throws_ok($$select public.lead_yes('maison-test-abc234', pg_temp.id(121), pg_temp.hash('phone'), '{"name": "Yasmine", "phone": "20"}')$$, 'P0001', 'needs_words', 'and a number to write to');
select extensions.throws_ok($$select public.lead_yes('maison-test-abc234', pg_temp.id(121), pg_temp.hash('phone'), '{"name": "Yasmine", "phone": "20 000 000", "email": "yasmine"}')$$, 'P0001', 'needs_words', 'and no half email');
select extensions.throws_ok($$select public.lead_yes('maison-test-abc234', pg_temp.id(121), 'phone', '{"name": "Yasmine", "phone": "20 000 000"}')$$, 'P0001', 'bad_call', 'and a device');
select extensions.lives_ok($$select public.lead_yes('maison-test-abc234', pg_temp.id(121), pg_temp.hash('phone'), '{"name": " Yasmine ", "phone": "20 000 000", "email": ""}')$$, 'yes');
select extensions.lives_ok($$select public.lead_yes('maison-test-abc234', pg_temp.id(122), pg_temp.hash('phone'), '{"name": "Yasmine", "phone": "20 000 000"}')$$, 'the same phone twice');
select extensions.throws_ok($$select public.lead_yes('maison-test-abc234', pg_temp.id(123), pg_temp.hash('other'), '{"name": "Karim", "phone": "20 000 001"}')$$, 'P0001', 'not_now', 'another phone is too late');
select extensions.is(pg_temp.count($$g.people where name = 'Yasmine'$$), 1::bigint, 'is one person');
select extensions.is(public.lead_offer('maison-test-abc234', pg_temp.hash('phone')) @> '{"yes": true, "mine": true, "who": "Yasmine", "pay": "By transfer", "paid": false}', true, 'that phone reads how to pay');
select extensions.is(public.lead_offer('maison-test-abc234', pg_temp.hash('other')) @> '{"yes": true, "mine": false, "who": null, "pay": null}', true, 'another phone learns no name and no payment');

-- ---------- the deposit, and the month ----------
set local role authenticated;
select pg_temp.as_('a1');
select extensions.is(pg_temp.mine(60)->'contact'->>'phone', '20 000 000', 'Gecko knows who to write to');
select extensions.throws_ok($$select public.next_press(pg_temp.id(130), 'offer_shut', pg_temp.id(60), null)$$, 'P0001', 'not_now', 'a yes can''t be shut out');
select pg_temp.as_('a2');
select extensions.throws_ok($$select public.next_press(pg_temp.id(131), 'offer_paid', pg_temp.id(60), null, jsonb_build_object('month', pg_temp.id(10), 'name', '2027-01', 'invite', pg_temp.id(70)))$$, 'P0001', 'not_you', 'an editor takes no money');
select pg_temp.as_('a1');
select extensions.lives_ok($$select public.next_press(pg_temp.id(132), 'offer_paid', pg_temp.id(60), null, jsonb_build_object('month', pg_temp.id(10), 'name', '2027-01', 'invite', pg_temp.id(70)))$$, 'the deposit opens the month');
select extensions.lives_ok($$select public.next_press(pg_temp.id(132), 'offer_paid', pg_temp.id(60), null, jsonb_build_object('month', pg_temp.id(10), 'name', '2027-01', 'invite', pg_temp.id(70)))$$, 'the same press twice');
select extensions.is(pg_temp.count($$g.money where amount = 1500 and label = 'deposit' and paid_on is not null and opens = 'shoot'$$), 1::bigint, 'counts one deposit, paid');
select extensions.is(pg_temp.count($$g.money where amount = 1499 and label = 'balance' and paid_on is null and opens = 'files'$$), 1::bigint, 'and the rest, for later');
select extensions.throws_ok($$select public.next_press(pg_temp.id(133), 'offer_paid', pg_temp.id(60), null, jsonb_build_object('month', pg_temp.id(11), 'name', '2027-02', 'invite', pg_temp.id(71)))$$, 'P0001', 'not_now', 'a deposit arrives once');
select extensions.lives_ok($$select public.next_press(pg_temp.id(134), 'undo', pg_temp.id(132), null)$$, 'pressed by mistake: taken back');
select extensions.is(pg_temp.mine(60)->>'month', null, 'no month');
select extensions.lives_ok($$select public.next_press(pg_temp.id(135), 'offer_paid', pg_temp.id(60), null, jsonb_build_object('month', pg_temp.id(12), 'name', '2027-01', 'invite', pg_temp.id(72)))$$, 'and pressed again when it did arrive');
select extensions.is(public.lead_offer('maison-test-abc234', pg_temp.hash('phone'))->>'paid', 'true', 'the lead''s page knows');

-- ---------- the way in ----------
reset role;
select extensions.is(public.next_open_link(pg_temp.hash('phone'), pg_temp.hash('device'))->>'name', 'Yasmine', 'the phone that said yes opens the month, with the key it made itself');
select extensions.throws_ok($$select public.next_open_link(pg_temp.hash('other'), pg_temp.hash('device'))$$, 'P0001', 'link_unknown', 'another phone doesn''t');
select public.next_opened(pg_temp.hash('phone'), pg_temp.hash('device'), '00000000-0000-4000-8000-0000000000a6');
set local role authenticated;
select pg_temp.as_('a6');
select extensions.is(public.next_home()->'months'->0->>'id', pg_temp.id(12)::text, 'and they are in their month');
select extensions.is(public.next_home()->'offers', null, 'with no view on what Gecko sells');
select pg_temp.as_('a1');
select extensions.throws_ok($$select public.next_press(pg_temp.id(136), 'undo', pg_temp.id(135), null)$$, 'P0001', 'nothing_to_undo', 'which can''t be taken back any more');

-- ---------- the questions after the yes ----------
set local role anon;
select pg_temp.as_(null);
select extensions.is(public.form_read('maison-test-abc234', pg_temp.hash('phone'))->'form', '{}'::jsonb, 'the phone that said yes has its questions, unanswered');
select extensions.throws_ok($$select public.form_read('maison-test-abc234', pg_temp.hash('other'))$$, 'P0001', 'not_found', 'another phone has none');
select extensions.lives_ok($$select public.form_save('maison-test-abc234', pg_temp.hash('phone'), '{"oneline": "We bake", "feel": ["warm", "bold"]}')$$, 'an answer is kept as it is typed');
select extensions.is(public.form_read('maison-test-abc234', pg_temp.hash('phone'))->'form'->>'oneline', 'We bake', 'and is there again');
select extensions.is(public.form_read('maison-test-abc234', pg_temp.hash('phone'))->>'done', 'false', 'not sent yet');
select extensions.throws_ok($$select public.form_read('maison-test-abc234', null)$$, 'P0001', 'not_found', 'the address alone shows no answer');
select extensions.throws_ok($$select public.form_save('maison-test-abc234', pg_temp.hash('other'), '{"oneline": "Mine now"}')$$, 'P0001', 'not_found', 'another phone answers nothing');
select extensions.throws_ok($$select public.form_save('maison-test-abc234', null, '{"oneline": "Mine now"}')$$, 'P0001', 'not_found', 'nor does no phone');
select extensions.throws_ok($$select public.form_save('maison-test-abc236', null, '{"oneline": "Before a yes"}')$$, 'P0001', 'not_found', 'nor anybody before a yes');
select extensions.throws_ok($$select public.form_save('maison-test-abc234', pg_temp.hash('phone'), '{"Not a key": "x"}')$$, 'P0001', 'bad_call', 'an answer has a plain name');
select extensions.throws_ok($$select public.form_save('maison-test-abc234', pg_temp.hash('phone'), '{"oneline": {"a": 1}}')$$, 'P0001', 'bad_call', 'and is words, or picked words');
select extensions.throws_ok($$select public.form_save('maison-test-abc234', pg_temp.hash('phone'), '{"feel": [1]}')$$, 'P0001', 'bad_call', 'nothing else in a list');
select extensions.throws_ok($$select public.form_save('maison-test-abc234', pg_temp.hash('phone'), '[]')$$, 'P0001', 'bad_call', 'nor a list by itself');
select extensions.throws_ok($$select public.form_save('maison-test-abc234', pg_temp.hash('phone'), jsonb_build_object('oneline', repeat('x', 6001)))$$, 'P0001', 'bad_call', 'nor a book');
select extensions.throws_ok($$select public.form_save('maison-test-abc234', pg_temp.hash('phone'), null)$$, 'P0001', 'bad_call', 'nor nothing');
select extensions.is(pg_temp.count($$g.events where what = 'offer_form'$$), 0::bigint, 'Gecko is not told of every letter');
select extensions.lives_ok($$select public.form_save('maison-test-abc234', pg_temp.hash('phone'), '{"oneline": "We bake at night"}', true)$$, 'sent');
select extensions.lives_ok($$select public.form_save('maison-test-abc234', pg_temp.hash('phone'), '{"oneline": "We bake at night"}', true)$$, 'sent twice');
select extensions.is(pg_temp.count($$g.events where what = 'offer_form'$$), 1::bigint, 'is told once');
select extensions.lives_ok($$select public.form_save('maison-test-abc234', pg_temp.hash('phone'), '{"oneline": "We bake at dawn"}')$$, 'and an answer can still change');
select extensions.is(public.form_read('maison-test-abc234', pg_temp.hash('phone'))->>'done', 'true', 'without being unsent');
set local role authenticated;
select pg_temp.as_('a1');
select extensions.is(pg_temp.mine(60)->'form'->>'oneline', 'We bake at dawn', 'the founder reads it with the proposal');
select extensions.ok(pg_temp.mine(60)->>'form_done' is not null and pg_temp.mine(60)->>'form_at' is not null, 'and when it came');

-- ---------- a small job, paid at once ----------
select extensions.lives_ok($$select pg_temp.make(140, 63, 20, 'maison-test-abc236', '{"price": 490, "deposit": 490}')$$, 'paid in full to book');
set local role anon;
select pg_temp.as_(null);
select extensions.lives_ok($$select public.lead_yes('maison-test-abc236', pg_temp.id(141), pg_temp.hash('second'), '{"name": "Karim", "phone": "+216 20 000 001"}')$$, 'yes');
set local role authenticated;
select pg_temp.as_('a1');
select extensions.throws_ok($$select public.next_press(pg_temp.id(142), 'offer_paid', pg_temp.id(63), null, jsonb_build_object('month', pg_temp.id(13), 'name', '2027-01', 'invite', pg_temp.id(73)))$$, 'P0001', 'month_exists', 'a brand has each month once');
select extensions.lives_ok($$select public.next_press(pg_temp.id(143), 'offer_paid', pg_temp.id(63), null, jsonb_build_object('month', pg_temp.id(13), 'name', '2027-02', 'invite', pg_temp.id(73)))$$, 'the next one');
select extensions.is(pg_temp.count('g.money where month_id = ' || quote_literal(pg_temp.id(13)) || $$ and label = 'full' and amount = 490 and paid_on is not null$$), 1::bigint, 'one payment');
select extensions.is(pg_temp.count('g.money where month_id = ' || quote_literal(pg_temp.id(13))), 1::bigint, 'and no other');

select * from extensions.finish();
rollback;
