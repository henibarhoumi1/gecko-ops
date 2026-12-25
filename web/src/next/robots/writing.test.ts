// Several people type on the same month at once, with bad signal, lost answers and closed tabs. No word may be lost.
import "fake-indexeddb/auto";
import { Outbox } from "../data/outbox";
import { memoryShelf, openShelf, type Parcel, type Shelf } from "../data/shelf";
import { Typist, type Op } from "../data/typist";
import { Offline, Refused } from "../data/wire";
import { PEOPLE, stage } from "./kit";

const nap = (_: number, wake: AbortSignal) =>
  new Promise<void>((go) => {
    const t = setTimeout(go, 2);
    wake.addEventListener("abort", () => (clearTimeout(t), go()), { once: true });
  });

/** The same dice every time, so a failure can be played again. */
function dice(seed: number) {
  return () => {
    seed = (seed + 0x6d2b79f5) | 0;
    let t = Math.imul(seed ^ (seed >>> 15), 1 | seed);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

it.each([1, 2, 3])(
  "three devices, a hundred and twenty changes each, dice %i",
  async (seed) => {
    const s = await stage("empty");
    const roll = dice(seed);
    const pick = <T>(xs: T[]) => xs[Math.floor(roll() * xs.length)]!;
    const reel = crypto.randomUUID();
    const lines = Array.from({ length: 4 }, () => crypto.randomUUID());
    await s.server.call(PEOPLE.founder, "next_type", {
      p_id: crypto.randomUUID(),
      p_ops: [
        { reel, month: s.month, pos: "a" },
        ...lines.map((line, i) => ({
          line,
          reel,
          kind: i ? "say" : "title",
          text: "",
          pos: `m${i}`,
        })),
      ],
    });
    // The database notes every change of words, in the order it happened.
    await s.server.db.exec(`
    create table every_write (n serial, line uuid, text text, who uuid);
    create function note_write() returns trigger language plpgsql as $$ begin
      insert into public.every_write (line, text, who) values (new.id, new.text, new.by_id); return null; end $$;
    create trigger note_write after update of text on g.lines for each row execute function note_write();`);
    const given: string[] = [];

    const device = (who: string, name: string) => {
      const shelf = memoryShelf();
      let up = true;
      let revs = new Map<string, number>(lines.map((l) => [l, 1]));
      const send = async (p: Parcel) => {
        if (!up || roll() < 0.1) throw new Offline();
        const answer = await s.server.call(who, p.door, p.args);
        for (const [l, r] of Object.entries(
          (answer as { lines?: Record<string, number> })?.lines ?? {},
        ))
          revs.set(l, r);
        if (roll() < 0.15) throw new Offline(); // it arrived, nobody heard
        return answer;
      };
      const open = () => {
        const box = new Outbox(shelf, { send, changed: () => {}, landed: () => {}, pause: nap });
        void box.start();
        return box;
      };
      let box = open();
      let typist = new Typist((ops) => give(ops), 3);
      const give = (ops: Op[]) => {
        const id = crypto.randomUUID();
        given.push(...ops.map((o) => `${o.line} ${o.text}`));
        void box
          .add({ id, door: "next_type", args: { p_id: id, p_ops: ops }, at: 0 })
          .catch(() => {});
      };
      return {
        async live(n: number) {
          for (let i = 0; i < n; i++) {
            const line = pick(lines);
            const text = `${name} ${i}`;
            typist.type({ line, reel, text, base: revs.get(line) });
            if (roll() < 0.4) typist.flush();
            else if (roll() < 0.3) await new Promise((go) => setTimeout(go, 5));
            if (roll() < 0.06) up = !up;
            if (roll() < 0.05) {
              typist.flush();
              await new Promise((go) => setTimeout(go, 1));
              box.close();
              box = open(); // the tab closed, and opened again
            }
            if (roll() < 0.1) {
              // Reads the page again, as the live line asks.
              const { rows } = await s.server.db.query<{ id: string; rev: number }>(
                "select id, rev from g.lines",
              );
              revs = new Map(rows.map((r) => [r.id, r.rev]));
            }
          }
          typist.flush();
          up = true;
          await new Promise((go) => setTimeout(go, 20)); // the last words reach the disk
          for (let t = 0; t < 2000 && (await shelf.queue()).length; t++) {
            box.kick();
            await new Promise((go) => setTimeout(go, 2));
          }
          expect(await shelf.queue()).toEqual([]);
          typist = new Typist(give);
          box.close();
        },
      };
    };
    await Promise.all(
      [PEOPLE.founder, PEOPLE.producer, PEOPLE.founder].map((who, i) =>
        device(who, "ABC"[i]!).live(120),
      ),
    );

    const { rows } = await s.server.db.query<{ line: string; text: string; who: string }>(
      "select line, text, who from every_write order by n",
    );
    // Everything that was typed and handed over arrived, on its line, once.
    const arrived = rows.map((r) => `${r.line} ${r.text}`);
    expect(given.length).toBeGreaterThan(100);
    expect(given.filter((g) => !arrived.includes(g))).toEqual([]);
    expect(new Set(arrived).size).toBe(arrived.length);
    // Whenever one person's words took the place of another's, the other's are kept under the line.
    const log = await s.server.db.query<{ k: string }>(
      "select line_id || ' ' || text k from g.line_log",
    );
    const kept = new Set(log.rows.map((r) => r.k));
    let replaced = 0;
    for (const line of lines) {
      const story = rows.filter((r) => r.line === line);
      story.slice(1).forEach((r, i) => {
        const before = story[i]!;
        if (before.who === r.who) return;
        replaced++;
        expect(kept.has(`${line} ${before.text}`), before.text).toBe(true);
      });
      const { rows: now } = await s.server.db.query<{ text: string }>(
        "select text from g.lines where id = $1",
        [line],
      );
      expect(now[0]!.text).toBe(story.at(-1)?.text ?? "");
    }
    expect(replaced).toBeGreaterThan(20);
  },
  60_000,
);

describe("typing", () => {
  beforeEach(() => void vi.useFakeTimers());
  afterEach(() => void vi.useRealTimers());
  it("goes 600 ms after the last key, as one change, on the revision it started from", () => {
    const given: Op[][] = [];
    const t = new Typist((ops) => given.push(ops));
    t.type({ line: "a", reel: "r", text: "H", base: 3 });
    vi.advanceTimersByTime(599);
    t.type({ line: "a", reel: "r", text: "He", base: 4 });
    vi.advanceTimersByTime(599);
    expect(given).toEqual([]);
    vi.advanceTimersByTime(1);
    expect(given).toEqual([[{ line: "a", reel: "r", text: "He", base: 3 }]]);
  });
  it("a new reel goes before its lines, and a press doesn't leave words behind", () => {
    const given: Op[][] = [];
    const t = new Typist((ops) => given.push(ops));
    t.type({ line: "a", reel: "r", text: "x" });
    t.type({ reel: "r", month: "m" });
    t.flush();
    expect(given[0]!.map((o) => o.line)).toEqual([undefined, "a"]);
    vi.advanceTimersByTime(5000);
    expect(given).toHaveLength(1);
  });
});

describe.each([
  ["on the disk", () => openShelf(`p-${crypto.randomUUID()}`)],
  ["in memory", async () => memoryShelf()],
])("the shelf %s", (_, make: () => Promise<Shelf>) => {
  const p = (id: string): Parcel => ({ id, door: "next_press", args: { x: id }, at: 1 });
  it("keeps the order, changes in place, and drops", async () => {
    const shelf = await make();
    const placed = [];
    for (const id of ["b", "a", "c"]) placed.push(await shelf.put(p(id)));
    await shelf.set({ ...placed[1]!, args: { x: "new" } });
    await shelf.drop("b");
    await shelf.set(placed[0]!); // gone is gone
    expect((await shelf.queue()).map((q) => [q.id, q.args.x])).toEqual([
      ["a", "new"],
      ["c", "c"],
    ]);
  });
  it("forgets what was seen, never what waits", async () => {
    const shelf = await make();
    await shelf.put(p("a"));
    await shelf.keep("home", { x: 1 });
    expect(await shelf.kept("home")).toEqual({ x: 1 });
    await shelf.forget();
    expect(await shelf.kept("home")).toBeUndefined();
    expect(await shelf.queue()).toHaveLength(1);
  });
});

it("a no comes back to whoever pressed, and the next press still goes", async () => {
  const sent: string[] = [];
  const box = new Outbox(memoryShelf(), {
    send: async (p) => {
      sent.push(p.id);
      if (p.id === "one") throw new Refused("not_now");
      return "fine";
    },
    changed: () => {},
    landed: () => {},
    pause: nap,
  });
  await box.start();
  const press = (id: string) => box.add({ id, door: "next_press", args: {}, at: 0 });
  await expect(press("one")).rejects.toThrow("not_now");
  await expect(press("two")).resolves.toBe("fine");
  expect(sent).toEqual(["one", "two"]);
});
