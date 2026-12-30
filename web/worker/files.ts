// The new app's files. Bytes come in and go out here; who may do what is asked of the database every time, with the login of
// the person who asks (next_file_*). A file is on R2 when the bucket is there, on Supabase's private shelf until then.
//
//   GET  /api/next/files              where a new file goes: r2 or shelf
//   POST /api/next/files              start, or carry on: which parts have landed
//   PUT  /api/next/files/<id>/<n>     one part
//   POST /api/next/files/<id>/done    all of it is there
//   POST /api/next/files/<id>/open    an address that stops after a while
//   GET  /api/next/file?t=...         the file behind that address, or a piece of it (videos are watched in pieces)
import { attachmentHeader, HttpError } from "./lib";
import type { Env, R2Bucket, R2Object, R2UploadedPart } from "./types";

type Ask = typeof fetch;

/** Small enough that a bad line loses little, big enough for R2, which wants 5 MB or more. */
export const PART = 8 * 1024 * 1024;
const WATCH = 3 * 60 * 60;
const KEEP = 15 * 60;
const UUID = "[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}";
const ONE = new RegExp(`^/api/next/files/(${UUID})/(done|open|[1-9][0-9]{0,3})$`);

export const isFiles = (path: string) =>
  path === "/api/next/file" || path === "/api/next/files" || path.startsWith("/api/next/files/");

interface Row {
  id: string;
  store: "r2" | "shelf";
  key: string;
  name: string;
  type: string;
  size: number;
  upload: string | null;
  done: boolean;
}

export async function files(request: Request, env: Env, ask: Ask = fetch): Promise<Response> {
  const url = new URL(request.url);
  if (url.pathname === "/api/next/file") return serve(request, env, url);
  if (url.pathname === "/api/next/files") {
    if (request.method === "GET") return json({ store: bucketOf(env) ? "r2" : "shelf" });
    if (request.method !== "POST") throw new HttpError(405, "method_not_allowed");
    return start(request, env, ask);
  }
  const [, id, what] = ONE.exec(url.pathname) ?? [];
  if (!id || !what) throw new HttpError(404, "not_found");
  const part = Number(what);
  if (request.method !== (part ? "PUT" : "POST")) throw new HttpError(405, "method_not_allowed");
  if (part) return onePart(request, env, ask, id, part);
  return what === "done" ? done(request, env, ask, id) : open(request, env, ask, id);
}

async function start(request: Request, env: Env, ask: Ask): Promise<Response> {
  const body = (await request.json().catch(() => null)) as Record<string, unknown> | null;
  const { id, kind, on, name, type, size, mark } = body ?? {};
  if (typeof id !== "string" || typeof on !== "string") throw new HttpError(400, "bad_call");
  let row = await door<Row & { parts: number[] }>(request, env, ask, "next_file_start", {
    p_id: id,
    p_kind: kind,
    p_on: on,
    p_store: bucketOf(env) ? "r2" : "shelf",
    p_data: { name, type, size, mark },
  });
  if (row.store === "r2" && !row.done && !row.upload) {
    const made = await r2(env).createMultipartUpload(row.key, {
      httpMetadata: { contentType: row.type },
    });
    const kept = await door<Row>(request, env, ask, "next_file_part", {
      p_id: row.id,
      p_data: { upload: made.uploadId },
    });
    if (kept.upload !== made.uploadId) await made.abort().catch(() => {});
    row = { ...row, upload: kept.upload };
  }
  const { store, key, done: all, parts } = row;
  return json({ id: row.id, store, key, done: all, parts, part: PART });
}

async function onePart(
  request: Request,
  env: Env,
  ask: Ask,
  id: string,
  n: number,
): Promise<Response> {
  const row = await door<Row>(request, env, ask, "next_file_part", { p_id: id, p_data: {} });
  if (row.done) return json({ done: true });
  if (row.store !== "r2" || !row.upload) throw new HttpError(400, "bad_call");
  const length = Number(request.headers.get("content-length"));
  // R2 takes parts of one length, and a shorter last one.
  const wanted = Math.min(PART, row.size - (n - 1) * PART);
  if (!request.body || length !== wanted) throw new HttpError(400, "bad_part");
  const part = await r2(env).resumeMultipartUpload(row.key, row.upload).uploadPart(n, request.body);
  await door(request, env, ask, "next_file_part", { p_id: id, p_data: { n, etag: part.etag } });
  return json({ n });
}

async function done(request: Request, env: Env, ask: Ask, id: string): Promise<Response> {
  const row = await door<Row & { parts: R2UploadedPart[] }>(request, env, ask, "next_file_part", {
    p_id: id,
    p_data: {},
  });
  if (!row.done && row.store === "r2") {
    if (!row.upload || row.parts.length !== Math.ceil(row.size / PART))
      throw new HttpError(409, "parts_missing");
    const whole: R2Object | null = await r2(env)
      .resumeMultipartUpload(row.key, row.upload)
      .complete(row.parts)
      // Joined already, and that answer got lost on the way.
      .catch(async (error: unknown) => {
        const there = await r2(env).head(row.key);
        if (!there) throw error;
        return there;
      });
    if (whole.size !== row.size) throw new HttpError(409, "parts_missing");
  }
  return json(await door(request, env, ask, "next_file_done", { p_id: id }));
}

async function open(request: Request, env: Env, ask: Ask, id: string): Promise<Response> {
  const { keep } = (await request.json().catch(() => ({}))) as { keep?: boolean };
  const row = await door<Row>(request, env, ask, "next_file_open", { p_id: id });
  // The shelf hands out its own addresses, after asking the database the same question.
  if (row.store === "shelf") return json({ store: "shelf", key: row.key, name: row.name });
  const secret = signingKey(env);
  if (!secret) throw new HttpError(503, "not_ready");
  const claims: Claims = {
    k: row.key,
    n: row.name,
    t: row.type,
    s: row.size,
    d: Boolean(keep) || !SHOWN.test(row.type),
    e: Math.floor(Date.now() / 1000) + (keep ? KEEP : WATCH),
  };
  const t = await sign(claims, secret);
  return json({ store: "r2", url: `/api/next/file?t=${t}` });
}

/** What a page may show. Anything else is kept as a file: nothing somebody uploaded ever runs on our address. */
export const SHOWN = /^(video\/(mp4|quicktime|webm)|image\/(jpeg|png|webp)|application\/pdf)$/;

interface Claims {
  k: string;
  n: string;
  t: string;
  s: number;
  d: boolean;
  e: number;
}

/** The file behind an address, or the piece of it that a player asks for. */
async function serve(request: Request, env: Env, url: URL): Promise<Response> {
  if (request.method !== "GET" && request.method !== "HEAD")
    throw new HttpError(405, "method_not_allowed");
  const secret = signingKey(env);
  if (!secret) throw new HttpError(503, "not_ready");
  const c = await claimed(url.searchParams.get("t") ?? "", secret);
  // A ticket to watch (watch.ts) is sealed with the same key, and is no address to a file: it has a door of its own.
  if (!c || "w" in c) throw new HttpError(403, "link_old");
  return pieceOf(request, env, c.k, c.t, c.s, c.d ? c.n : undefined);
}
/** A file on R2, or the piece of it that a player asks for. With a name, it is kept under that name. */
export async function pieceOf(
  request: Request,
  env: Env,
  key: string,
  type: string,
  size: number,
  keep?: string,
): Promise<Response> {
  const headers = new Headers({
    "content-type": SHOWN.test(type) ? type : "application/octet-stream",
    "content-disposition": keep ? attachmentHeader(keep) : "inline",
    "accept-ranges": "bytes",
    "cache-control": "private, max-age=3600",
    "x-content-type-options": "nosniff",
    "referrer-policy": "no-referrer",
  });
  // A browser's own reader for a PDF doesn't open in a box. Everything else gets one.
  if (type !== "application/pdf")
    headers.set("content-security-policy", "default-src 'none'; sandbox");
  const piece = range(request.headers.get("range"), size);
  if (piece === "none") {
    headers.set("content-range", `bytes */${size}`);
    return new Response(null, { status: 416, headers });
  }
  headers.set("content-length", String(piece ? piece.length : size));
  if (piece)
    headers.set(
      "content-range",
      `bytes ${piece.offset}-${piece.offset + piece.length - 1}/${size}`,
    );
  const status = piece ? 206 : 200;
  if (request.method === "HEAD") return new Response(null, { status, headers });
  const object = await r2(env).get(key, piece ? { range: piece } : undefined);
  if (!object) throw new HttpError(404, "not_found");
  return new Response(object.body, { status, headers });
}

/** "bytes=0-", "bytes=100-199", "bytes=-500". Several pieces at once, or anything odd: the whole file. */
export function range(
  asked: string | null,
  size: number,
): { offset: number; length: number } | null | "none" {
  const m = /^bytes=(\d*)-(\d*)$/.exec(asked?.trim() ?? "");
  if (!m || (!m[1] && !m[2])) return null;
  if (!m[1]) {
    const length = Math.min(Number(m[2]), size);
    return length ? { offset: size - length, length } : "none";
  }
  const offset = Number(m[1]);
  const end = m[2] ? Math.min(Number(m[2]), size - 1) : size - 1;
  if (offset >= size) return "none";
  return end < offset ? null : { offset, length: end - offset + 1 };
}

/** R2 counts once the bucket is there and its addresses can be signed. Before, everything goes on the shelf. */
const bucketOf = (env: Env) => (signingKey(env) ? env.FINALS : undefined);
function r2(env: Env): R2Bucket {
  if (!env.FINALS) throw new HttpError(503, "not_ready");
  return env.FINALS;
}

/** Signs the addresses. Its own secret if there is one, else one drawn from the key this worker already holds. */
export const signingKey = (env: Env) =>
  env.LINK_SECRET || (env.SUPABASE_SERVICE_KEY && `files of ${env.SUPABASE_SERVICE_KEY}`);

const text = new TextEncoder();
const hmac = (secret: string) =>
  crypto.subtle.importKey(
    "raw",
    text.encode(`next/file ${secret}`),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign", "verify"],
  );
const pack = (bytes: Uint8Array) =>
  btoa(Array.from(bytes, (b) => String.fromCharCode(b)).join(""))
    .replace(/\+/g, "-")
    .replace(/\//g, "_")
    .replace(/=+$/, "");
const unpack = (s: string) =>
  Uint8Array.from(atob(s.replace(/-/g, "+").replace(/_/g, "/")), (c) => c.charCodeAt(0));

export const sign = (claims: Claims, secret: string) => seal(claims, secret);
/** Anything small, sealed: it comes back as it was, or not at all. */
export async function seal(claims: { e: number }, secret: string): Promise<string> {
  const body = pack(text.encode(JSON.stringify(claims)));
  const mark = await crypto.subtle.sign("HMAC", await hmac(secret), text.encode(body));
  return `${body}.${pack(new Uint8Array(mark))}`;
}
const claimed = (token: string, secret: string) => unseal<Claims>(token, secret);
export async function unseal<T extends { e: number }>(
  token: string,
  secret: string,
): Promise<T | null> {
  const [body = "", seal = ""] = token.split(".");
  try {
    if (!(await crypto.subtle.verify("HMAC", await hmac(secret), unpack(seal), text.encode(body))))
      return null;
    const c = JSON.parse(new TextDecoder().decode(unpack(body))) as T;
    return c.e > Date.now() / 1000 ? c : null;
  } catch {
    return null;
  }
}

/** One of the database's doors, with the login of whoever asks. Its no goes back as it is. */
export async function door<T>(
  request: Request,
  env: Env,
  ask: Ask,
  name: string,
  args: object,
): Promise<T> {
  const authorization = request.headers.get("authorization");
  if (!authorization?.startsWith("Bearer ")) throw new HttpError(401, "sign_in");
  const res = await ask(`${env.SUPABASE_URL}/rest/v1/rpc/${name}`, {
    method: "POST",
    headers: { apikey: env.SUPABASE_ANON_KEY, authorization, "content-type": "application/json" },
    body: JSON.stringify(args),
  });
  const answer = (await res.json().catch(() => null)) as Record<string, unknown> | null;
  if (res.ok) return answer as T;
  if (res.status === 401) throw new HttpError(401, "sign_in");
  if (answer?.code === "P0001") throw new HttpError(400, String(answer.message));
  if (answer?.code === "PGRST202") throw new HttpError(503, "not_ready");
  console.error("files", name, res.status, answer?.code);
  throw new HttpError(502, "no_answer");
}

export const json = (body: unknown) =>
  new Response(JSON.stringify(body), {
    headers: {
      "content-type": "application/json",
      "cache-control": "no-store",
      "x-content-type-options": "nosniff",
    },
  });
