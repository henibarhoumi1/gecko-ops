-- The new Gecko app: references and ideas, papers, and the invitation to help. Who writes, who reads, who never learns of it.
begin;
create extension if not exists pgtap with schema extensions;
select extensions.no_plan();

insert into auth.users (id, aud, role, email, encrypted_password, email_confirmed_at, raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
select ('00000000-0000-4000-8000-0000000000' || n)::uuid, 'authenticated', 'authenticated', n || '@next.test', '', now(), '{}', '{}', now(), now()
from unnest(array['a1', 'a2', 'a3', 'a5', 'a6', 'a7']) n;
create function pg_temp.as_(n text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', case when n is null then '' else '00000000-0000-4000-8000-0000000000' || n end, true),
         set_config('request.jwt.claims', case when n is null then '' else format('{"sub":"00000000-0000-4000-8000-0000000000%s","role":"authenticated"}', n) end, true);
$$;
create function pg_temp.id(n int) returns uuid language sql immutable as $$ select ('30000000-0000-4000-8000-' || lpad(n::text, 12, '0'))::uuid $$;
create function pg_temp.refs() returns int language sql as $$ select jsonb_array_length(public.next_month(pg_temp.id(30))->'refs') $$;
create function pg_temp.papers() returns text language sql as $$ select string_agg(e->>'title', ', ' order by e->>'title') from jsonb_array_elements(public.next_month(pg_temp.id(30))->'papers') e $$;
insert into g.people (id, user_id, name, side, role) values
  (pg_temp.id(1), '00000000-0000-4000-8000-0000000000a1', 'Founder', 'gecko', 'founder'),
  (pg_temp.id(2), '00000000-0000-4000-8000-0000000000a2', 'Producer', 'gecko', 'producer'),
  (pg_temp.id(3), '00000000-0000-4000-8000-0000000000a3', 'Editor', 'gecko', 'editor'),
  (pg_temp.id(5), '00000000-0000-4000-8000-0000000000a5', 'Decides', 'client', null),
  (pg_temp.id(6), '00000000-0000-4000-8000-0000000000a6', 'Another brand', 'client', null),
  (pg_temp.id(7), '00000000-0000-4000-8000-0000000000a7', 'Reads', 'client', null);
insert into g.brands (id, name) values (pg_temp.id(20), 'Maison Test'), (pg_temp.id(21), 'Another');
insert into g.seats (person_id, brand_id, decides, money) values (pg_temp.id(3), pg_temp.id(20), true, true), (pg_temp.id(5), pg_temp.id(20), true, false), (pg_temp.id(6), pg_temp.id(21), true, true), (pg_temp.id(7), pg_temp.id(20), false, false);
insert into g.months (id, brand_id, name) values (pg_temp.id(30), pg_temp.id(20), '2027-01'), (pg_temp.id(31), pg_temp.id(21), '2027-01');
insert into g.reels (id, brand_id, month_id, kind, pos) values (pg_temp.id(40), pg_temp.id(20), pg_temp.id(30), 'reel', 'a');
grant execute on all functions in schema pg_temp to authenticated, anon;

-- references
set local role authenticated; select pg_temp.as_('a1');
select extensions.lives_ok($$select public.next_ref_save(pg_temp.id(50), pg_temp.id(30), '{"url": "https://x.test/a", "text": "The light"}')$$, 'Gecko adds a reference');
select extensions.lives_ok($$select public.next_ref_save(pg_temp.id(51), pg_temp.id(30), jsonb_build_object('url', 'https://x.test/b', 'reel', pg_temp.id(40), 'shown', true))$$, 'and one for a reel, shown');
select extensions.is(pg_temp.refs(), 2, 'Gecko sees both');
select extensions.throws_ok($$select public.next_ref_save(pg_temp.id(52), pg_temp.id(30), '{"url": "javascript:alert(1)"}')$$, 'P0001', 'bad_call', 'a link is a web page');
select extensions.throws_ok($$select public.next_ref_save(pg_temp.id(52), pg_temp.id(30), '{"text": " "}')$$, 'P0001', 'needs_words', 'nothing is no idea');
select extensions.throws_ok($$select * from g.refs$$, '42501', null, 'the table is closed');
select pg_temp.as_('a5');
select extensions.is(pg_temp.refs(), 0, 'the client sees neither: one is private, the other is on a reel they were never given');
select extensions.throws_ok($$select public.next_ref_save(pg_temp.id(50), pg_temp.id(30), '{"text": "Mine"}')$$, 'P0001', 'not_you', 'and cannot write over it');
select extensions.throws_ok($$select public.next_ref_save(pg_temp.id(53), pg_temp.id(30), jsonb_build_object('text', 'Hm', 'reel', pg_temp.id(40)))$$, 'P0001', 'not_found', 'nor learn of that reel');
select extensions.lives_ok($$select public.next_ref_save(pg_temp.id(54), pg_temp.id(30), '{"text": "The oven at six", "shown": false}')$$, 'they add an idea');
select extensions.lives_ok($$select public.next_ref_save(pg_temp.id(54), pg_temp.id(30), '{"text": "The oven at six"}')$$, 'twice, because the answer got lost');
select extensions.is(pg_temp.refs(), 1, 'and it is there once');
select extensions.is(public.next_home() ? 'ideas', false, 'a client is not told what Gecko has read');
select pg_temp.as_('a7');
select extensions.is(pg_temp.refs(), 1, 'whoever only reads may read');
select extensions.throws_ok($$select public.next_ref_save(pg_temp.id(55), pg_temp.id(30), '{"text": "Me too"}')$$, 'P0001', 'not_you', 'and not write');
select pg_temp.as_('a6');
select extensions.throws_ok($$select public.next_ref_save(pg_temp.id(55), pg_temp.id(30), '{"text": "Hello"}')$$, 'P0001', 'not_found', 'another brand does not reach it');
select pg_temp.as_('a3');
select extensions.throws_ok($$select public.next_ref_save(pg_temp.id(55), pg_temp.id(30), '{"text": "Hello"}')$$, 'P0001', 'not_you', 'an editor looks and does not add');
select extensions.is(pg_temp.refs(), 3, 'they look at everything');
select extensions.throws_ok($$select public.next_refs_seen(pg_temp.id(30))$$, 'P0001', 'not_you', 'and do not answer for the founder');
select pg_temp.as_('a1');
select extensions.is((public.next_home()->'ideas'->0->>'n')::int, 1, 'the founder hears of the idea');
select extensions.throws_ok($$select public.next_ref_save(pg_temp.id(54), pg_temp.id(30), '{"gone": true}')$$, 'P0001', 'not_you', 'and does not touch their words');
select extensions.lives_ok($$select public.next_refs_seen(pg_temp.id(30))$$, 'read');
select extensions.is(public.next_home()->'ideas', '[]'::jsonb, 'nothing new any more');
select extensions.lives_ok($$select public.next_ref_save(pg_temp.id(50), pg_temp.id(30), '{"shown": true}')$$, 'the private one is shown');
select pg_temp.as_('a5');
select extensions.is(pg_temp.refs(), 2, 'and the client sees it');
select extensions.lives_ok($$select public.next_ref_save(pg_temp.id(54), pg_temp.id(30), '{"gone": true}')$$, 'they take their idea back');
select extensions.is(pg_temp.refs(), 1, 'and it is gone');

-- papers
select pg_temp.as_('a1');
select extensions.lives_ok($$select public.next_paper_save(pg_temp.id(60), jsonb_build_object('kind', 'strategy', 'brand', pg_temp.id(20), 'title', 'Plan', 'body', '# Plan'))$$, 'a strategy');
select extensions.throws_ok($$select public.next_paper_save(pg_temp.id(61), jsonb_build_object('kind', 'strategy', 'brand', pg_temp.id(20), 'title', 'Plan 2'))$$, 'P0001', 'changed_since', 'one for each brand');
select extensions.throws_ok($$select public.next_paper_save(pg_temp.id(61), '{"kind": "text", "title": "X", "who": "client"}')$$, 'P0001', 'bad_call', 'a client needs a brand');
select extensions.throws_ok($$select public.next_paper_save(pg_temp.id(61), '{"kind": "file", "title": "X", "file": "somebody/else.pdf"}')$$, 'P0001', 'bad_call', 'a file lies under its own number');
select extensions.lives_ok($$select public.next_paper_save(pg_temp.id(62), jsonb_build_object('kind', 'link', 'brand', pg_temp.id(20), 'title', 'Money', 'url', 'https://x.test/m', 'who', 'me'))$$, 'one for the founder alone');
select extensions.lives_ok($$select public.next_paper_save(pg_temp.id(63), jsonb_build_object('kind', 'file', 'brand', pg_temp.id(20), 'title', 'Proposal', 'file', pg_temp.id(63) || '/file.pdf', 'name', 'Proposal.pdf', 'who', 'client'))$$, 'one for the client');
select extensions.is(jsonb_array_length(public.next_papers()), 3, 'the founder has three');
select extensions.is(public.next_may_paper(pg_temp.id(64) || '/file.pdf', true), true, 'and may put a file away');
select extensions.throws_ok($$select public.next_paper_save(pg_temp.id(60), '{"body": "New", "seen": "2020-01-01T00:00:00Z"}')$$, 'P0001', 'changed_since', 'words written over an old copy are refused');
select extensions.lives_ok($$select public.next_paper_save(pg_temp.id(60), jsonb_build_object('body', 'New', 'seen', public.next_paper(pg_temp.id(60))->>'changed_at'))$$, 'over the last one they are kept');
select pg_temp.as_('a2');
select extensions.is(pg_temp.papers(), 'Plan, Proposal', 'the producer does not see what is the founder''s alone');
select extensions.throws_ok($$select public.next_paper(pg_temp.id(62))$$, 'P0001', 'not_found', 'by no door');
select extensions.throws_ok($$select public.next_paper_save(pg_temp.id(62), '{"who": "gecko"}')$$, 'P0001', 'not_found', 'nor opens it for themselves');
select extensions.throws_ok($$select public.next_paper_save(pg_temp.id(60), '{"who": "me"}')$$, 'P0001', 'not_you', 'nor takes the founder''s page away');
select pg_temp.as_('a3');
select extensions.is(pg_temp.papers(), null, 'an editor sees no paper');
select extensions.throws_ok($$select public.next_papers()$$, 'P0001', 'not_you', 'nor the archive');
select extensions.is(public.next_may_paper(pg_temp.id(63) || '/file.pdf'), false, 'nor a file');
select extensions.is(public.next_may_paper(pg_temp.id(64) || '/file.pdf', true), false, 'and puts none away');
select pg_temp.as_('a5');
select extensions.is(pg_temp.papers(), 'Proposal', 'the client sees what is theirs');
select extensions.is(public.next_month(pg_temp.id(30))->'papers'->0 ? 'who', false, 'and nothing about who else');
select extensions.is(public.next_may_paper(pg_temp.id(63) || '/file.pdf'), true, 'and opens the file');
select extensions.throws_ok($$select public.next_paper(pg_temp.id(60))$$, 'P0001', 'not_found', 'not the strategy');
select extensions.throws_ok($$select public.next_paper_save(pg_temp.id(63), '{"title": "Mine"}')$$, 'P0001', 'not_you', 'and writes none');
select pg_temp.as_('a6');
select extensions.is(public.next_may_paper(pg_temp.id(63) || '/file.pdf'), false, 'another brand does not open it');
select pg_temp.as_('a1');
select extensions.lives_ok($$select public.next_paper_save(pg_temp.id(63), '{"gone": true}')$$, 'taken away');
select pg_temp.as_('a5');
select extensions.is(public.next_may_paper(pg_temp.id(63) || '/file.pdf'), false, 'its file closes too');

-- helping with the day
select extensions.throws_ok($$select public.next_help_save(pg_temp.id(30), '{"amount": 1}')$$, 'P0001', 'not_you', 'a client does not set it');
select pg_temp.as_('a1');
select extensions.throws_ok($$select public.next_help_save(pg_temp.id(30), '{"amount": -5}')$$, 'P0001', 'bad_call', 'an amount is more than nothing');
select extensions.lives_ok($$select public.next_help_save(pg_temp.id(30), '{"amount": 400, "fr": "Bienvenu", "en": "Welcome"}')$$, 'an invitation');
select pg_temp.as_('a5');
select extensions.is(public.next_month(pg_temp.id(30))->'help'->>'en', 'Welcome', 'the client reads it, even without the money of the month');
select extensions.is(public.next_month(pg_temp.id(30))->'money', 'null'::jsonb, 'which stays closed');
select pg_temp.as_('a3');
select extensions.is(public.next_month(pg_temp.id(30))->'help', 'null'::jsonb, 'an editor does not');
select pg_temp.as_('a1');
select extensions.lives_ok($$select public.next_help_save(pg_temp.id(30))$$, 'taken back');
select extensions.is(public.next_month(pg_temp.id(30))->'help', 'null'::jsonb, 'and it is gone');
select extensions.finish();
rollback;
