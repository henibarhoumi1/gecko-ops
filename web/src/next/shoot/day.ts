import { typed } from "../data/reels";
import type { About, FullReel, Home, Line, Reel, Shoot, Stand, Step } from "../data/types";
import type { Parcel } from "../data/shelf";
import type { Op } from "../data/typist";

export interface DayRow {
  id: string;
  title: string;
  day: string;
  at: string | null;
  until: string | null;
  place: string;
  state: "plan" | "on" | "wrapped";
  brands: string[];
  reels: number;
}
export interface DayReel {
  id: string;
  brand: string;
  kind: Reel["kind"];
  title: string;
  lines: Line[];
  // What the office knows and the crew doesn't.
  month?: string;
  step?: Step;
  stand?: Stand;
}
export type ThingKind = "who" | "slot" | "gear" | "bring" | "shot" | "cost";
export interface Thing {
  id: string;
  kind: ThingKind;
  brand: string | null;
  pos: number;
  name?: string;
  role?: string;
  phone?: string;
  /** Who it is in the studio's book. */
  book?: string;
  show?: boolean;
  at?: string | null;
  text?: string;
  ok?: boolean;
  what?: "broll" | "photo";
  where?: string;
  light?: string;
  lens?: number;
  nice?: boolean;
  label?: string;
  amount?: number;
}
export interface Mark {
  shot: string;
  state: "" | "got" | "again";
  takes: number;
  at: string;
  who?: string;
}
export interface SetNote {
  id: string;
  shot: string;
  text: string;
  at: string;
  who: string;
}
/** What a call sheet is made of: the office has it, and so does whoever opens the crew's link. */
export interface Sheet {
  title: string;
  day: string;
  at: string | null;
  until: string | null;
  place: string;
  address: string;
  map: string;
  note: string;
  sort: "script" | "place" | "own";
  own: string[];
  script: DayReel[];
  things: Thing[];
  marks: Mark[];
}
export interface Told {
  month: string;
  brand: string;
  name: string;
  shoot: Shoot | null;
  open: boolean;
}
export interface Day extends DayRow, Sheet {
  today: string;
  split: "even" | "reels";
  began: string | null;
  wrapped: string | null;
  code: string | null;
  notes: SetNote[];
  told: Told[];
  past?: { days: number; shots: number; minutes: number };
}
export interface CrewDay extends Sheet {
  today: string;
  state: DayRow["state"];
  brands: { id: string; name: string }[];
}

// ---------- the shots ----------
export interface Shot {
  id: string;
  reel: DayReel | null;
  brand: string | null;
  what: "shot" | "broll" | "photo";
  /** The picture, in words. */
  see: string;
  /** What is said, shown or heard over it. */
  lines: Line[];
  about: About;
  where: string;
}
const blank = (t: string) => !t.trim();

/** Read off the scripts, in the order of the scripts, then what was added to the day by hand. */
export function shotsOf(d: Sheet): Shot[] {
  const out: Shot[] = [];
  for (const reel of d.script) {
    let where = "";
    const what = reel.kind === "photos" ? "photo" : "shot";
    const mine: Shot[] = [];
    let first: Line[] = [];
    for (const l of reel.lines) {
      if (l.kind === "see") {
        where = l.about.where ?? where;
        if (blank(l.text)) continue;
        // Hooks and words written before the first picture are said over it.
        mine.push({
          ...{ id: l.id, reel, brand: reel.brand, what, see: l.text, about: l.about, where },
          lines: first,
        });
        first = [];
      } else if (["hook", "say", "screen", "sound"].includes(l.kind) && !blank(l.text))
        (mine.at(-1)?.lines ?? first).push(l);
    }
    // No picture written yet: the reel itself is one thing to film.
    if (!mine.length)
      mine.push({
        ...{ id: reel.id, reel, brand: reel.brand, what, see: "", lines: first, about: {}, where },
      });
    out.push(...mine);
  }
  for (const t of d.things)
    if (t.kind === "shot")
      out.push({
        ...{ id: t.id, reel: null, brand: t.brand, what: t.what ?? "broll", see: t.text ?? "" },
        about: { light: t.light, lens: t.lens, nice: t.nice, where: t.where },
        where: t.where ?? "",
        lines: [],
      });
  return out;
}

export interface Group {
  key: string;
  /** The reel these belong to, in script order. */
  reel?: DayReel;
  /** The brand of what was added by hand. */
  brand?: string | null;
  extra?: boolean;
  where?: string;
  sets: { key: string; light?: string; lens?: number; shots: Shot[] }[];
}
const setOf = (s: Shot) => `${s.about.light ?? ""} ${s.about.lens ?? ""}`;
export function groupsOf(d: Sheet, shots: Shot[] = shotsOf(d)): Group[] {
  if (d.sort === "own") {
    const place = new Map(d.own.map((id, i) => [id, i]));
    const last = d.own.length;
    const all = shots
      .map((s, i) => [place.get(s.id) ?? last + i, s] as const)
      .sort((a, b) => a[0] - b[0])
      .map(([, s]) => s);
    return all.length ? [{ key: "own", sets: [{ key: "all", shots: all }] }] : [];
  }
  const groups = new Map<string, Group>();
  for (const s of shots) {
    const byPlace = d.sort === "place";
    const key = byPlace ? `at ${s.where}` : s.reel ? s.reel.id : `more ${s.brand ?? ""}`;
    let g = groups.get(key);
    if (!g) {
      g = byPlace
        ? { key, where: s.where, sets: [] }
        : { key, sets: [], ...(s.reel ? { reel: s.reel } : { brand: s.brand, extra: true }) };
      groups.set(key, g);
    }
    const set = byPlace ? setOf(s) : "all";
    let at = g.sets.find((x) => x.key === set);
    if (!at) g.sets.push((at = { key: set, shots: [] }));
    if (byPlace) Object.assign(at, { light: s.about.light, lens: s.about.lens });
    at.shots.push(s);
  }
  return [...groups.values()];
}
export const inOrder = (groups: Group[]): Shot[] =>
  groups.flatMap((g) => g.sets.flatMap((s) => s.shots));

// ---------- time ----------
/** A first guess, in the order the shots stand in: 4 minutes a shot, 8 each time light or lens changes, 15 a new place. */
export function guess(shots: Shot[]): number {
  let [min, where, set] = [0, null as string | null, null as string | null];
  for (const s of shots) {
    if (s.where !== where) min += 15;
    if (s.where !== where || setOf(s) !== set) min += 8;
    [where, set] = [s.where, setOf(s)];
    min += 4;
  }
  return min;
}
/** Enough days behind us to say how long a shot takes here. */
export const learned = (d: Pick<Day, "past">) => (d.past && d.past.shots >= 10 ? d.past : null);
export function minutes(d: Pick<Day, "past">, shots: Shot[]): number {
  const past = learned(d);
  return Math.round(past ? (past.minutes / past.shots) * shots.length : guess(shots));
}
/** When we wrap, from now. After three shots, at the pace of the day so far. */
export function wrapAt(d: Day, shots: Shot[], now = Date.now()) {
  const got = new Set(d.marks.filter((m) => m.state === "got").map((m) => m.shot));
  const done = shots.filter((s) => got.has(s.id));
  const left = shots.filter((s) => !got.has(s.id));
  let pace = 1;
  const last = Math.max(0, ...d.marks.filter((m) => m.state === "got").map((m) => +new Date(m.at)));
  const seen = done.length >= 3 && d.began;
  if (seen && minutes(d, done)) {
    const took = (last - +new Date(d.began!)) / 60_000;
    pace = Math.min(3, Math.max(0.5, took / minutes(d, done)));
  }
  return {
    left: left.length,
    got: done.length,
    from: seen ? done.length : 0,
    at: now + minutes(d, left) * pace * 60_000,
  };
}

// ---------- money ----------
/** What the day costs each brand. A cost with a brand is theirs, the others are shared. To the millime, nothing lost. */
export function shares(d: Pick<Day, "things" | "script" | "split" | "brands">) {
  const all = d.things.filter((t) => t.kind === "cost");
  const total = all.reduce((n, t) => n + Math.round(Number(t.amount) * 1000), 0);
  const by = new Map(d.brands.map((b) => [b, 0]));
  let shared = 0;
  for (const t of all) {
    const n = Math.round(Number(t.amount) * 1000);
    if (t.brand) by.set(t.brand, (by.get(t.brand) ?? 0) + n);
    else shared += n;
  }
  const weight = d.brands.map((b) =>
    d.split === "reels" ? d.script.filter((r) => r.brand === b).length : 1,
  );
  const sum = weight.reduce((a, b) => a + b, 0);
  let [given, seen] = [0, 0];
  d.brands.forEach((b, i) => {
    seen += weight[i]!;
    const upTo = sum ? Math.round((shared * seen) / sum) : 0;
    by.set(b, by.get(b)! + upTo - given);
    given = upTo;
  });
  return { total: total / 1000, by: [...by].map(([brand, n]) => ({ brand, amount: n / 1000 })) };
}

// ---------- on top of the last copy ----------
export interface DayPress {
  id: string;
  what: string;
  on: string;
  at: number;
  data: Record<string, unknown>;
}
const DAYS = ["day", "day_reels", "day_thing", "day_drop", "day_link", "day_state"];
const WORDS = new Set([...DAYS, "shot", "shot_note"]);
/** The presses about days. An undo carries what it puts back, as the press that would do it. */
export function dayPresses(waiting: readonly Parcel[]): DayPress[] {
  return waiting.flatMap((p) => {
    if (p.door !== "next_press") return [];
    const {
      p_what: what,
      p_on: on,
      p_data,
    } = p.args as { p_what: string; p_on: string } & {
      p_data: Record<string, unknown>;
    };
    const back = p_data.back as { what: string; data: Record<string, unknown> } | undefined;
    if (what === "undo" && back)
      return [{ id: p.id, what: back.what, on: String(p_data.day), at: p.at, data: back.data }];
    return WORDS.has(what) ? [{ id: p.id, what, on, at: p.at, data: p_data }] : [];
  });
}
const FACTS = [
  ...(["title", "day", "at", "until", "place", "address", "map", "note"] as const),
  ...(["sort", "own", "split"] as const),
];
const facts = (d: Record<string, unknown>) =>
  Object.fromEntries(FACTS.filter((k) => k in d).map((k) => [k, d[k]]));
const newRow = (id: string): DayRow => ({
  ...{ id, title: "", day: "", at: null, until: null, place: "", state: "plan", brands: [] },
  reels: 0,
});

export function overDays(days: DayRow[], home: Home, list: DayPress[]): DayRow[] {
  for (const p of list) {
    const change = (to: Partial<DayRow>) =>
      (days = days.map((d) => (d.id === p.on ? { ...d, ...to } : d)));
    if (p.what === "day") {
      if (!days.some((d) => d.id === p.on)) days = [newRow(p.on), ...days];
      const { title, day, at, until, place } = p.data as Partial<DayRow>;
      const said = { title, day, at, until, place };
      change(Object.fromEntries(Object.entries(said).filter(([, v]) => v !== undefined)));
    } else if (p.what === "day_drop") days = days.filter((d) => d.id !== p.on);
    else if (p.what === "day_state") change({ state: p.data.state as DayRow["state"] });
    else if (p.what === "day_reels") {
      const ids = p.data.reels as string[];
      const brand = (id: string) =>
        home.months.find((m) => m.reels.some((r) => r.id === id))?.brand ?? "";
      change({ reels: ids.length, brands: [...new Set(ids.map(brand).filter(Boolean))] });
    } else if (p.what === "shot" && p.data.state)
      days = days.map((d) => (d.id === p.on && d.state === "plan" ? { ...d, state: "on" } : d));
  }
  return [...days].sort((a, b) => b.day.localeCompare(a.day));
}

export function overDay(
  day: Day | undefined,
  id: string,
  home: Home,
  list: DayPress[],
  words: readonly Op[],
): Day | undefined {
  let d = day;
  const about = list.filter((p) => p.on === id);
  if (!d) {
    // Planned a second ago and not sent yet.
    if (!about.some((p) => p.what === "day")) return undefined;
    d = {
      ...newRow(id),
      ...{ address: "", map: "", note: "", sort: "script", own: [], split: "even", today: "" },
      ...{ began: null, wrapped: null, code: null, script: [], things: [], marks: [] },
      ...{ notes: [], told: [] },
    };
  }
  const who = home.me?.name ?? "";
  for (const { id: press, what, at, data } of about) {
    const now = new Date(at).toISOString();
    if (what === "day") d = { ...d, ...facts(data) };
    if (what === "day_reels") d = withReels(d, home, data.reels as string[]);
    if (what === "day_link") d = { ...d, code: (data.code as string) || null };
    if (what === "day_state") {
      const state = data.state as Day["state"];
      const { filmed, began, wrapped } = data as Partial<Day> & { filmed?: string[] };
      d = {
        ...d,
        state,
        began: began !== undefined ? began : (d.began ?? now),
        wrapped: wrapped !== undefined ? wrapped : state === "wrapped" ? now : null,
        script: d.script.map((r) =>
          state === "wrapped" && filmed?.includes(r.id) ? { ...r, step: "edit" as const } : r,
        ),
      };
    }
    if (what === "day_thing") {
      const { gone, ...t } = data as unknown as Thing & { gone?: boolean };
      const had: Thing | undefined = d.things.find((x) => x.id === t.id);
      const rest: Thing[] = d.things.filter((x) => x.id !== t.id);
      const thing: Thing = { ...t, brand: t.brand || null, pos: t.pos ?? had?.pos ?? 0 };
      d = { ...d, things: gone ? rest : [...rest, thing].sort((a, b) => a.pos - b.pos) };
    }
    if (what === "shot") {
      const { shot, state, at_time, takes } = data as unknown as Mark & { at_time?: string };
      const had: Mark | undefined = d.marks.find((m) => m.shot === shot);
      // The copy may have this press in it already: then its hour is there, and it isn't counted twice.
      const time = at_time ?? now;
      if (had && takes === undefined && +new Date(had.at) >= +new Date(time)) continue;
      const mark: Mark = {
        shot,
        state,
        at: time,
        who,
        takes: takes ?? (had?.takes ?? 0) + +!!state,
      };
      d = { ...d, marks: [...d.marks.filter((m) => m.shot !== shot), mark] };
      if (state && d.state === "plan") d = { ...d, state: "on", began: d.began ?? time };
    }
    if (what === "shot_note") {
      const { gone, text, shot, id: note = press } = data as { [k: string]: string | undefined };
      const rest: SetNote[] = d.notes.filter((n) => n.id !== note);
      const n = { id: note, shot: shot!, text: text ?? "", at: now, who };
      d = { ...d, notes: gone ? rest : [...rest, n] };
    }
  }
  if (words.length) {
    const order = d.script.map((r) => r.id);
    const now = typed(d.script as unknown as FullReel[], "", words) as unknown as DayReel[];
    d = { ...d, script: order.map((x) => now.find((r) => r.id === x)!) };
  }
  return d;
}
/** The reels of the day, as far as this device knows them. Their lines come with the next copy. */
function withReels(d: Day, home: Home, ids: string[]): Day {
  const script = ids.flatMap((id): DayReel[] => {
    const had = d.script.find((r) => r.id === id);
    if (had) return [had];
    for (const m of home.months) {
      const r = m.reels.find((x) => x.id === id);
      if (r) return [{ ...r, brand: m.brand, month: m.id, lines: [] }];
    }
    return [];
  });
  const brands = [...new Set(script.map((r) => r.brand))];
  return { ...d, script, brands, reels: script.length };
}
