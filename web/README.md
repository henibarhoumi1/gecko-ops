# Gecko app (web)

The app in React and TypeScript. The database rules and their tests in `../supabase` decide who can see what; this app never relies on hiding things in the browser.

## Run it

```sh
cp .env.example .env.local   # fill in the project URL and anon key
npm install
npm run dev
```

## Checks

`npm run lint`, `npm run typecheck`, `npm test` and `npm run build` all run on every pull request (see `.github/workflows/web.yml`).

## Hosting

Cloudflare Workers serves `dist/` (see `wrangler.jsonc`), on `app.gecko-creative.com` and `client.gecko-creative.com`. Set `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY` as build variables. Full steps in `../DEPLOY.md`.

## Layout

- `next.html` and `src/next`: the app, for the team and for clients. `docs/next-app.md` says how it is made.
- `src/lib`: the config check, the language and the team/client addresses.
- `worker`: files, clients' links, Claude's door, and where old addresses lead.
