# From the old app to the new one

Two moves, both Heni's. Nothing here is done by a merge alone.

## Move A: the team's address opens the new app

Before it: the branch is merged, `deploy-production` has run, and the "Moving in" page (New app > your name > Settings > Moving in) has been pressed through. Not in the two days around a shoot.

1. Cloudflare > Workers & Pages > `gecko-app` > Settings > Variables and Secrets > Add. Type **Secret**, name `NEW_APP`, value `on`. Deploy.
2. Open `https://app.gecko-creative.com` in a private window. The new app's sign-in is there.

**One press back:** delete the secret `NEW_APP` (or give it the value `off`) and deploy. Both apps write to their own tables, so nothing is lost either way.

| Address | With the switch off | With the switch on |
| --- | --- | --- |
| `app.…/`, `/today`, `/sign-in` | old app | new app |
| `app.…/next/…` | new app | new app |
| `app.…/old` | old app, or its sign-in | old app, or its sign-in |
| `app.…/clients/<client>/review` | old app | old app |
| `client.…/` and everything behind it | old portal | old portal |
| `/invite`, `/day`, `/p`, `/doc` on either address | old app's public links | the same |
| `/for/<code>`, `/call/<code>` | new app's public links | the same |

- The client whose videos are being reviewed in the old portal stays there, whole. The brand's page in the new app has one link to the old page, to answer notes and put up a second version.
- To open the old app at `/old` once the switch is on, sign in with the email and password. An emailed link asked for there lands on `/`, which is the new app by then.
- New clients get links from the new app.
- The rule is in `web/worker/switch.ts`, and its test next to it.

## Move B: the old code goes

Only after the client in the old portal has approved and received everything, and in a pull request of its own.

1. In the new app, Moving in > **Bring the latest** on that campaign, once more. Look at the pairs, then press.
2. Make that client's link in the new app and send it.
3. The pull request:
   - `web/worker/switch.ts`: the clients' address opens the new app too (drop the `client.` line), and the secret isn't needed any more.
   - `/invite/*`, `/day/*`, `/p/*` and `/doc/*` answer with one kind page: this link has moved, write to Gecko on WhatsApp.
   - Remove `web/src/App.tsx`, `web/src/main.tsx`, `web/index.html`, `web/src/features`, `web/src/components`, `web/src/styles`, and what only they use in `web/src/lib` (the new app uses `env.ts` and `hosts.ts`). `web/next.html` becomes the only page.
   - Remove the Stream routes in `web/worker/index.ts` (`matchVideoRoute` and what follows). `/api/next/*`, `/api/claude/*` and the daily ping stay.
   - In the new app: the link to the old portal goes (`home.old`).
4. The old tables stay, readable, and nothing drops them. The website's door (`submit_site_lead`, `site_events`) stays as it is: the new app reads what comes in through it.

## Supabase's newer keys

Supabase retires the older keys (`eyJ…`) in 2027. Both apps, the worker and its daily ping work with the newer ones (`sb_publishable_…`, `sb_secret_…`) already. In this order nothing goes down, because old and new keys work side by side until the older ones are switched off:

1. Supabase > the live project > Project Settings > API Keys: create the new keys, if they aren't there. Don't disable the old ones yet.
2. Cloudflare > `gecko-app` > Settings > Variables and Secrets: replace the secret `SUPABASE_SERVICE_KEY` with the `sb_secret_…` key.
3. Cloudflare > `gecko-app` > Settings > Build > Variables: `VITE_SUPABASE_ANON_KEY` = the `sb_publishable_…` key.
4. `web/wrangler.jsonc`: `SUPABASE_ANON_KEY` in `vars` = the same `sb_publishable_…` key. A small pull request, merged and deployed.
5. The website (`gecko-site`): the public key it sends with its form. Replace it there and deploy.
6. Anything else that was given a key: the `SUPABASE_…` settings of other tools. The backup and the deploys use the database's own password, not a key: nothing to do.
7. Open both apps, sign in, open a client's link, send a test from the website's form. Look at API Keys: "last used" of the older ones stops moving.
8. A few days later, disable the older keys there. If something breaks, the same page switches them on again.

Then the same for `gecko-testing`: its key stands in `web/vite.config.ts` and twice in `web/wrangler.jsonc`.
