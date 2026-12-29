// What leaves the page as a file: subtitles for the editor, and a timeline for Premiere.
import { lasts, spoken, timeline, type PageLine } from "./page";

export interface Cue {
  from: number;
  to: number;
  text: string;
}
const LONG = 42;
/** One sentence becomes cues a phone can hold: two rows of some forty letters at most. */
function cut(text: string): string[] {
  const clean = text
    .replace(/\([^)]*\)/g, " ")
    .replace(/\s+/g, " ")
    .trim();
  const out: string[] = [];
  let now = "";
  for (const word of clean.split(" ")) {
    const next = now ? `${now} ${word}` : word;
    if (next.length > LONG * 2 && now) {
      out.push(now);
      now = word;
    } else now = next;
    // A sentence that ends is a good place to stop.
    if (/[.!?؟]$/.test(word) && now.length > LONG) {
      out.push(now);
      now = "";
    }
  }
  if (now) out.push(now);
  return out;
}
const rows = (text: string) => {
  if (text.length <= LONG) return text;
  const words = text.split(" ");
  let [best, at] = [Infinity, 1];
  for (let i = 1; i < words.length; i++) {
    const off = Math.abs(words.slice(0, i).join(" ").length - text.length / 2);
    if (off < best) [best, at] = [off, i];
  }
  return `${words.slice(0, at).join(" ")}\n${words.slice(at).join(" ")}`;
};
/** What is said, when the script says it is said. The first hook opens; the others are for their own version. */
export function cuesOf(page: readonly PageLine[], hook = 0): Cue[] {
  const hooks = page.filter((l) => l.kind === "hook");
  const out: Cue[] = [];
  const say = (l: PageLine, from: number) => {
    const sec = lasts(l);
    if (!spoken(l.text) || !sec) return from;
    const parts = cut(l.text);
    const all = parts.reduce((n, p) => n + p.length, 0);
    let t = from;
    for (const p of parts) {
      const long = (sec * p.length) / all;
      out.push({ from: t, to: t + long, text: rows(p) });
      t += long;
    }
    return t;
  };
  timeline(page).blocks.forEach((b, i) => {
    let t = b.start;
    const first = !i ? hooks[hook] : undefined;
    if (first) t = say(first, t);
    for (const id of b.lines) {
      const l = page.find((x) => x.id === id)!;
      if (l.kind === "say") t = say(l, t);
    }
  });
  return out;
}
const stamp = (t: number) => {
  const ms = Math.round(t * 1000);
  const two = (n: number) => String(n).padStart(2, "0");
  return `${two(Math.floor(ms / 3_600_000))}:${two(Math.floor(ms / 60_000) % 60)}:${two(Math.floor(ms / 1000) % 60)},${String(ms % 1000).padStart(3, "0")}`;
};
export const srt = (cues: readonly Cue[]) =>
  cues.map((c, i) => `${i + 1}\n${stamp(c.from)} --> ${stamp(c.to)}\n${c.text}\n`).join("\n");

const FPS = 25;
const xml = (s: string) =>
  [...s]
    .filter((c) => c >= " " || c === "\n" || c === "\t")
    .join("")
    .replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`);
/** One sequence for each reel, upright, with a marker for every shot: its name, how long it is, what we see and hear. */
export function premiere(reels: readonly { name: string; page: readonly PageLine[] }[]): string {
  const rate = `<rate><timebase>${FPS}</timebase><ntsc>FALSE</ntsc></rate>`;
  const frames = (t: number) => Math.round(t * FPS);
  const all = reels.map(({ name, page }) => {
    const { blocks, total } = timeline(page);
    const text = (id: string) => page.find((l) => l.id === id)?.text.trim() ?? "";
    const marks = blocks.map((b, i) => {
      const said = b.lines.map(text).filter(Boolean).join("\n");
      return `<marker><name>${xml(b.name || `${i + 1}`)}</name><comment>${xml(said)}</comment><in>${frames(b.start)}</in><out>${frames(b.start + b.sec)}</out></marker>`;
    });
    return [
      `<sequence><name>${xml(name)}</name><duration>${frames(total)}</duration>${rate}`,
      `<media><video><format><samplecharacteristics>${rate}<width>1080</width><height>1920</height><pixelaspectratio>square</pixelaspectratio></samplecharacteristics></format><track></track></video><audio><track></track></audio></media>`,
      ...marks,
      "</sequence>",
    ].join("");
  });
  return `<?xml version="1.0" encoding="UTF-8"?>\n<!DOCTYPE xmeml>\n<xmeml version="5"><project><name>Gecko</name><children>${all.join("")}</children></project></xmeml>\n`;
}
/** A name a file can have, on any computer. */
export const fileSafe = (s: string) =>
  s
    .replace(/[\\/:*?"<>|\n\r\t]+/g, " ")
    .trim()
    .slice(0, 80) || "gecko";
