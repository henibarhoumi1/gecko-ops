import { useEffect } from "react";
import { useApp } from "../base/context";
import type { Store } from "../data/store";
import type { Parcel } from "../data/shelf";

/** Something the studio keeps: somebody, a place, a payment, a task. Its own fields stand beside these. */
export interface Thing {
  id: string;
  kind: string;
  brand: string | null;
  month: string | null;
  reel: string | null;
  day: string | null;
  made?: string;
  /** What the studio starts with. It is written down the first time somebody changes it. */
  usual?: boolean;
}
export interface List {
  what: string;
  today: string;
  items: Thing[];
}
type Fields = Record<string, unknown>;

export interface Stay {
  from: string;
  to: string;
  why?: string;
}
/** A person, a place, or gear. */
export interface BookThing extends Thing {
  kind: "person" | "place" | "gear";
  name: string;
  role?: string;
  phone?: string;
  email?: string;
  contact?: string;
  ig?: string;
  link?: string;
  map?: string;
  city?: string;
  address?: string;
  from?: string;
  count?: number;
  price?: number;
  per?: Per;
  rating?: number;
  light?: string;
  tags?: string[];
  note?: string;
  /** A small square, and the ids of the full pictures. */
  photo?: string;
  photos?: string[];
  busy?: Stay[];
  // Somebody: what they are, and what a filter asks.
  is?: string[];
  gender?: string;
  age?: string;
  speaks?: string[];
  craft?: string[];
  height?: number;
  sizes?: string;
  /** How many people follow them. */
  reach?: number;
  /** What we may do with what they film. */
  rights?: string;
  // A place.
  type?: string;
  has?: string[];
  size?: string;
  hours?: string;
  rules?: string;
  /** Where to see what they did. */
  works?: string[];
  stand?: string;
  /** A picture that stands somewhere else on the web. */
  pic?: string;
  /** The rental house a piece of gear comes from. */
  house?: string;
}
export const PER = ["hour", "half", "day", "shoot", "week", "item"] as const;
export type Per = (typeof PER)[number];
export interface Book extends List {
  items: BookThing[];
  /** The days they are on a shoot. */
  shoots: { who: string; day: string; shoot: string }[];
}

// ---------- what was pressed, before the server has answered ----------
interface Press {
  p_what: string;
  p_on: string;
  p_data: Fields;
}
/** An undo carries what it puts back, as the press that would do it. */
const things = (waiting: readonly Parcel[]): Press[] =>
  waiting.flatMap((p) => {
    if (p.door !== "next_press") return [];
    const { p_what, p_on, p_data } = p.args as unknown as Press;
    if (p_what === "undo" && p_data.thing)
      return [{ p_what: "item", p_on: String(p_data.thing), p_data: p_data.back as Fields }];
    return /^item|^ask_answer$/.test(p_what) ? [{ p_what, p_on, p_data }] : [];
  });
const OWN = new Set(["id", "kind", "brand", "month", "reel", "day"]);
const merged = (had: Thing | undefined, id: string, d: Fields): Thing =>
  Object.fromEntries(
    Object.entries({ brand: null, month: null, reel: null, day: null, ...had, ...d, id }).filter(
      ([k, v]) => OWN.has(k) || (v !== null && v !== undefined && v !== ""),
    ),
  ) as unknown as Thing;

/** Which kinds stand in which list, so a new thing shows in its own. */
const KINDS: Record<string, string[]> = {
  book: ["person", "place", "gear"],
  money: ["line", "doc", "plan", "rate", "studio"],
  tasks: ["task"],
  results: ["result", "report"],
  formats: ["format"],
};

/** The page of a brand holds one thing, with the id of the brand. */
const isIn = (what: string, id: string, kind: string) =>
  what === `brand ${id}` ? kind === "brand" : !!KINDS[what]?.includes(kind);

export function overList<T extends List>(list: T, waiting: readonly Parcel[]): T {
  let { items } = list;
  for (const { p_what, p_on, p_data } of things(waiting)) {
    const had = items.find((x) => x.id === p_on);
    if (p_what === "item_drop" || (p_what === "item" && p_data.gone))
      items = items.filter((x) => x.id !== p_on);
    else if (p_what === "item" && had)
      items = items.map((x) => (x === had ? merged(x, p_on, p_data) : x));
    else if (p_what === "item" && isIn(list.what, p_on, String(p_data.kind)))
      items = [...items, merged(undefined, p_on, p_data)];
  }
  const now = items === list.items ? list : { ...list, items };
  return "payments" in now ? overPayments(now, waiting) : now;
}
/** A client's payment that just arrived, or didn't. */
function overPayments<T extends List>(list: T, waiting: readonly Parcel[]): T {
  let { payments } = list as unknown as { payments: { id: string; paid: string | null }[] };
  for (const p of waiting) {
    const { p_what, p_on } = p.args as unknown as Press;
    if (p.door !== "next_press" || (p_what !== "paid" && p_what !== "unpaid")) continue;
    const paid = p_what === "paid" ? list.today : null;
    payments = payments.map((x) => (x.id === p_on ? { ...x, paid } : x));
  }
  return { ...list, payments };
}
type Name = { id: string; kind: BookThing["kind"]; name: string; role?: string };
export function overBook(book: Name[], waiting: readonly Parcel[]): Name[] {
  for (const { p_what, p_on, p_data: d } of things(waiting)) {
    const had = book.find((x) => x.id === p_on);
    if (p_what === "item_drop" || (p_what === "item" && d.gone))
      book = book.filter((x) => x !== had);
    else if (p_what === "item" && (had || KINDS.book!.includes(String(d.kind)))) {
      const { name = had?.name ?? "", role = had?.role, kind = had?.kind } = d as Partial<Name>;
      const now = { id: p_on, kind: kind!, name, ...(role && { role }) };
      book = had ? book.map((x) => (x === had ? now : x)) : [...book, now];
    }
  }
  return book;
}
/** The answers a client just gave, and the questions Gecko just took back. */
export function overAsks<T extends { id: string }>(
  asks: T[],
  waiting: readonly Parcel[],
  me: string,
): T[] {
  for (const { p_what, p_on, p_data: d } of things(waiting)) {
    if (p_what === "item_drop") asks = asks.filter((x) => x.id !== p_on);
    if (p_what === "ask_answer")
      asks = asks.map((x) =>
        x.id === p_on ? { ...x, state: d.state, answer: d.answer || undefined, by: me } : x,
      );
    if (p_what === "item" && "state" in d)
      asks = asks.map((x) => (x.id === p_on ? { ...x, state: d.state ?? undefined } : x));
  }
  return asks;
}

// ---------- pressing ----------
/** One list, kept fresh while it is on the screen. `on`: whether this person may read it at all. */
export function useList<T extends List>(what: string, on = true) {
  const { store, state } = useApp();
  useEffect(() => (on ? store.look(`list ${what}`) : undefined), [store, what, on]);
  return { store, list: store.list<T>(what), copy: state.lists[what] };
}

const same = (a: unknown, b: unknown) =>
  (a ?? null) === (b ?? null) || JSON.stringify(a ?? null) === JSON.stringify(b ?? null);
/** Writes a thing down. Only what is different goes, so two people on one page don't write over each other. */
export function putThing(
  store: Store,
  {
    id = crypto.randomUUID(),
    was,
    kind,
    data,
  }: {
    id?: string;
    kind: string;
    was?: object;
    data: Fields;
  },
  toast?: string,
  name?: string,
): string {
  const old = (was ?? {}) as Fields;
  const patch = Object.fromEntries(
    Object.entries(data)
      .filter(([k, v]) => !same(v === "" ? null : v, old[k]))
      .map(([k, v]) => [k, v === "" || v === undefined ? null : v]),
  );
  if (was && !Object.keys(patch).length) return id;
  if (old.usual) {
    // Nobody wrote it down before: all of it goes, and taking it back writes the old one.
    const whole = { ...old, kind, usual: null };
    store.press("item", id, { ...whole, ...patch });
    if (toast) store.say(`studio.${toast}`, name, () => void store.press("item", id, whole));
    return id;
  }
  const { id: press } = store.press("item", id, was ? patch : { ...patch, kind });
  const back = was
    ? Object.fromEntries(Object.keys(patch).map((k) => [k, old[k] ?? null]))
    : { gone: true };
  const undo = () => void store.press("undo", press, { thing: id, back });
  if (toast) store.say(`studio.${toast}`, name, undo);
  return id;
}
export function dropThing(store: Store, t: Thing, name: string, toast = "aside") {
  if (t.usual) store.press("item", t.id, { ...t, usual: null });
  const { id: press } = store.press("item_drop", t.id);
  store.say(
    `studio.${toast}`,
    name,
    () => void store.press("undo", press, { thing: t.id, back: { ...t } }),
  );
}

/** Is this person or this place taken on a day, and by what? */
export function takenOn(book: Pick<Book, "shoots">, t: BookThing, day: string): Stay | null {
  const stay = t.busy?.find((b) => b.from <= day && day <= b.to);
  if (stay) return stay;
  const shoot = book.shoots.some((s) => s.who === t.id && s.day === day);
  return shoot ? { from: day, to: day } : null;
}
