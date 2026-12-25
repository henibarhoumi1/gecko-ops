# The new app's rules, tested twice

`test_rules.py` holds the same rules as `supabase/migrations/202612260001_next_rules.sql`, written a second time in Python. It tries every press, by every person, in every situation a reel can reach, and both must agree. It also plays ordinary life at speed, several people typing on one page with bad signal, two presses in the same second, and direct attempts on the tables.

It needs a throwaway PostgreSQL 16 and `pip install "psycopg[binary]"`. It empties schema `g`, so never point it at a real database.

```sh
createdb rules
psql -d rules -f supabase/tests/local/supabase_stub.sql
for f in supabase/migrations/*.sql; do psql -d rules -f "$f"; done
DSN="dbname=rules" python3 supabase/tests/next/test_rules.py        # everything, about 15 minutes
DSN="dbname=rules" python3 supabase/tests/next/test_rules.py rest   # or one part: every, life N, write N, rest
```

It must end with `ALL HOLD`. The way in, the links and who hears what are in `../next_foundation.test.sql`, which runs with the other database tests on every pull request.
