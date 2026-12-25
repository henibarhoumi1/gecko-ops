# The new Gecko app

The new client portal and team app are built on this branch (`next/app`), beside the live app. The live app doesn't change until moving day.

- New code lives in `web/src/next/`, with its own entry page `web/next.html`, served under `/next/`.
- Nothing in `web/src/next/` imports from `src/features`, `src/components` or `src/styles`.
- Same database. Database changes are added migrations only, and the live app keeps working with them.
- Order: client portal first, then the team app.
- One draft pull request that grows with each step. Heni merges and deploys.

## How it is built

- `web/src/next/data/`: what the screens know and how it travels. Every press and every typed word is written on the device first, shown at once, then sent in order. The same press sent twice counts once.
- `web/src/next/pages/`, `base/`, `words/`: the screens, the pieces they are made of, and every sentence in English and French.
- `supabase/migrations/*_next_*.sql`: the database side, in its own schema `g`. Browsers reach it only through the `public.next_*` functions.
- `web/worker/next.ts`: the page under `/next/`, and `POST /api/next/open`, which turns a client's link into a login. It needs the worker secret `SUPABASE_SERVICE_KEY` (the database's admin key). Without it nothing is spent and the page says the app isn't ready.

## Trying it

Previews and local development have a try-it mode: `/next/?try`, or the button on the sign-in page. It runs the same screens and the same database code on made-up people, inside the browser. The live build doesn't contain it.

## Checking it

- `npm test` in `web/` presses the real screens against the real migrations, in both languages (`web/src/next/robots/`).
- `bash supabase/tests/run.sh` checks the database.
- `supabase/tests/next/README.md` says how to run the long check of the rules: every press, by everybody, in every situation. Run it when a `next` migration changes.
