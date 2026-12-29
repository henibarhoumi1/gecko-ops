import type { Stage } from "../leads/leads";
import type { DayRow } from "../shoot/day";

export const KINDS = ["meeting", "shoot", "deadline", "delivery", "post", "other"] as const;
export interface DateRow {
  id: string;
  title: string;
  kind: (typeof KINDS)[number];
  day: string;
  at: string | null;
  brand: string | null;
  place: string;
  note: string;
  done: boolean;
}
export interface Calendar {
  today: string;
  dates: DateRow[];
  shoots: { month: string; brand: string; day: string; at: string | null; place: string }[];
  /** The days with a page of their own. For the founder and the producer. */
  days?: DayRow[];
  /** Videos somebody has to finish. */
  cuts: {
    id: string;
    month: string;
    brand: string;
    day: string;
    title: string;
    mine: boolean;
  }[];
  leads?: { id: string; name: string; day: string; stage: Stage }[];
  owed?: {
    month: string;
    brand: string;
    name: string;
    label: string;
    amount: number;
    opens: "shoot" | "files" | null;
  }[];
}

// Days are words like "2027-01-20", and are counted at noon in no time zone: no clock change ever moves one.
const at = (day: string) => new Date(`${day}T12:00:00Z`);
const text = (d: Date) => d.toISOString().slice(0, 10);
export const plus = (day: string, n: number) => {
  const d = at(day);
  d.setUTCDate(d.getUTCDate() + n);
  return text(d);
};
export const between = (a: string, b: string) => Math.round((+at(b) - +at(a)) / 864e5);
/** Here and now, on this device. */
export function here(now = new Date()): string {
  const two = (n: number) => String(n).padStart(2, "0");
  return `${now.getFullYear()}-${two(now.getMonth() + 1)}-${two(now.getDate())}`;
}
/** The weeks a month is drawn on, each from Monday to Sunday. */
export function weeks(month: string): string[][] {
  const first = `${month}-01`;
  const start = plus(first, -((at(first).getUTCDay() + 6) % 7));
  const all: string[][] = [];
  for (let d = start; d.slice(0, 7) <= month; d = plus(d, 7))
    all.push(Array.from({ length: 7 }, (_, i) => plus(d, i)));
  return all;
}
export const monthBy = (month: string, by: number) => {
  const [y, m] = month.split("-").map(Number) as [number, number];
  return text(new Date(Date.UTC(y, m - 1 + by, 1, 12))).slice(0, 7);
};
