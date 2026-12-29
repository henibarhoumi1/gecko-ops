// The new app's two jobs in the worker: its page under /next/, and a client's link.
import { HttpError } from "./lib";
import type { Env } from "./types";

type Ask = typeof fetch;

/** Every address under /next, every proposal (/for/brookie-x7k2m9) and every crew link (/call/…) is one page. The app inside reads the rest of the address. */
export const isNextPage = (path: string) =>
  path === "/next" || path.startsWith("/next/") || /^\/(for|call)\/[^/]+\/?$/.test(path);

export async function nextPage(request: Request, env: Env, ask: Ask = fetch): Promise<Response> {
  if (request.method !== "GET" && request.method !== "HEAD")
    throw new HttpError(405, "method_not_allowed");
  const page = await env.ASSETS.fetch(
    new Request(new URL("/next", request.url), { headers: request.headers }),
  );
  const code = /^\/for\/([a-z0-9-]{8,80})\/?$/.exec(new URL(request.url).pathname)?.[1];
  // Only for the messengers that draw a small card under a link. A person gets the page at once.
  const draws = /whatsapp|facebookexternalhit|telegram|twitterbot|slackbot|linkedinbot|discord/i;
  if (!code || !page.ok || !draws.test(request.headers.get("user-agent") ?? "")) return page;
  return withCard(page, code, env, ask);
}

/** The card under the link in WhatsApp: whose proposal it is, and its first page. */
async function withCard(page: Response, code: string, env: Env, ask: Ask): Promise<Response> {
  const key = env.SUPABASE_ANON_KEY;
  const offer = (await ask(`${env.SUPABASE_URL}/rest/v1/rpc/lead_offer`, {
    method: "POST",
    headers: { ...keyHeaders(key), "content-type": "application/json" },
    body: JSON.stringify({ p_code: code }),
  })
    .then((r) => (r.ok ? r.json() : null))
    .catch(() => null)) as { name: string; title?: string; file?: string } | null;
  if (!offer) return page;
  const safe = (s: string) => s.replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`);
  const tag = (name: string, value?: string) =>
    value ? `<meta property="og:${name}" content="${safe(value)}" />` : "";
  const picture =
    offer.file && `${env.SUPABASE_URL}/storage/v1/object/public/offers/${offer.file}/1`;
  const card =
    tag("title", `${offer.name} x Gecko`) +
    tag("description", offer.title) +
    tag("site_name", "Gecko Creative Studio") +
    tag("image", picture);
  const headers = new Headers(page.headers);
  for (const old of ["etag", "last-modified", "content-length"]) headers.delete(old);
  headers.set("cache-control", "no-store");
  const html = (await page.text()).replace("</head>", () => `${card}</head>`);
  return new Response(html, { status: 200, headers });
}

/**
 * A client pressed "Open my month". The secret of their link becomes a login on their device: the database says whose link it
 * is and spends it, the login is made here the first time, and the browser gets a key that works once.
 *
 * The login's address is made up from the person's own id. Nothing somebody typed decides whose login it is.
 */
export async function openLink(request: Request, env: Env, ask: Ask = fetch): Promise<Response> {
  if (request.method !== "POST") throw new HttpError(405, "method_not_allowed");
  const body = (await request.json().catch(() => null)) as Record<string, unknown> | null;
  const { secret, device } = body ?? {};
  if (typeof secret !== "string" || !/^[A-Za-z0-9_-]{43}$/.test(secret))
    throw new HttpError(400, "link_unknown");
  if (typeof device !== "string" || device.length < 32 || device.length > 200)
    throw new HttpError(400, "bad_call");
  // Before anything is spent: without the key the link would be used up and nobody let in.
  const key = env.SUPABASE_SERVICE_KEY;
  if (!key) throw new HttpError(503, "not_ready");

  const call = async (path: string, args: object) => {
    const res = await ask(`${env.SUPABASE_URL}${path}`, {
      method: "POST",
      headers: { ...keyHeaders(key), "content-type": "application/json" },
      body: JSON.stringify(args),
    });
    const answer = (await res.json().catch(() => null)) as Record<string, unknown> | null;
    return { ok: res.ok, status: res.status, answer };
  };
  const door = async (name: string, args: object) => {
    const { ok, status, answer } = await call(`/rest/v1/rpc/${name}`, args);
    if (ok) return answer;
    if (answer?.code === "P0001") throw new HttpError(400, String(answer.message));
    if (answer?.code === "PGRST202") throw new HttpError(503, "not_ready");
    console.error("next", name, status, answer?.code);
    throw new HttpError(502, "no_answer");
  };

  const mine = { p_hash: await sha256(secret), p_opener: await sha256(device) };
  const person = await door("next_open_link", mine);
  const email = `p-${String(person?.person)}@link.gecko-creative.com`;
  if (!person?.user) {
    const made = await call("/auth/v1/admin/users", {
      email,
      email_confirm: true,
      app_metadata: { gecko_next: true },
    });
    // It may be there already: the first try made it, and its answer got lost.
    if (!made.ok && made.status !== 422) return lost("login", made.status);
  }
  const link = await call("/auth/v1/admin/generate_link", { type: "magiclink", email });
  const { id, hashed_token: token } = link.answer ?? {};
  if (!link.ok || !id || !token) return lost("key", link.status);
  await door("next_opened", { ...mine, p_user: id });
  return new Response(JSON.stringify({ token }), {
    headers: {
      "content-type": "application/json",
      "cache-control": "no-store",
      "x-content-type-options": "nosniff",
    },
  });
}

/** Supabase's older keys go in both headers. The newer ones (sb_…) are refused as a bearer, and go in one. */
export const keyHeaders = (key: string): Record<string, string> =>
  /^sb_/.test(key) ? { apikey: key } : { apikey: key, authorization: `Bearer ${key}` };

/** The same device can ask again for a quarter of an hour, so nothing is lost for good. */
function lost(what: string, status: number): never {
  console.error("next", what, status);
  throw new HttpError(502, "no_answer");
}

async function sha256(text: string): Promise<string> {
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text));
  return Array.from(new Uint8Array(digest), (b) => b.toString(16).padStart(2, "0")).join("");
}
