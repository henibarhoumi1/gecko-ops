// The way a visit goes, whole: the browser's own code, the worker, and the database, with nothing in between but the network.
import { supabaseWire } from "../data/supabaseWire";
import worker from "../../../worker/index";
import type { Env } from "../../../worker/types";
import type { VisitNow } from "../delivery/visit";
import { PEOPLE, stage, type Stage } from "./kit";

const DB = "http://localhost:54321";
const CODE = "maison-test-abcdefgh23";
const env = { SUPABASE_URL: DB, SUPABASE_ANON_KEY: "sb_publishable_x" } as unknown as Env;
const now: VisitNow = {
  ...{ stay: 2, nth: 1, items: {} },
  device: { kind: "phone", system: "iOS", browser: "Safari", model: "", w: 390, h: 844 },
};
const id = () => crypto.randomUUID();

/** One browser: its cookies, and who is signed in on this address. */
function browser(s: Stage, host: string, cookies: Map<string, string>, as?: string) {
  localStorage.clear();
  if (as)
    localStorage.setItem(
      "gecko-next",
      JSON.stringify({
        ...{ access_token: `x.${as}.x`, refresh_token: "r", token_type: "bearer" },
        ...{ expires_in: 3600, expires_at: Math.floor(Date.now() / 1000) + 3600, user: { id: as } },
      }),
    );
  const database = async (url: string, init: RequestInit) => {
    const user = /^Bearer x\.(.+)\.x$/.exec(new Headers(init.headers).get("authorization") ?? "");
    const door = url.split("/").pop()!;
    if (!url.includes("/rest/")) return new Response("{}");
    try {
      const args = JSON.parse(init.body as string) as Record<string, unknown>;
      return Response.json(await s.server.call(user?.[1] ?? null, door, args));
    } catch (e) {
      return Response.json({ code: "P0001", message: (e as Error).message }, { status: 400 });
    }
  };
  const net = vi.fn(async (to: string | URL | Request, init: RequestInit = {}) => {
    const url = String(to instanceof Request ? to.url : to);
    if (url.startsWith(DB)) return database(url, init);
    const headers = new Headers(init.headers);
    headers.set("user-agent", "Mozilla/5.0 (iPhone) Version/18.5 Mobile Safari/604.1");
    // jsdom's own Headers keep a cookie out, as a page should. The browser adds it by itself.
    const request = new Request(`https://${host}${url}`, { method: init.method, body: init.body });
    headers.set("cookie", [...cookies].map((c) => c.join("=")).join("; "));
    Object.defineProperty(request, "headers", { value: headers });
    const res = await worker.fetch(request, env);
    const [, name, value] = /^([a-z_]+)=([^;]*)/.exec(res.headers.get("set-cookie") ?? "") ?? [];
    if (name) cookies.set(name, value!);
    return res;
  });
  vi.stubGlobal("fetch", net);
  return { wire: supabaseWire({ url: DB, anonKey: "sb_publishable_x" }), net };
}
afterEach(() => {
  vi.unstubAllGlobals();
  Reflect.deleteProperty(navigator, "sendBeacon");
});
const made = async () => {
  const s = await stage("empty");
  const p_data = { name: "Maison Test", code: CODE };
  await s.server.call(PEOPLE.founder, "next_delivery_save", { p_id: id(), p_data });
  return { s, visits: () => s.count("from g.delivery_visits") };
};

it("a client's visit is written down, and its last word goes even while the page closes", async () => {
  const { s, visits } = await made();
  const { wire, net } = browser(s, "client.gecko-creative.com", new Map());
  const beacon = vi.fn((url: string, body: string) => {
    void net(url, { method: "POST", body });
    return true;
  });
  Object.defineProperty(navigator, "sendBeacon", { value: beacon, configurable: true });
  const v = id();
  // Closed before it is known who is there: nothing is sent.
  expect(await wire.visit(CODE, v, now, true)).toBe(true);
  expect(net).not.toHaveBeenCalled();
  expect(await wire.visit(CODE, v, now, false)).toBe(true);
  expect(await wire.visit(CODE, v, { ...now, stay: 5 }, true)).toBe(true);
  expect(beacon).toHaveBeenCalledOnce();
  await vi.waitFor(async () =>
    expect(await s.count("from g.delivery_visits where stay = 5")).toBe(1),
  );
  expect(await visits()).toBe(1);
  // A browser without that way out takes the other one.
  Reflect.deleteProperty(navigator, "sendBeacon");
  expect(await wire.visit(CODE, v, { ...now, stay: 6 }, true)).toBe(true);
  expect(net.mock.calls.at(-2)![1]).toMatchObject({ keepalive: true }); // the last one is the worker, asking the database
});

it("the founder's own: by his login on one address, by the mark of his browser on the other", async () => {
  const { s, visits } = await made();
  const cookies = new Map<string, string>();
  const app = browser(s, "app.gecko-creative.com", cookies, PEOPLE.founder);
  expect(await app.wire.visit(CODE, id(), now, false)).toBe(false); // before any mark, by his login
  await app.wire.ours(); // what the app does when it opens
  expect(cookies.get("gecko_ours")).toBe("1");
  // The link he copied opens where nobody is signed in.
  const client = browser(s, "client.gecko-creative.com", cookies);
  expect(await client.wire.visit(CODE, id(), now, false)).toBe(false);
  expect(await visits()).toBe(0);
  // Signed out, this browser is like any other.
  const again = browser(s, "app.gecko-creative.com", cookies, PEOPLE.founder);
  await again.wire.leave();
  await vi.waitFor(() => expect(cookies.get("gecko_ours")).toBe(""));
  const later = browser(s, "client.gecko-creative.com", cookies);
  expect(await later.wire.visit(CODE, id(), now, false)).toBe(true);
  expect(await visits()).toBe(1);
});

it("a client who is signed in counts, and a wrong code doesn't", async () => {
  const { s, visits } = await made();
  const c = browser(s, "app.gecko-creative.com", new Map(), PEOPLE.client);
  expect(await c.wire.visit("maison-test-zzzzzzzzzz", id(), now, false)).toBe(false);
  expect(await visits()).toBe(0);
  expect(await c.wire.visit(CODE, id(), now, false)).toBe(true);
  expect(await visits()).toBe(1);
});
