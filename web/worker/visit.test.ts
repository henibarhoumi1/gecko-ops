// @vitest-environment node
import worker from "./index";
import type { Env } from "./types";
import { isMachine, visit } from "./visit";

const env = { SUPABASE_URL: "https://db.test", SUPABASE_ANON_KEY: "anon" } as unknown as Env;
const ID = "20000000-0000-4000-8000-000000000001";
const PHONE =
  "Mozilla/5.0 (iPhone; CPU iPhone OS 18_5 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.5 Mobile/15E148 Safari/604.1";
const now = { stay: 4, nth: 1, items: {} };
const tell = (headers: Record<string, string> = {}, body: unknown = null, path = "") =>
  new Request(`https://client.gecko-creative.com/api/next/visit${path}`, {
    method: "POST",
    headers: { "user-agent": PHONE, ...headers },
    body: JSON.stringify(body ?? { code: "maison-test-abcdefgh23", id: ID, visit: now }),
  });
function database(status = 200, answer: unknown = true) {
  const asked: { url: string; headers: Headers; body: string }[] = [];
  const ask = (async (url: string, init: RequestInit) => {
    asked.push({ url, headers: new Headers(init.headers), body: init.body as string });
    return new Response(JSON.stringify(answer), { status });
  }) as typeof fetch;
  return { ask, asked };
}

it("a client's visit reaches the database, and nothing of where it came from does", async () => {
  const { ask, asked } = database();
  const place = { "cf-connecting-ip": "203.0.113.9", "x-forwarded-for": "203.0.113.9" };
  const res = await visit(tell({ ...place, "cf-ipcountry": "TN" }), env, ask);
  expect(await res.json()).toEqual({ counted: true });
  expect(asked[0]!.url).toBe("https://db.test/rest/v1/rpc/delivery_seen");
  expect(asked[0]!.headers.get("authorization")).toBe("Bearer anon");
  expect(JSON.parse(asked[0]!.body)).toEqual({
    ...{ p_code: "maison-test-abcdefgh23", p_visit: ID, p_data: now },
  });
  expect(JSON.stringify([...asked[0]!.headers]) + asked[0]!.body).not.toMatch(/203|TN|iPhone/);
});

it("somebody signed in is shown to the database with their own login, and its no is passed on", async () => {
  const { ask, asked } = database(200, false);
  const res = await visit(tell({ authorization: "Bearer founder" }), env, ask);
  expect(asked[0]!.headers.get("authorization")).toBe("Bearer founder");
  expect(await res.json()).toEqual({ counted: false });
});

it("a browser of ours is marked for both addresses, and left out until it signs out", async () => {
  const { ask, asked } = database();
  const on = await visit(tell({}, { on: true }, "/ours"), env, ask);
  const cookie = on.headers.get("set-cookie")!;
  expect(cookie).toContain("gecko_ours=1;");
  expect(cookie).toContain("Domain=gecko-creative.com");
  expect(cookie).toMatch(/HttpOnly; Secure; SameSite=Lax/);
  const mine = await visit(tell({ cookie: "a=b; gecko_ours=1" }), env, ask);
  expect(await mine.json()).toEqual({ counted: false });
  expect(asked).toHaveLength(0);
  const off = await visit(tell({}, { on: false }, "/ours"), env, ask);
  expect(off.headers.get("set-cookie")).toMatch(/gecko_ours=;.*Max-Age=0/);
  await visit(tell({ cookie: "not_gecko_ours=1; gecko_ours=" }), env, ask);
  expect(asked).toHaveLength(1);
  // On a preview's address the mark is for that address alone.
  const preview = new Request("https://x-gecko-app.example.workers.dev/api/next/visit/ours", {
    ...{ method: "POST", body: '{"on":true}' },
  });
  expect((await visit(preview, env, ask)).headers.get("set-cookie")).not.toContain("Domain");
});

it("what draws a card under a link isn't a person. An app that opens it in a window of its own is one", async () => {
  for (const agent of [
    "",
    "WhatsApp/2.24.20.89 A",
    "WhatsApp/2.2587.9 W",
    "facebookexternalhit/1.1 (+http://www.facebook.com/externalhit_uatext.php)",
    "TelegramBot (like TwitterBot)",
    "Slackbot-LinkExpanding 1.0 (+https://api.slack.com/robots)",
    "Mozilla/5.0 (compatible; Googlebot/2.1; +http://www.google.com/bot.html)",
    "Mozilla/5.0 (compatible; Discordbot/2.0; +https://discordapp.com)",
    "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 HeadlessChrome/126.0.0.0 Safari/537.36",
    "curl/8.5.0",
  ])
    expect(isMachine(agent), agent).toBe(true);
  for (const agent of [
    PHONE,
    "Mozilla/5.0 (Linux; Android 10; K) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36 Telegram-Android/11.3.3 (Samsung SM-S911B; Android 14; SDK 34; HIGH)",
    "Mozilla/5.0 (Linux; Android 9; CUBOT_X19) AppleWebKit/537.36 Chrome/131.0.0.0 Mobile Safari/537.36",
    "Mozilla/5.0 (Linux; Android 11; CUBOT X30 Build/RP1A) AppleWebKit/537.36 Chrome/131.0.0.0 Mobile Safari/537.36",
    `${PHONE} Instagram 350.0.0.1 (iPhone15,2; iOS 18_5)`,
    `${PHONE} [LinkedInApp]/9.30`,
  ])
    expect(isMachine(agent), agent).toBe(false);
  const { ask, asked } = database();
  await visit(tell({ "user-agent": "WhatsApp/2.24.20.89 A" }), env, ask);
  expect(asked).toHaveLength(0);
});

it("anything else gets a plain no", async () => {
  const { ask } = database();
  const no = (status: number, message: string) => expect.objectContaining({ status, message });
  const get = new Request("https://client.gecko-creative.com/api/next/visit");
  await expect(visit(get, env, ask)).rejects.toEqual(no(405, "method_not_allowed"));
  await expect(visit(tell({}, "x"), env, ask)).rejects.toEqual(no(400, "bad_call"));
  await expect(visit(tell({}, { code: "../x", id: ID }), env, ask)).rejects.toEqual(
    no(400, "bad_call"),
  );
  await expect(visit(tell({}, { x: "y".repeat(70_000) }), env, ask)).rejects.toEqual(
    no(413, "too_big"),
  );
  const answers: [number, unknown, number, string][] = [
    [404, { code: "PGRST202" }, 503, "not_ready"],
    [400, { code: "P0001", message: "bad_call" }, 400, "bad_call"],
    [401, { code: "PGRST301" }, 401, "sign_in"],
    [500, null, 502, "no_answer"],
  ];
  for (const [status, answer, gives, says] of answers)
    await expect(visit(tell(), env, database(status, answer).ask)).rejects.toEqual(no(gives, says));
  // It has its own way in the worker.
  const res = await worker.fetch(tell({ "user-agent": "curl/8" }), env);
  expect(await res.json()).toEqual({ counted: false });
});
