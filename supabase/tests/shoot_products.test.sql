begin;
create extension if not exists pgtap with schema extensions;
select extensions.plan(9);

insert into auth.users (id, aud, role, email, encrypted_password, email_confirmed_at, raw_app_meta_data, raw_user_meta_data, created_at, updated_at) values
  ('00000000-0000-4000-8000-000000000e01', 'authenticated', 'authenticated', 'founder@pr.test', '', now(), '{}', '{}', now(), now()),
  ('00000000-0000-4000-8000-000000000e04', 'authenticated', 'authenticated', 'owner@prclient.test', '', now(), '{}', '{}', now(), now());
insert into public.workspaces (id, name) values ('10000000-0000-4000-8000-000000000e01', 'Products GECKO');
insert into public.workspace_members (workspace_id, member_id, user_id, email, display_name, role) values
  ('10000000-0000-4000-8000-000000000e01', 'founder', '00000000-0000-4000-8000-000000000e01', 'founder@pr.test', 'Heni', 'founder');
insert into public.clients (workspace_id, id, brand) values ('10000000-0000-4000-8000-000000000e01', 'c-pr', 'Products Brand');

create function pg_temp.act_as(p_user text, p_email text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', p_user, true),
         set_config('request.jwt.claims', format('{"sub":"%s","role":"authenticated","email":"%s"}', p_user, p_email), true);
$$;
create table pg_temp.vals (k text primary key, v text);
grant all on pg_temp.vals to authenticated, anon;

set local role authenticated;
select pg_temp.act_as('00000000-0000-4000-8000-000000000e01', 'founder@pr.test');
insert into pg_temp.vals values ('owner', public.invite_client_account('10000000-0000-4000-8000-000000000e01', 'c-pr', 'owner@prclient.test', 'owner'));
insert into pg_temp.vals values ('day', public.save_shoot_day('10000000-0000-4000-8000-000000000e01', 'c-pr',
  format('{"day":"%s","title":"Products day"}', current_date)::jsonb)::text);

select extensions.lives_ok(
  $$select public.save_shoot_day_extras('10000000-0000-4000-8000-000000000e01', 'c-pr', (select v::uuid from pg_temp.vals where k = 'day'),
    '{"products":[{"id":"javel","kind":"product","name":"Eau de Javel","detail":"1.5 L","count":1,"image":"https://cdn.example.com/javel.webp","note":"Toilet bowl"},
                  {"id":"c1","kind":"combo","name":"Kitchen trio","items":["javel","sol"],"note":"Hob and dishes"}]}')$$,
  'the founder saves the products and a combo'
);
select extensions.is(
  (select (g->'days'->0->'products'->0->>'name') || '|' || (g->'days'->0->'products'->1->'items'->>1)
   from public.get_shoot_days('10000000-0000-4000-8000-000000000e01', 'c-pr') g),
  'Eau de Javel|sol', 'the team reads them back'
);
select extensions.throws_ok(
  $$select public.save_shoot_day_extras('10000000-0000-4000-8000-000000000e01', 'c-pr', (select v::uuid from pg_temp.vals where k = 'day'),
    '{"products":[{"name":"Bad","image":"javascript:alert(1)"}]}')$$,
  'invalid_shoot_day', 'an image that isn''t an https link is refused'
);
select extensions.lives_ok(
  $$select public.save_shoot_day_extras('10000000-0000-4000-8000-000000000e01', 'c-pr', (select v::uuid from pg_temp.vals where k = 'day'),
    '{"broll":[{"id":"b1","title":"Pack slide"}]}')$$,
  'saving the b-roll leaves the products as they are'
);

select extensions.lives_ok(
  $$select public.save_shoot_day_extras('10000000-0000-4000-8000-000000000e01', 'c-pr', (select v::uuid from pg_temp.vals where k = 'day'),
    '{"briefs":[{"id":"mo","kind":"role","person":"Mohamed","title":"Your day","intro":"You run the time.","photo":"ws/c/mo.jpg",
      "sections":[{"id":"s1","title":"Step by step","kind":"steps","items":[{"id":"i1","time":"07:30","label":"Arrive","text":"Keys","done":false}]}]}]}')$$,
  'the founder saves a role brief'
);
select extensions.is(
  (select g->'days'->0->'briefs'->0->'sections'->0->'items'->0->>'label'
   from public.get_shoot_days('10000000-0000-4000-8000-000000000e01', 'c-pr') g),
  'Arrive', 'the team reads the brief back'
);
select extensions.throws_ok(
  $$select public.save_shoot_day_extras('10000000-0000-4000-8000-000000000e01', 'c-pr', (select v::uuid from pg_temp.vals where k = 'day'),
    '{"briefs":[{"id":"x","photo":"javascript:alert(1)"}]}')$$,
  'invalid_shoot_day', 'a photo link that isn''t https or a storage path is refused'
);

select pg_temp.act_as('00000000-0000-4000-8000-000000000e04', 'owner@prclient.test');
select public.accept_client_invite((select v from pg_temp.vals where k = 'owner'), 'Youcef');
select extensions.is(
  jsonb_array_length(public.get_shoot_days('10000000-0000-4000-8000-000000000e01', 'c-pr')->'days'->0->'products'),
  2, 'the client reads the products'
);
select extensions.throws_ok(
  $$select public.save_shoot_day_extras('10000000-0000-4000-8000-000000000e01', 'c-pr', (select v::uuid from pg_temp.vals where k = 'day'), '{"products":[]}')$$,
  'forbidden', 'the client doesn''t change it'
);

select * from extensions.finish();
rollback;
