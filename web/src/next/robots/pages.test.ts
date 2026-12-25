// The page behind the screen: three people write, move, cut and undo at the same time, and in the end everybody has the same
// page as the database. And the small sums both sides must do alike.
import { history, undo } from "prosemirror-history";
import { EditorState, TextSelection, type Command } from "prosemirror-state";
import { Store } from "../data/store";
import { labDevice } from "../lab/device";
import { md5 } from "../write/md5";
import { between, places } from "../write/order";
import { back, carry, cycle, double, enter, ids, paste, step, stepReel } from "../write/keys";
import { lasts, mark, readText, timeline } from "../write/page";
import { docOf, lineNode, pageOf, reelNode, titleNode } from "../write/schema";
import { Sync } from "../write/sync";
import type { GivenLine } from "../data/types";
import { PEOPLE, cleanDevice, stage, type Stage } from "./kit";

beforeEach(cleanDevice);
const dice = (seed: number) => () => {
  seed = (seed + 0x6d2b79f5) | 0;
  let t = Math.imul(seed ^ (seed >>> 15), 1 | seed);
  t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
  return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
};

/** One person with the page open: what Desk does, without a screen. */
async function writer(s: Stage, who: string, roll: () => number) {
  const device = labDevice(s.server, { user: who });
  const store = new Store(device.wire, {
    pause: (ms) => new Promise((go) => setTimeout(go, ms / 200)),
  });
  const stop = store.start();
  store.look(s.month);
  const month = () => store.month(s.month);
  await vi.waitFor(() => expect(month()?.reels.length).toBeGreaterThan(0));
  const sync = new Sync(s.month, {
    type: (op) => store.typist.type(op),
    drop: (reel) => void store.press("drop", reel),
    restore: (reel) => void store.press("restore", reel),
  });
  sync.know(month()!.reels);
  let state = EditorState.create({ doc: docOf(month()!.reels), plugins: [history(), ids] });
  const apply = (tr: Parameters<EditorState["apply"]>[0]) => {
    state = state.apply(tr);
    if (tr.docChanged && tr.getMeta("from") !== "elsewhere") sync.push(state.doc);
  };
  store.subscribe(() => {
    const m = month();
    const tr = m && sync.pull(state, m.reels);
    if (tr) apply(tr);
  });
  const keys: Command[] = [enter, enter, back, cycle(1), cycle(-1), step(1), step(-1), double];
  return {
    device,
    store,
    stop,
    doc: () => state.doc,
    act(n: number) {
      const x = roll();
      if (x < 0.25) {
        const spots: number[] = [];
        state.doc.descendants((node, pos) => {
          if (node.isTextblock) spots.push(pos + 1 + Math.floor(roll() * (node.content.size + 1)));
          return !node.isTextblock;
        });
        const at = spots[Math.floor(roll() * spots.length)]!;
        apply(state.tr.setSelection(TextSelection.create(state.doc, at)));
      } else if (x < 0.6) apply(state.tr.insertText(` ${who.at(-1)}${n}`));
      else if (x < 0.9) keys[Math.floor(roll() * keys.length)]!(state, apply);
      else if (x < 0.93) stepReel(roll() < 0.5 ? 1 : -1)(state, apply);
      else if (x < 0.95)
        apply(state.tr.insert(state.doc.content.size, reelNode({}, titleNode(`${n}`))));
      else if (x < 0.96 && state.doc.childCount > 2) {
        const { $from } = state.selection;
        apply(state.tr.delete($from.before(1), $from.after(1)));
      } else undo(state, apply);
      if (roll() < 0.05) device.signal(roll() < 0.5);
    },
  };
}

it.each([1, 2, 3, 4, 5, 6])(
  "three people on one page, dice %i: the same page for everybody in the end",
  async (seed) => {
    const s = await stage("full");
    const roll = dice(seed);
    const all = await Promise.all(
      [PEOPLE.founder, PEOPLE.producer, PEOPLE.founder].map((who) => {
        cleanDevice(); // each on a device of their own
        return writer(s, who, roll);
      }),
    );
    for (let n = 0; n < 150; n++) {
      all[Math.floor(roll() * 3)]!.act(n);
      if (roll() < 0.3) await new Promise((go) => setTimeout(go, roll() * 12));
    }
    for (const w of all) {
      w.device.signal(true);
      w.store.typist.flush();
    }
    const plain = (doc: ReturnType<typeof docOf>) => {
      const out: string[] = [];
      doc.forEach((r) => {
        out.push(`# ${r.attrs.id}`);
        pageOf(r).forEach((l) => out.push(`${l.id} ${l.kind}: ${l.text}`));
      });
      return out;
    };
    await vi.waitFor(
      async () => {
        for (const w of all) {
          expect(w.store.typist.pending).toEqual([]);
          expect(w.store.get().waiting).toBe(0);
        }
        const { rows } = await s.server.db.query<{ x: string }>(
          `select x from (
             select r.pos rp, r.id rid, '' lp, r.id lid, 0 o, '# ' || r.id x from g.reels r where not r.gone and r.month_id = $1
             union all
             select r.pos, r.id, l.pos, l.id, case l.kind when 'title' then 1 else 2 end, l.id || ' ' || l.kind || ': ' || l.text
               from g.lines l join g.reels r on r.id = l.reel_id where not r.gone and not l.gone and r.month_id = $1
           ) y order by rp collate "C", rid, o, lp collate "C", lid`,
          [s.month],
        );
        // A reel nobody named has no title line in the database yet.
        const real = rows.map((r) => r.x);
        for (const w of all)
          expect(plain(w.doc()).filter((x) => !/ title: $/.test(x))).toEqual(
            real.filter((x) => !/ title: $/.test(x)),
          );
      },
      { timeout: 15_000, interval: 100 },
    );
    all.forEach((w) => w.stop());
  },
  60_000,
);

it("the mark of a page is the same here and in the database, in every alphabet", async () => {
  const s = await stage("first");
  const roll = dice(9);
  const bits = ["a", "é", "’", "نعم", "🙂", " ", "\n", "ß", "日本", "œ", "\u200f", "9", '"', "\\"];
  for (let i = 0; i < 60; i++) {
    const page: GivenLine[] = Array.from({ length: 1 + Math.floor(roll() * 6) }, (_, k) => ({
      id: String(k),
      kind: k ? "say" : "title",
      text: Array.from(
        { length: Math.floor(roll() * 90) },
        () => bits[Math.floor(roll() * bits.length)],
      ).join(""),
    }));
    const { rows } = await s.server.db.query<{ m: string }>("select g.mark($1::jsonb) m", [
      JSON.stringify(page),
    ]);
    expect(mark(page)).toBe(rows[0]!.m);
  }
});

it("a place between two others, ten thousand times, and never a long one for writing downwards", () => {
  const roll = dice(4);
  const list = ["m"];
  for (let i = 0; i < 10_000; i++) {
    const at = Math.floor(roll() * (list.length + 1));
    const p = between(list[at - 1], list[at]);
    if (at > 0) expect(p > list[at - 1]!).toBe(true);
    if (at < list.length) expect(p < list[at]!).toBe(true);
    if (list.length < 400) list.splice(at, 0, p);
  }
  let last = "m";
  for (let i = 0; i < 300; i++) last = between(last);
  expect(last.length).toBeLessThan(70);
});
it("moving one line gives a new place to that line only", () => {
  const list = ["a", "b", "c", "d", "e"].map((pos) => ({ id: pos, pos }));
  const moved = [list[0]!, list[3]!, list[1]!, list[2]!, list[4]!];
  expect([...places(moved).keys()]).toEqual(["d"]);
});

it("cutting over several reels takes the words out and leaves every reel its own", () => {
  const doc = docOf([]).type.create(null, [
    reelNode({}, titleNode("One"), [lineNode("idea", "first"), lineNode("hook", "second")]),
    reelNode({ kind: "carousel" }, titleNode("Two"), [
      lineNode("slide", "third"),
      lineNode("slide", "fourth"),
    ]),
  ]);
  let from = 0;
  let to = 0;
  doc.descendants((n, pos) => {
    if (n.isTextblock && n.textContent === "second") from = pos + 1 + 3;
    if (n.isTextblock && n.textContent === "fourth") to = pos + 1 + 2;
    return true;
  });
  let state = EditorState.create({ doc, plugins: [history(), ids] });
  state = state.apply(state.tr.setSelection(TextSelection.create(state.doc, from, to)));
  back(state, (tr) => (state = state.apply(tr)));
  const page: string[] = [];
  state.doc.forEach((r) => pageOf(r).forEach((l) => page.push(`${l.kind}: ${l.text}`)));
  expect(page).toEqual(["title: One", "idea: first", "hook: sec", "title: ", "slide: urth"]);
  undo(state, (tr) => (state = state.apply(tr)));
  expect(state.doc.eq(doc)).toBe(true);
});

it("text from anywhere: titles, hooks, pictures in brackets, and the rest is the voice", () => {
  const { reels, loose } = readText(
    "1. The kettle\nHook A: Three minutes.\n(The kettle on the flame)\nLe thé est sur le feu.\n\n2. The jar\nOn screen: 1 / 3",
  );
  expect(loose).toEqual([]);
  expect(reels).toEqual([
    {
      title: "The kettle",
      lines: [
        ["hook", "Three minutes."],
        ["see", "The kettle on the flame"],
        ["say", "Le thé est sur le feu."],
      ],
    },
    { title: "The jar", lines: [["screen", "1 / 3"]] },
  ]);
  const doc = docOf([]);
  const state = EditorState.create({ doc: doc.type.create(null, [reelNode({}, titleNode())]) });
  const tr = paste(
    state.apply(state.tr.setSelection(TextSelection.create(state.doc, 2))),
    "1. One\nA line\n2. Two\nAnother",
  )!;
  expect(tr.doc.childCount).toBe(2);
  expect(tr.doc.textBetween(0, tr.doc.content.size, "|")).toBe("One|A line|Two|Another");
});

it("a line is carried into another reel, and becomes an idea where its kind has no place", () => {
  const made = [
    reelNode({}, titleNode("One"), [lineNode("idea", "first"), lineNode("hook", "second")]),
    reelNode({ kind: "photos" }, titleNode("Two"), [lineNode("see", "third")]),
  ];
  const state = EditorState.create({ doc: docOf([]).type.create(null, made) });
  const [first, second, third] = made.flatMap((r) =>
    pageOf(r)
      .slice(1)
      .map((l) => l.id),
  );
  const read = (doc: typeof state.doc) => {
    const out: string[] = [];
    doc.forEach((r) => pageOf(r).forEach((l) => out.push(`${l.kind}: ${l.text}`)));
    return out;
  };
  expect(read(carry(state, second!, first!, false)!.doc).slice(1, 3)).toEqual([
    "hook: second",
    "idea: first",
  ]);
  expect(read(carry(state, second!, third!, true)!.doc)).toEqual([
    "title: One",
    "idea: first",
    "title: Two",
    "see: third",
    "idea: second",
  ]);
  expect(carry(state, first!, first!, true)).toBeNull();
});

it("read aloud: the real seconds count until the words change", () => {
  const text = "un deux trois quatre cinq";
  const line = { id: "a", kind: "say" as const, text, about: { aloud: { sec: 7, of: md5(text) } } };
  expect(lasts(line)).toBe(7);
  expect(lasts({ ...line, text: `${text} six` })).toBeCloseTo(6 / 2.5);
});

it("the reel as time: a picture lasts as long as the words over it, and says when it was given too little", () => {
  const line = (id: string, kind: GivenLine["kind"], text: string, about = {}) => ({
    id,
    kind,
    text,
    about,
  });
  const { blocks } = timeline([
    line("t", "title", "X"),
    line("a", "see", "One"),
    line("b", "say", "un deux trois quatre cinq six sept huit neuf dix"),
    line("c", "see", "Two", { sec: 1 }),
    line("d", "say", "un deux trois quatre cinq six sept huit neuf dix"),
  ]);
  expect(blocks).toHaveLength(2);
  expect(blocks[0]!.sec).toBeGreaterThan(3);
  expect(blocks[1]).toMatchObject({ sec: 1, start: blocks[0]!.sec });
  expect(blocks[1]!.short).toBeGreaterThan(2);
});
