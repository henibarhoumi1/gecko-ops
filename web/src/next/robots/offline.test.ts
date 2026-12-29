// The file that opens the app without signal, run the way a browser runs it, with a network we can cut.
import source from "../offline/sw.js?raw";
import { scopeOf } from "../offline/keep";

type Shelf = Map<string, Response>;
const HOST = "https://gecko.test";
const path = (x: string | Request) => new URL(typeof x === "string" ? x : x.url, HOST).pathname;

function browser(
  files: string[],
  version = "one",
  shelves = new Map<string, Shelf>(),
  scope = "/next/",
) {
  const net = { on: true, slow: false, missing: "", html: "", asked: [] as string[] };
  const listens: Record<string, (e: unknown) => void> = {};
  const fetch = async (x: string | Request) => {
    net.asked.push(path(x));
    if (!net.on) throw new TypeError("no network");
    if (net.slow) return new Promise<Response>(() => {});
    if (path(x) === net.missing) return new Response("", { status: 404 });
    const page = path(x) === net.html || path(x) === "/next/";
    return new Response(`net ${path(x)}`, {
      headers: { "content-type": page ? "text/html; charset=utf-8" : "text/javascript" },
    });
  };
  const caches = {
    keys: async () => [...shelves.keys()],
    delete: async (k: string) => shelves.delete(k),
    open: async (k: string) => {
      if (!shelves.has(k)) shelves.set(k, new Map());
      const shelf = shelves.get(k)!;
      const put = async (x: string | Request, r: Response) => void shelf.set(path(x), r);
      return {
        put,
        match: async (x: string | Request) => shelf.get(path(x))?.clone(),
      };
    },
  };
  const self = {
    registration: { scope: HOST + scope },
    location: new URL(HOST),
    addEventListener: (what: string, go: (e: unknown) => void) => (listens[what] = go),
  };
  const code = source
    .replace("__FILES__", JSON.stringify(files))
    .replace("__VERSION__", JSON.stringify(version));
  new Function("self", "caches", "fetch", code)(self, caches, fetch);
  const wait = (what: string) => {
    let work: Promise<unknown> = Promise.resolve();
    listens[what]!({ waitUntil: (p: Promise<unknown>) => (work = p) });
    return work;
  };
  return {
    net,
    shelves,
    install: () => wait("install"),
    activate: () => wait("activate"),
    /** What the page gets, or nothing when the file leaves the request alone. */
    get: (at: string, more: { mode?: string; method?: string; range?: boolean } = {}) => {
      let answer: Promise<Response> | undefined;
      const headers = { has: (x: string) => x === "range" && !!more.range };
      const request = {
        ...{ url: new URL(at, HOST).href, method: more.method ?? "GET", headers },
        mode: more.mode ?? "cors",
      };
      listens.fetch!({ request, respondWith: (p: Promise<Response>) => (answer = p) });
      return answer?.then((r) => r.text());
    },
  };
}
const go = { mode: "navigate" };

it("without signal, every page of the app opens, and so do its files", async () => {
  const b = browser(["/assets/a.js", "/fonts/f.woff2"]);
  await b.install();
  await b.activate();
  b.net.on = false;
  expect(await b.get("/next/shoots/1?see=set", go)).toBe("net /next/");
  expect(await b.get("/assets/a.js")).toBe("net /assets/a.js");
  await expect(b.get("/assets/never.js")).rejects.toThrow();
});

it("with signal, the page is always the new one", async () => {
  const b = browser([]);
  await b.install();
  expect(await b.get("/next/months", go)).toBe("net /next/months");
});

it("one bar of signal is no signal: it stops waiting and opens what it has", async () => {
  vi.useFakeTimers();
  try {
    const b = browser([]);
    await b.install();
    b.net.slow = true;
    const page = b.get("/next/", go);
    await vi.advanceTimersByTimeAsync(4100);
    expect(await page).toBe("net /next/");
  } finally {
    vi.useRealTimers();
  }
});

it("leaves the server, other sites, videos in pieces and everything sent alone", async () => {
  const b = browser([]);
  await b.install();
  for (const [at, more] of [
    ["/api/next/open", {}],
    ["https://x.supabase.test/rest/v1/rpc/next_home", {}],
    ["/assets/a.js", { method: "POST" }],
    ["/assets/film.mp4", { range: true }],
  ] as const)
    expect(b.get(at, more), at).toBeUndefined();
});

it("half a download is no download, and a new version clears only its own shelf", async () => {
  const half = browser(["/assets/a.js"]);
  half.net.missing = "/assets/a.js";
  await expect(half.install()).rejects.toThrow();

  const old = browser([], "one");
  await old.install();
  const crew = browser([], "one", old.shelves, "/call/");
  await crew.install();
  old.shelves.set("somebody else's", new Map());
  const now = browser([], "two", old.shelves);
  await now.install();
  await now.activate();
  expect([...old.shelves.keys()].sort()).toEqual(
    ["gecko-next:/call/:one", "gecko-next:/next/:two", "somebody else's"].sort(),
  );
});

it("a page sent in place of a file is never kept as the file", async () => {
  // While a new version goes out, a missing file is answered with the app's page.
  const b = browser([]);
  await b.install();
  b.net.html = "/assets/late.js";
  await b.get("/assets/late.js");
  b.net.html = "";
  await b.get("/assets/late.js");
  b.net.asked.length = 0;
  expect(await b.get("/assets/late.js")).toBe("net /assets/late.js");
  expect(b.net.asked).toEqual([]);

  const early = browser(["/assets/a.js"]);
  early.net.html = "/assets/a.js";
  await expect(early.install()).rejects.toThrow("no /assets/a.js");
});

it("only the new app and the crew's link have it", () => {
  expect(
    ["/next", "/next/post", "/call/abc", "/", "/clients", "/nextdoor", "/for/x"].map(scopeOf),
  ).toEqual(["/next/", "/next/", "/call/", null, null, null, null]);
});
