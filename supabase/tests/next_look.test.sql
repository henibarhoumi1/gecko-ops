-- The new Gecko app: seeing a month as one of the client's people. The same words, nothing more, and no way to act as them.
begin;
create extension if not exists pgtap with schema extensions;
select extensions.no_plan();

insert into auth.users (id, aud, role, email, encrypted_password, email_confirmed_at, raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
select ('00000000-0000-4000-8000-0000000000' || n)::uuid, 'authenticated', 'authenticated', n || '@look.test', '', now(), '{}', '{}', now(), now()
from unnest(array['a1', 'a2', 'a3', 'a5', 'a9']) n;
create function pg_temp.as_(n text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', case when n is null then '' else '00000000-0000-4000-8000-0000000000' || n end, true),
         set_config('request.jwt.claims', case when n is null then '' else format('{"sub":"00000000-0000-4000-8000-0000000000%s","role":"authenticated"}', n) end, true);
$$;
create function pg_temp.id(n int) returns uuid language sql immutable as $$ select ('30000000-0000-4000-8000-' || lpad(n::text, 12, '0'))::uuid $$;
insert into g.people (id, user_id, name, side, role) values
  (pg_temp.id(1), '00000000-0000-4000-8000-0000000000a1', 'Founder', 'gecko', 'founder'),
  (pg_temp.id(2), '00000000-0000-4000-8000-0000000000a2', 'Producer', 'gecko', 'producer'),
  (pg_temp.id(3), '00000000-0000-4000-8000-0000000000a3', 'Editor', 'gecko', 'editor'),
  (pg_temp.id(5), '00000000-0000-4000-8000-0000000000a5', 'Decides', 'client', null),
  (pg_temp.id(6), null, 'Not opened yet', 'client', null);
insert into g.people (id, user_id, name, side, role, gone) values (pg_temp.id(7), null, 'Gone', 'client', null, true);
insert into g.brands (id, name) values (pg_temp.id(20), 'Maison Test'), (pg_temp.id(21), 'Another');
insert into g.seats (person_id, brand_id, decides, money) values (pg_temp.id(3), pg_temp.id(20), true, true), (pg_temp.id(5), pg_temp.id(20), true, false), (pg_temp.id(6), pg_temp.id(20), true, false);
insert into g.months (id, brand_id, name) values (pg_temp.id(30), pg_temp.id(20), '2027-01'), (pg_temp.id(31), pg_temp.id(21), '2027-01');
grant execute on all functions in schema pg_temp to authenticated, anon;

set local role authenticated;
select pg_temp.as_('a1');
select public.next_form_ask(pg_temp.id(30), 'kitchen');
select public.next_paper_save(pg_temp.id(50), jsonb_build_object('kind', 'text', 'brand', pg_temp.id(20), 'title', 'For them', 'body', 'Hello', 'who', 'client'));
select public.next_paper_save(pg_temp.id(51), jsonb_build_object('kind', 'text', 'brand', pg_temp.id(20), 'title', 'For us', 'body', 'Secret', 'who', 'gecko'));

-- What they get and what Gecko sees over their shoulder is the same answer, word for word.
select pg_temp.as_('a5');
create temp table theirs on commit drop as select public.next_home() h, public.next_month(pg_temp.id(30)) m, public.next_form(pg_temp.id(30)) f, public.next_paper(pg_temp.id(50)) p;
select pg_temp.as_('a1');
select extensions.is(public.next_as(pg_temp.id(5), 'next_home'), (select h from theirs), 'the first screen is theirs');
select extensions.is(public.next_as(pg_temp.id(5), 'next_month', pg_temp.id(30)), (select m from theirs), 'the month is theirs');
select extensions.is(public.next_as(pg_temp.id(5), 'next_form', pg_temp.id(30)), (select f from theirs), 'the questions are theirs');
select extensions.is(public.next_as(pg_temp.id(5), 'next_paper', pg_temp.id(50)), (select p from theirs), 'a document is theirs');
select extensions.throws_ok(format('select public.next_as(%L, ''next_paper'', %L)', pg_temp.id(5), pg_temp.id(51)), 'P0001', 'not_found', 'what they may not open stays shut');
select extensions.throws_ok(format('select public.next_as(%L, ''next_month'', %L)', pg_temp.id(5), pg_temp.id(31)), 'P0001', 'not_found', 'another brand is not there');
select extensions.is(public.next_home()->'me'->>'name', 'Founder', 'afterwards, who asks is themselves again');
select extensions.is(public.next_as(pg_temp.id(6), 'next_home')->'me'->>'name', 'Not opened yet', 'before they open their link too');
select extensions.is((select e->>'in' from jsonb_array_elements(public.next_month(pg_temp.id(30))->'people') e where e->>'name' = 'Not opened yet'), 'false', 'and that opens nothing');

-- Only to read, only a client, only by who runs the studio.
select extensions.throws_ok(format('select public.next_as(%L, %L, %L)', pg_temp.id(5), d, pg_temp.id(30)), 'P0001', 'bad_call', d || ' cannot be reached') from unnest(array['next_press', 'next_type', 'next_form_save', 'next_ref_save', 'next_papers', 'next_leads']) d;
select extensions.throws_ok(format('select public.next_as(%L, null)', pg_temp.id(5)), 'P0001', 'bad_call', 'no door, no answer');
select extensions.throws_ok(format('select public.next_as(%L, ''next_home'')', pg_temp.id(n)), 'P0001', 'not_found', w) from (values (1, 'not the founder'), (2, 'not a producer'), (3, 'not an editor'), (7, 'not somebody who left'), (99, 'not nobody')) x(n, w);
select pg_temp.as_('a2');
select extensions.is(public.next_as(pg_temp.id(5), 'next_home')->'me'->>'name', 'Decides', 'a producer may look');
select pg_temp.as_('a3');
select extensions.throws_ok(format('select public.next_as(%L, ''next_home'')', pg_temp.id(5)), 'P0001', 'not_you', 'an editor may not');
select pg_temp.as_('a5');
select extensions.throws_ok(format('select public.next_as(%L, ''next_home'')', pg_temp.id(6)), 'P0001', 'not_you', 'a client may not');
select pg_temp.as_('a9');
select extensions.throws_ok(format('select public.next_as(%L, ''next_home'')', pg_temp.id(5)), 'P0001', 'sign_in', 'a stranger may not');
set local role anon;
select pg_temp.as_(null);
select extensions.throws_ok(format('select public.next_as(%L, ''next_home'')', pg_temp.id(5)), '42501', null, 'nobody signed in cannot even ask');
reset role;
select extensions.ok(not has_function_privilege('authenticated', 'g.look_as(uuid, text, uuid)', 'execute'), 'the inner door has no handle');
select * from extensions.finish();
rollback;
