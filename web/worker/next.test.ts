// @vitest-environment node
import worker from "./index";
import { keyHeaders } from "./lib";
import { nextPage, openLink } from "./next";
import type { Env } from "./types";

const PERSON = "20000000-0000-4000-8000-000000000001";
const USER = "20000000-0000-4000-8000-000000000002";
const secret = "s".repeat(43);
const device = "d".repeat(40);
const env = {
  SUPABASE_URL: "https://db.test",
  SUPABASE_SERVICE_KEY: "admin",
} as unknown as Env;

type Answer = [status: number, body: unknown];
function server(answers: Record<string, Answer | Answer[]>) {
  const asked: { path: string; args: Record<string, unknown>; headers: Headers }[] = [];
  const ask = (async (url: string, init: RequestInit) => {
    const path = new URL(url).pathname.split("/").pop()!;
    asked.push({
      path,
      args: JSON.parse(init.body as string) as Record<string, unknown>,
      headers: new Headers(init.headers),
    });
    const a = answers[path]!;
    const [status, body] = Array.isArray(a[0])
      ? ((a as Answer[]).shift() as Answer)
      : (a as Answer);
    return new Response(JSON.stringify(body), { status });
  }) as typeof fetch;
  return { ask, asked };
}
const post = (body: unknown, method = "POST") =>
  new Request("https://app.test/api/next/open", {
    method,
    ...(method === "POST" && { body: JSON.stringify(body) }),
  });
const no = (status: number, message: string) => expect.objectContaining({ status, message });

const fine = {
  next_open_link: [200, { person: PERSON, name: "Yasmine", user: null }] as Answer,
  users: [200, { id: USER }] as Answer,
  generate_link: [200, { id: USER, hashed_token: "key" }] as Answer,
  next_opened: [200, null] as Answer,
};

describe("a client's link", () => {
  it("becomes a key that works once, and the first time a login", async () => {
    const { ask, asked } = server({ ...fine });
    const res = await openLink(post({ secret, device }), env, ask);
    expect(await res.json()).toEqual({ token: "key" });
    expect(res.headers.get("cache-control")).toBe("no-store");
    expect(asked.map((a) => a.path)).toEqual([
      "next_open_link",
      "users",
      "generate_link",
      "next_opened",
    ]);
    expect(asked[3]!.args).toEqual({ ...asked[0]!.args, p_user: USER });
    expect(asked[1]!.args.email).toBe(`p-${PERSON}@link.gecko-creative.com`);
    // The secret itself goes nowhere.
    expect(JSON.stringify(asked)).not.toContain(secret);
    expect(asked[0]!.args.p_hash).toMatch(/^[0-9a-f]{64}$/);
  });
  it("uses the login a person already has", async () => {
    const { ask, asked } = server({
      ...fine,
      next_open_link: [200, { person: PERSON, user: USER }],
    });
    await openLink(post({ secret, device }), env, ask);
    expect(asked.map((a) => a.path)).not.toContain("users");
  });
  it("goes on when the first try already made the login", async () => {
    const { ask } = server({ ...fine, users: [422, { error_code: "email_exists" }] });
    expect((await openLink(post({ secret, device }), env, ask)).status).toBe(200);
  });
  it.each(["link_unknown", "link_used", "link_old", "link_replaced"])(
    "passes %s on and makes nothing",
    async (why) => {
      const { ask, asked } = server({
        ...fine,
        next_open_link: [400, { code: "P0001", message: why }],
      });
      await expect(openLink(post({ secret, device }), env, ask)).rejects.toEqual(no(400, why));
      expect(asked).toHaveLength(1);
    },
  );
  it("spends nothing while the admin key is missing", async () => {
    const { ask, asked } = server({ ...fine });
    const bare = { ...env, SUPABASE_SERVICE_KEY: undefined };
    await expect(openLink(post({ secret, device }), bare, ask)).rejects.toEqual(
      no(503, "not_ready"),
    );
    expect(asked).toHaveLength(0);
  });
  it("says it isn't ready when the database doesn't have the doors yet", async () => {
    const { ask } = server({ ...fine, next_open_link: [404, { code: "PGRST202" }] });
    await expect(openLink(post({ secret, device }), env, ask)).rejects.toEqual(
      no(503, "not_ready"),
    );
  });
  it.each([["users"], ["generate_link"]])("no answer from %s can be asked again", async (path) => {
    const { ask } = server({ ...fine, [path]: [500, null] });
    await expect(openLink(post({ secret, device }), env, ask)).rejects.toEqual(
      no(502, "no_answer"),
    );
  });
  it("never gives a key the database didn't agree to", async () => {
    const { ask } = server({ ...fine, next_opened: [400, { code: "P0001", message: "bad_call" }] });
    await expect(openLink(post({ secret, device }), env, ask)).rejects.toEqual(no(400, "bad_call"));
  });
  it.each([
    [{ secret: "short", device }, 400],
    [{ secret, device: "x" }, 400],
    ["nothing", 400],
  ])("refuses what isn't a link", async (body, status) => {
    const { ask, asked } = server({ ...fine });
    await expect(openLink(post(body), env, ask)).rejects.toMatchObject({ status });
    expect(asked).toHaveLength(0);
  });
  it("answers only a press, never a preview of the link", async () => {
    const { ask } = server({ ...fine });
    await expect(openLink(post(null, "GET"), env, ask)).rejects.toMatchObject({ status: 405 });
  });
});

describe("the database's keys", () => {
  it("an older one goes in both headers, a newer one only in its own", () => {
    expect(keyHeaders("eyJ.a.b")).toEqual({ apikey: "eyJ.a.b", authorization: "Bearer eyJ.a.b" });
    expect(keyHeaders("sb_secret_x")).toEqual({ apikey: "sb_secret_x" });
  });
});

describe("addresses", () => {
  const seen: string[] = [];
  const assets = {
    ...env,
    ASSETS: {
      fetch: async (r: Request) => (seen.push(new URL(r.url).pathname), new Response("page")),
    },
  } as unknown as Env;
  const get = (path: string, method = "GET") =>
    worker.fetch(new Request(`https://app.test${path}`, { method }), assets);
  beforeEach(() => void (seen.length = 0));

  it.each(["/next", "/next/", "/next/open?l=fr", "/next/months/abc", "/for/brookie-x7k2m9"])(
    "%s is the new app",
    async (path) => {
      expect((await get(path)).status).toBe(200);
      expect(seen).toEqual(["/next"]);
    },
  );
  it.each(["/", "/nextdoor", "/client/next/", "/for", "/for/a/b", "/assets/a.js"])(
    "%s is not",
    async (path) => {
      await get(path);
      // A file is looked for. Anything else leads to the front door (front.test.ts).
      expect(seen).toEqual(path.endsWith(".js") ? [path] : []);
    },
  );
  it("the page only answers to being read", async () => {
    expect((await get("/next/", "POST")).status).toBe(405);
  });
  it("the link door is behind /api/", async () => {
    expect((await get("/api/next/open")).status).toBe(405);
    expect((await get("/api/next/other")).status).toBe(404);
  });
});

describe("the card under a proposal's link", () => {
  const assets = {
    ...env,
    ASSETS: { fetch: async () => new Response("<head><title>Gecko</title></head>") },
  } as unknown as Env;
  const offer = { name: 'Maison "Test"', title: "Our proposal", file: "shelf" };
  const card = async (agent: string, answer: () => Promise<Response>) => {
    const ask = vi.fn(answer);
    const request = new Request("https://client.test/for/maison-test-abc234", {
      headers: { "user-agent": agent },
    });
    const html = await (await nextPage(request, assets, ask as unknown as typeof fetch)).text();
    return { html, asked: ask.mock.calls.length };
  };
  it("says whose it is, to WhatsApp", async () => {
    const { html } = await card("WhatsApp/2.24", async () => Response.json(offer));
    expect(html).toContain('og:title" content="Maison &#34;Test&#34; x Gecko"');
    expect(html).toContain("/offers/shelf/1");
  });
  it("a person gets the page at once", async () => {
    const { html, asked } = await card("Mozilla/5.0", async () => Response.json(offer));
    expect([html.includes("og:"), asked]).toEqual([false, 0]);
  });
  it("a wrong code, or no answer, is still the page", async () => {
    const wrong = await card("WhatsApp/2", async () => Response.json({}, { status: 400 }));
    const none = await card("WhatsApp/2", () => Promise.reject(new Error("no")));
    for (const { html } of [wrong, none]) expect(html).toBe("<head><title>Gecko</title></head>");
  });
});
