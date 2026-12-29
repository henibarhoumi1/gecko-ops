import type { formEn } from "../words/form";

/**
 * What Gecko asks a brand once they said yes. Short on purpose: the old sheet had sixty four questions, and nobody finished it.
 * None is required. An answer is stored under its id, and a picked one by its key, so it reads in either language.
 */
export type Answers = Record<string, string | string[]>;
export interface Question {
  id: string;
  /** line: one line. text: a few. one, some: pick from the words' own list. */
  as: "line" | "text" | "one" | "some";
  keys?: readonly string[];
}
const line = (id: string): Question => ({ id, as: "line" });
const text = (id: string): Question => ({ id, as: "text" });
const one = (id: string, ...keys: string[]): Question => ({ id, as: "one", keys });
const some = (id: string, ...keys: string[]): Question => ({ id, as: "some", keys });

const GROUPS = [
  {
    id: "brand",
    asks: [
      line("oneline"),
      text("story"),
      some("feel", ..."premium,warm,bold,fun,elegant,natural,modern,expert,local".split(",")),
      text("never"),
      line("pages"),
    ],
  },
  { id: "sell", asks: [text("products"), text("soon"), text("links")] },
  { id: "buyers", asks: [text("who"), text("asked"), text("said")] },
  {
    id: "reels",
    asks: [
      one("goal", "sales", "launch", "known", "messages", "visits"),
      text("ideas"),
      text("love"),
      some("faces", "founder", "team", "actors", "hands", "open"),
      some("tongue", "tunisian", "french", "english", "arabic", "silent"),
    ],
  },
  {
    id: "day",
    asks: [
      some("place", "yours", "home", "outside", "studio", "open"),
      line("address"),
      text("dates"),
      line("decides"),
      text("files"),
    ],
  },
] as const satisfies readonly { id: string; asks: Question[] }[];

/**
 * For a kitchen whose ideas are already agreed: what the shoot needs to know. Who bakes, at what time, and who says yes.
 */
const KITCHEN = [
  {
    id: "brand",
    asks: [
      text("story"),
      some("feel", ..."premium,warm,bold,fun,elegant,natural,modern,expert,local".split(",")),
      text("never"),
    ],
  },
  { id: "sell", asks: [text("products"), text("soon"), text("asked")] },
  {
    id: "kitchen",
    asks: [line("baker"), text("baking"), text("quiet"), line("address"), text("dates")],
  },
  {
    id: "camera",
    asks: [
      some("faces", "founder", "team", "hands", "open"),
      some("tongue", "tunisian", "french", "english", "silent"),
      text("love"),
    ],
  },
  {
    id: "post",
    asks: [
      one("collab", "yes", "talk", "no"),
      some("stories", "you", "us", "no"),
      line("orders"),
      line("decides"),
      text("files"),
    ],
  },
] as const satisfies readonly { id: string; asks: Question[] }[];

/** Which questions a brand gets. */
export type Kind = "brand" | "kitchen";
type Group = { id: keyof typeof formEn.group; asks: readonly Question[] };
export const SHEETS: Record<Kind, readonly Group[]> = { brand: GROUPS, kitchen: KITCHEN };
export const asked = (kind: Kind = "brand"): readonly Question[] =>
  SHEETS[kind].flatMap((g) => g.asks);
export const has = (a: string | string[] | undefined) =>
  Array.isArray(a) ? a.length > 0 : !!a?.trim();
export const answered = (a: Answers, kind?: Kind) => asked(kind).filter((q) => has(a[q.id])).length;

/** What was typed and has not reached Gecko yet stays on this device: a closed page or a dead signal loses nothing. */
const KEY = "gecko-form-";
export function unsent(code: string): Answers | null {
  try {
    return JSON.parse(localStorage.getItem(KEY + code) ?? "null") as Answers | null;
  } catch {
    return null;
  }
}
export function keepUnsent(code: string, answers: Answers | null): void {
  try {
    if (answers) localStorage.setItem(KEY + code, JSON.stringify(answers));
    else localStorage.removeItem(KEY + code);
  } catch {
    // Private browsing: it is still on the page, and is sent as they type.
  }
}
