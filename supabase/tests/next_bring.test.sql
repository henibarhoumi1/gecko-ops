-- The new Gecko app, the video (versions, who may watch, the seconds, the files), and a campaign brought over from the live app.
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

-- ---------- a campaign in the live app, with a little of everything ----------
create function pg_temp.ws() returns uuid language sql immutable as $$ select '10000000-0000-4000-8000-0000000000a1'::uuid $$;
set local session_replication_role = replica;  -- the live app's own guards ask who is there; this only sets the stage
insert into public.clients (workspace_id, id, brand) values (pg_temp.ws(), 'c-old', 'Maison Old'), (pg_temp.ws(), 'c-other', 'Maison Other');
insert into public.projects (workspace_id, id, client_id, name) values (pg_temp.ws(), 'p-old', 'c-old', 'Winter'), (pg_temp.ws(), 'p-empty', 'c-old', 'Spring'), (pg_temp.ws(), 'p-other', 'c-other', 'Other');
insert into public.client_accounts (workspace_id, client_id, email, display_name, role, invited_by, revoked_at) values
  (pg_temp.ws(), 'c-old', 'sara@next.test', 'Sara', 'owner', '00000000-0000-4000-8000-0000000000a1', null), (pg_temp.ws(), 'c-old', 'karim@next.test', '', 'viewer', '00000000-0000-4000-8000-0000000000a1', null),
  (pg_temp.ws(), 'c-old', 'left@next.test', 'Left', 'approver', '00000000-0000-4000-8000-0000000000a1', now());
insert into public.client_portals (workspace_id, client_id, price, deposit_status, balance_status) values (pg_temp.ws(), 'c-old', 1500, 'paid', 'due') on conflict (workspace_id, client_id) do update set price = 1500, deposit_status = 'paid', balance_status = 'due';
insert into public.production_options (id, workspace_id, client_id, kind, name) values (pg_temp.id(300), pg_temp.ws(), 'c-old', 'talent', 'Nour'), (pg_temp.id(301), pg_temp.ws(), 'c-old', 'location', 'Kitchen');
insert into public.concepts (id, workspace_id, client_id, project_id, title, body, refs, hook, format, status, version, approved_version, approved_at, approved_by, position, from_client, author_name) values
  (pg_temp.id(400), pg_temp.ws(), 'c-old', 'p-old', 'The stain', 'A stain that leaves in one wipe.', 'https://example.test/a', '', 'reel', 'approved', 1, 1, '2026-11-20 10:00+01', 'Sara', 1, false, 'Founder'),
  (pg_temp.id(401), pg_temp.ws(), 'c-old', 'p-old', 'Agreed idea', 'No script yet.', '', 'Look.', 'reel', 'approved', 1, 1, '2026-11-21 10:00+01', 'Sara', 2, false, 'Founder'),
  (pg_temp.id(402), pg_temp.ws(), 'c-old', 'p-old', 'Idea to read', 'They are reading it.', '', '', 'carousel', 'review', 1, null, null, null, 3, false, 'Founder'),
  (pg_temp.id(403), pg_temp.ws(), 'c-old', 'p-old', 'Their idea', 'From them.', '', '', 'static', 'idea', 1, null, null, null, 4, true, 'Sara');
insert into public.scripts (id, workspace_id, client_id, project_id, concept_id, title, seconds, goal, hooks, beats, cta, status, version, hook, approved_version, approved_at, approved_by, position, written_by, author_name, shoot) values
  (pg_temp.id(500), pg_temp.ws(), 'c-old', 'p-old', pg_temp.id(400), 'The stain', 25, 'Sell the pack', '[{"see": "A glass falls", "hear": "One wipe."}, {"see": "Only a picture"}]', '[{"see": "The table", "hear": "Look at it.", "text": "Before", "part": "lead"}, {"hear": "Gone.", "part": "body"}]',
    '{"see": "The pack", "hear": "The link is below."}', 'approved', 2, 1, 2, '2026-11-25 10:00+01', 'Sara', 1, 'gecko', 'Founder', jsonb_build_object('talent', jsonb_build_array(pg_temp.id(300)), 'sets', jsonb_build_array(pg_temp.id(301)), 'extraProps', 'Two glasses')),
  (pg_temp.id(501), pg_temp.ws(), 'c-old', 'p-old', null, 'They answered', 20, '', '[{"hear": "Hello"}]', '[{"hear": "Words"}]', 'Come.', 'changes', 1, null, null, null, null, 2, 'gecko', 'Founder', '{}'),
  (pg_temp.id(502), pg_temp.ws(), 'c-old', 'p-old', null, 'They are reading', 20, '', '[{"hear": "Hello"}]', '[{"hear": "Words"}]', '', 'review', 1, null, null, null, null, 3, 'gecko', 'Founder', '{}'),
  (pg_temp.id(503), pg_temp.ws(), 'c-old', 'p-old', null, 'They rewrote it', 20, '', '[{"hear": "Hello"}]', '[{"hear": "Their words"}]', '', 'review', 4, null, null, null, null, 4, 'client', 'Sara', '{}'),
  (pg_temp.id(504), pg_temp.ws(), 'c-old', 'p-old', null, 'A draft', 20, '', '[{"hear": "Not ready"}]', '[]', '', 'draft', 1, null, null, null, null, 5, 'gecko', 'Founder', '{}');
insert into public.script_notes (workspace_id, client_id, script_id, kind, line, from_client, author_name, body, version, created_at) values
  (pg_temp.ws(), 'c-old', pg_temp.id(500), 'comment', 'beat-0', true, 'Sara', 'Use our own table', 1, '2026-11-24 10:00+01'),
  (pg_temp.ws(), 'c-old', pg_temp.id(501), 'changes', 'hook-0', true, 'Sara', 'Warmer, please', 1, '2026-11-24 11:00+01'),
  (pg_temp.ws(), 'c-old', pg_temp.id(501), 'comment', null, false, 'Founder', 'On it', 1, '2026-11-24 12:00+01');
insert into public.cuts (id, workspace_id, client_id, project_id, title, position, status, version, approved_version, approved_at, approved_by, final_link, delivered_at) values
  (pg_temp.id(600), pg_temp.ws(), 'c-old', 'p-old', 'V01', 1, 'review', 2, null, null, null, null, null), (pg_temp.id(601), pg_temp.ws(), 'c-old', 'p-old', 'V02', 2, 'changes', 1, null, null, null, null, null),
  (pg_temp.id(602), pg_temp.ws(), 'c-old', 'p-old', 'V03', 3, 'approved', 1, 1, '2026-12-20 10:00+01', 'Sara', 'https://drive.test/v03', '2026-12-21 10:00+01'), (pg_temp.id(603), pg_temp.ws(), 'c-old', 'p-old', 'V04', 4, 'draft', 1, null, null, null, null, null);
create function pg_temp.old_file(cut int, v int) returns text language sql immutable as $$ select pg_temp.ws() || '/c-old/' || pg_temp.id(cut) || '/v' || v || '.mp4' $$;
insert into public.cut_versions (cut_id, workspace_id, client_id, version, path, size, seconds, what_changed)
  select pg_temp.id(c), pg_temp.ws(), 'c-old', v, pg_temp.old_file(c, v), 1000, 30.5, w from (values (600, 1, ''), (600, 2, 'Bigger logo'), (601, 1, ''), (602, 1, ''), (603, 1, '')) y(c, v, w);
insert into public.cut_notes (cut_id, workspace_id, client_id, version, at_seconds, kind, from_client, author_name, body) values
  (pg_temp.id(600), pg_temp.ws(), 'c-old', 1, 12.4, 'comment', true, 'Sara', 'The logo is small'), (pg_temp.id(601), pg_temp.ws(), 'c-old', 1, 3, 'changes', true, 'Sara', 'Cut this');
insert into public.shoot_days (workspace_id, client_id, project_id, day, call_time, place) values (pg_temp.ws(), 'c-old', 'p-old', '2026-12-06', '08:30', 'The flat');
set local session_replication_role = origin;

create function pg_temp.reel(t text) returns jsonb language sql as $$ select x from jsonb_array_elements(public.next_month(pg_temp.id(10))->'reels') x where x->>'title' = t $$;
create function pg_temp.words(t text) returns text language sql as $$ select string_agg((l->>'kind') || ': ' || (l->>'text'), ' | ' order by o) from jsonb_array_elements(pg_temp.reel(t)->'lines') with ordinality q(l, o) $$;
create function pg_temp.at(t text) returns text language sql as $$ select concat_ws(' ', pg_temp.reel(t)->>'step', pg_temp.reel(t)->>'stand', pg_temp.reel(t)->>'turn') $$;
create function pg_temp.bring(press int, month int, project text, more jsonb default '{}') returns jsonb language sql as $$
  select public.next_press(pg_temp.id(press), 'bring', pg_temp.id(month), null, jsonb_build_object('workspace', pg_temp.ws(), 'client', 'c-old', 'project', project, 'name', 'Winter') || more) $$;
create function pg_temp.login(who text, n text) returns void language sql security definer as $$ update g.people set user_id = ('00000000-0000-4000-8000-0000000000' || n)::uuid where name = who $$;
create function pg_temp.old_app() returns text language sql security definer as $$ select md5(string_agg(t, '')) from (select (select string_agg(s::text, '' order by s.id) from public.scripts s) || (select string_agg(s::text, '' order by s.id) from public.concepts s) || (select string_agg(s::text, '' order by s.id) from public.cuts s) || (select string_agg(s::text, '' order by s.id) from public.cut_notes s) t) y $$;
create function pg_temp.unpaid() returns table (id uuid) language sql security definer as $$ select m.id from g.money m where m.paid_on is null $$;
create table pg_temp.before as select pg_temp.old_app() h; grant select on pg_temp.before to authenticated;
grant execute on all functions in schema pg_temp to authenticated;

-- ---------- who may, and what there is ----------
set local role authenticated;
select pg_temp.as_('a2');
select extensions.throws_ok($$select public.next_old()$$, 'P0001', 'not_you', 'a producer doesn''t bring campaigns over');
select extensions.throws_ok($$select pg_temp.bring(100, 10, 'p-old')$$, 'P0001', 'not_you', 'nor press it');
select pg_temp.as_('a6');
select extensions.throws_ok($$select public.next_old()$$, 'P0001', 'not_you', 'nor does a stranger');
select pg_temp.as_('a1');
select extensions.is((select string_agg(x->>'name', ' ' order by x->>'name') from jsonb_array_elements(public.next_old()) x), 'Other Spring Winter', 'the founder sees every campaign');
select extensions.is((select jsonb_array_length(x->'videos') || ' ' || jsonb_array_length(x->'scripts') || ' ' || (x->>'ideas') || ' ' || (x->>'people') from jsonb_array_elements(public.next_old()) x where x->>'name' = 'Winter'), '4 5 4 2', 'with what is in it');
select extensions.throws_ok($$select pg_temp.bring(101, 10, 'p-other')$$, 'P0001', 'not_found', 'a campaign of another client is not this client''s');
select extensions.throws_ok($$select pg_temp.bring(102, 10, 'p-old', '{"name": " "}')$$, 'P0001', 'needs_words', 'the month needs a name');

select extensions.lives_ok($$select pg_temp.bring(103, 10, 'p-old', jsonb_build_object('join', jsonb_build_object(pg_temp.id(600), pg_temp.id(500))))$$, 'one press');
select extensions.lives_ok($$select pg_temp.bring(103, 10, 'p-old')$$, 'twice is once');
select extensions.throws_ok($$select pg_temp.bring(104, 11, 'p-old', '{"name": "Again"}')$$, 'P0001', 'month_exists', 'the same campaign comes once');
select extensions.is(jsonb_array_length(public.next_month(pg_temp.id(10))->'reels'), 11, 'five scripts, three ideas without one, three videos of their own');

-- ---------- the words ----------
select extensions.is(pg_temp.words('The stain'), 'title: The stain | idea: A stain that leaves in one wipe. | note: References: https://example.test/a | hook: One wipe. | see: A glass falls | hook: Only a picture | see: The table | say: Look at it. | note: Sara, 24/11: Use our own table | screen: Before | say: Gone. | see: The pack | say: The link is below. | note: Goal: Sell the pack | note: On set: Nour, Kitchen, Two glasses',
  'every word is there, in its order, with what was said beside its line');
select extensions.is(pg_temp.at('The stain'), 'edit sent client', 'it has its video, and the client is watching it');
select extensions.is((pg_temp.reel('The stain')->>'agreed_at')::timestamptz, '2026-11-25 10:00+01'::timestamptz, 'agreed on the day it was');
select extensions.is(pg_temp.at('Agreed idea'), 'script making gecko', 'an agreed idea waits for its script');
select extensions.is(pg_temp.at('Idea to read') || ' ' || (pg_temp.reel('Idea to read')->>'kind'), 'idea sent client carousel', 'one they were reading is still with them');
select extensions.is(pg_temp.at('Their idea') || ' ' || (pg_temp.reel('Their idea')->>'kind'), 'idea making gecko photos', 'their own idea is on Gecko''s table');
select extensions.is(pg_temp.at('They answered'), 'script change gecko', 'an answer waits for Gecko');
select extensions.is(pg_temp.reel('They answered')->'items'->0->>'text', 'Warmer, please', 'with what they asked');
select extensions.is(pg_temp.reel('They answered')->'items'->0->>'line', (select l->>'id' from jsonb_array_elements(pg_temp.reel('They answered')->'lines') l where l->>'kind' = 'hook'), 'on its line');
select extensions.is(pg_temp.at('They are reading'), 'script sent client', 'a script they were reading');
select extensions.is(pg_temp.at('They rewrote it'), 'script making gecko', 'a script they rewrote is Gecko''s to read');
select extensions.is(pg_temp.at('A draft'), 'idea making gecko', 'a draft is a draft');

-- ---------- the videos ----------
select extensions.is((pg_temp.reel('The stain')->'cut') - 'at'::text, jsonb_build_object('v', 2, 'given', true, 'file', 'previews/' || pg_temp.old_file(600, 2), 'seconds', 30.5, 'changed', 'Bigger logo'), 'the latest version, where it always was');
select extensions.is(pg_temp.reel('The stain')->'notes'->0->>'spot', '12.40', 'a note keeps its second');
select extensions.is(pg_temp.at('V02') || ' ' || (pg_temp.reel('V02')->'notes'->0->>'state'), 'edit change gecko open', 'an answer on a video waits for Gecko');
select extensions.is(pg_temp.at('V03') || ' ' || (pg_temp.reel('V03')->'final'->>'link'), 'ready sent client https://drive.test/v03', 'an agreed one has its files');
select extensions.is(pg_temp.at('V04') || ' ' || (pg_temp.reel('V04')->'cut'->>'given'), 'edit making gecko false', 'one that wasn''t sent isn''t');
select extensions.is(public.next_month(pg_temp.id(10))->'shoot'->>'place', 'The flat', 'the day of the shoot');
select extensions.is((select string_agg(p->>'name' || case when (p->>'decides')::boolean then ' decides' else '' end || case when (p->>'money')::boolean then ' money' else '' end, ', ' order by p->>'name') from jsonb_array_elements(public.next_month(pg_temp.id(10))->'people') p), 'Sara decides money, karim', 'the people, with what they may, and not who left');
select extensions.is(pg_temp.old_app(), (select h from pg_temp.before), 'and the live app is as it was');

-- ---------- the client, in their month ----------
select pg_temp.login('Sara', 'a3'); select pg_temp.login('karim', 'a4');
select pg_temp.as_('a3');
select extensions.is((select count(*)::int from jsonb_array_elements(public.next_month(pg_temp.id(10))->'reels') r where (r - 'lines'::text)::text ~ 'References|On set|Goal'), 0, 'the client reads nothing private');
select extensions.is(pg_temp.reel('A draft'), null, 'and no draft');
select extensions.ok(public.next_may_watch('previews/' || pg_temp.old_file(600, 2)) and public.next_may_watch('previews/' || pg_temp.old_file(600, 1)), 'they watch what they were given');
select extensions.is(public.next_may_watch('previews/' || pg_temp.old_file(603, 1)), false, 'not what they weren''t');
select extensions.is(pg_temp.reel('V04')->>'cut', null, 'nor do they know it is there');
select extensions.is((select string_agg(m->>'label' || ' ' || (m->>'amount') || case when m->>'paid_on' is null then ' waits' else ' paid' end, ', ' order by m->>'label') from jsonb_array_elements(public.next_month(pg_temp.id(10))->'money') m), 'balance 750.000 waits, deposit 750.000 paid', 'they see what is paid and what isn''t');
select extensions.is(pg_temp.reel('V03')->'final', '{"locked": true}'::jsonb, 'the files wait for the balance');
select extensions.throws_ok($$select public.next_press(pg_temp.id(120), 'yes', (pg_temp.reel('The stain')->>'id')::uuid, '1')$$, 'P0001', 'changed_since', 'a yes to an older video is no yes');
select extensions.lives_ok($$select public.next_press(pg_temp.id(121), 'answer', (pg_temp.reel('The stain')->>'id')::uuid, '2', '{"items": [{"kind": "note", "text": "Slower here", "spot": 4.5}]}')$$, 'a note on a second');
select extensions.is(pg_temp.reel('The stain')->'notes'->0->>'text', 'Slower here', 'is there');
select pg_temp.as_('a4');
select extensions.is(public.next_month(pg_temp.id(10))->'money', 'null'::jsonb, 'who may not see money sees none');
select extensions.throws_ok($$select public.next_press(pg_temp.id(122), 'yes', (pg_temp.reel('The stain')->>'id')::uuid, '2')$$, 'P0001', 'not_now', 'who only reads doesn''t decide');
select pg_temp.as_('a5');
select extensions.is(public.next_may_watch('previews/' || pg_temp.old_file(600, 2)), false, 'a stranger watches nothing');

-- ---------- a new version, a yes, the files ----------
select pg_temp.as_('a2');
select extensions.lives_ok($$select public.next_press(pg_temp.id(130), 'handle', (pg_temp.reel('The stain')->>'id')::uuid, null, jsonb_build_object('item', pg_temp.reel('The stain')->'notes'->0->>'id', 'how', 'taken'))$$, 'done');
select extensions.throws_ok($$select public.next_press(pg_temp.id(131), 'send', (pg_temp.reel('The stain')->>'id')::uuid)$$, 'P0001', 'needs_content', 'nothing is sent without a video');
select extensions.lives_ok($$select public.next_press(pg_temp.id(132), 'send', (pg_temp.reel('The stain')->>'id')::uuid, null, '{"content": {"file": "cuts/new.mp4", "seconds": 31, "changed": "Slower"}}')$$, 'the new version goes');
select extensions.is(pg_temp.reel('The stain')->'cut'->>'v', '3', 'the third');
select pg_temp.as_('a3');
select extensions.ok(public.next_may_watch('cuts/new.mp4'), 'the client watches it');
select extensions.lives_ok($$select public.next_press(pg_temp.id(133), 'yes', (pg_temp.reel('The stain')->>'id')::uuid, '3')$$, 'yes');
select extensions.is(pg_temp.at('The stain'), 'ready making gecko', 'ready to hand over');
select extensions.is((pg_temp.reel('The stain')->>'agreed_at')::timestamptz, '2026-11-25 10:00+01'::timestamptz, 'and the words keep their own day');
select pg_temp.as_('a1');
select extensions.lives_ok($$select public.next_press(pg_temp.id(134), 'deliver', (pg_temp.reel('The stain')->>'id')::uuid, null, '{"content": {"link": "https://drive.test/stain"}}')$$, 'the files are handed over');
select extensions.lives_ok($$select public.next_press(gen_random_uuid(), 'paid', m.id) from pg_temp.unpaid() m$$, 'the balance is in');
select pg_temp.as_('a3');
select extensions.is(pg_temp.reel('The stain')->'final'->>'link', 'https://drive.test/stain', 'and the files open');

-- ---------- the next campaign, and taking one back ----------
select pg_temp.as_('a1');
select extensions.lives_ok($$select pg_temp.bring(140, 12, 'p-empty', '{"name": "Spring"}')$$, 'an empty campaign is an empty month');
select extensions.is((select count(*)::int from jsonb_array_elements(public.next_home()->'brands') b where b->>'name' = 'Maison Old'), 1, 'of the same brand');
select extensions.is((select jsonb_array_length(public.next_month(pg_temp.id(12))->'people')), 2, 'and the same people, once');
select extensions.throws_ok($$select public.next_press(pg_temp.id(141), 'undo', pg_temp.id(103), null)$$, 'P0001', 'nothing_to_undo', 'a month people have pressed in stays');
select extensions.lives_ok($$select public.next_press(pg_temp.id(142), 'undo', pg_temp.id(140), null)$$, 'one nobody touched can go');
select extensions.lives_ok($$select pg_temp.bring(143, 13, 'p-empty', '{"name": "Spring"}')$$, 'and come again');

select * from extensions.finish();
rollback;
