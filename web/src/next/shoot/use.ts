import { useEffect } from "react";
import { useApp } from "../base/context";
import type { Store } from "../data/store";
import { useWords } from "../words";
import type { Day, Shot, Thing } from "./day";

export function useDay(id: string) {
  const { store, state } = useApp();
  useEffect(() => store.look(`day ${id}`), [store, id]);
  return { store, day: store.day(id), copy: state.days[id] };
}

type Back = { what: string; data: Record<string, unknown> };
/** One press about a day, with what would take it back. The undo shows at once, with or without signal. */
export function dayPress(
  store: Store,
  day: string,
  what: string,
  data: Record<string, unknown>,
  back?: Back | ((press: string) => Back),
  toast?: string,
) {
  const { id } = store.press(what, day, data);
  const undo = back && {
    go: () =>
      void store.press("undo", id, { day, back: typeof back === "function" ? back(id) : back }),
  };
  if (toast) store.say(`shoots.${toast}`, undefined, undo?.go);
  return { id, undo: undo?.go };
}
export const putThing = (
  store: Store,
  day: string,
  t: Partial<Thing>,
  before?: Thing,
  tell = true,
) =>
  dayPress(
    store,
    day,
    "day_thing",
    { ...t },
    { what: "day_thing", data: before ? { ...before } : { ...t, gone: true } },
    tell ? "thingSaved" : undefined,
  );
export const dropThing = (store: Store, day: string, t: Thing) =>
  dayPress(
    store,
    day,
    "day_thing",
    { ...t, gone: true },
    { what: "day_thing", data: { ...t } },
    "thingGone",
  );
/** After the last one of its kind. */
export const nextPos = (d: Day, kind: Thing["kind"]) =>
  Math.max(0, ...d.things.filter((t) => t.kind === kind).map((t) => t.pos)) + 1;

export const minText = (n: number) => {
  const m = Math.max(0, Math.round(n));
  return m < 60
    ? `${m} min`
    : `${Math.floor(m / 60)} h${m % 60 ? ` ${String(m % 60).padStart(2, "0")}` : ""}`;
};
export const clock = (t: number | string) => {
  const d = new Date(t);
  return `${String(d.getHours()).padStart(2, "0")}:${String(d.getMinutes()).padStart(2, "0")}`;
};
const mins = (t: string) => Number(t.slice(0, 2)) * 60 + Number(t.slice(3, 5));
/** How long the day is, or nothing when one of the hours is missing. A wrap after midnight is the next day. */
export const dayLength = (d: Pick<Day, "at" | "until">) =>
  d.at && d.until ? (mins(d.until) - mins(d.at) + 1440) % 1440 : null;

export const mapOf = (d: Pick<Day, "map" | "address" | "place">) =>
  d.map ||
  (d.address || d.place
    ? `https://www.google.com/maps/search/?api=1&query=${encodeURIComponent([d.place, d.address].filter(Boolean).join(", "))}`
    : "");
const digits = (phone: string) => phone.replace(/\D/g, "").replace(/^(\d{8})$/, "216$1");
export const whatsapp = (phone: string) => `https://wa.me/${digits(phone)}`;

/** What stands under a shot: how it is filmed, in a few words. */
export function useHow() {
  const w = useWords();
  return (s: Shot, where = true) =>
    [
      where && s.where,
      s.about.size && w.write.size[s.about.size as "wide"],
      s.about.lens && w.write.mm(s.about.lens),
      s.about.cam && w.write.cam[s.about.cam as "locked"],
      s.about.light && w.write.light[s.about.light as "lamp"],
      ...(s.about.who ?? []),
      ...(s.about.bring ?? []),
      s.about.nice && w.shoots.nice,
    ]
      .filter(Boolean)
      .join(", ");
}
export function useNameOf() {
  const w = useWords();
  return (s: Shot) => s.see || s.reel?.title.trim() || w.shoots.whole;
}
/** A small thing this device remembers, or nothing in a private window. */
export const memo = {
  get(key: string) {
    try {
      return localStorage.getItem(key);
    } catch {
      return null;
    }
  },
  set(key: string, value: string) {
    try {
      localStorage.setItem(key, value);
    } catch {
      // it lasts as long as the page
    }
  },
};
