import { plus } from "../day/day";
import type { List, Thing } from "./things";

export const NUMBERS = [
  "views",
  "reach",
  "likes",
  "comments",
  "saves",
  "shares",
  "follows",
] as const;
export type Metric = (typeof NUMBERS)[number];
export const WHERE = ["instagram", "tiktok", "facebook", "youtube", "other"] as const;
export type Numbers = Partial<Record<Metric, number>>;

/** What one reel did, so many days after it went online. */
export interface Result extends Numbers {
  id: string;
  reel: string | null;
  /** The day it went online, when that isn't the day somebody pressed it. */
  day?: string | null;
  at: "7" | "30";
  hook?: "a" | "b";
  where?: (typeof WHERE)[number];
  watch?: number;
  link?: string;
  note?: string;
}
/** What Gecko says about a month, and the day its client could read it. */
export interface Report {
  words?: string;
  next?: string;
  given?: string;
}
export interface OnlineReel {
  id: string;
  month: string;
  month_name: string;
  brand: string;
  kind: "reel" | "carousel" | "photos";
  format: string | null;
  day: string;
  title: string;
  hooks: string[];
  /** It has a second start. */
  two: boolean;
}
export type ResultThing = Thing & Result & { kind: "result" };
export type ReportThing = Thing & Report & { kind: "report" };
export interface Results extends List {
  items: (ResultThing | ReportThing)[];
  reels: OnlineReel[];
}
export const numbersOf = (l: Results) =>
  l.items.filter((x): x is ResultThing => x.kind === "result");
export const reportOf = (l: Results, month: string) =>
  l.items.find((x): x is ReportThing => x.kind === "report" && x.id === month);

// ---------- reading ----------
/** Everything a reel did at one age, wherever it was posted. */
export function didAt(all: readonly Result[], reel: string, at: "7" | "30", hook?: "a" | "b") {
  const these = all.filter(
    (x) => x.reel === reel && x.at === at && (!hook || (x.hook ?? "a") === hook),
  );
  if (!these.length) return null;
  const out: Numbers = {};
  for (const k of NUMBERS)
    for (const x of these) if (x[k] !== undefined) out[k] = (out[k] ?? 0) + x[k];
  return out;
}
/** The oldest look we have: thirty days, or seven while it is young. */
export function latest(all: readonly Result[], reel: string) {
  for (const at of ["30", "7"] as const) {
    const did = didAt(all, reel, at);
    if (did) return { at, ...did };
  }
  return null;
}
/** Two starts, the same age, both counted: one of them held more people. */
export function winner(all: readonly Result[], reel: string) {
  for (const at of ["30", "7"] as const) {
    const a = didAt(all, reel, at, "a")?.views;
    const b = didAt(all, reel, at, "b")?.views;
    const both = all.some((x) => x.reel === reel && x.at === at && x.hook === "b");
    if (both && a !== undefined && b !== undefined && a !== b)
      return { at, hook: a > b ? ("a" as const) : ("b" as const), a, b };
  }
  return null;
}
export const typical = (all: readonly number[]) => {
  const x = [...all].sort((a, b) => a - b);
  const i = Math.floor(x.length / 2);
  return x.length % 2 ? x[i]! : Math.round((x[i - 1]! + x[i]!) / 2);
};
/** Which reels are old enough to be counted and haven't been. */
export function toCount(l: Results) {
  const all = numbersOf(l);
  return l.reels.flatMap((r): { reel: OnlineReel; at: "7" | "30" }[] => {
    const day = all.find((x) => x.reel === r.id && x.day)?.day ?? r.day;
    const has = (at: "7" | "30") => all.some((x) => x.reel === r.id && x.at === at);
    // After thirty days nobody can count the seventh any more.
    if (plus(day, 30) <= l.today) return has("30") ? [] : [{ reel: r, at: "30" }];
    return plus(day, 7) <= l.today && !has("7") ? [{ reel: r, at: "7" }] : [];
  });
}
/** What each format did, by the reels that used it. */
export function byFormat(l: Results) {
  const all = numbersOf(l);
  const by = new Map<string, number[]>();
  for (const r of l.reels) {
    const views = latest(all, r.id)?.views;
    if (r.format && views !== undefined) by.set(r.format, [...(by.get(r.format) ?? []), views]);
  }
  return [...by]
    .map(([format, views]) => ({ format, n: views.length, views: typical(views) }))
    .sort((a, b) => b.views - a.views);
}
/** The first lines that held the most people. With two starts, each has its own number. */
export function byHook(l: Results) {
  const all = numbersOf(l);
  return l.reels
    .flatMap((r) => {
      const at = latest(all, r.id)?.at;
      if (!at) return [];
      const two = all.some((x) => x.reel === r.id && x.hook === "b");
      return (two ? (["a", "b"] as const) : ([undefined] as const)).flatMap((hook) => {
        const text = r.hooks[hook === "b" ? 1 : 0];
        const views = didAt(all, r.id, at, hook)?.views;
        return text && views !== undefined
          ? [{ key: r.id + (hook ?? ""), text, views, reel: r }]
          : [];
      });
    })
    .sort((a, b) => b.views - a.views);
}
/** A month added up. It always says how many reels it was counted on. */
export function total(all: readonly Result[], reels: readonly string[]) {
  const did = reels.flatMap((r) => latest(all, r) ?? []);
  const out: Numbers = {};
  for (const k of NUMBERS)
    for (const x of did) if (x[k] !== undefined) out[k] = (out[k] ?? 0) + x[k];
  return { n: did.length, ...out };
}

// ---------- pasting ----------
const NAMES: [Metric, RegExp][] = [
  ["views", /vues?|views?|plays?|lectures?|مشاهد(?:ة|ات)/],
  ["reach", /comptes? touchés?|accounts? reached|reach|couverture|personnes touchées/],
  ["likes", /j['’]aime|likes?|إعجاب(?:ات)?/],
  ["comments", /commentaires?|comments?|تعليق(?:ات)?/],
  ["saves", /enregistrements?|enregistré(?:e)?s?|sauvegardes?|saves?|saved|حفظ/],
  ["shares", /partages?|shares?|reposts?|مشارك(?:ة|ات)/],
  ["follows", /abonnements?|abonnés?|nouveaux abonnés|follow(?:er)?s?|متابع(?:ون|ين|ات)?/],
];
const number = (s: string): number | null => {
  const m = /^(\d[\d\s\u00a0\u202f.,]*)\s*(k|m|mille|million)?$/i.exec(s.trim());
  if (!m) return null;
  const by = { k: 1e3, mille: 1e3, m: 1e6, million: 1e6 }[m[2]?.toLowerCase() ?? ""];
  const raw = m[1]!.replace(/[\s\u00a0\u202f]/g, "");
  if (by) return Math.round(Number(raw.replace(",", ".")) * by);
  return Number(raw.replace(/[.,]/g, ""));
};
/** The numbers out of anything somebody copied: "12,3 k vues", or "Views" on one line and 12 345 under it. */
export function readNumbers(text: string): Numbers {
  const found: { at: number; k?: Metric; n?: number }[] = [];
  let rest = text.toLowerCase();
  for (const [k, name] of NAMES)
    rest = rest.replace(new RegExp(name.source, "g"), (hit, ...more) => {
      const at = more.find((x) => typeof x === "number") as number;
      found.push({ at, k });
      return " ".repeat(hit.length).replace(/ /g, "_");
    });
  // Not a length of time, nor a part of a hundred.
  const figures =
    /(?<![\d:.,])\d{1,3}(?:[ \u00a0\u202f.,]\d{3})+(?!\d)(?:\s?[km]\b)?|(?<![\d:])\d+(?:[.,]\d+)?(?:\s?(?:k|m|mille|million)\b)?/g;
  for (const m of rest.matchAll(figures)) {
    const after = rest.slice(m.index + m[0].length);
    if (/^\s?(%|:|s\b|sec|min|h\b)/.test(after)) continue;
    const n = number(m[0]);
    if (n !== null) found.push({ at: m.index, n });
  }
  found.sort((a, b) => a.at - b.at);
  const out: Numbers = {};
  const nameFirst = found[0]?.k !== undefined;
  found.forEach((x, i) => {
    const other = found[i + 1];
    const [k, n] = nameFirst ? [x.k, other?.n] : [other?.k, x.n];
    if (k && n !== undefined && out[k] === undefined) out[k] = n;
  });
  return out;
}
