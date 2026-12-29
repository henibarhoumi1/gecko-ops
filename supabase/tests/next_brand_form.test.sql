-- The new Gecko app, the questions inside a month: who asks, who answers, who reads.
begin;
create extension if not exists pgtap with schema extensions;
select extensions.no_plan();

insert into auth.users (id, aud, role, email, encrypted_password, email_confirmed_at, raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
select ('00000000-0000-4000-8000-0000000000' || n)::uuid, 'authenticated', 'authenticated', n || '@next.test', '', now(), '{}', '{}', now(), now()
from unnest(array['a1', 'a3', 'a5', 'a6', 'a7']) n;
create function pg_temp.as_(n text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', case when n is null then '' else '00000000-0000-4000-8000-0000000000' || n end, true),
         set_config('request.jwt.claims', case when n is null then '' else format('{"sub":"00000000-0000-4000-8000-0000000000%s","role":"authenticated"}', n) end, true);
$$;
create function pg_temp.id(n int) returns uuid language sql immutable as $$ select ('30000000-0000-4000-8000-' || lpad(n::text, 12, '0'))::uuid $$;
create function pg_temp.sent() returns bigint language sql security definer as $$ select count(*) from g.events where what = 'brand_form' $$;
insert into g.people (id, user_id, name, side, role) values
  (pg_temp.id(1), '00000000-0000-4000-8000-0000000000a1', 'Founder', 'gecko', 'founder'),
  (pg_temp.id(3), '00000000-0000-4000-8000-0000000000a3', 'Editor', 'gecko', 'editor'),
  (pg_temp.id(5), '00000000-0000-4000-8000-0000000000a5', 'Decides', 'client', null),
  (pg_temp.id(6), '00000000-0000-4000-8000-0000000000a6', 'Another brand', 'client', null),
  (pg_temp.id(7), '00000000-0000-4000-8000-0000000000a7', 'Reads', 'client', null);
insert into g.brands (id, name) values (pg_temp.id(20), 'Maison Test'), (pg_temp.id(21), 'Another');
insert into g.seats (person_id, brand_id, decides) values (pg_temp.id(3), pg_temp.id(20), true), (pg_temp.id(5), pg_temp.id(20), true), (pg_temp.id(6), pg_temp.id(21), true), (pg_temp.id(7), pg_temp.id(20), false);
insert into g.months (id, brand_id, name) values (pg_temp.id(30), pg_temp.id(20), '2027-01'), (pg_temp.id(31), pg_temp.id(21), '2027-01');
grant execute on all functions in schema pg_temp to authenticated, anon;

set local role authenticated; select pg_temp.as_('a5');
select extensions.throws_ok($$select public.next_form(pg_temp.id(30))$$, 'P0001', 'not_found', 'no questions before Gecko asks');
select extensions.throws_ok($$select public.next_form_ask(pg_temp.id(30), 'brand')$$, 'P0001', 'not_you', 'a client does not ask');
select extensions.throws_ok($$select * from g.forms$$, '42501', null, 'the table itself is closed');
select pg_temp.as_('a3');
select extensions.throws_ok($$select public.next_form_ask(pg_temp.id(30), 'brand')$$, 'P0001', 'not_you', 'nor does an editor');
select pg_temp.as_('a1');
select extensions.throws_ok($$select public.next_form_ask(pg_temp.id(30), 'other')$$, 'P0001', 'bad_call', 'only the questions there are');
select extensions.throws_ok($$select public.next_form_ask(pg_temp.id(39), 'brand')$$, 'P0001', 'not_found', 'a month that exists');
select extensions.lives_ok($$select public.next_form_ask(pg_temp.id(30), 'brand')$$, 'the founder asks');
select extensions.lives_ok($$select public.next_form_ask(pg_temp.id(30))$$, 'takes it back');
select extensions.is(public.next_home()->'forms', '[]'::jsonb, 'and it is gone');
select extensions.lives_ok($$select public.next_form_ask(pg_temp.id(30), 'kitchen')$$, 'asks again, other questions');
select extensions.is(public.next_home()->'forms'->0->>'kind', 'kitchen', 'the first screen knows');
select extensions.throws_ok($$select public.next_form_save(pg_temp.id(30), '{"baker": "Me"}')$$, 'P0001', 'not_you', 'Gecko does not answer for them');

select pg_temp.as_('a6');
select extensions.throws_ok($$select public.next_form(pg_temp.id(30))$$, 'P0001', 'not_found', 'another brand sees nothing');
select extensions.throws_ok($$select public.next_form_save(pg_temp.id(30), '{"baker": "Me"}', true)$$, 'P0001', 'not_found', 'and writes nothing');
select extensions.is(public.next_home()->'forms', '[]'::jsonb, 'nor on its first screen');
select pg_temp.as_('a7');
select extensions.is(public.next_form(pg_temp.id(30))->'form', '{}'::jsonb, 'whoever only reads may read');
select extensions.throws_ok($$select public.next_form_save(pg_temp.id(30), '{"baker": "Me"}')$$, 'P0001', 'not_you', 'and not write');
select pg_temp.as_('a5');
select extensions.lives_ok($$select public.next_form_save(pg_temp.id(30), '{"baker": "Leila", "faces": ["team"]}')$$, 'an answer is kept as it is typed');
select extensions.is(pg_temp.sent(), 0::bigint, 'Gecko is not told of every letter');
select extensions.throws_ok($$select public.next_form_save(pg_temp.id(30), '{"baker": {"a": 1}}')$$, 'P0001', 'bad_call', 'an answer is words');
select extensions.throws_ok($$select public.next_form_save(pg_temp.id(30), null)$$, 'P0001', 'bad_call', 'nothing is no answer');
select extensions.lives_ok($$select public.next_form_save(pg_temp.id(30), '{"baker": "Leila"}', true)$$, 'sent');
select extensions.lives_ok($$select public.next_form_save(pg_temp.id(30), '{"baker": "Leila"}', true)$$, 'sent twice');
select extensions.is(pg_temp.sent(), 1::bigint, 'is told once');
select extensions.lives_ok($$select public.next_form_save(pg_temp.id(30), '{"baker": "Sana"}')$$, 'and an answer can still change');
select pg_temp.as_('a1');
select extensions.is(public.next_home()->'forms'->0->'form'->>'baker', 'Sana', 'Gecko reads the latest');
select extensions.ok(public.next_home()->'forms'->0->>'form_done' is not null, 'and that it was sent');
select extensions.throws_ok($$select public.next_form_ask(pg_temp.id(30))$$, 'P0001', 'not_now', 'what was answered is not taken back');
select pg_temp.as_('a3');
select extensions.is(public.next_home() ? 'forms', false, 'an editor sees none of it');
select extensions.throws_ok($$select public.next_form(pg_temp.id(30))$$, 'P0001', 'not_found', 'by no door');
select extensions.finish();
rollback;
