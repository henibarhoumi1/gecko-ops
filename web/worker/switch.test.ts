// @vitest-environment node
import worker from "./index";
import type { Env } from "./types";

const seen: string[] = [];
const env = (NEW_APP?: string) =>
  ({
    SUPABASE_URL: "https://db.test",
    NEW_APP,
    ASSETS: {
      fetch: async (r: Request) => (seen.push(new URL(r.url).pathname), new Response("page")),
    },
  }) as unknown as Env;
const get = (address: string, on?: string, method = "GET") =>
  worker.fetch(new Request(`https://${address}`, { method }), env(on));
beforeEach(() => void (seen.length = 0));

describe("the switch", () => {
  it.each(["/", "/today", "/sign-in"])("on: the team's %s opens the new app", async (path) => {
    const res = await get(`app.studio.test${path}`, "on");
    expect([res.status, res.headers.get("location")]).toEqual([302, "/next/"]);
    expect(res.headers.get("cache-control")).toBe("no-store");
    expect(seen).toEqual([]);
  });
  it.each([undefined, "", "off", "no"])("%s: everything is where it was", async (off) => {
    for (const path of ["/", "/today", "/sign-in"]) await get(`app.studio.test${path}`, off);
    expect(seen).toEqual(["/", "/today", "/sign-in"]);
  });
  it.each(["/", "/today", "/sign-in", "/review", "/invite/abc"])(
    "on: the clients' %s stays the old portal",
    async (path) => {
      expect((await get(`client.studio.test${path}`, "on")).status).toBe(200);
      expect(seen).toEqual([path]);
    },
  );
  it.each(["/old", "/clients/a/review", "/invite/a", "/day/a", "/p/a", "/doc/a", "/reset"])(
    "on: the old app's %s still opens",
    async (path) => {
      expect((await get(`app.studio.test${path}`, "on")).status).toBe(200);
      expect(seen).toEqual([path]);
    },
  );
  it("on: the new app's own addresses don't turn in a circle", async () => {
    for (const path of ["/next/", "/for/maison-x7k2m9", "/call/abc"])
      expect((await get(`app.studio.test${path}`, "on")).status).toBe(200);
  });
  it("on: what came with an email goes along", async () => {
    const res = await get("app.studio.test/?code=abc", " ON ");
    expect(res.headers.get("location")).toBe("/next/?code=abc");
  });
});
