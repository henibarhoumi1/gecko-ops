begin;
create extension if not exists pgtap with schema extensions;
select extensions.plan(6);

insert into auth.users (id, aud, role, email, encrypted_password, email_confirmed_at, raw_app_meta_data, raw_user_meta_data, created_at, updated_at) values
  ('00000000-0000-4000-8000-000000000f01', 'authenticated', 'authenticated', 'founder@br.test', '', now(), '{}', '{}', now(), now()),
  ('00000000-0000-4000-8000-000000000f04', 'authenticated', 'authenticated', 'owner@brclient.test', '', now(), '{}', '{}', now(), now());
insert into public.workspaces (id, name) values ('10000000-0000-4000-8000-000000000f01', 'Broll GECKO');
insert into public.workspace_members (workspace_id, member_id, user_id, email, display_name, role) values
  ('10000000-0000-4000-8000-000000000f01', 'founder', '00000000-0000-4000-8000-000000000f01', 'founder@br.test', 'Heni', 'founder');
insert into public.clients (workspace_id, id, brand) values ('10000000-0000-4000-8000-000000000f01', 'c-br', 'Broll Brand');

create function pg_temp.act_as(p_user text, p_email text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', p_user, true),
         set_config('request.jwt.claims', format('{"sub":"%s","role":"authenticated","email":"%s"}', p_user, p_email), true);
$$;
create table pg_temp.vals (k text primary key, v text);
grant all on pg_temp.vals to authenticated, anon;

set local role authenticated;
select pg_temp.act_as('00000000-0000-4000-8000-000000000f01', 'founder@br.test');
insert into pg_temp.vals values ('owner', public.invite_client_account('10000000-0000-4000-8000-000000000f01', 'c-br', 'owner@brclient.test', 'owner'));
insert into pg_temp.vals values ('day', public.save_shoot_day('10000000-0000-4000-8000-000000000f01', 'c-br',
  format('{"day":"%s","title":"B-roll day"}', current_date)::jsonb)::text);

select extensions.lives_ok(
  $$select public.save_shoot_day_extras('10000000-0000-4000-8000-000000000f01', 'c-br', (select v::uuid from pg_temp.vals where k = 'day'),
    '{"broll":[{"id":"x1","title":"Degreaser: grease melting, macro","group":"Products in use","shot":"macro","done":false,"note":""},
               {"id":"x2","title":"The whole pack, slow slide","group":"The pack","shot":"","done":true}]}')$$,
  'the founder saves the b-roll list'
);
select extensions.is(
  (select (g->'days'->0->'broll'->0->>'title') || '|' || (g->'days'->0->'broll'->1->>'done')
   from public.get_shoot_days('10000000-0000-4000-8000-000000000f01', 'c-br') g),
  'Degreaser: grease melting, macro|true', 'the team reads it back with the ticks'
);
select extensions.throws_ok(
  $$select public.save_shoot_day_extras('10000000-0000-4000-8000-000000000f01', 'c-br', (select v::uuid from pg_temp.vals where k = 'day'),
    '{"broll":[{"title":"Bad shot","shot":"Not A Shot"}]}')$$,
  'invalid_shoot_day', 'a shot outside the library''s format is refused'
);
select extensions.lives_ok(
  $$select public.save_shoot_day_extras('10000000-0000-4000-8000-000000000f01', 'c-br', (select v::uuid from pg_temp.vals where k = 'day'),
    '{"schedule":[{"id":"b1","time":"09:00","title":"Skits","kind":"scene"}]}')$$,
  'saving the schedule leaves the b-roll as it is'
);

select pg_temp.act_as('00000000-0000-4000-8000-000000000f04', 'owner@brclient.test');
select public.accept_client_invite((select v from pg_temp.vals where k = 'owner'), 'Youcef');
select extensions.is(
  jsonb_array_length(public.get_shoot_days('10000000-0000-4000-8000-000000000f01', 'c-br')->'days'->0->'broll'),
  2, 'the client reads the b-roll list'
);
select extensions.throws_ok(
  $$select public.save_shoot_day_extras('10000000-0000-4000-8000-000000000f01', 'c-br', (select v::uuid from pg_temp.vals where k = 'day'), '{"broll":[]}')$$,
  'forbidden', 'the client doesn''t change it'
);

select * from extensions.finish();
rollback;
