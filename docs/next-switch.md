# After the old app

The old app's screens left with this version. What stays from them:

- **The tables.** Every one of them, readable, never dropped. Taking the code away changed nothing in the database.
- **The website's door** (`submit_site_lead`, `site_events`). The app reads what comes in through it.
- **The old addresses.** `app.…/`, `client.…/`, `/today`, `/sign-in`, `/old`, `/clients/…` lead to the app. `/invite`, `/day`, `/p` and `/doc` say kindly that the link has moved. The rule is in `web/worker/front.ts`, and its test next to it.

What Heni can take away afterwards, and needn't: the worker's secrets `NEW_APP` and `STREAM_TOKEN` (nothing reads them), and the workflow `.github/workflows/phone-check.yml` (it photographed the old portal). Keep `LINK_SECRET` if it is there: it signs the file links.

**One press back:** Cloudflare > Workers & Pages > `gecko-app` > Deployments > the one before > Rollback. The old app reads its own tables, so it opens as it was left.

## Supabase's newer keys

Supabase retires the older keys (`eyJ…`) in 2027. The app, the worker and its daily ping work with the newer ones (`sb_publishable_…`, `sb_secret_…`) already. In this order nothing goes down, because old and new keys work side by side until the older ones are switched off:

1. Supabase > the live project > Project Settings > API Keys: create the new keys, if they aren't there. Don't disable the old ones yet.
2. Cloudflare > `gecko-app` > Settings > Variables and Secrets: replace the secret `SUPABASE_SERVICE_KEY` with the `sb_secret_…` key.
3. Cloudflare > `gecko-app` > Settings > Build > Variables: `VITE_SUPABASE_ANON_KEY` = the `sb_publishable_…` key.
4. `web/wrangler.jsonc`: `SUPABASE_ANON_KEY` in `vars` = the same `sb_publishable_…` key. A small pull request, merged and deployed.
5. The website (`gecko-site`): the public key it sends with its form. Replace it there and deploy.
6. Anything else that was given a key: the `SUPABASE_…` settings of other tools. The backup and the deploys use the database's own password, not a key: nothing to do.
7. Open the app, sign in, open a client's link, send a test from the website's form. Look at API Keys: "last used" of the older ones stops moving.
8. A few days later, disable the older keys there. If something breaks, the same page switches them on again.

Then the same for `gecko-testing`: its key stands in `web/vite.config.ts` and twice in `web/wrangler.jsonc`.
