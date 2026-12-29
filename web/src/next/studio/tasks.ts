import type { Store } from "../data/store";
import { between, plus } from "../day/day";
import { putThing, type List, type Thing } from "./things";

export const EVERY = ["day", "week", "two", "month"] as const;
export interface Task extends Thing {
  kind: "task";
  title: string;
  /** Somebody at Gecko. */
  who?: string;
  at?: string;
  /** The day it was done. */
  done?: string;
  by?: string;
  /** It comes back once it is done. */
  every?: (typeof EVERY)[number];
  last?: string;
  /** The message to a client that it was. */
  nudge?: string;
  note?: string;
  title_of?: string | null;
}
export interface Tasks extends List {
  items: Task[];
  me: string;
  people: { id: string; name: string; photo: string | null }[];
}

/** The same day of the next month, or its last day when it has fewer. */
const monthOn = (day: string) => {
  const [y, m, d] = day.split("-").map(Number) as [number, number, number];
  const last = new Date(Date.UTC(y, m + 1, 0)).getUTCDate();
  return new Date(Date.UTC(y, m, Math.min(d, last), 12)).toISOString().slice(0, 10);
};
/** When it comes back: its next day that isn't behind us. */
export function nextOf(t: Pick<Task, "every" | "day">, today: string): string {
  let day = t.day ?? today;
  do
    day =
      t.every === "month"
        ? monthOn(day)
        : plus(day, { day: 1, week: 7, two: 14 }[t.every as "day"] ?? 1);
  while (day <= today);
  return day;
}
/** Done, or not after all. One that comes back goes to its next day instead. */
export function tick(store: Store, t: Task, today: string) {
  const by = store.home()?.me?.name;
  if (t.every && !t.done) {
    const data = { day: nextOf(t, today), last: today };
    return putThing(store, { id: t.id, kind: "task", was: t, data }, "taskAgain", t.title);
  }
  const data = t.done ? { done: null, by: null } : { done: today, by };
  putThing(
    store,
    { id: t.id, kind: "task", was: t, data },
    t.done ? "taskNot" : "taskDone",
    t.title,
  );
}

export const GROUPS = ["late", "today", "soon", "later", "none"] as const;
export type Group = (typeof GROUPS)[number];
export const groupOf = (t: Pick<Task, "day">, today: string): Group => {
  if (!t.day) return "none";
  const n = between(today, t.day);
  return n < 0 ? "late" : n === 0 ? "today" : n <= 7 ? "soon" : "later";
};
export const isLateTask = (t: Task, today: string) => !t.done && groupOf(t, today) === "late";
/** By day, then by hour, then as they were written. */
export const byDay = (a: Task, b: Task) =>
  (a.day ?? "9").localeCompare(b.day ?? "9") || (a.at ?? "99").localeCompare(b.at ?? "99");
