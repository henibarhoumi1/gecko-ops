// A video that is watched on our page, and nowhere else.
//
// Its address is made for one browser: a key that no page can read (an HttpOnly cookie) has to come with it. Copied into another
// browser, a private window or a download tool, it answers nothing. In the same browser it answers a player, and not a tab.
// The file itself lies on a private shelf that only this worker reads.
//
//   POST /api/next/watch            {code}: every file of a delivery, for whoever has its link
//                                   {file}: one file, for somebody signed in who may see it
//   GET  /api/next/watch/<ticket>   the file, or the piece of it that a player asks for
//
// Nothing shown on a screen can be made impossible to copy: a phone can film it. That is what the watermark is for, and why the
// clean files are never here.
import { door, json, pieceOf, seal, signingKey, SHOWN, unseal } from "./files";
import { HttpError, keyHeaders } from "./lib";
import type { Env } from "./types";

type Ask = typeof fetch;
export interface Later {
  waitUntil(work: Promise<unknown>): void;
}

const HOME = "/api/next/watch";
const COOKIE = "gecko_watch";
const LASTS = 3 * 60 * 60;

/** film: only a player. picture: only a picture on a page. page: a document, which may have a tab of its own. */
type As = "film" | "picture" | "page";
interface Ticket {
  /** The shelf, or "r2". */
  b: string;
  k: string;
  a: As;
  /** The browser it was made for. */
  w: string;
  e: number;
  /** What only R2 needs to be told. */
  t?: string;
  s?: number;
}

export const isWatch = (path: string) => path === HOME || path.startsWith(`${HOME}/`);

export async function watch(
  request: Request,
  env: Env,
  ask: Ask = fetch,
  later?: Later,
): Promise<Response> {
  const { pathname } = new URL(request.url);
  if (pathname !== HOME) return show(request, env, ask, later, pathname.slice(HOME.length + 1));
  if (request.method !== "POST") throw new HttpError(405, "method_not_allowed");
  const secret = signingKey(env);
  if (!secret || !env.SUPABASE_SERVICE_KEY) throw new HttpError(503, "not_ready");
  const body = (await request.json().catch(() => null)) as Record<string, unknown> | null;
  const mine = browserOf(request) ?? made();
  const w = await fingerprint(mine);
  const e = Math.floor(Date.now() / 1000) + LASTS;
  const address = async (x: Omit<Ticket, "w" | "e">) =>
    `${HOME}/${await seal({ ...x, w, e } as Ticket, secret)}`;

  let answer: object;
  if (typeof body?.code === "string") {
    const all = await delivery(body.code, env, ask);
    const at: Record<string, string> = {};
    for (const f of all) {
      const a = ({ video: "film", invoice: "page", ad: "picture" } as const)[f.kind];
      if (f.file) at[f.file] = await address({ b: "deliveries", k: f.file, a });
      if (f.still) at[f.still] = await address({ b: "deliveries", k: f.still, a: "picture" });
    }
    answer = { at };
  } else if (typeof body?.file === "string")
    answer = { url: await address(await allowed(body.file, request, env, ask)) };
  else throw new HttpError(400, "bad_call");

  const res = json(answer);
  res.headers.set(
    "set-cookie",
    `${COOKIE}=${mine}; Path=${HOME}; Max-Age=${30 * 86400}; HttpOnly; Secure; SameSite=Lax`,
  );
  return res;
}

interface Shown {
  kind: "video" | "ad" | "invoice";
  file: string;
  still: string;
}
/** What the database shows whoever has the code of a delivery. The same question the page asks. */
async function delivery(code: string, env: Env, ask: Ask): Promise<Shown[]> {
  const res = await ask(`${env.SUPABASE_URL}/rest/v1/rpc/lead_offer`, {
    method: "POST",
    headers: { ...keyHeaders(env.SUPABASE_ANON_KEY), "content-type": "application/json" },
    body: JSON.stringify({ p_code: code }),
  });
  const said = (await res.json().catch(() => null)) as { files?: Shown[]; code?: string } | null;
  if (res.ok && Array.isArray(said?.files)) return said.files;
  if (res.ok || said?.code === "P0001") throw new HttpError(404, "not_found");
  console.error("watch", res.status, said?.code);
  throw new HttpError(502, "no_answer");
}

/** One file, if the database says that this person may see it. */
async function allowed(
  file: string,
  request: Request,
  env: Env,
  ask: Ask,
): Promise<Omit<Ticket, "w" | "e">> {
  const [, shelf, key] = /^([a-z]+)\/([A-Za-z0-9._/-]{1,300})$/.exec(file) ?? [];
  if (!shelf || !key || key.includes("..")) throw new HttpError(400, "bad_call");
  if (shelf === "files") {
    const row = await door<{ store: string; key: string; type: string; size: number }>(
      ...([request, env, ask] as const),
      "next_file_open",
      { p_id: key },
    );
    const a: As = row.type.startsWith("video/") ? "film" : "picture";
    return { b: row.store === "r2" ? "r2" : "files", k: row.key, a, t: row.type, s: row.size };
  }
  const may = {
    cuts: () => door<boolean>(request, env, ask, "next_may_watch", { p_file: file }),
    previews: () => door<boolean>(request, env, ask, "next_may_watch", { p_file: file }),
    deliveries: () => door<boolean>(request, env, ask, "next_may_deliver", { p_name: key }),
  }[shelf];
  if (!may) throw new HttpError(400, "bad_call");
  if (!(await may())) throw new HttpError(404, "not_found");
  // On the founder's own page a delivery is a list of small pictures.
  return { b: shelf, k: key, a: shelf === "deliveries" ? "picture" : "film" };
}

async function show(
  request: Request,
  env: Env,
  ask: Ask,
  later: Later | undefined,
  token: string,
): Promise<Response> {
  if (request.method !== "GET" && request.method !== "HEAD")
    throw new HttpError(405, "method_not_allowed");
  const secret = signingKey(env);
  if (!secret || !env.SUPABASE_SERVICE_KEY) throw new HttpError(503, "not_ready");
  const c = await unseal<Ticket>(token, secret);
  const mine = browserOf(request);
  // Too old, somebody else's, or changed: one answer for all three.
  if (!c?.w || !mine || c.w !== (await fingerprint(mine))) throw new HttpError(403, "not_here");
  // What the browser wants it for. It says so itself, and no page can make it lie. The oldest ones say nothing.
  const dest = request.headers.get("sec-fetch-dest");
  const good = { film: ["video", "audio"], picture: ["image"], page: null }[c.a];
  if (dest && good && !good.includes(dest)) throw new HttpError(403, "not_here");

  if (c.b === "r2") return guarded(await pieceOf(request, env, c.k, c.t ?? "", c.s ?? 0));
  const from = await shelf(request, env, ask, later, c);
  if (from.status !== 200 && from.status !== 206 && from.status !== 416) {
    console.error("watch", c.b, from.status);
    throw new HttpError(from.status === 400 || from.status === 404 ? 404 : 502, "no_file");
  }
  const type = from.headers.get("content-type")?.split(";")[0] ?? "";
  const headers = new Headers({
    "content-type": SHOWN.test(type) ? type : "application/octet-stream",
    "content-disposition": "inline",
    "accept-ranges": "bytes",
    "x-content-type-options": "nosniff",
  });
  if (type !== "application/pdf")
    headers.set("content-security-policy", "default-src 'none'; sandbox");
  for (const h of ["content-length", "content-range"]) {
    const v = from.headers.get(h);
    if (v) headers.set(h, v);
  }
  return guarded(new Response(from.body, { status: from.status, headers }));
}

/** No other site may show it, and nothing between here and the browser may keep it. */
function guarded(res: Response): Response {
  res.headers.set("cache-control", "private, max-age=3600");
  res.headers.set("cross-origin-resource-policy", "same-origin");
  res.headers.set("referrer-policy", "no-referrer");
  return res;
}

/**
 * The file, from the private shelf. The first watch puts a copy in this worker's own store, which has no address: the database's
 * free plan lets five gigabytes out a month, and a few people watching twenty videos twice would use that up.
 */
async function shelf(
  request: Request,
  env: Env,
  ask: Ask,
  later: Later | undefined,
  c: Ticket,
): Promise<Response> {
  const range = request.headers.get("range");
  const piece: Record<string, string> = range ? { range } : {};
  const name = `https://films.invalid/${c.b}/${c.k}`;
  const kept = await store()
    ?.then((s) => s.match(new Request(name, { headers: piece })))
    .catch(() => undefined);
  if (kept) return kept;
  const whole = (headers: Record<string, string>) =>
    ask(`${env.SUPABASE_URL}/storage/v1/object/${c.b}/${c.k}`, {
      headers: { ...keyHeaders(env.SUPABASE_SERVICE_KEY!), ...headers },
    });
  if (later && (!range || /^bytes=0-/.test(range)))
    later.waitUntil(
      (async () => {
        const s = await store();
        const file = s && (await whole({}));
        if (!file || file.status !== 200) return;
        const headers = new Headers({ "cache-control": "public, max-age=604800" });
        for (const h of ["content-type", "content-length"])
          if (file.headers.get(h)) headers.set(h, file.headers.get(h)!);
        await s.put(new Request(name), new Response(file.body, { headers }));
      })().catch(() => {}), // it plays without a copy too
    );
  return whole(piece);
}
const store = () =>
  (globalThis as { caches?: { open?(name: string): Promise<Cache> } }).caches?.open?.("films");

const browserOf = (request: Request) =>
  new RegExp(`(?:^|;\\s*)${COOKIE}=([0-9a-f]{64})(?:;|$)`).exec(
    request.headers.get("cookie") ?? "",
  )?.[1];
const hex = (bytes: Uint8Array) =>
  Array.from(bytes, (b) => b.toString(16).padStart(2, "0")).join("");
const made = () => hex(crypto.getRandomValues(new Uint8Array(32)));
const fingerprint = async (key: string) =>
  hex(new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(key)))).slice(
    0,
    32,
  );
