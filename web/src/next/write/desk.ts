import { createContext, useContext } from "react";
import type { Command, EditorState, Transaction } from "prosemirror-state";
import type { EditorView } from "prosemirror-view";
import type { About, FullReel, GivenLine, Month } from "../data/types";
import type { Store } from "../data/store";
import { changes, mark, shown, worthSending, type Scope } from "./page";
import { closeHistory } from "prosemirror-history";
import {
  findLine,
  findReel,
  lineAttrs,
  lineNode,
  pageOf,
  reelAttrs,
  schema,
  titleNode,
  words,
  type ReelAttrs,
} from "./schema";

/** The editor behind a page on the screen. The robots write through it: jsdom has no keyboard that writes. */
export const editors = new WeakMap<Element, EditorView>();

/** What every piece around the page needs: the page, the month behind it, and the ways to change them. */
export interface Desk {
  store: Store;
  month: Month;
  state: EditorState;
  view: EditorView;
  /** Nobody may write here: an editor reads. */
  still: boolean;
  past: (reel: string) => void;
  aloud: (reel: string) => void;
  /** Opens the video of a reel. */
  cut: (reel: string) => void;
}
export const DeskContext = createContext<Desk | null>(null);
export const useDesk = () => useContext(DeskContext)!;

export const cursorLine = (s: EditorState): string | null => {
  const p = s.selection.$from.parent;
  return p.type === schema.nodes.line ? lineAttrs(p).id : null;
};
export const cursorReel = (s: EditorState): string | null =>
  s.selection.$from.depth ? reelAttrs(s.selection.$from.node(1)).id : null;

export const run = (view: EditorView, command: Command) => {
  command(view.state, view.dispatch);
  view.focus();
};
export const send = (view: EditorView, tr: Transaction) => {
  view.dispatch(tr);
  view.focus();
};
/** Changes what stands beside a line. A part set to nothing goes away. */
export function setAbout(view: EditorView, id: string, part: Partial<About>) {
  const f = findLine(view.state.doc, id);
  if (!f) return;
  const about = Object.fromEntries(
    Object.entries({ ...lineAttrs(f.node).about, ...part }).filter(
      ([, v]) => v !== undefined && v !== "" && v !== false && !(Array.isArray(v) && !v.length),
    ),
  );
  view.dispatch(view.state.tr.setNodeMarkup(f.pos, null, { ...f.node.attrs, about }));
}
export function setReel(view: EditorView, id: string, part: Partial<ReelAttrs>) {
  const f = findReel(view.state.doc, id);
  if (f) view.dispatch(view.state.tr.setNodeMarkup(f.pos, null, { ...f.node.attrs, ...part }));
}
export function setWords(view: EditorView, id: string, text: string, about?: Partial<About>) {
  const f = findLine(view.state.doc, id);
  if (!f) return;
  const tr = closeHistory(view.state.tr);
  if (about)
    tr.setNodeMarkup(f.pos, null, {
      ...f.node.attrs,
      about: { ...lineAttrs(f.node).about, ...about },
    });
  tr.replaceWith(f.pos + 1, f.pos + 1 + f.node.content.size, words(text));
  send(view, tr);
}
/** Puts an older page back. What was beside each line stays, and so do the private lines. */
export function putBack(view: EditorView, reel: string, page: readonly GivenLine[]) {
  const f = findReel(view.state.doc, reel);
  if (!f) return;
  const now = new Map(pageOf(f.node).map((l) => [l.id, l]));
  const title = pageOf(f.node)[0]!;
  const old = new Set(page.map((l) => l.id));
  const lines = page
    .filter((l) => l.kind !== "title")
    .map((l) => lineNode(l.kind, l.text, now.get(l.id)?.about, l.id));
  for (const l of now.values())
    if (l.kind === "note" && !old.has(l.id)) lines.push(lineNode("note", l.text, l.about, l.id));
  const name = page.find((l) => l.kind === "title")?.text ?? title.text;
  const made = f.node.type.create(f.node.attrs, [titleNode(name, title.id), ...lines]);
  send(view, closeHistory(view.state.tr).replaceWith(f.pos, f.pos + f.node.nodeSize, made));
}

export interface Standing {
  /** What changed on the page since the other side got it, or agreed it. */
  touched: Set<string>;
  /** Asked, and not handled yet. */
  open: number;
  left: number;
  /** Changed besides what they asked. */
  others: number;
}
export function standing(r: FullReel, page: readonly GivenLine[]): Standing {
  const agreed = r.step !== "idea" && r.step !== "script";
  const photos = r.kind === "photos";
  const base = r.stand === "sent" && !agreed ? r.given : agreed ? r.agreed : null;
  const scope: Scope = r.stand === "sent" && !agreed ? (r.scope ?? "all") : photos ? "idea" : "all";
  const asked = new Set(r.items.filter((i) => i.state === "taken").map((i) => i.line));
  const more =
    r.stand === "change" && r.given && !asked.has(null)
      ? [...changes(r.given, shown(page, r.scope ?? "all"))].filter((x) => !asked.has(x))
      : [];
  return {
    touched: base ? changes(base, shown(page, scope)) : new Set(),
    open: r.items.filter((i) => i.state === "open").length,
    left: r.items.filter((i) => i.state === "left").length,
    others: more.length,
  };
}

/** Presses about a reel's words carry the fingerprint of the page on this screen. */
export function pressWords(
  store: Store,
  what: "send" | "ask_again" | "close" | "fix",
  reel: string,
  page: readonly GivenLine[],
  scope: Scope,
  text?: string,
) {
  const given = shown(page, scope);
  if (!worthSending(given)) return false;
  const data = what === "send" || what === "ask_again" ? { scope, ...(text && { text }) } : {};
  store.press(what, reel, data, mark(given));
  return true;
}
