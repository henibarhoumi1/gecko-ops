// A client's page tells how a visit goes (web/src/next/delivery/visit.ts). Here it is decided who doesn't count, before the
// database is asked at all.
//
//   POST /api/next/visit        {code, id, visit}: true if it counts
//   POST /api/next/visit/ours   {on}: this browser is Gecko's, or isn't any more
//
// Gecko is signed in on app., and the link that is sent opens on client., where nobody is signed in. So a browser that opened
// the app as Gecko carries a mark that both addresses can read. It says "ours" and nothing else.
//
// The address a request comes from is never read here, never sent on, and never kept.
import { json } from "./files";
import { HttpError, keyHeaders } from "./lib";
import type { Env } from "./types";

type Ask = typeof fetch;
const HOME = "/api/next/visit";
const MARK = "gecko_ours";

export const isVisit = (path: string) => path === HOME || path === `${HOME}/ours`;

// What reads a link to draw a card, or to look through it, and isn't a person. They seldom run a page at all. An app that opens
// a link in a window of its own says its name too ("Telegram-Android", "LinkedInApp"), and that is a person: it stays out of here.
// (CUBOT makes phones.)
const MACHINE =
  /^whatsapp\/|facebookexternalhit|facebot|(?<!cu)bot\b|bot\/|crawler|spider|slurp|preview|slack-imgproxy|embedly|iframely|headless|lighthouse|google-inspectiontool|googleother|meta-external|^(curl|wget|python|node|axios|okhttp|go-http)/i;
export const isMachine = (agent: string) => !agent || MACHINE.test(agent);

export async function visit(request: Request, env: Env, ask: Ask = fetch): Promise<Response> {
  if (request.method !== "POST") throw new HttpError(405, "method_not_allowed");
  const { pathname, hostname } = new URL(request.url);
  const said = await request.text();
  if (said.length > 60_000) throw new HttpError(413, "too_big");
  const body = read(said);

  if (pathname !== HOME) {
    const on = body.on === true;
    const res = json({ ok: true });
    const wide = /(?:^|\.)(gecko-creative\.com)$/.exec(hostname)?.[1];
    res.headers.set(
      "set-cookie",
      `${MARK}=${on ? 1 : ""}; Path=${HOME}; Max-Age=${on ? 400 * 86400 : 0}; HttpOnly; Secure; SameSite=Lax${wide ? `; Domain=${wide}` : ""}`,
    );
    return res;
  }

  if (isMachine(request.headers.get("user-agent") ?? "") || ours(request))
    return json({ counted: false });
  const { code, id, visit: now } = body;
  if (typeof code !== "string" || !/^[a-z0-9-]{8,80}$/.test(code) || typeof id !== "string")
    throw new HttpError(400, "bad_call");
  // With their login if they have one: the database knows who is Gecko.
  const login = request.headers.get("authorization");
  const res = await ask(`${env.SUPABASE_URL}/rest/v1/rpc/delivery_seen`, {
    method: "POST",
    headers: {
      ...keyHeaders(env.SUPABASE_ANON_KEY),
      ...(login?.startsWith("Bearer ") && { authorization: login }),
      "content-type": "application/json",
    },
    body: JSON.stringify({ p_code: code, p_visit: id, p_data: now }),
  });
  const answer = (await res.json().catch(() => null)) as unknown;
  if (res.ok) return json({ counted: answer === true });
  const no = answer as { code?: string } | null;
  if (res.status === 401) throw new HttpError(401, "sign_in");
  if (no?.code === "PGRST202") throw new HttpError(503, "not_ready");
  if (res.status < 500) throw new HttpError(400, "bad_call");
  throw new HttpError(502, "no_answer");
}

const ours = (request: Request) =>
  new RegExp(`(?:^|;\\s*)${MARK}=1(?:;|$)`).test(request.headers.get("cookie") ?? "");

function read(text: string): Record<string, unknown> {
  try {
    const x = JSON.parse(text) as unknown;
    if (x && typeof x === "object") return x as Record<string, unknown>;
  } catch {
    // not ours
  }
  throw new HttpError(400, "bad_call");
}
