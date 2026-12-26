import type { Role, Stand, Step } from "../data/types";

export interface Try {
  id: string;
  n: number;
  at: string;
  by: string;
  content: { file: string; seconds: number | null; changed: string };
  /** Why it isn't ready yet. Empty: nobody has looked. */
  back: string | null;
}
export interface Card {
  id: string;
  month: string;
  month_name: string;
  brand: string;
  kind: string;
  step: Step;
  stand: Stand;
  since: string;
  title: string;
  due: string | null;
  editor: string | null;
  started: string | null;
  /** This person may work on it. */
  mine: boolean;
  v: number | null;
  seconds: number | null;
  notes: number;
  final: boolean;
  try: Try | null;
}
export interface Board {
  today: string;
  people: { id: string; name: string; role: Role; photo: string | null }[];
  reels: Card[];
}
export const COLS = ["todo", "doing", "check", "change", "client", "ready", "done"] as const;
export type Col = (typeof COLS)[number];

/** Nobody drags a card: where it stands is what happened to it. */
export function colOf(c: Card): Col {
  if (c.step === "live" || (c.step === "ready" && c.final)) return "done";
  if (c.step === "ready") return "ready";
  if (c.stand === "sent") return "client";
  if (c.try && !c.try.back) return "check";
  if (c.stand === "change") return "change";
  return c.started || c.try ? "doing" : "todo";
}
