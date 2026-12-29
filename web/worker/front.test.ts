// @vitest-environment node
import worker from "./index";
import type { Env } from "./types";

const env = (files: string[] = []) =>
  ({
    SUPABASE_URL: "https://abcdefghijklmnopqrst.supabase.co",
    SUPABASE_ANON_KEY: "public",
    ASSETS: {
      fetch: async (r: Request) => {
        const path = new URL(r.url).pathname;
        return files.includes(path)
          ? new Response(`file ${path}`)
          : new Response("", { status: 404 });
      },
    },
  }) as unknown as Env;
const go = (path: string, files?: string[], host = "app") =>
  worker.fetch(new Request(`https://${host}.gecko-creative.com${path}`), env(files));

it.each(["/", "/today", "/sign-in", "/old", "/clients/a/review", "/reset"])(
  "%s leads to the app, for the team and for clients",
  async (path) => {
    for (const host of ["app", "client"]) {
      const res = await go(path, [], host);
      expect([res.status, res.headers.get("location")]).toEqual([302, "/next/"]);
    }
  },
);
it("keeps what stands behind the question mark", async () => {
  expect((await go("/?code=abc")).headers.get("location")).toBe("/next/?code=abc");
});
it.each(["/invite/abc", "/day/abc", "/p/abc", "/doc/abc", "/doc"])(
  "%s says that the link has moved",
  async (path) => {
    const res = await go(path);
    expect(res.status).toBe(410);
    expect(await res.text()).toContain("This link has moved");
  },
);
it("the app's own pages and links answer as before", async () => {
  for (const path of ["/next/", "/next/today", "/for/brookie-x7k2m9", "/call/abcdefgh"])
    expect(await (await go(path, ["/next"])).text()).toBe("file /next");
});
it("a file is a file, and one that is gone is not a page", async () => {
  expect(await (await go("/favicon.svg", ["/favicon.svg"])).text()).toBe("file /favicon.svg");
  expect((await go("/assets/old-abc123.js")).status).toBe(404);
});
it("the old app's video doors are closed", async () => {
  const at = "/api/videos/20000000-0000-4000-8000-000000000001/watch";
  const res = await worker.fetch(
    new Request(`https://app.gecko-creative.com${at}`, { method: "POST" }),
    env(),
  );
  expect(res.status).toBe(404);
});
