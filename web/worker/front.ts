// Every address that isn't the app's own. The old app's pages lead to the front door, and its public links say they have moved.

const MOVED = /^\/(invite|day|p|doc)(\/|$)/;

/** Where an address outside the app leads, or null when it is a file. */
export function front(request: Request): Response | null {
  if (request.method !== "GET" && request.method !== "HEAD") return null;
  const url = new URL(request.url);
  if (MOVED.test(url.pathname)) return page();
  // A file that isn't there is not a page: a screen left open since the last version hears so, and asks to be refreshed.
  if (/\.[a-z0-9]+$/i.test(url.pathname)) return null;
  // What stands behind the question mark goes along: an email's way in may land on the front door.
  return new Response(null, {
    status: 302,
    headers: { location: `/next/${url.search}`, "cache-control": "no-store" },
  });
}

const page = () =>
  new Response(
    `<!doctype html>
<html lang="fr">
  <head>
    <meta charset="UTF-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1.0" />
    <meta name="robots" content="noindex" />
    <title>Gecko</title>
    <style>
      @font-face { font-family: "Instrument Serif"; src: url("/fonts/instrument-serif.woff2") format("woff2"); }
      @font-face { font-family: "Instrument Sans"; src: url("/fonts/instrument-sans.woff2") format("woff2"); font-weight: 400 700; }
      body { margin: 0; min-height: 100vh; display: grid; place-items: center; background: #f4eee4; color: #0a0a0a; font: 17px/26px "Instrument Sans", sans-serif; }
      main { padding: 32px 24px; max-width: 420px; }
      h1 { font: 400 40px/44px "Instrument Serif", serif; margin: 0 0 12px; }
      p { margin: 0 0 28px; color: #5c5a55; }
      p:last-child { margin: 0; }
    </style>
  </head>
  <body>
    <main>
      <h1>Ce lien a changé</h1>
      <p>Écrivez à Gecko sur WhatsApp, et le nouveau arrive.</p>
      <h1 lang="en">This link has moved</h1>
      <p lang="en">Write to Gecko on WhatsApp, and the new one comes to you.</p>
    </main>
  </body>
</html>
`,
    {
      status: 410,
      headers: { "content-type": "text/html; charset=utf-8", "cache-control": "no-store" },
    },
  );
