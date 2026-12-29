import type { Book, BookThing } from "./things";
import { takenOn } from "./things";

export const IS = ["model", "actor", "ugc", "voice", "host", "extra", "crew"] as const;
export const GENDER = ["woman", "man", "other"] as const;
export const AGE = ["kid", "teen", "18", "25", "35", "45", "60"] as const;
export const SPEAKS = [
  ...(["tunisian", "french", "english", "arabic"] as const),
  ...(["italian", "german", "spanish"] as const),
];
export const CRAFT = [
  ...(["camera", "direct", "edit", "light", "sound", "makeup", "hair"] as const),
  ...(["style", "photo", "design", "motion", "drone", "assist", "write"] as const),
];
export const TYPE = [
  ...(["studio", "home", "shop", "cafe", "restaurant"] as const),
  ...(["outdoor", "office", "rental", "other"] as const),
];
export const HAS = [
  ...(["daylight", "kitchen", "white", "green", "makeup", "parking"] as const),
  ...(["quiet", "power", "garden", "sea", "lift", "wifi"] as const),
];
export const STAND = ["new", "talking", "ready", "no"] as const;

/** The pages of the book. Somebody who is two things stands on two of them. */
export const PAGES = ["models", "ugc", "crew", "studios", "locations", "gear"] as const;
export type Page = (typeof PAGES)[number];
const FACES = ["model", "actor", "voice", "host", "extra"];
export const isOn = (page: Page, x: BookThing): boolean => {
  if (page === "gear") return x.kind === "gear" || x.type === "rental";
  if (x.kind === "place")
    return page === "studios"
      ? x.type === "studio"
      : page === "locations" && x.type !== "studio" && x.type !== "rental";
  if (x.kind !== "person") return false;
  // Nobody said what they do yet: they wait where most people are looked for.
  if (!x.is?.length) return page === "models";
  if (page === "models") return x.is.some((i) => FACES.includes(i));
  return page === "ugc" ? x.is.includes("ugc") : page === "crew" && x.is.includes("crew");
};
/** What a new one is, from the page it was added on. */
export const START: Record<Page, Partial<BookThing>> = {
  models: { kind: "person", is: ["model"] },
  ugc: { kind: "person", is: ["ugc"] },
  crew: { kind: "person", is: ["crew"] },
  studios: { kind: "place", type: "studio" },
  locations: { kind: "place", type: "home" },
  gear: { kind: "gear" },
};
/** Somebody seen or heard in a video. */
export const onScreen = (x: Pick<BookThing, "kind" | "is">) =>
  x.kind === "person" && (!x.is?.length || x.is.some((i) => i !== "crew"));

// ---------- looking for somebody ----------
export type Facet = "is" | "gender" | "age" | "speaks" | "craft" | "type" | "has" | "city" | "tags";
export const FACETS: Record<Page, readonly Facet[]> = {
  models: ["gender", "age", "is", "speaks", "city", "tags"],
  ugc: ["gender", "age", "speaks", "city", "tags"],
  crew: ["craft", "city", "tags"],
  studios: ["has", "city", "tags"],
  locations: ["type", "has", "city", "tags"],
  gear: ["tags"],
};
const plain = (s: string) =>
  s
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .toLowerCase()
    .trim();
/** What somebody has under a name, as it is compared: "la marsa" and "La Marsa" are one city. */
export const valuesOf = (x: BookThing, f: Facet): string[] => {
  const v = x[f];
  const all = Array.isArray(v) ? v : v ? [v] : [];
  return f === "city" || f === "tags" ? all.map(plain) : all;
};
/** A city the way somebody wrote it, with its capitals and its accents if anybody took the time. */
export const cityName = (book: Pick<Book, "items">, v: string) => {
  const all = book.items.flatMap((x) => (x.city && plain(x.city) === v ? [x.city.trim()] : []));
  return all.find((c) => c !== c.toLowerCase()) ?? all[0];
};
export interface Filter {
  words?: string;
  day?: string;
  most?: number;
  least?: number;
  known?: boolean;
  todo?: boolean;
  at: Partial<Record<Facet, string>>;
}
/** What would make a card useful, and isn't on it yet. */
export function missing(x: BookThing) {
  const out: ("photo" | "phone" | "price" | "gender" | "age" | "is" | "city" | "address")[] = [];
  if (!x.photo && !x.pic) out.push("photo");
  if (!x.phone && !x.ig && !x.email) out.push("phone");
  if (x.price === undefined) out.push("price");
  if (x.kind === "person" && !x.is?.length) out.push("is");
  if (onScreen(x)) {
    if (!x.gender) out.push("gender");
    if (!x.age) out.push("age");
  }
  if (x.kind === "place" && !x.address && !x.map) out.push("address");
  return out;
}
/** The shoots behind us that somebody was on. */
export const worked = (book: Pick<Book, "shoots" | "today">, x: BookThing) =>
  book.shoots.filter((s) => s.who === x.id && s.day <= book.today);

export function fits(book: Pick<Book, "shoots" | "today">, x: BookThing, f: Filter, but?: Facet) {
  for (const [facet, want] of Object.entries(f.at) as [Facet, string][])
    if (want && facet !== but && !valuesOf(x, facet).includes(want)) return false;
  if (f.most !== undefined && !(x.price !== undefined && x.price <= f.most)) return false;
  if (f.least && !((x.rating ?? 0) >= f.least)) return false;
  if (f.known && !worked(book, x).length) return false;
  if (f.todo && !missing(x).length) return false;
  if (!f.words?.trim()) return true;
  const said = [x.name, x.role, x.city, x.from, x.note, x.address, ...(x.tags ?? [])];
  const all = plain(said.join(" "));
  return plain(f.words)
    .split(/\s+/)
    .every((w) => all.includes(w));
}
/** What there is to choose from, with how many it would leave. Nothing that leads to an empty page. */
export function choices(book: Book, page: Page, facet: Facet, f: Filter) {
  const n = new Map<string, number>();
  for (const x of book.items)
    if (isOn(page, x) && fits(book, x, f, facet))
      for (const v of new Set(valuesOf(x, facet))) n.set(v, (n.get(v) ?? 0) + 1);
  return n;
}
/** Whoever can come first, then whoever we know and liked. Somebody we don't call stands last. */
export function inOrder(book: Book, all: readonly BookThing[], day?: string) {
  const rank = (x: BookThing) =>
    (day && takenOn(book, x, day) ? -100 : 0) +
    (x.stand === "no" ? -50 : x.stand === "ready" ? 2 : 0) +
    (x.rating ?? 2.5) * 2 +
    Math.min(worked(book, x).length, 5) -
    missing(x).length / 4;
  return [...all].sort((a, b) => rank(b) - rank(a) || a.name.localeCompare(b.name));
}

/** The same person twice: one number, one account, or one name. */
export function twin(items: readonly BookThing[], x: Partial<BookThing>, id?: string) {
  const phone = (p?: string) => (p ?? "").replace(/\D/g, "").slice(-8);
  const handle = (ig?: string) =>
    plain(ig ?? "")
      .replace(/^https?:\/\/(www\.)?instagram\.com\//, "")
      .replace(/^@|[/?].*$/g, "");
  return items.find((y) => {
    if (y.id === id || y.kind !== x.kind) return false;
    if (phone(x.phone).length >= 6 && phone(x.phone) === phone(y.phone)) return true;
    if (handle(x.ig).length > 2 && handle(x.ig) === handle(y.ig)) return true;
    return plain(x.name ?? "").length > 3 && plain(x.name ?? "") === plain(y.name);
  });
}
