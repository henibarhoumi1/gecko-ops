// Move A: the team's address opens the new app. One setting, and one press back.
//
// The setting is a secret of this worker, NEW_APP, with the value "on". A secret stays when a new version is deployed, so what
// was switched on in the dashboard isn't switched off by the next merge. Taking it away, or any other value, is off.
//
// What stays where it was, on or off: the clients' address, whole; every public link (/invite, /day, /p, /doc); and every page
// of the old app behind the first one. /old opens the old app, or its sign-in when nobody is signed in there.
import type { Env } from "./types";

const FRONT = new Set(["/", "/today", "/sign-in"]);

/** Where the front door leads now, or null when it is the old one. */
export function moved(request: Request, env: Env): Response | null {
  if (env.NEW_APP?.trim().toLowerCase() !== "on") return null;
  if (request.method !== "GET" && request.method !== "HEAD") return null;
  const url = new URL(request.url);
  if (!FRONT.has(url.pathname) || url.hostname.startsWith("client.")) return null;
  // What stands behind the question mark goes along: an email's way in may land on the front door.
  return new Response(null, {
    status: 302,
    headers: { location: `/next/${url.search}`, "cache-control": "no-store" },
  });
}
