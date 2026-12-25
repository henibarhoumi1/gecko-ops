-- The new Gecko app, leads: a list becomes messages, messages become answers, a proposal becomes a client. And the team, and Claude's key.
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
insert into g.brands (id, name) values (pg_temp.id(20), 'Maison Test'); insert into g.seats (person_id, brand_id) values (pg_temp.id(5), pg_temp.id(20));
create function pg_temp.lead(t text) returns jsonb language sql as $$ select x from jsonb_array_elements(public.next_leads()->'leads') x where x->>'name' = t $$;
create function pg_temp.did(press int, t text, how text, more jsonb default '{}') returns jsonb language sql as $$ select public.next_press(pg_temp.id(press), 'lead_did', (pg_temp.lead(t)->>'id')::uuid, null, jsonb_build_object('how', how) || more) $$;
create function pg_temp.at(t text) returns text language sql as $$ select concat_ws(' ', pg_temp.lead(t)->>'stage', pg_temp.lead(t)->>'step') $$;
create function pg_temp.day(n int) returns text language sql security definer as $$ select case when n = 0 then g.today() else g.in_days(n) end::text $$;
create function pg_temp.key(k text, what text, args jsonb default '{}') returns jsonb language sql as $$ select public.claude_door(rpad(k, 43, 'x'), what, args) $$;
grant execute on all functions in schema pg_temp to authenticated, anon;

-- ---------- who ----------
set local role authenticated;
select pg_temp.as_('a3');
select extensions.throws_ok($$select public.next_leads()$$, 'P0001', 'not_you', 'an editor sees no leads');
select extensions.throws_ok($$select public.next_press(pg_temp.id(100), 'leads', pg_temp.id(1), null, '{"leads": [{"name": "X"}]}')$$, 'P0001', 'not_you', 'nor makes one');
select pg_temp.as_('a5');
select extensions.throws_ok($$select public.next_leads()$$, 'P0001', 'not_you', 'a client even less');
select extensions.throws_ok($$select public.next_press(pg_temp.id(101), 'lead_did', pg_temp.id(50), null, '{"how": "sent"}')$$, 'P0001', 'not_you', 'and presses nothing there');
select extensions.is(g.hears('g:leads:gecko'), false, 'nor hears that something moved');

-- ---------- a list ----------
select pg_temp.as_('a2');
select extensions.is(g.hears('g:leads:gecko'), true, 'the producer does');
select extensions.is(public.next_press(pg_temp.id(110), 'leads', pg_temp.id(1), null, jsonb_build_object('leads', jsonb_build_array(
  jsonb_build_object('name', 'Atelier Un', 'niche', 'Food', 'phone', '+216 20 000 001', 'rank', 'A', 'fit', 5, 'due', '2026-01-05', 'words', jsonb_build_array(jsonb_build_object('fr', 'Un', 'due', '2026-01-05'), jsonb_build_object('fr', 'Deux', 'after', 3), jsonb_build_object('fr', 'Trois', 'due', '2199-01-05'))),
  '{"name": "Atelier Deux", "phone": "20 000 002"}'::jsonb, '{"name": "atelier un", "area": "La Marsa"}'::jsonb, '{"name": "Another name", "phone": "0021620000002", "why": "Same number"}'::jsonb))) - 'ids', '{"new": 2, "known": 2}'::jsonb, 'the same name or the same number is the same lead');
select extensions.is(jsonb_array_length(public.next_leads()->'leads'), 2, 'two, then');
select extensions.is(pg_temp.at('atelier un') || ' ' || (pg_temp.lead('atelier un')->>'area'), 'ready 0 La Marsa', 'words make a lead ready, and what is new is added');
select extensions.is(pg_temp.at('Another name'), 'found 0', 'without words it is only found');
select extensions.throws_ok($$select public.next_press(pg_temp.id(111), 'leads', pg_temp.id(1), null, '{"leads": [{"name": "Y", "rank": "Z"}]}')$$, 'P0001', 'bad_call', 'a list that makes no sense changes nothing');
select extensions.is(pg_temp.lead('Y'), null, 'at all');

-- ---------- writing to them ----------
select extensions.lives_ok($$select pg_temp.did(120, 'atelier un', 'sent')$$, 'the first message is sent');
select extensions.lives_ok($$select pg_temp.did(120, 'atelier un', 'sent')$$, 'pressed twice');
select extensions.is(pg_temp.at('atelier un') || ' ' || (pg_temp.lead('atelier un')->>'due'), 'waiting 1 ' || pg_temp.day(3), 'is once, and the next one knows its day');
select extensions.lives_ok($$select public.next_press(pg_temp.id(121), 'undo', pg_temp.id(120), null)$$, 'taken back');
select extensions.is(pg_temp.at('atelier un') || ' ' || (pg_temp.lead('atelier un')->>'due'), 'ready 0 2026-01-05', 'as it was');
select extensions.lives_ok($$select pg_temp.did(122, 'atelier un', 'sent')$$, 'sent'); select extensions.lives_ok($$select pg_temp.did(123, 'atelier un', 'sent')$$, 'and the second');
select extensions.is(pg_temp.lead('atelier un')->>'due', '2199-01-05', 'a day that was chosen is kept');
select extensions.lives_ok($$select pg_temp.did(124, 'atelier un', 'sent')$$, 'the last');
select extensions.is(pg_temp.lead('atelier un')->>'due', null, 'after it, nobody is chased');
select extensions.lives_ok($$select public.next_press(pg_temp.id(132), 'leads', pg_temp.id(1), null, '{"leads": [{"name": "atelier un", "due": "2026-01-05", "words": [{"fr": "Again"}], "site": "atelier.test"}]}')$$, 'the same list, loaded again');
select extensions.is(pg_temp.at('atelier un') || ' ' || (pg_temp.lead('atelier un')->>'steps') || coalesce(pg_temp.lead('atelier un')->>'due', ''), 'waiting 3 3', 'doesn''t start a conversation over');
select extensions.lives_ok($$select pg_temp.did(125, 'atelier un', 'answered', '{"text": "How much?"}')$$, 'they answer');
select extensions.is(pg_temp.at('atelier un') || ' ' || (pg_temp.lead('atelier un')->>'due'), 'answered 3 ' || pg_temp.day(0), 'and that is for today');
select extensions.throws_ok($$select public.next_press(pg_temp.id(126), 'undo', pg_temp.id(124), null)$$, 'P0001', 'nothing_to_undo', 'an older press stays once something came after');
select extensions.throws_ok($$select pg_temp.did(127, 'atelier un', 'note')$$, 'P0001', 'needs_words', 'a note has words');
select extensions.lives_ok($$select pg_temp.did(128, 'atelier un', 'meeting', '{"due": "2199-02-01"}')$$, 'a meeting');
select extensions.throws_ok($$select pg_temp.did(129, 'atelier un', 'back')$$, 'P0001', 'bad_call', 'to call back, a day');
select extensions.lives_ok($$select pg_temp.did(130, 'Another name', 'no')$$, 'a no'); select extensions.lives_ok($$select pg_temp.did(131, 'Another name', 'again')$$, 'isn''t for ever');
select extensions.is(pg_temp.at('Another name'), 'found 0', 'it starts again where it was');

-- ---------- the proposal, the yes, the deposit ----------
select extensions.lives_ok($$select public.next_press(pg_temp.id(140), 'offer', pg_temp.id(60), null, jsonb_build_object('brand', pg_temp.id(30), 'brand_name', 'Atelier Un', 'code', 'atelier-un-abc234', 'title', 'January', 'lang', 'fr', 'file', 'shelf', 'pages', '[]'::jsonb, 'price', 1000, 'deposit', 500, 'lead', pg_temp.lead('atelier un')->>'id'))$$, 'a proposal for a lead');
select extensions.is(pg_temp.at('atelier un') || ' ' || (pg_temp.lead('atelier un')->>'due'), 'proposal 3 ' || pg_temp.day(3), 'moves it, and says when to ask');
set local role anon; select pg_temp.as_(null);
select extensions.lives_ok($$select public.lead_yes('atelier-un-abc234', pg_temp.id(141), pg_temp.hash('phone'), '{"name": "Ines", "phone": "20 000 001"}')$$, 'their yes');
set local role authenticated; select pg_temp.as_('a1');
select extensions.is(pg_temp.lead('atelier un')->>'due', pg_temp.day(0), 'is for today');
select extensions.lives_ok($$select public.next_press(pg_temp.id(142), 'offer_paid', pg_temp.id(60), null, jsonb_build_object('month', pg_temp.id(10), 'name', '2027-01', 'invite', pg_temp.id(70)))$$, 'the deposit');
select extensions.is(pg_temp.at('atelier un'), 'won 3', 'a client');
select extensions.is((select string_agg(x->>'what', ' ' order by (x->>'at')) from jsonb_array_elements(public.next_lead((pg_temp.lead('atelier un')->>'id')::uuid)->'log') x where not (x->>'undone')::boolean), 'sent sent sent saved answered meeting offered agreed won', 'and the whole way is written down');
select extensions.throws_ok($$select pg_temp.did(143, 'atelier un', 'no')$$, 'P0001', 'not_now', 'a client isn''t a lost lead');

-- ---------- Claude ----------
select pg_temp.as_('a2');
select extensions.throws_ok($$select public.next_press(pg_temp.id(150), 'key', pg_temp.id(80), null, jsonb_build_object('hash', pg_temp.hash(rpad('one', 43, 'x'))))$$, 'P0001', 'not_you', 'only the founder makes a key');
select extensions.is(public.next_leads()->'claude', 'null'::jsonb, 'or knows there is one');
select pg_temp.as_('a1');
select extensions.lives_ok($$select public.next_press(pg_temp.id(151), 'key', pg_temp.id(80), null, jsonb_build_object('hash', pg_temp.hash(rpad('one', 43, 'x'))))$$, 'and he does');
set local role anon; select pg_temp.as_(null);
select extensions.throws_ok($$select pg_temp.key('two', 'today')$$, 'P0001', 'not_found', 'another key opens nothing');
select extensions.throws_ok($$select public.claude_door(null, 'today')$$, 'P0001', 'not_found', 'nor does none');
select extensions.is(pg_temp.key('one', 'today')->'proposals'->0->>'deposit' is not null, true, 'this one reads where things stand');
select extensions.is(pg_temp.key('one', 'save', '{"leads": [{"name": "Atelier Trois", "stage": "won", "words": [{"fr": "Bonjour"}]}]}') - 'ids', '{"new": 1, "known": 0}'::jsonb, 'adds a lead with its words');
select extensions.is(pg_temp.key('one', 'find', '{"text": "trois"}')->'leads'->0->>'stage', 'ready', 'which can''t say by itself that it is won');
select extensions.lives_ok($$select pg_temp.key('one', 'log', jsonb_build_object('id', pg_temp.key('one', 'find', '{"text": "trois"}')->'leads'->0->>'id', 'how', 'note', 'text', 'Closed on Mondays'))$$, 'writes a note');
select extensions.is(pg_temp.key('one', 'read', jsonb_build_object('id', pg_temp.key('one', 'find', '{"text": "trois"}')->'leads'->0->>'id'))->'log'->0->>'who', 'Claude', 'under its own name');
select extensions.throws_ok($$select pg_temp.key('one', 'offer_paid')$$, 'P0001', 'bad_call', 'and has no other door');
set local role authenticated; select pg_temp.as_('a1');
select extensions.lives_ok($$select public.next_press(pg_temp.id(152), 'key_off', pg_temp.id(80), null)$$, 'taken back');
set local role anon; select pg_temp.as_(null);
select extensions.throws_ok($$select pg_temp.key('one', 'today')$$, 'P0001', 'not_found', 'it opens nothing any more');

-- ---------- the team ----------
set local role authenticated; select pg_temp.as_('a2');
select extensions.throws_ok($$select public.next_press(pg_temp.id(160), 'teammate', pg_temp.id(90), null, jsonb_build_object('name', 'New', 'role', 'producer', 'invite', pg_temp.id(91), 'hash', pg_temp.hash('new')))$$, 'P0001', 'not_you', 'a producer hires nobody');
select pg_temp.as_('a1');
select extensions.throws_ok($$select public.next_press(pg_temp.id(161), 'teammate', pg_temp.id(90), null, jsonb_build_object('name', 'New', 'role', 'founder', 'invite', pg_temp.id(91), 'hash', pg_temp.hash('new')))$$, 'P0001', 'needs_words', 'there is one founder');
select extensions.lives_ok($$select public.next_press(pg_temp.id(162), 'teammate', pg_temp.id(90), null, jsonb_build_object('name', 'New', 'role', 'producer', 'invite', pg_temp.id(91), 'hash', pg_temp.hash('new')))$$, 'somebody joins');
reset role;
select public.next_open_link(pg_temp.hash('new'), pg_temp.hash('device')); select public.next_opened(pg_temp.hash('new'), pg_temp.hash('device'), '00000000-0000-4000-8000-0000000000a6');
set local role authenticated; select pg_temp.as_('a6');
select extensions.is(public.next_home()->'me'->>'role', 'producer', 'with one link');
select extensions.is(jsonb_array_length(public.next_leads()->'leads'), 3, 'and works on the same leads');
select extensions.is(public.next_home()->'team', null, 'the team is the founder''s to see');
select pg_temp.as_('a1');
select extensions.throws_ok($$select public.next_press(pg_temp.id(163), 'teammate_out', pg_temp.id(1), null)$$, 'P0001', 'not_you', 'the founder can''t leave by accident');
select extensions.lives_ok($$select public.next_press(pg_temp.id(164), 'teammate_out', pg_temp.id(90), null)$$, 'somebody leaves');
select pg_temp.as_('a6');
select extensions.throws_ok($$select public.next_leads()$$, 'P0001', 'sign_in', 'and their login opens nothing');

select * from extensions.finish();
rollback;
