-- The new Gecko app, the writing space: what each person gets of a reel, what a reel has been, and who may look.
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

set local role authenticated;
select pg_temp.as_('a1');
select extensions.lives_ok($$select public.next_type(pg_temp.id(100), jsonb_build_array(
  jsonb_build_object('reel', pg_temp.id(50), 'month', pg_temp.id(10), 'format', 'one-take', 'seconds', 24, 'job', 'sale', 'code', 'KETTLE'),
  jsonb_build_object('line', pg_temp.id(51), 'reel', pg_temp.id(50), 'kind', 'title', 'text', 'The kettle', 'pos', 'a'),
  jsonb_build_object('line', pg_temp.id(52), 'reel', pg_temp.id(50), 'kind', 'idea', 'text', 'She has until it boils.', 'pos', 'b'),
  jsonb_build_object('line', pg_temp.id(53), 'reel', pg_temp.id(50), 'kind', 'hook', 'text', 'Three minutes.', 'pos', 'c'),
  jsonb_build_object('line', pg_temp.id(54), 'reel', pg_temp.id(50), 'kind', 'see', 'text', 'The flame', 'pos', 'd', 'about', '{"lens": 50, "who": ["Amal"]}'::jsonb),
  jsonb_build_object('line', pg_temp.id(55), 'reel', pg_temp.id(50), 'kind', 'note', 'text', 'A secret', 'pos', 'e')))$$, 'a reel is written');

-- ---------- a draft ----------
select extensions.is(jsonb_array_length(pg_temp.reel()->'lines'), 5, 'Gecko gets every line');
select extensions.is(pg_temp.reel()->>'format' || ' ' || (pg_temp.reel()->>'seconds') || ' ' || (pg_temp.reel()->>'job') || ' ' || (pg_temp.reel()->>'code'), 'one-take 24 sale KETTLE', 'with what surrounds them');
select extensions.is(pg_temp.reel()->'given', 'null', 'and nothing was given');
select extensions.is(public.next_month(pg_temp.id(10))->>'may', 'true', 'the founder may write');
select pg_temp.as_('a3');
select extensions.is(public.next_month(pg_temp.id(10))->'reels', '[]', 'the client gets nothing of a draft');

-- ---------- given ----------
select pg_temp.as_('a1');
select extensions.lives_ok($$select public.next_press(pg_temp.id(101), 'send', pg_temp.id(50), pg_temp.seen(), '{"scope": "all"}')$$, 'sent');
select pg_temp.as_('a3');
select extensions.is(jsonb_array_length(pg_temp.reel()->'given'), 4, 'she gets the four lines that were given');
select extensions.ok(public.next_month(pg_temp.id(10))::text not like '%A secret%', 'never the private one');
select extensions.ok(public.next_month(pg_temp.id(10))::text not like '%Amal%', 'nor who is in the shot');
select extensions.is(pg_temp.reel()->'lines', 'null', 'nor the live lines');
select extensions.ok(not pg_temp.reel() ?| array['pos', 'format', 'seconds', 'job', 'code'], 'nor what Gecko calls it');
select extensions.is(public.next_month(pg_temp.id(10))->>'may', 'true', 'she may answer');
select pg_temp.as_('a1');
select public.next_type(pg_temp.id(102), jsonb_build_array(jsonb_build_object('line', pg_temp.id(53), 'reel', pg_temp.id(50), 'text', 'Three minutes, better', 'base', 1)));
select pg_temp.as_('a3');
select extensions.ok(public.next_month(pg_temp.id(10))::text not like '%better%', 'what is typed after sending stays at Gecko until it is sent again');
select pg_temp.as_('a4');
select extensions.is(public.next_month(pg_temp.id(10))->>'may', 'false', 'somebody who only reads is told so');
select extensions.throws_ok($$select public.next_press(pg_temp.id(103), 'yes', pg_temp.id(50), '1')$$, 'P0001', 'not_you', 'and can''t say yes');

-- ---------- answered ----------
select pg_temp.as_('a3');
select extensions.lives_ok($$select public.next_press(pg_temp.id(104), 'answer', pg_temp.id(50), pg_temp.reel()->>'table', jsonb_build_object('if_done', true, 'items', jsonb_build_array(jsonb_build_object('id', pg_temp.id(60), 'line', pg_temp.id(54), 'kind', 'words', 'text', 'My flame'))))$$, 'yes, with a change');
select pg_temp.as_('a1');
select extensions.is(pg_temp.reel()->'items'->0->>'text', 'My flame', 'Gecko reads what she asked');
select extensions.is(pg_temp.reel()->>'if_done', 'true', 'and that it is a yes once done');

-- ---------- two people on one line ----------
select public.next_type(pg_temp.id(105), jsonb_build_array(jsonb_build_object('line', pg_temp.id(52), 'reel', pg_temp.id(50), 'text', 'Mine', 'base', 1)));
select pg_temp.as_('a3');
select extensions.throws_ok($$select public.next_past(pg_temp.id(50))$$, 'P0001', 'not_found', 'a client can''t open the history of what Gecko writes');
select extensions.throws_ok($$select public.next_looked((select 1::bigint))$$, 'P0001', null, 'nor say that she has looked');
select pg_temp.as_('a5');
select extensions.throws_ok($$select public.next_past(pg_temp.id(50))$$, 'P0001', 'not_found', 'nor can another brand');
select extensions.throws_ok($$select public.next_month(pg_temp.id(10))$$, 'P0001', 'not_found', 'which doesn''t know the month exists');
select pg_temp.as_('a1');
select extensions.is(public.next_past(pg_temp.id(50))->'versions'->0->>'who', 'Founder', 'the history says who sent what');
select extensions.is(jsonb_array_length(public.next_past(pg_temp.id(50))->'versions'), 1, 'once per time it was given');
select pg_temp.as_('a2');
select extensions.lives_ok($$select public.next_past(pg_temp.id(50))$$, 'an editor of the brand may read it');
select pg_temp.as_(null);
select extensions.throws_ok($$select public.next_past(pg_temp.id(50))$$, 'P0001', null, 'signed out: nothing');
reset role;
insert into g.line_log (line_id, text, by_id, at) values (pg_temp.id(52), 'Hers', pg_temp.id(1), now());
create temp table under as select max(n) n from g.line_log; grant select on under to authenticated;
set local role authenticated;
select pg_temp.as_('a5');
select extensions.throws_ok($$select public.next_looked((select n from under))$$, 'P0001', 'not_found', 'another brand can''t look at the words underneath');
select pg_temp.as_('a3');
select extensions.throws_ok($$select public.next_looked((select n from under))$$, 'P0001', 'not_you', 'nor the client, while Gecko holds the pen');
select pg_temp.as_('a1');
select extensions.lives_ok($$select public.next_looked((select n from under))$$, 'whoever writes can');
reset role;
select extensions.ok((select looked from g.line_log where n = (select n from under)), 'and it is written down');

select * from extensions.finish();
rollback;
