// @vitest-environment node
// The whole way of a file: the real uploader, the real worker, the real rules. Only the bucket and the line are made up.
import { LabServer } from "../src/next/lab/server";
import { emptyMonth, newStudio, PEOPLE } from "../src/next/lab/people";
import { Stopped, Uploads } from "../src/next/data/upload";
import { Offline, reason, type Going, type Refused, type Wire } from "../src/next/data/wire";
import { files, PART, range } from "./files";
import worker from "./index";
import { HttpError } from "./lib";
import type { Env, R2Bucket } from "./types";

const MB = 1024 * 1024;

/** R2 as this worker uses it: parts, joined in the end. It keeps the bytes, so what comes out can be compared. */
function bucket() {
  const whole = new Map<string, Blob>();
  const open = new Map<string, { key: string; parts: Map<number, Blob> }>();
  const got: string[] = [];
  let uploads = 0;
  const resume = (key: string, uploadId: string) => ({
    key,
    uploadId,
    async uploadPart(n: number, body: ReadableStream | ArrayBuffer) {
      const up = open.get(uploadId);
      if (up?.key !== key) throw new Error("NoSuchUpload");
      up.parts.set(n, await new Response(body).blob());
      got.push(`${n}`);
      return { partNumber: n, etag: `e${n}` };
    },
    async complete(parts: { partNumber: number; etag: string }[]) {
      const up = open.get(uploadId);
      if (up?.key !== key) throw new Error("NoSuchUpload");
      const all = parts.map((p) => up.parts.get(p.partNumber)!);
      if (all.slice(0, -1).some((p) => p.size !== PART)) throw new Error("EntityTooSmall");
      const file = new Blob(all);
      whole.set(key, file);
      open.delete(uploadId);
      return { key, size: file.size };
    },
    abort: async () => void open.delete(uploadId),
  });
  const r2: R2Bucket = {
    async get(key, o) {
      const file = whole.get(key);
      if (!file) return null;
      const { offset, length } = o?.range ?? { offset: 0, length: file.size };
      return { key, size: file.size, body: file.slice(offset, offset + length).stream() };
    },
    async head(key) {
      const file = whole.get(key);
      return file ? { key, size: file.size } : null;
    },
    delete: async () => {},
    async createMultipartUpload(key) {
      const id = `u${++uploads}`;
      open.set(id, { key, parts: new Map() });
      return resume(key, id);
    },
    resumeMultipartUpload: resume,
  };
  return { r2, whole, got, open };
}

async function studio() {
  const server = await LabServer.open();
  await newStudio(server);
  const at = await emptyMonth(server);
  const reel = crypto.randomUUID();
  await server.db.query(
    "insert into g.reels (id, month_id, brand_id, step, stand, maker) values ($1, $2, $3, 'edit', 'making', 'gecko')",
    [reel, at.month, at.brand],
  );
  const box = bucket();
  const env = {
    SUPABASE_URL: "https://db.test",
    SUPABASE_ANON_KEY: "anon",
    LINK_SECRET: "a secret",
    FINALS: box.r2,
  } as unknown as Env;
  // The database, behind the address the worker calls. The login is the bearer.
  const ask = (async (url: string, init: RequestInit) => {
    const door = new URL(url).pathname.split("/").pop()!;
    const user = new Headers(init.headers).get("authorization")!.slice(7);
    try {
      return Response.json(await server.call(user, door, JSON.parse(init.body as string)));
    } catch (e) {
      return Response.json({ code: "P0001", message: (e as Refused).code }, { status: 400 });
    }
  }) as typeof fetch;
  const go = async (user: string, method: string, path: string, body?: BodyInit) => {
    const headers: Record<string, string> = { authorization: `Bearer ${user}` };
    if (body instanceof Blob) headers["content-length"] = String(body.size);
    const request = new Request(`https://app.test/api/next/files${path}`, {
      method,
      headers,
      body: body instanceof Blob ? body.stream() : body,
      ...({ duplex: "half" } as object),
    });
    try {
      const res = await files(request, env, ask);
      return (await res.json()) as Record<string, unknown>;
    } catch (e) {
      if (!(e instanceof HttpError)) throw e;
      throw e.status === 409
        ? new Offline()
        : reason({ status: e.status, code: "P0001", message: e.message });
    }
  };
  /** Somebody's browser. `line` may cut any request: before it arrives, or its answer on the way back. */
  const wire = (user: string, line = { cut: () => false }) => {
    const through = async <T>(work: () => Promise<T>) => {
      if (line.cut()) throw new Offline();
      const answer = await work();
      if (line.cut()) throw new Offline();
      return answer;
    };
    return {
      start: (f: object) =>
        through(() => go(user, "POST", "", JSON.stringify(f)) as unknown as Promise<Going>),
      part: (g: Going, n: number, piece: Blob) =>
        through(async () => void (await go(user, "PUT", `/${g.id}/${n}`, piece))),
      done: (g: Going) => through(async () => void (await go(user, "POST", `/${g.id}/done`, "{}"))),
    } as unknown as Wire;
  };
  return { server, at, reel, box, env, ask, go, wire };
}

/** Bytes that say where they are, so a part in the wrong place would show. */
function film(size: number, name = "V01.mp4") {
  const parts: Uint8Array[] = [];
  for (let at = 0, i = 1; at < size; at += PART, i++)
    parts.push(new Uint8Array(Math.min(PART, size - at)).fill(i));
  return new File(parts as BlobPart[], name, { type: "video/mp4", lastModified: 5 });
}
const at = (url: unknown, head: Record<string, string> = {}, method = "GET") =>
  new Request(`https://app.test${String(url)}`, { method, headers: head });
const nobody: typeof fetch = () => Promise.reject(new Error("nobody asks"));

describe("a file on the worker", () => {
  it("goes up at 300 MB on a line that keeps breaking, and comes down whole, once it is paid for", async () => {
    const s = await studio();
    // Four in ten get lost, on the way there or on the way back. The same ones each time this test runs.
    let n = 7;
    const cut = () => (n = (n * 48271) % 2147483647) % 10 < 2;
    const up = new Uploads(s.wire(PEOPLE.founder, { cut }), async () => {});
    const size = 300 * MB;
    const id = await up.send("final", s.reel, film(size));
    expect(up.get()).toEqual([]);
    const [key, whole] = [...s.box.whole][0]!;
    expect([key, whole.size]).toEqual([`next/final/${id}`, size]);
    expect(s.box.whole.size).toBe(1);
    expect(s.box.open.size).toBe(0);
    // Nothing that had landed went again, but for a part whose answer got lost.
    expect(s.box.got.length).toBeLessThan(80);

    // Given with its yes. The client's month still waits for its balance.
    await s.server.db.query("update g.reels set step = 'ready' where id = $1", [s.reel]);
    await s.server.db.query(
      "insert into g.money (month_id, dir, label, amount, opens) values ($1, 'in', 'balance', 10, 'files')",
      [s.at.month],
    );
    const press = { p_id: crypto.randomUUID(), p_what: "deliver", p_on: s.reel };
    await s.server.call(PEOPLE.founder, "next_press", {
      ...press,
      p_data: { content: { files: [id] } },
    });
    const client = PEOPLE.client;
    await expect(s.go(client, "POST", `/${id}/open`, "{}")).rejects.toThrow("balance_first");
    await s.server.db.query("update g.money set paid_on = current_date");
    const { url } = await s.go(client, "POST", `/${id}/open`, '{"keep": true}');
    const all = await files(at(url), s.env, nobody);
    expect(all.status).toBe(200);
    expect(all.headers.get("content-disposition")).toContain('filename="V01.mp4"');
    expect(all.headers.get("content-length")).toBe(String(size));

    // A player asks for the middle of it, and gets the middle of it.
    const seen = await s.go(client, "POST", `/${id}/open`, "{}");
    const middle = 20 * PART;
    const piece = await files(
      at(seen.url, { range: `bytes=${middle - 2}-${middle + 1}` }),
      s.env,
      nobody,
    );
    expect(piece.status).toBe(206);
    expect(piece.headers.get("content-disposition")).toBe("inline");
    expect(piece.headers.get("content-range")).toBe(`bytes ${middle - 2}-${middle + 1}/${size}`);
    expect([...new Uint8Array(await piece.arrayBuffer())]).toEqual([20, 20, 21, 21]);
    const past = await files(at(seen.url, { range: `bytes=${size}-` }), s.env, nobody);
    expect(past.status).toBe(416);
    await s.server.db.close();
  }, 60_000);

  it("carries on after the page was closed, from where it was", async () => {
    const s = await studio();
    const file = film(20 * MB);
    const wire = s.wire(PEOPLE.founder);
    const first: Uploads = new Uploads({
      ...wire,
      part: async (g, n, piece, sent) => {
        if (n === 2) first.get()[0]!.stop();
        return wire.part(g, n, piece, sent);
      },
    });
    await expect(first.send("preview", s.reel, file)).rejects.toThrow(Stopped);
    await vi.waitFor(() => expect(s.box.got).toEqual(["1", "2"]));
    await new Uploads(wire).send("preview", s.reel, film(20 * MB));
    expect(s.box.got).toEqual(["1", "2", "3"]);
    expect([...s.box.whole.values()][0]!.size).toBe(20 * MB);
    await s.server.db.close();
  });

  it("goes to nobody who shouldn't have it", async () => {
    const s = await studio();
    const id = await new Uploads(s.wire(PEOPLE.founder)).send("preview", s.reel, film(3 * MB));
    const client = PEOPLE.client;
    await expect(s.go(client, "POST", `/${id}/open`, "{}")).rejects.toThrow("not_found");
    await expect(s.go(client, "POST", `/${id}/done`, "{}")).rejects.toThrow("not_found");
    await expect(new Uploads(s.wire(client)).send("preview", s.reel, film(3 * MB))).rejects.toThrow(
      "not_you",
    );
    const no = (path: string, init?: RequestInit) =>
      files(new Request(`https://app.test/api/next/files${path}`, init), s.env, s.ask);
    await expect(no(`/${id}/open`, { method: "POST" })).rejects.toThrow("sign_in");
    await expect(no("/../secrets", { method: "POST" })).rejects.toThrow("not_found");

    const { url } = await s.go(PEOPLE.founder, "POST", `/${id}/open`, "{}");
    const wrong = `${String(url).slice(0, -3)}abc`;
    await expect(files(at(wrong), s.env, nobody)).rejects.toThrow("link_old");
    vi.useFakeTimers({ now: Date.now() + 4 * 60 * 60 * 1000, toFake: ["Date"] });
    await expect(files(at(url), s.env, nobody)).rejects.toThrow("link_old");
    vi.useRealTimers();
    await s.server.db.close();
  });

  it("goes on the shelf until the bucket is there", async () => {
    const s = await studio();
    const env = { ...s.env, FINALS: undefined } as unknown as Env;
    const where = await worker.fetch(at("/api/next/files"), env);
    expect(await where.json()).toEqual({ store: "shelf" });
    const start = (size: number) =>
      files(
        new Request("https://app.test/api/next/files", {
          method: "POST",
          headers: { authorization: `Bearer ${PEOPLE.founder}` },
          body: JSON.stringify({
            ...{ id: crypto.randomUUID(), kind: "final", on: s.reel, mark: "" },
            ...{ name: "a.mp4", type: "video/mp4", size },
          }),
        }),
        env,
        s.ask,
      );
    expect(await (await start(MB)).json()).toMatchObject({ store: "shelf", parts: [] });
    await expect(start(51 * MB)).rejects.toThrow("too_big");
    await s.server.db.close();
  });

  it("reads what a player asks for", () => {
    expect(range(null, 100)).toBeNull();
    expect(range("bytes=0-", 100)).toEqual({ offset: 0, length: 100 });
    expect(range("bytes=90-200", 100)).toEqual({ offset: 90, length: 10 });
    expect(range("bytes=-10", 100)).toEqual({ offset: 90, length: 10 });
    expect(range("bytes=5-2", 100)).toBeNull();
    expect(range("bytes=0-1,5-6", 100)).toBeNull();
    expect(range("bytes=100-", 100)).toBe("none");
  });
});
