# Gecko app

Gecko's working tool and client portal, in one app.

- **Team** (`app.gecko-creative.com`): today, leads and proposals, each client's own space (creative, pre-production, production, post-production, finance, documents), shoots, people and places, videos, money and results. Everybody sees their own part.
- **Clients** (`client.gecko-creative.com`): the project given to them, the scripts to read and say yes to, the shoot day, the watermarked videos, and the clean files once they are paid. A client comes in through a private link.

## Layout

```
web/        the app: React, TypeScript, Vite. Served by Cloudflare Workers (web/wrangler.jsonc)
web/worker/ the worker in front of it: files, clients' links, and where old addresses lead
supabase/   the database: migrations/, setup.sql (all migrations in one file), tests/
DEPLOY.md   putting it online: Supabase, Cloudflare, domains, first people
```

## Work on it

```sh
cd web
cp .env.example .env.local   # the project URL and anon key
npm install
npm run dev
```

Every pull request runs format, lint, typecheck, tests and build (`.github/workflows/web.yml`). Database rules and their tests: `sh supabase/tests/local/run.sh` (needs `postgresql-16` and `postgresql-16-pgtap`).

## Security in one paragraph

Sign-in is Supabase Auth. The app's tables are in their own schema, and browsers reach only a short list of functions, each of which asks who is calling before it answers. A client's link is random, stored only as a hash, opens once per device, and can be closed. The client sees what was given to them and nothing else; money is for the founder and the producer; an editor sees his videos, and the crew see one day. Files leave only through short-lived signed links, and a clean file only after it was marked paid. The browser only ever holds the public key.
