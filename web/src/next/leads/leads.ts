import { useCallback, useEffect, useRef, useState } from "react";
import { Offline, Refused } from "../data/wire";
import { useApp } from "../base/context";

export type Stage =
  "found" | "ready" | "waiting" | "answered" | "meeting" | "proposal" | "won" | "lost";
export const STAGES: Stage[] = [
  ...(["answered", "meeting", "proposal", "waiting", "ready", "found", "won", "lost"] as const),
];
export interface Message {
  fr?: string;
  tn?: string;
  en?: string;
  due?: string | null;
  after?: number;
  attach?: string;
  note?: string;
  subject?: string;
}
export interface LeadRow {
  id: string;
  name: string;
  kind: "brand" | "partner";
  niche: string;
  area: string;
  phone: string;
  email: string;
  ig: string;
  offer: string;
  rank: "A" | "B" | "C" | null;
  fit: number | null;
  stage: Stage;
  step: number;
  steps: number;
  due: string | null;
  /** "website" when they wrote to us there. */
  source?: string;
  moved_at: string;
}
/** What the website brought, and who looked at it. */
export interface Web {
  today: number;
  week: number;
  talks: number;
  came: number;
  waiting: number;
}
export interface Lead extends LeadRow {
  site: string;
  who: string;
  why: string;
  idea: string;
  care: string;
  words: Message[];
  more: { title: string; off?: boolean; words: Message[] }[];
  facts: { what: string; text?: string; link?: string }[];
  rev: number;
  offers: { id: string; code: string; title: string; seen: number; yes_at: string | null }[];
  log: { id: string; at: string; what: string; text: string; who: string; undone: boolean }[];
}
export interface Leads {
  today: string;
  leads: LeadRow[];
  claude: { id: string; at: string; used_at: string | null } | null;
}

/** Tunisia's eight digits, or a whole number from elsewhere. */
export function digits(phone: string): string {
  const n = phone.split(/[/,(]/)[0]!.replace(/\D/g, "").replace(/^00/, "");
  return n.length === 8 ? `216${n}` : n;
}
/** WhatsApp lives on mobiles. A Tunisian landline starts with 3, 7 or 8. */
export const isMobile = (phone: string) => !/^216[378]/.test(digits(phone));
export const instagram = (ig: string) =>
  /^https?:/.test(ig) ? ig : `https://www.instagram.com/${ig.replace(/^@/, "").trim()}/`;

/** Something asked from the server, and asked again when a lead moves, wherever it was moved. */
export function useAsked<T>(
  door:
    null | "next_leads" | "next_lead" | "next_calendar" | "next_board" | "next_papers" | "next_web",
  args?: Record<string, unknown>,
) {
  const { store, state } = useApp();
  const key = JSON.stringify(args ?? null);
  const [got, setGot] = useState<{ key: string; value?: T; trouble?: string }>();
  const turn = useRef(0);
  const again = useCallback(async () => {
    if (!door) return;
    const mine = ++turn.current;
    try {
      const value = await store.wire.call<T>(door, JSON.parse(key) ?? undefined);
      if (mine === turn.current) setGot({ key, value });
    } catch (e) {
      const trouble = e instanceof Offline ? "offline" : e instanceof Refused ? e.code : "broken";
      if (mine === turn.current)
        setGot((had) => ({ key, trouble, value: had?.key === key ? had.value : undefined }));
    }
  }, [store, door, key]);
  useEffect(() => {
    const ask = () => void again();
    ask();
    const off = store.wire.hear("g:leads:gecko", ask, () => {});
    window.addEventListener("online", ask);
    window.addEventListener("focus", ask);
    return () => {
      off();
      window.removeEventListener("online", ask);
      window.removeEventListener("focus", ask);
    };
  }, [again, store]);
  // Something moved for a brand: what was read off its reels may have, too.
  const beat = state.home?.value?.brands.map((b) => b.n).join() ?? "";
  const heard = useRef(beat);
  useEffect(() => {
    if (heard.current === beat) return;
    heard.current = beat;
    if (door === "next_calendar" || door === "next_board" || door === "next_papers") void again();
  }, [beat, door, again]);
  const now = got?.key === key ? got : undefined;
  return { value: now?.value, trouble: now?.trouble, again };
}

/** A file of leads: {"leads": [...]}, or the list by itself. */
export function readList(text: string): Record<string, unknown>[] | null {
  try {
    const x = JSON.parse(text) as unknown;
    const list = Array.isArray(x) ? x : (x as { leads?: unknown }).leads;
    if (!Array.isArray(list) || !list.length) return null;
    return list.every((l) => typeof (l as { name?: unknown } | null)?.name === "string")
      ? (list as Record<string, unknown>[])
      : null;
  } catch {
    return null;
  }
}
