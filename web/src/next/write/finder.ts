import { Plugin, PluginKey, type EditorState, type Transaction } from "prosemirror-state";
import { Decoration, DecorationSet } from "prosemirror-view";
import type { Node } from "prosemirror-model";

/** One letter for one letter, so a place in the plain text is a place in the page: É is e, and capitals don't count. */
const plain = (s: string) =>
  [...s]
    .map((c) => {
      const p = c
        .normalize("NFD")
        .replace(/[\u0300-\u036f]/g, "")
        .toLowerCase();
      return p.length === c.length ? p : c;
    })
    .join("");

export interface Hit {
  from: number;
  to: number;
}
export function hitsIn(doc: Node, words: string): Hit[] {
  const want = plain(words);
  const out: Hit[] = [];
  if (!want) return out;
  doc.descendants((n, pos) => {
    if (!n.isTextblock) return true;
    const text = plain(n.textBetween(0, n.content.size, "\n", "\n"));
    for (let i = text.indexOf(want); i >= 0; i = text.indexOf(want, i + want.length))
      out.push({ from: pos + 1 + i, to: pos + 1 + i + want.length });
    return false;
  });
  return out;
}
interface Finding {
  words: string;
  at: number;
  hits: Hit[];
}
const NONE: Finding = { words: "", at: 0, hits: [] };
export const finding = new PluginKey<Finding>("finding");
/** Shows on the page what is looked for, and which one the hand is on. */
export const finder = new Plugin<Finding>({
  key: finding,
  state: {
    init: () => NONE,
    apply(tr, had, _old, now) {
      const asked = tr.getMeta(finding) as Partial<Finding> | undefined;
      if (!asked && !tr.docChanged) return had;
      const words = asked?.words ?? had.words;
      const hits = hitsIn(now.doc, words);
      const at = asked?.at ?? had.at;
      return {
        words,
        hits,
        at: hits.length ? ((at % hits.length) + hits.length) % hits.length : 0,
      };
    },
  },
  props: {
    decorations(state) {
      const f = finding.getState(state)!;
      return DecorationSet.create(
        state.doc,
        f.hits.map((h, i) =>
          Decoration.inline(h.from, h.to, { class: i === f.at ? "w-hit on" : "w-hit" }),
        ),
      );
    },
  },
});
export const look = (state: EditorState, part: Partial<Finding>): Transaction =>
  state.tr.setMeta(finding, part);
/** Other words in the place of one, or of every one of them. The lines stay what they were. */
export function replace(state: EditorState, by: string, all: boolean): Transaction {
  const f = finding.getState(state)!;
  const tr = state.tr;
  const these = all ? f.hits : f.hits.slice(f.at, f.at + 1);
  for (const h of [...these].reverse()) {
    if (by) tr.insertText(by, h.from, h.to);
    else tr.delete(h.from, h.to);
  }
  return tr;
}
