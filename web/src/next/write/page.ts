import type { About, GivenLine, Kind } from "../data/types";
import { md5 } from "./md5";

/** A line as the screen holds it. */
export interface PageLine extends GivenLine {
  about: About;
}
export type ReelKind = "reel" | "carousel" | "photos";

export const KINDS: Record<ReelKind, Kind[]> = {
  reel: ["idea", "hook", "see", "say", "sound", "screen", "caption", "note"],
  carousel: ["idea", "slide", "see", "caption", "note"],
  photos: ["idea", "see", "note"],
};
/** Enter on an empty line walks on. At the end of the road, the next reel. */
export const NEXT: Record<ReelKind, Partial<Record<Kind, Kind>>> = {
  reel: {
    idea: "hook",
    hook: "see",
    see: "say",
    sound: "say",
    screen: "say",
    caption: "say",
    note: "say",
  },
  carousel: { idea: "slide", slide: "caption", see: "caption", note: "caption" },
  photos: { idea: "see", note: "see" },
};
const SCRIPT = new Set<Kind>(["see", "say", "screen", "slide"]);
export const hasScript = (kind: ReelKind, lines: readonly GivenLine[]) =>
  kind !== "photos" && lines.some((l) => SCRIPT.has(l.kind) && !blank(l.text));
// As the database trims: spaces only.
const blank = (text: string) => /^ *$/.test(text);

export type Scope = "idea" | "all";
/** The page as the other side would get it now: never a private line, never an empty one. */
export const shown = (lines: readonly GivenLine[], scope: Scope): GivenLine[] =>
  lines
    .filter(
      (l) =>
        l.kind !== "note" &&
        !blank(l.text) &&
        (scope === "all" || l.kind === "title" || l.kind === "idea" || l.kind === "hook"),
    )
    .map(({ id, kind, text }) => ({ id, kind, text }));
export const mark = (page: readonly GivenLine[]) =>
  md5(page.map((l) => `${l.kind}:${l.text}`).join("\n"));
/** It has a name and something under it. */
export const worthSending = (page: readonly GivenLine[]) =>
  page.length > 1 && page.some((l) => l.kind === "title");

/** The lines that differ, by id. A line that only moved isn't called changed: "order" says it once. */
export function changes(a: readonly GivenLine[], b: readonly GivenLine[]): Set<string> {
  const A = new Map(a.map((l) => [l.id, l]));
  const B = new Map(b.map((l) => [l.id, l]));
  const out = new Set<string>();
  for (const [id, l] of B) {
    const o = A.get(id);
    if (!o || o.text !== l.text || o.kind !== l.kind) out.add(id);
  }
  for (const id of A.keys()) if (!B.has(id)) out.add(id);
  const both = (x: readonly GivenLine[], y: Map<string, GivenLine>) =>
    x
      .filter((l) => y.has(l.id))
      .map((l) => l.id)
      .join();
  if (both(a, B) !== both(b, A)) out.add("order");
  return out;
}

export type Piece = [how: "same" | "out" | "in", words: string];
/** The words that went and the words that came. Mostly rewritten: the old line, then the new one. */
export function diffWords(a: string, b: string): Piece[] {
  const x = a.match(/\S+/g) ?? [];
  const y = b.match(/\S+/g) ?? [];
  const same = Array.from({ length: x.length + 1 }, () => new Array<number>(y.length + 1).fill(0));
  for (let i = x.length - 1; i >= 0; i--)
    for (let j = y.length - 1; j >= 0; j--)
      same[i]![j] =
        x[i] === y[j] ? same[i + 1]![j + 1]! + 1 : Math.max(same[i + 1]![j]!, same[i]![j + 1]!);
  const out: Piece[] = [];
  const add = (how: Piece[0], words: string[]) => {
    if (words.length) out.push([how, words.join(" ")]);
  };
  if (same[0]![0]! * 3 < Math.max(x.length, y.length)) {
    add("out", x);
    add("in", y);
    return out;
  }
  let [i, j] = [0, 0];
  let [gone, came, kept]: string[][] = [[], [], []];
  const turn = () => {
    add("out", gone!);
    add("in", came!);
    [gone, came] = [[], []];
  };
  while (i < x.length || j < y.length) {
    if (i < x.length && j < y.length && x[i] === y[j]) {
      turn();
      kept!.push(x[i]!);
      i++;
      j++;
      continue;
    }
    add("same", kept!);
    kept = [];
    if (i < x.length && (j >= y.length || same[i + 1]![j]! >= same[i]![j + 1]!))
      gone!.push(x[i++]!);
    else came!.push(y[j++]!);
  }
  turn();
  add("same", kept!);
  return out;
}

/** How long it takes to say: 2.5 words a second, 2.2 in Arabic. An estimate. What's in brackets isn't said. */
export function spoken(text: string): number {
  const words = text.replace(/\([^)]*\)/g, " ").match(/[\p{L}\p{M}\p{N}’']+/gu) ?? [];
  return words.length / (/[\u0600-\u06ff]/.test(text) ? 2.2 : 2.5);
}

/** How long a line takes: as it was read aloud, until its words change. Then the guess again. */
export const lasts = (l: PageLine): number =>
  l.about.aloud && l.about.aloud.of === md5(l.text) ? l.about.aloud.sec : spoken(l.text);

export interface Block {
  /** The line to go to. */
  id: string;
  name: string;
  see?: string;
  lines: string[];
  start: number;
  sec: number;
  /** Seconds missing for the words. */
  short: number;
}
/** The reel as time. A block is a picture with what is said over it. The hooks are said over the first one. */
export function timeline(lines: readonly PageLine[]): { blocks: Block[]; total: number } {
  interface Making extends Block {
    voice: number;
    fixed: number;
    hook?: boolean;
  }
  const blocks: Making[] = [];
  let hook = 0;
  const open = (id: string): Making => {
    const b = { id, name: "", lines: [], start: 0, sec: 0, short: 0, voice: 0, fixed: 0 };
    blocks.push(b);
    return b;
  };
  for (const l of lines) {
    let now = blocks.at(-1);
    if (l.kind === "hook") {
      hook = Math.max(hook, lasts(l));
      if (!now) (now = open(l.id)).hook = true;
      blocks[0]!.lines.push(l.id);
    } else if (l.kind === "see") {
      if (!now?.hook || now.see) now = open(l.id);
      Object.assign(now, {
        id: l.id,
        see: l.id,
        name: l.about.beat ?? "",
        fixed: l.about.sec ?? 0,
      });
      now.lines.push(l.id);
    } else if (l.kind === "say" || l.kind === "screen" || l.kind === "sound") {
      now ??= open(l.id);
      now.lines.push(l.id);
      if (l.kind === "say") now.voice += lasts(l);
    }
  }
  let t = 0;
  blocks.forEach((b, i) => {
    const need = b.voice + (i ? 0 : hook);
    b.sec = b.fixed || Math.max(need, b.see ? 2 : 1);
    b.short = b.fixed && need > b.fixed + 0.4 ? need - b.fixed : 0;
    b.start = t;
    t += b.sec;
  });
  return { blocks, total: t };
}
export function mmss(t: number): string {
  const s = Math.round(t);
  return `${Math.floor(s / 60)}:${String(s % 60).padStart(2, "0")}`;
}

/** Text from anywhere to reels: numbered titles, hooks, brackets for the picture, plain lines for the voice. */
export function readText(text: string) {
  type Row = [kind: Kind, text: string];
  const reels: { title: string; lines: Row[] }[] = [];
  const loose: Row[] = [];
  const say =
    /^(?:we hear|hear|say|says|she says|he says|voice|voix(?: off)?|on entend|vo)\s*:\s*(.+)$/i;
  const MARKED: [RegExp, Kind][] = [
    [/^(?:hook|accroche|opening)\s*[a-f1-6]?\s*[:.\-–)]\s*(.+)$/i, "hook"],
    [/^[A-F]\s*[:.)]\s*(.+)$/, "hook"],
    [/^(?:idea|idée|concept)\s*:\s*(.+)$/i, "idea"],
    [/^(?:we see|see|picture|visual|visuel|on voit|image|shot|plan)\s*:\s*(.+)$/i, "see"],
    [/^\((.+)\)\.?$/, "see"],
    [/^\[(.+)\]$/, "see"],
    [say, "say"],
    [/^(?:on screen|screen|text|texte|à l['’]écran|super)\s*:\s*(.+)$/i, "screen"],
    [/^(?:sound|sfx|music|son|musique|bruit)\s*:\s*(.+)$/i, "sound"],
    [/^(?:caption|légende|legende)\s*:\s*(.+)$/i, "caption"],
    [/^(?:note|private|nb)\s*:\s*(.+)$/i, "note"],
  ];
  for (const raw of text.replace(/\r/g, "").split("\n")) {
    const t = raw
      .replace(/^\s*(?:[#>*•\-–]+\s+)?/, "")
      .replace(/\*\*/g, "")
      .replace(/^\*|\*$/g, "")
      .trim();
    if (!t) continue;
    const name = /^(?:reel|video|vidéo|script)?\s*#?\d{1,2}\s*[.):\-–]\s*(.{2,140})$/i.exec(t);
    if (name) {
      reels.push({ title: name[1]!.trim(), lines: [] });
      continue;
    }
    const lines = reels.at(-1)?.lines ?? loose;
    const hit = MARKED.map(([r, kind]) => [r.exec(t)?.[1], kind] as const).find(([x]) => x);
    if (hit) lines.push([hit[1], hit[0]!.trim()]);
    else {
      const first = reels.length > 0 && !lines.length;
      lines.push([first ? "idea" : "say", t.replace(/^[“"«]\s*|\s*[”"»]$/g, "")]);
    }
  }
  return { reels, loose };
}
