begin;
create extension if not exists pgtap with schema extensions;
select extensions.plan(24);

-- A founder, an assigned editor, an editor without the client, and the client's owner.
insert into auth.users (id, aud, role, email, encrypted_password, email_confirmed_at, raw_app_meta_data, raw_user_meta_data, created_at, updated_at) values
  ('00000000-0000-4000-8000-000000000e01', 'authenticated', 'authenticated', 'founder@as.test', '', now(), '{}', '{}', now(), now()),
  ('00000000-0000-4000-8000-000000000e02', 'authenticated', 'authenticated', 'editor@as.test', '', now(), '{}', '{}', now(), now()),
  ('00000000-0000-4000-8000-000000000e03', 'authenticated', 'authenticated', 'other@as.test', '', now(), '{}', '{}', now(), now()),
  ('00000000-0000-4000-8000-000000000e04', 'authenticated', 'authenticated', 'owner@asclient.test', '', now(), '{}', '{}', now(), now());
insert into public.workspaces (id, name) values ('10000000-0000-4000-8000-000000000e01', 'Assistant GECKO');
insert into public.workspace_members (workspace_id, member_id, user_id, email, display_name, role) values
  ('10000000-0000-4000-8000-000000000e01', 'founder', '00000000-0000-4000-8000-000000000e01', 'founder@as.test', 'Heni', 'founder'),
  ('10000000-0000-4000-8000-000000000e01', 'ed', '00000000-0000-4000-8000-000000000e02', 'editor@as.test', 'Mohamed', 'editor'),
  ('10000000-0000-4000-8000-000000000e01', 'ed2', '00000000-0000-4000-8000-000000000e03', 'other@as.test', 'Nour', 'editor');
insert into public.clients (workspace_id, id, brand) values ('10000000-0000-4000-8000-000000000e01', 'c-as', 'Clean Brand');
insert into public.client_assignments (workspace_id, client_id, member_id) values
  ('10000000-0000-4000-8000-000000000e01', 'c-as', 'ed');
insert into public.scripts (id, workspace_id, client_id, title, style, hooks, beats, cta, status, version, approved_version, approved_at, approved_by, hook) values
  ('30000000-0000-4000-8000-000000000e01', '10000000-0000-4000-8000-000000000e01', 'c-as', 'The jealous neighbour', 'skit',
   '[{"hear":"Look at her balcony."}]', '[{"hear":"One pack, the whole house.","part":"body"}]', 'Order today', 'approved', 1, 1, now(), 'Owner', 0);

create function pg_temp.act_as(p_user text, p_email text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', p_user, true),
         set_config('request.jwt.claims', format('{"sub":"%s","role":"authenticated","email":"%s"}', p_user, p_email), true);
$$;
create table pg_temp.vals (k text primary key, v text);
grant all on pg_temp.vals to authenticated, anon;

select extensions.ok(
  not has_function_privilege('anon', 'public.save_shoot_day_extras(uuid, text, uuid, jsonb)', 'execute')
  and not has_function_privilege('anon', 'public.add_script_link(uuid, text, uuid, text, text)', 'execute')
  and not has_function_privilege('authenticated', 'public.script_links_actor(uuid, text)', 'execute'),
  'the new functions need an account, and the helper is only used from inside them'
);

set local role authenticated;
select pg_temp.act_as('00000000-0000-4000-8000-000000000e01', 'founder@as.test');
insert into pg_temp.vals values ('owner', public.invite_client_account('10000000-0000-4000-8000-000000000e01', 'c-as', 'owner@asclient.test', 'owner'));
insert into pg_temp.vals values ('day', public.save_shoot_day('10000000-0000-4000-8000-000000000e01', 'c-as',
  format('{"day":"%s","title":"Launch","callTime":"07:50"}', current_date)::jsonb)::text);
select public.set_shoot_reels('10000000-0000-4000-8000-000000000e01', 'c-as', (select v::uuid from pg_temp.vals where k = 'day'),
  array['30000000-0000-4000-8000-000000000e01']::uuid[]);
insert into pg_temp.vals select 'reel', public.get_shoot_days('10000000-0000-4000-8000-000000000e01', 'c-as')->'days'->0->'reels'->0->>'id';

-- The schedule, the essentials and the money.
select extensions.lives_ok(
  $$select public.save_shoot_day_extras('10000000-0000-4000-8000-000000000e01', 'c-as', (select v::uuid from pg_temp.vals where k = 'day'),
    '{"schedule":[{"id":"b1","time":"09:00","end":"10:30","title":"Living room skits","kind":"scene","reelIds":["x"],"done":false},
                  {"id":"b2","time":"13:00","end":"13:30","title":"Lunch","kind":"break"}],
      "essentials":{"keys":"Host hands keys at 7:50","parking":"Free on site"},
      "ledger":[{"id":"m1","label":"Talents","amount":600,"to":"Taher","method":"cash","paid":false,"kind":"cost"}]}')$$,
  'the founder saves the schedule, the essentials and the money'
);
select extensions.is(
  (select (g->'days'->0->'schedule'->1->>'title') || '|' || (g->'days'->0->'essentials'->>'parking') || '|' ||
          (g->'days'->0->'ledger'->0->>'amount')
   from public.get_shoot_days('10000000-0000-4000-8000-000000000e01', 'c-as') g),
  'Lunch|Free on site|600', 'the team reads all three'
);
select extensions.lives_ok(
  $$select public.save_shoot_day_extras('10000000-0000-4000-8000-000000000e01', 'c-as', (select v::uuid from pg_temp.vals where k = 'day'),
    '{"essentials":{"keys":"Host hands keys at 7:50","parking":"Free on site","wifi":"gecko / 1234"}}')$$,
  'saving one part leaves the others as they are'
);
select extensions.is(
  jsonb_array_length(public.get_shoot_days('10000000-0000-4000-8000-000000000e01', 'c-as')->'days'->0->'schedule'),
  2, 'the schedule is still there'
);
select extensions.throws_ok(
  $$select public.save_shoot_day_extras('10000000-0000-4000-8000-000000000e01', 'c-as', (select v::uuid from pg_temp.vals where k = 'day'),
    '{"schedule":[{"time":"25:00","title":"Never","kind":"scene"}]}')$$,
  'invalid_shoot_day', 'an impossible time in the schedule is refused'
);
select extensions.throws_ok(
  $$select public.save_shoot_day_extras('10000000-0000-4000-8000-000000000e01', 'c-as', (select v::uuid from pg_temp.vals where k = 'day'),
    '{"ledger":[{"label":"Refund","amount":-50}]}')$$,
  'invalid_shoot_day', 'a negative amount is refused'
);
select extensions.throws_ok(
  $$select public.save_shoot_day_extras('10000000-0000-4000-8000-000000000e01', 'c-as', (select v::uuid from pg_temp.vals where k = 'day'),
    '{"privateNotes":"sneaky"}')$$,
  'invalid_shoot_day', 'only the three parts can be saved this way'
);

-- Shots for the lines.
select extensions.lives_ok(
  $$select public.update_shoot_reel('10000000-0000-4000-8000-000000000e01', 'c-as', (select v::uuid from pg_temp.vals where k = 'reel'),
    '{"lineShots":{"hook-0":["window-pov","close-up"],"beat-0":["wide"]}}')$$,
  'the founder picks shots for two lines'
);
select extensions.is(
  public.get_shoot_days('10000000-0000-4000-8000-000000000e01', 'c-as')->'days'->0->'reels'->0->'lineShots'->'hook-0'->>1,
  'close-up', 'the shots read back in order'
);
select extensions.throws_ok(
  $$select public.update_shoot_reel('10000000-0000-4000-8000-000000000e01', 'c-as', (select v::uuid from pg_temp.vals where k = 'reel'),
    '{"lineShots":{"beat-0":["Wide Shot!"]}}')$$,
  'invalid_reel', 'a shot name outside the library''s format is refused'
);
select extensions.throws_ok(
  $$select public.update_shoot_reel('10000000-0000-4000-8000-000000000e01', 'c-as', (select v::uuid from pg_temp.vals where k = 'reel'),
    '{"lineShots":{"beat-0":["a","b","c","d","e","f","g"]}}')$$,
  'invalid_reel', 'six shots a line at most'
);

-- Documents for a reel.
insert into pg_temp.vals values ('link', public.add_script_link('10000000-0000-4000-8000-000000000e01', 'c-as',
  '30000000-0000-4000-8000-000000000e01', 'Shot list', '/pages/abc-123')::text);
select extensions.lives_ok(
  $$select public.add_script_link('10000000-0000-4000-8000-000000000e01', 'c-as', '30000000-0000-4000-8000-000000000e01', 'Reference', 'https://www.tiktok.com/@x/video/1')$$,
  'a full address works too'
);
select extensions.throws_ok(
  $$select public.add_script_link('10000000-0000-4000-8000-000000000e01', 'c-as', '30000000-0000-4000-8000-000000000e01', 'Bad', 'javascript:alert(1)')$$,
  'invalid_link', 'only web addresses and pages of the app'
);
select extensions.lives_ok(
  $$select public.remove_script_link('10000000-0000-4000-8000-000000000e01', 'c-as', (select v::uuid from pg_temp.vals where k = 'link'))$$,
  'the founder removes a link'
);
select extensions.is(
  (select string_agg(x->>'label', ',') from jsonb_array_elements(public.get_script_links('10000000-0000-4000-8000-000000000e01', 'c-as')) x),
  'Reference', 'a removed link is gone from the list'
);

-- The assigned editor runs the day too; an editor without the client can't.
select pg_temp.act_as('00000000-0000-4000-8000-000000000e02', 'editor@as.test');
select extensions.lives_ok(
  $$select public.save_shoot_day_extras('10000000-0000-4000-8000-000000000e01', 'c-as', (select v::uuid from pg_temp.vals where k = 'day'),
    '{"ledger":[{"id":"m1","label":"Talents","amount":600,"to":"Taher","method":"cash","paid":true,"kind":"cost"}]}')$$,
  'the assigned editor marks a payment done'
);
select pg_temp.act_as('00000000-0000-4000-8000-000000000e03', 'other@as.test');
select extensions.throws_ok(
  $$select public.get_script_links('10000000-0000-4000-8000-000000000e01', 'c-as')$$,
  'forbidden', 'an editor without the client reads no documents'
);

-- The client reads the plan and the essentials, never the money, and changes neither.
select pg_temp.act_as('00000000-0000-4000-8000-000000000e04', 'owner@asclient.test');
select public.accept_client_invite((select v from pg_temp.vals where k = 'owner'), 'Youcef');
select extensions.is(
  (select (g->'days'->0->'schedule'->0->>'title') || '|' || coalesce(g->'days'->0->>'ledger', 'hidden')
   from public.get_shoot_days('10000000-0000-4000-8000-000000000e01', 'c-as') g),
  'Living room skits|hidden', 'the client reads the schedule and not the money'
);
select extensions.throws_ok(
  $$select public.save_shoot_day_extras('10000000-0000-4000-8000-000000000e01', 'c-as', (select v::uuid from pg_temp.vals where k = 'day'),
    '{"schedule":[]}')$$,
  'forbidden', 'the client doesn''t change the schedule'
);
select extensions.throws_ok(
  $$select public.get_script_links('10000000-0000-4000-8000-000000000e01', 'c-as')$$,
  'forbidden', 'the client doesn''t read the team''s documents'
);

-- A crew link: the plan, the essentials and the shots; no money.
select pg_temp.act_as('00000000-0000-4000-8000-000000000e01', 'founder@as.test');
insert into pg_temp.vals values ('token', public.create_shoot_link('10000000-0000-4000-8000-000000000e01', 'c-as',
  (select v::uuid from pg_temp.vals where k = 'day'), 'Mohamed, set'));
reset role;
select set_config('request.jwt.claim.sub', '', true), set_config('request.jwt.claims', '', true);
set local role anon;
select extensions.is(
  (select (g->'day'->'essentials'->>'keys') || '|' || coalesce(g->'day'->>'ledger', 'hidden') || '|' ||
          (g->'day'->'reels'->0->'lineShots'->'beat-0'->>0)
   from public.get_shoot_day_by_link((select v from pg_temp.vals where k = 'token')) g),
  'Host hands keys at 7:50|hidden|wide', 'the crew link shows the essentials and the shots, not the money'
);
select extensions.lives_ok(
  $$select public.update_shoot_reel_by_link((select v from pg_temp.vals where k = 'token'), (select v::uuid from pg_temp.vals where k = 'reel'),
    '{"lineShots":{"beat-0":["wide","macro"]}}')$$,
  'the crew picks shots through the link'
);
select extensions.throws_ok(
  $$select public.save_shoot_day_extras('10000000-0000-4000-8000-000000000e01', 'c-as', (select v::uuid from pg_temp.vals where k = 'day'), '{"schedule":[]}')$$,
  '42501', NULL, 'without an account the schedule can''t be changed'
);

select * from extensions.finish();
rollback;
