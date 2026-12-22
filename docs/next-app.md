# The new Gecko app

The new client portal and team app are built on this branch (`next/app`), beside the live app. The live app doesn't change until moving day.

- New code lives in `web/src/next/`, with its own entry page `web/next.html`, served under `/next/`.
- Nothing in `web/src/next/` imports from `src/features`, `src/components` or `src/styles`.
- Same database. Database changes are added migrations only, and the live app keeps working with them.
- Order: client portal first, then the team app.
- One draft pull request that grows with each step. Heni merges and deploys.
