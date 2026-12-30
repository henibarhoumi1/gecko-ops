// @vitest-environment node
// What somebody tries first: the address of the video, copied out of the page and pasted somewhere else.
import type { Env } from "./types";
import worker from "./index";

const BIN = Uint8Array.from({ length: 1000 }, (_, i) => i % 251);
const CODE = "maison-test-k7m2x9q4ab";
const FILM = "4a9c3dc5-5abf-463d-86a9-7867aa9365ff/video.mp4";
const STILL = "4a9c3dc5-5abf-463d-86a9-7867aa9365ff/still.jpg";
const BILL = "5a9c3dc5-5abf-463d-86a9-7867aa9365ff/bill.pdf";
const env = {
  SUPABASE_URL: "https://db.test",
  SUPABASE_ANON_KEY: "anon",
  SUPABASE_SERVICE_KEY: "service",
} as unknown as Env;

/** The database and its shelf. The shelf is private: only the worker's own key opens it. */
let asked: string[] = [];
const db = async (input: RequestInfo | URL, init?: RequestInit) => {
  const { pathname } = new URL(String(input));
  const head = new Headers(init?.headers);
  const sent = init?.body ? (JSON.parse(init.body as string) as Record<string, string>) : {};
  asked.push(pathname);
  const no = Response.json({ code: "P0001", message: "not_found" }, { status: 400 });
  if (pathname.endsWith("/lead_offer")) {
    if (sent.p_code === "a-proposal-x7k2m9") return Response.json({ name: "Maison Test" });
    if (sent.p_code !== CODE) return no;
    return Response.json({
      files: [
        { kind: "video", file: FILM, still: STILL },
        { kind: "invoice", file: BILL, still: "" },
      ],
    });
  }
  if (pathname.endsWith("/next_may_watch"))
    return Response.json(head.get("authorization") === "Bearer client");
  if (pathname.endsWith("/next_file_open")) return no;
  if (pathname.startsWith("/storage/v1/object/")) {
    if (pathname.includes("/public/") || head.get("authorization") !== "Bearer service")
      return new Response("{}", { status: 400 });
    const [, a, b] = /^bytes=(\d+)-(\d*)$/.exec(head.get("range") ?? "") ?? [];
    const type = pathname.endsWith("pdf")
      ? "application/pdf"
      : pathname.endsWith("jpg")
        ? "image/jpeg"
        : "video/mp4";
    if (!a)
      return new Response(BIN, { headers: { "content-type": type, "content-length": "1000" } });
    const end = b ? Number(b) : 999;
    return new Response(BIN.slice(Number(a), end + 1), {
      status: 206,
      headers: { "content-type": type, "content-range": `bytes ${a}-${end}/1000` },
    });
  }
  throw new Error(pathname);
};
beforeEach(() => {
  asked = [];
  vi.stubGlobal("fetch", vi.fn(db));
});
afterEach(() => {
  vi.unstubAllGlobals();
  vi.useRealTimers();
});

const ask = (path: string, headers: Record<string, string> = {}, body?: object) =>
  worker.fetch(
    new Request(`https://client.test${path}`, {
      method: body ? "POST" : "GET",
      headers,
      body: body && JSON.stringify(body),
    }),
    env,
  );
async function opens(headers: Record<string, string> = {}, body: object = { code: CODE }) {
  const res = await ask("/api/next/watch", headers, body);
  const cookie = res.headers.get("set-cookie") ?? "";
  const said = (await res.json()) as { at: Record<string, string>; url: string; error: string };
  return { ...said, res, cookie, key: cookie.split(";")[0]! };
}
const player = { "sec-fetch-dest": "video", "sec-fetch-mode": "no-cors" };
const tab = { "sec-fetch-dest": "document", "sec-fetch-mode": "navigate" };

describe("a delivery's video", () => {
  it("plays in the browser that opened the page, piece by piece", async () => {
    const p = await opens();
    expect(p.cookie).toMatch(/HttpOnly; Secure; SameSite=Lax/);
    const res = await ask(p.at[FILM]!, { ...player, cookie: p.key, range: "bytes=100-199" });
    expect(res.status).toBe(206);
    expect(res.headers.get("content-range")).toBe("bytes 100-199/1000");
    expect(new Uint8Array(await res.arrayBuffer())).toEqual(BIN.slice(100, 200));
    expect(res.headers.get("cross-origin-resource-policy")).toBe("same-origin");
  });
  it("copied into a private window, another browser or a tool, it opens nothing", async () => {
    const p = await opens();
    const other = await opens();
    asked = [];
    for (const who of [
      tab, // a private window
      {}, // a tool
      player, // a page somewhere else
      { ...player, cookie: other.key }, // another browser that opened the same page
      { ...player, cookie: "gecko_watch=1" },
    ]) {
      const res = await ask(p.at[FILM]!, who);
      expect(res.status).toBe(403);
      expect(await res.json()).toEqual({ error: "not_here" });
    }
    expect(asked).toEqual([]);
  });
  it("in a tab of the same browser it opens nothing either, nor does a download", async () => {
    const p = await opens();
    for (const dest of ["document", "empty", "iframe", "embed", "object"])
      expect((await ask(p.at[FILM]!, { "sec-fetch-dest": dest, cookie: p.key })).status).toBe(403);
    expect((await ask(p.at[STILL]!, { ...tab, cookie: p.key })).status).toBe(403);
  });
  it("an old browser that doesn't say what it is for still plays it, with its key", async () => {
    const p = await opens();
    expect((await ask(p.at[FILM]!, { cookie: p.key })).status).toBe(200);
  });
  it("its address says nothing about where the file is, and can't be changed", async () => {
    const p = await opens();
    expect(p.at[FILM]).not.toContain("supabase");
    const [body, mark] = p.at[FILM]!.split("/").pop()!.split(".") as [string, string];
    const t = JSON.parse(atob(body.replace(/-/g, "+").replace(/_/g, "/"))) as object;
    const more = btoa(JSON.stringify({ ...t, e: 9e9, a: "page" })).replace(/=+$/, "");
    const res = await ask(`/api/next/watch/${more}.${mark}`, { ...player, cookie: p.key });
    expect(res.status).toBe(403);
    // Nor is it a way in at the door for the clean files, which is sealed with the same key.
    expect((await ask(`/api/next/file?t=${body}.${mark}`, { cookie: p.key })).status).toBe(403);
  });
  it("it stops after three hours, and the same browser is given another", async () => {
    const p = await opens();
    vi.useFakeTimers({ now: Date.now() + 3 * 3600_000 + 1000, toFake: ["Date"] });
    expect((await ask(p.at[FILM]!, { ...player, cookie: p.key })).status).toBe(403);
    const again = await opens({ cookie: p.key });
    expect(again.key).toBe(p.key);
    expect((await ask(again.at[FILM]!, { ...player, cookie: p.key })).status).toBe(200);
  });
  it("the invoice may have a tab of its own, in that browser only", async () => {
    const p = await opens();
    const res = await ask(p.at[BILL]!, { ...tab, cookie: p.key });
    expect(res.headers.get("content-type")).toBe("application/pdf");
    expect((await ask(p.at[BILL]!, tab)).status).toBe(403);
  });
  it("a closed delivery, a wrong code and a proposal give nothing", async () => {
    for (const code of ["maison-test-aaaaaaaaaa", "a-proposal-x7k2m9"]) {
      const p = await opens({}, { code });
      expect([p.res.status, p.error]).toEqual([404, "not_found"]);
    }
  });
});

describe("a video of a month", () => {
  const file = "cuts/4a9c3dc5-5abf-463d-86a9-7867aa9365ff/a.mp4";
  it("is given to who may see it, and to nobody else", async () => {
    const yes = await opens({ authorization: "Bearer client" }, { file });
    expect((await ask(yes.url, { ...player, cookie: yes.key })).status).toBe(200);
    expect((await ask(yes.url, tab)).status).toBe(403);
    expect((await opens({ authorization: "Bearer stranger" }, { file })).res.status).toBe(404);
    expect((await opens({}, { file })).res.status).toBe(401);
  });
  it("only from the shelves it knows", async () => {
    for (const odd of ["receipts/a.pdf", "cuts/../receipts/a.pdf", "cuts", "https://x.test/a"])
      expect((await opens({ authorization: "Bearer client" }, { file: odd })).res.status).toBe(400);
  });
});

it("the second watch comes from the worker's own copy, not from the database", async () => {
  const kept = new Map<string, Response>();
  vi.stubGlobal("caches", {
    open: async () => ({
      match: async (r: Request) => kept.get(r.url)?.clone(),
      put: async (r: Request, res: Response) => void kept.set(r.url, res),
    }),
  });
  const p = await opens();
  const jobs: Promise<unknown>[] = [];
  const see = () =>
    worker.fetch(
      new Request(`https://client.test${p.at[FILM]!}`, { headers: { ...player, cookie: p.key } }),
      env,
      { waitUntil: (x) => void jobs.push(x) },
    );
  await (await see()).arrayBuffer();
  await Promise.all(jobs);
  asked = [];
  const res = await see();
  expect(new Uint8Array(await res.arrayBuffer())).toEqual(BIN);
  expect(res.headers.get("cache-control")).toBe("private, max-age=3600");
  expect(asked).toEqual([]);
});

it("only proposals and the old app's pictures lie on an open shelf", async () => {
  const all = Object.values(
    import.meta.glob("../../supabase/migrations/*.sql", {
      ...{ query: "?raw", import: "default", eager: true },
    }),
  ).join("\n");
  const open = new Set([...all.matchAll(/values \('(\w+)', '\1', true/g)].map(([, name]) => name!));
  for (const [, name] of all.matchAll(/set public = false where id = '(\w+)'/g)) open.delete(name!);
  expect([...open].sort()).toEqual(["media", "offers"]);
  expect(all).not.toMatch(/set public = true/);
});
