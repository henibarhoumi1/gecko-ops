-- On set, the team can now change what we see on a line as well as what is said (Heni, 6 Dec 2026).
-- A direction change is kept next to the words, under the line's key with ":see" ("beat-2:see"), so the
-- script itself stays as approved and the editor gets both notes.

create or replace function public.shoot_line_changes_ok(p jsonb)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select jsonb_typeof(p) = 'object'
    and (select count(*) from jsonb_object_keys(p)) <= 120
    and not exists (
      select 1 from jsonb_each(p) e
      where e.key !~ '^(hook-[0-2]|beat-[0-9]{1,2}|cta)(:see)?$' or jsonb_typeof(e.value) <> 'string'
        or length(e.value #>> '{}') > 600
    )
$$;
