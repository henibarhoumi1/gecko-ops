import { shares, type Day } from "../shoot/day";
import type { List, Per, Thing } from "./things";

export const CATS = [
  ...(["shoot", "edit", "crew", "place", "gear", "travel"] as const),
  ...(["food", "props", "app", "ads", "office", "other"] as const),
];
export const HOWS = ["cash", "transfer", "cheque", "card", "other"] as const;
export type Cat = (typeof CATS)[number];
export type How = (typeof HOWS)[number];

/** Something that came in or went out, or will. Its day is when it is due. */
export interface Line extends Thing {
  kind: "line";
  dir: "in" | "out";
  label: string;
  amount: number;
  paid?: string;
  who?: string;
  book?: string;
  /** The cost of a shoot that it pays. */
  cost?: string;
  cat?: Cat;
  how?: How;
  ref?: string;
  receipt?: string;
  note?: string;
}
export interface PaperLine {
  label: string;
  detail?: string;
  qty: number;
  unit: number;
}
export interface Cost {
  label: string;
  amount: number;
}
/** A quote or an invoice. Until it has a number it is a draft. */
export interface Paper extends Thing {
  kind: "doc";
  type: "quote" | "invoice";
  lang: "fr" | "en";
  number?: string;
  state?: "sent" | "yes" | "no" | "void";
  title: string;
  to: string;
  address?: string;
  contact?: string;
  intro?: string;
  lines?: PaperLine[];
  less?: number;
  more?: Cost[];
  until?: string;
  inside?: string;
  outside?: string;
  terms?: string;
  seller?: string;
  paid?: string;
  /** The month's payment that it asks for. */
  money?: string;
  /** What the job costs. Never on the paper. */
  costs?: Cost[];
  note?: string;
}
export interface Plan extends Thing {
  kind: "plan";
  name: string;
  name_fr?: string;
  words?: string;
  words_fr?: string;
  price: number;
  deposit?: number;
  reels?: number;
}
export interface Rate extends Thing {
  kind: "rate";
  label: string;
  amount: number;
  per?: Extract<Per, "day" | "shoot"> | "reel" | "month";
}
export interface Rules extends Thing {
  kind: "studio";
  goal?: number;
  days?: number;
  valid?: number;
  seller?: string;
  seller_en?: string;
  terms?: string;
  terms_en?: string;
}
/** What a client pays for their month. */
export interface Pay {
  id: string;
  month: string;
  brand: string;
  name: string;
  label: string;
  amount: number;
  paid: string | null;
  made: string;
  /** It can be asked for already. */
  now: boolean;
}
export interface ShootCost {
  id: string;
  day: string;
  title: string;
  split: "even" | "reels";
  costs: { id: string; label: string; amount: number; brand: string | null }[];
  months: { month: string; brand: string; n: number }[];
}
export interface Money extends List {
  items: (Line | Paper | Plan | Rate | Rules)[];
  next: { invoice: string; quote: string };
  payments: Pay[];
  shoots: ShootCost[];
}

const of =
  <K extends Money["items"][number]["kind"]>(kind: K) =>
  (m: Money) =>
    m.items.filter((x): x is Extract<Money["items"][number], { kind: K }> => x.kind === kind);
export const linesOf = of("line");
export const papersOf = of("doc");
export const plansOf = of("plan");
export const ratesOf = of("rate");
export const rulesOf = (m: Money) => of("studio")(m)[0];

/** To the millime, so a hundred small amounts still add up. */
const mil = (n: number) => Math.round(n * 1000);
export const sum = (all: readonly number[]) => all.reduce((a, n) => a + mil(n), 0) / 1000;
const raw = (p: Pick<Paper, "lines">) => (p.lines ?? []).reduce((n, l) => n + l.qty * l.unit, 0);
export const linesTotal = (p: Pick<Paper, "lines">) => sum([raw(p)]);
export const totalOf = (p: Pick<Paper, "lines" | "less" | "more">) =>
  sum([raw(p) - (p.less ?? 0) + (p.more ?? []).reduce((n, x) => n + x.amount, 0)]);

const later = (day: string, n: number) => {
  const d = new Date(`${day}T12:00:00Z`);
  d.setUTCDate(d.getUTCDate() + n);
  return d.toISOString().slice(0, 10);
};
/** An invoice that is asked for on its own. One that goes with a month's payment is that payment. */
const alone = (p: Paper) => p.type === "invoice" && !!p.number && p.state !== "void" && !p.money;

/** One amount, whatever wrote it down: a client's payment, an invoice, a line, or a cost of a shoot. */
export interface Move {
  id: string;
  from: "payment" | "paper" | "line" | "cost";
  dir: "in" | "out";
  /** What it is. A payment says "deposit", and the screen finds the word. */
  label: string;
  who?: string;
  brand: string | null;
  /** The name of the month it is for, and its id. */
  name?: string;
  month: string | null;
  amount: number;
  /** The day it moved, or the day it is due. */
  day: string;
  paid: boolean;
  cat?: Cat;
  how?: How;
  ref?: string;
  receipt?: string;
  number?: string;
  line?: Line;
}

/** Everything that moved, and everything that has to. */
export function movesOf(m: Money): Move[] {
  const days = rulesOf(m)?.days ?? 7;
  const papers = papersOf(m);
  const all: Move[] = [];
  for (const p of m.payments) {
    const paper = papers.find((d) => d.money === p.id && d.number && d.state !== "void");
    if (!p.paid && !p.now && !paper) continue; // the files aren't ready: nobody owes it yet
    all.push({
      ...{ id: p.id, from: "payment", dir: "in", label: p.label, brand: p.brand, name: p.name },
      ...{ month: p.month, amount: p.amount, paid: !!p.paid },
      day: p.paid ?? paper?.until ?? later(p.made.slice(0, 10), days),
      ...(paper && { number: paper.number }),
    });
  }
  for (const d of papers.filter(alone))
    all.push({
      ...{ id: d.id, from: "paper", dir: "in", label: d.title, who: d.to, brand: d.brand },
      ...{ month: d.month, amount: totalOf(d), paid: !!d.paid, number: d.number },
      day: d.paid ?? d.until ?? later(d.day!, days),
    });
  for (const l of linesOf(m))
    all.push({
      ...{ id: l.id, from: "line", dir: l.dir, label: l.label, who: l.who, brand: l.brand },
      ...{ month: l.month, amount: l.amount, paid: !!l.paid, cat: l.cat, how: l.how, ref: l.ref },
      ...{ receipt: l.receipt, line: l },
      day: l.paid ?? l.day ?? m.today,
    });
  const covered = new Set(linesOf(m).map((l) => l.cost));
  for (const s of m.shoots)
    for (const c of s.costs)
      if (!covered.has(c.id) && c.amount > 0)
        all.push({
          ...{ id: c.id, from: "cost", dir: "out", label: c.label, brand: c.brand, month: null },
          ...{ amount: c.amount, day: s.day, paid: false, cat: "shoot", name: s.title },
        });
  return all.sort((a, b) => a.day.localeCompare(b.day) || a.label.localeCompare(b.label));
}
/** Payments nobody owes yet: the second half of a price, until its files are ready. */
export const laterOf = (m: Money, brand?: string) => {
  const asked = new Set(movesOf(m).map((x) => x.id));
  return sum(
    m.payments
      .filter((p) => !p.paid && !asked.has(p.id) && (!brand || p.brand === brand))
      .map((p) => p.amount),
  );
};
/** Everything clients still have to pay, now or later. Every screen that says "to come" says this number. */
export const toCome = (m: Money, brand?: string) =>
  sum([
    laterOf(m, brand),
    ...movesOf(m)
      .filter((x) => x.dir === "in" && !x.paid && (!brand || x.brand === brand))
      .map((x) => x.amount),
  ]);
export const isLate = (x: Move, today: string) => !x.paid && x.day < today;

/** What moved in one month of the calendar, "2027-01", and what is still to come in it. */
export function monthOf(moves: readonly Move[], ym: string) {
  const here = moves.filter((x) => x.day.startsWith(ym) || (!x.paid && x.day < `${ym}-01`));
  const n = (dir: Move["dir"], paid: boolean) =>
    sum(here.filter((x) => x.dir === dir && x.paid === paid).map((x) => x.amount));
  const [into, out, owed, due] = [n("in", true), n("out", true), n("in", false), n("out", false)];
  return { in: into, out, kept: sum([into, -out]), owed, due, end: sum([into, owed, -out, -due]) };
}

/** What each month costs in shoots: its brand's share of the day, divided by its own reels. */
export function shootShare(m: Pick<Money, "shoots">, month: string): number {
  return sum(
    m.shoots.map((s) => {
      const at = s.months.find((x) => x.month === month);
      if (!at) return 0;
      const brands = [...new Set(s.months.map((x) => x.brand))];
      const day = {
        ...{ split: s.split, brands },
        things: s.costs.map((c) => ({ ...c, kind: "cost" })),
        script: s.months.flatMap((x) => Array.from({ length: x.n }, () => ({ brand: x.brand }))),
      } as unknown as Pick<Day, "things" | "script" | "split" | "brands">;
      const mine = shares(day).by.find((x) => x.brand === at.brand)?.amount ?? 0;
      const reels = s.months.filter((x) => x.brand === at.brand).reduce((n, x) => n + x.n, 0);
      return (mine * at.n) / reels;
    }),
  );
}
/** What a client's month leaves, once everything that was made for it is paid. */
export function leaves(m: Money, month: string) {
  const price = sum(m.payments.filter((p) => p.month === month).map((p) => p.amount));
  const more = movesOf(m).filter((x) => x.month === month && x.from !== "payment");
  const mine = (dir: Move["dir"]) =>
    sum(more.filter((x) => x.dir === dir && !x.line?.cost).map((x) => x.amount));
  const [extra, costs, shoot] = [mine("in"), mine("out"), shootShare(m, month)];
  return { price, extra, costs, shoot, left: sum([price, extra, -costs, -shoot]) };
}

// ---------- for the accountant ----------
/** A table a spreadsheet opens as it is. Nothing somebody wrote can run in it as a formula. */
export function csv(rows: readonly (readonly (string | number)[])[], lang: "fr" | "en"): string {
  const end = lang === "fr" ? ";" : ",";
  const cell = (x: string | number) => {
    if (typeof x === "number") return lang === "fr" ? String(x).replace(".", ",") : String(x);
    const safe = /^[=+\-@\t\r]/.test(x) ? `'${x}` : x;
    return /[";,\n\r]/.test(safe) ? `"${safe.replaceAll('"', '""')}"` : safe;
  };
  return `\ufeff${rows.map((r) => r.map(cell).join(end)).join("\r\n")}\r\n`;
}
export function saveFile(name: string, text: string, type = "text/csv") {
  const url = URL.createObjectURL(new Blob([text], { type: `${type};charset=utf-8` }));
  const a = Object.assign(document.createElement("a"), { href: url, download: name });
  a.click();
  setTimeout(() => URL.revokeObjectURL(url), 10_000);
}
