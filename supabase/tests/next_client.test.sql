-- The new Gecko app, the client's month: the day it is filmed, and when each reel was agreed.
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

-- A studio, a brand, a client who decides, one who only reads, an editor, and somebody from another brand.
insert into g.people (id, user_id, name, side, role) values
  (pg_temp.id(1), '00000000-0000-4000-8000-0000000000a1', 'Founder', 'gecko', 'founder'),
  (pg_temp.id(2), '00000000-0000-4000-8000-0000000000a2', 'Editor', 'gecko', 'editor'),
  (pg_temp.id(3), '00000000-0000-4000-8000-0000000000a3', 'Yasmine', 'client', null),
  (pg_temp.id(4), '00000000-0000-4000-8000-0000000000a4', 'Karim', 'client', null),
  (pg_temp.id(5), '00000000-0000-4000-8000-0000000000a5', 'Somebody else', 'client', null);
insert into g.brands (id, name) values (pg_temp.id(20), 'Maison Test'), (pg_temp.id(21), 'Another');
insert into g.months (id, brand_id, name) values (pg_temp.id(10), pg_temp.id(20), '2027-01'), (pg_temp.id(11), pg_temp.id(21), '2027-01');
insert into g.seats (person_id, brand_id, decides) values
  (pg_temp.id(1), pg_temp.id(20), true), (pg_temp.id(2), pg_temp.id(20), true), (pg_temp.id(3), pg_temp.id(20), true), (pg_temp.id(4), pg_temp.id(20), false), (pg_temp.id(5), pg_temp.id(21), true);
create function pg_temp.reel() returns jsonb language sql as $$ select public.next_month(pg_temp.id(10))->'reels'->0 $$;
create function pg_temp.seen() returns text language sql security definer as $$ select g.mark(g.page(pg_temp.id(50), 'all')) $$;
grant execute on all functions in schema pg_temp to authenticated;

create function pg_temp.shoot() returns jsonb language sql as $$ select public.next_month(pg_temp.id(10))->'shoot' $$;
grant execute on all functions in schema pg_temp to authenticated;
set local role authenticated;
select pg_temp.as_('a1');
select extensions.is(pg_temp.shoot(), 'null', 'no day yet');
select extensions.lives_ok($$select public.next_press(pg_temp.id(200), 'shoot', pg_temp.id(10), null, '{"day": "2027-01-20", "at": "09:30", "place": " La Marsa ", "ready": ["Two jars", " ", "A table"]}')$$, 'the founder sets the day');
select extensions.is(pg_temp.shoot(), '{"day": "2027-01-20", "at": "09:30", "place": "La Marsa", "ready": ["Two jars", "A table"]}'::jsonb, 'and it reads as it was meant');
select extensions.lives_ok($$select public.next_press(pg_temp.id(200), 'shoot', pg_temp.id(10), null, '{"day": "2027-02-01"}')$$, 'the same press twice');
select extensions.is(pg_temp.shoot()->>'day', '2027-01-20', 'counts once');
select extensions.throws_ok($$select public.next_press(pg_temp.id(201), 'shoot', pg_temp.id(10), null, '{"day": "2027-02-31"}')$$, 'P0001', 'bad_call', 'a day that doesn''t exist');
select extensions.throws_ok($$select public.next_press(pg_temp.id(202), 'shoot', pg_temp.id(10), null, '{"day": "2027-02-01", "at": "25:00"}')$$, 'P0001', 'bad_call', 'an hour that doesn''t exist');
select extensions.throws_ok($$select public.next_press(pg_temp.id(203), 'shoot', pg_temp.id(10), null, '{"day": "2027-02-01", "ready": "all"}')$$, 'P0001', 'bad_call', 'a list that isn''t one');

select pg_temp.as_('a3');
select extensions.is(pg_temp.shoot()->>'place', 'La Marsa', 'the client reads it');
select extensions.throws_ok($$select public.next_press(pg_temp.id(204), 'shoot', pg_temp.id(10), null, '{"day": "2027-02-01"}')$$, 'P0001', 'not_you', 'and can''t move it');
select pg_temp.as_('a2');
select extensions.throws_ok($$select public.next_press(pg_temp.id(205), 'shoot', pg_temp.id(10), null, '{"day": null}')$$, 'P0001', 'not_you', 'nor can an editor');
select pg_temp.as_('a5');
select extensions.throws_ok($$select public.next_press(pg_temp.id(206), 'shoot', pg_temp.id(10), null, '{"day": null}')$$, 'P0001', 'not_found', 'another brand doesn''t know it exists');
select extensions.throws_ok($$select public.next_press(pg_temp.id(207), 'undo', pg_temp.id(200), null)$$, 'P0001', 'not_found', 'nor its press');

select pg_temp.as_('a1');
select extensions.lives_ok($$select public.next_press(pg_temp.id(208), 'shoot', pg_temp.id(10), null, '{"day": null}')$$, 'the day is taken away');
select extensions.is(pg_temp.shoot(), 'null', 'gone');
select extensions.throws_ok($$select public.next_press(pg_temp.id(209), 'undo', pg_temp.id(200), null)$$, 'P0001', 'nothing_to_undo', 'only the last change can be undone');
select extensions.lives_ok($$select public.next_press(pg_temp.id(210), 'undo', pg_temp.id(208), null)$$, 'undone');
select extensions.is(pg_temp.shoot()->>'at', '09:30', 'and everything is back');

-- ---------- when they said yes ----------
select extensions.lives_ok($$select public.next_type(pg_temp.id(100), jsonb_build_array(
  jsonb_build_object('reel', pg_temp.id(50), 'month', pg_temp.id(10)),
  jsonb_build_object('line', pg_temp.id(51), 'reel', pg_temp.id(50), 'kind', 'title', 'text', 'The kettle', 'pos', 'a'),
  jsonb_build_object('line', pg_temp.id(52), 'reel', pg_temp.id(50), 'kind', 'idea', 'text', 'She has until it boils.', 'pos', 'b'),
  jsonb_build_object('line', pg_temp.id(53), 'reel', pg_temp.id(50), 'kind', 'say', 'text', 'Three minutes.', 'pos', 'c')))$$, 'a reel is written');
select extensions.lives_ok($$select public.next_press(pg_temp.id(101), 'send', pg_temp.id(50), pg_temp.seen(), '{"scope": "all"}')$$, 'the old presses still work through the new door');
select extensions.is(pg_temp.reel()->'agreed_at', 'null', 'no yes, no day');
select pg_temp.as_('a3');
select extensions.lives_ok($$select public.next_press(pg_temp.id(102), 'yes', pg_temp.id(50), '1')$$, 'she says yes');
select extensions.is((pg_temp.reel()->>'agreed_at')::timestamptz::date, now()::date, 'and the day is written');
select extensions.lives_ok($$select public.next_press(pg_temp.id(103), 'reopen', pg_temp.id(50), null, jsonb_build_object('items', jsonb_build_array(jsonb_build_object('id', pg_temp.id(60), 'line', pg_temp.id(52), 'kind', 'note', 'text', 'In my kitchen?'))))$$, 'she changes her mind before it is filmed');
select extensions.is(pg_temp.reel()->'agreed_at', 'null', 'and that yes is no longer shown');
reset role;
select extensions.ok(not has_function_privilege('authenticated', 'g.press_before(uuid, text, uuid, text, jsonb)', 'execute') and not has_function_privilege('authenticated', 'g.put_shoot(uuid, jsonb)', 'execute')
  and not has_function_privilege('authenticated', 'g.month_before(uuid)', 'execute') and not has_table_privilege('authenticated', 'g.shoots', 'select'), 'nothing behind the doors can be reached');

select * from extensions.finish();
rollback;
