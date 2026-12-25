import type { Node, ResolvedPos } from "prosemirror-model";
import {
  Plugin,
  Selection,
  TextSelection,
  type Command,
  type EditorState,
  type Transaction,
} from "prosemirror-state";
import { closeHistory } from "prosemirror-history";
import type { Kind } from "../data/types";
import { KINDS, NEXT, readText } from "./page";
import {
  findLine,
  lineAttrs,
  lineNode,
  newId,
  reelAttrs,
  reelNode,
  schema,
  titleNode,
} from "./schema";

const N = schema.nodes;
const after = ($p: ResolvedPos): Node | null => {
  const r = $p.node(1);
  const i = $p.index(1);
  return i + 1 < r.childCount ? r.child(i + 1) : null;
};
/** An empty line that waits with a direction in it. */
const waits = (n: Node | null) => !!n && !n.content.size && !!lineAttrs(n).about?.dir;
const cursor = (tr: Transaction, at: number) =>
  tr.setSelection(TextSelection.create(tr.doc, at)).scrollIntoView();

/**
 * Takes out a selection that runs over several reels. Each reel keeps its name and its own lines: what was selected goes, and
 * nothing of one reel lands in another. Without that, the usual deleting would join them.
 */
export function clear(state: EditorState): Transaction | null {
  const { $from, $to } = state.selection;
  if (!$from.depth || !$to.depth || $from.before(1) === $to.before(1)) return null;
  const { from, to } = state.selection;
  const cuts: [from: number, to: number][] = [];
  state.doc.nodesBetween(from, to, (n, pos) => {
    if (!n.isTextblock) return true;
    const end = pos + n.nodeSize;
    const whole = n.type === N.line && from <= pos + 1 && to >= end - 1 && pos + 1 !== from;
    cuts.push(whole ? [pos, end] : [Math.max(from, pos + 1), Math.min(to, end - 1)]);
    return false;
  });
  const tr = closeHistory(state.tr);
  for (const [a, b] of cuts.reverse()) if (b > a) tr.delete(a, b);
  return cursor(tr, from);
}
const clearing: Command = (state, go) => {
  const tr = clear(state);
  if (tr) go?.(tr);
  return !!tr;
};

/** Next line. On an empty one: on to the next kind, and at the end of the road the next reel. */
export const enter: Command = (state, go) => {
  const { $from, empty } = state.selection;
  const tr = closeHistory(state.tr); // one undo takes back one line, not a minute
  if (clearing(state, go)) return true;
  if (!empty) return go?.(tr.deleteSelection().scrollIntoView()), true;
  const here = $from.parent;
  const end = $from.after();
  const next = after($from);
  if (waits(next) && $from.parentOffset === here.content.size)
    return go?.(cursor(tr, end + 1)), true;
  if (here.type === N.title) {
    const rest = here.content.cut($from.parentOffset);
    tr.delete($from.pos, $from.end());
    const at = tr.mapping.map(end);
    tr.insert(at, N.line.create({ id: newId(), kind: "idea", about: {} }, rest));
    return go?.(cursor(tr, at + 1)), true;
  }
  if (here.type !== N.line) return false;
  const { kind, about } = lineAttrs(here);
  const road = NEXT[reelAttrs($from.node(1)).kind];
  if (!here.content.size) {
    if (about.dir) return next && go?.(cursor(tr, end + 1)), true;
    const to = road[kind];
    if (to) return go?.(tr.setNodeMarkup($from.before(), null, { ...here.attrs, kind: to })), true;
    if (next) return true;
    const out = $from.after(1);
    if ($from.node(1).childCount > 2) tr.delete($from.before(), $from.after());
    const at = tr.mapping.map(out);
    tr.insert(at, reelNode({}, titleNode()));
    return go?.(cursor(tr, at + 2)), true;
  }
  // The new line keeps the place and the people, not the beat, the seconds or the other versions.
  const { where, who } = about;
  const keep = { ...(where && { where }), ...(who && { who }) };
  tr.split($from.pos, 1, [{ type: N.line, attrs: { id: newId(), kind, about: keep } }]);
  return go?.(tr.scrollIntoView()), true;
};

/** At the start of a line: joins it to the one before. An empty reel goes. */
export const back: Command = (state, go) => {
  if (clearing(state, go)) return true;
  const { $cursor } = state.selection as TextSelection;
  if (!$cursor || $cursor.parentOffset > 0) return false;
  const here = $cursor.parent;
  const reel = $cursor.node(1);
  const tr = state.tr;
  if (here.type === N.title) {
    if (!here.content.size && reel.childCount === 1 && state.doc.childCount > 1) {
      const at = $cursor.before(1);
      tr.delete(at, $cursor.after(1));
      tr.setSelection(Selection.near(tr.doc.resolve(Math.max(0, at - 1)), -1));
      go?.(tr.scrollIntoView());
    }
    return true;
  }
  if (!here.content.size) {
    const at = $cursor.before();
    tr.delete(at, $cursor.after());
    go?.(tr.setSelection(Selection.near(tr.doc.resolve(at - 1), -1)).scrollIntoView());
    return true;
  }
  if ($cursor.index(1) > 1) go?.(tr.join($cursor.before()).scrollIntoView());
  return true;
};
export const remove: Command = (state, go) => {
  if (clearing(state, go)) return true;
  const { $cursor } = state.selection as TextSelection;
  if (!$cursor || $cursor.parentOffset < $cursor.parent.content.size) return false;
  const next = after($cursor);
  if (!next) return true;
  const end = $cursor.after();
  if (!next.content.size) go?.(state.tr.delete(end, end + next.nodeSize));
  else if ($cursor.parent.type !== N.title) go?.(state.tr.join(end).scrollIntoView());
  return true;
};

export function picked(state: EditorState): { pos: number; node: Node }[] {
  const { from, to } = state.selection;
  const out: { pos: number; node: Node }[] = [];
  state.doc.nodesBetween(from, to, (node, pos) => {
    if (node.type !== N.line) return true;
    out.push({ pos, node });
    return false;
  });
  return out;
}
export const cycle =
  (by: 1 | -1): Command =>
  (state, go) => {
    const { $from } = state.selection;
    if ($from.parent.type === N.title) {
      if (by < 0) return true;
      return after($from) ? (go?.(cursor(state.tr, $from.after() + 1)), true) : enter(state, go);
    }
    const kinds = KINDS[reelAttrs($from.node(1)).kind];
    const lines = picked(state);
    if (!lines.length) return true;
    const now = kinds.indexOf(lineAttrs(lines[0]!.node).kind);
    const kind = kinds[(now + by + kinds.length) % kinds.length]!;
    const tr = closeHistory(state.tr);
    for (const { pos, node } of lines) tr.setNodeMarkup(pos, null, { ...node.attrs, kind });
    return go?.(tr), true;
  };

/** Moves the line, or every line that is selected, by one. The neighbour jumps over, so the cursor stays. */
export const step =
  (by: 1 | -1): Command =>
  (state, go) => {
    const lines = picked(state);
    if (!lines.length) return true;
    const first = lines[0]!;
    const last = lines.at(-1)!;
    const $a = state.doc.resolve(first.pos);
    const $z = state.doc.resolve(last.pos);
    if ($a.index(0) !== $z.index(0)) return true;
    const reel = $a.node(1);
    const end = last.pos + last.node.nodeSize;
    const tr = closeHistory(state.tr);
    const i = by < 0 ? $a.index(1) - 1 : $z.index(1) + 1;
    if (i < 1 || i >= reel.childCount) return true;
    const jumps = reel.child(i);
    const from = by < 0 ? first.pos - jumps.nodeSize : end;
    tr.delete(from, from + jumps.nodeSize);
    tr.insert(tr.mapping.map(by < 0 ? end : first.pos, by < 0 ? 1 : -1), jumps);
    return go?.(tr.scrollIntoView()), true;
  };
/** Puts a line before or after another one, in its own reel or in another. A kind that has no place there becomes the idea. */
export function carry(
  state: EditorState,
  line: string,
  to: string,
  after: boolean,
): Transaction | null {
  const from = findLine(state.doc, line);
  const at = findLine(state.doc, to);
  if (!from || !at || line === to) return null;
  const { kind } = reelAttrs(state.doc.resolve(at.pos).node(1));
  const node = KINDS[kind].includes(lineAttrs(from.node).kind)
    ? from.node
    : from.node.type.create({ ...from.node.attrs, kind: "idea" }, from.node.content);
  const tr = closeHistory(state.tr);
  tr.delete(from.pos, from.pos + from.node.nodeSize);
  const pos = tr.mapping.map(at.pos + (after ? at.node.nodeSize : 0));
  tr.insert(pos, node);
  return cursor(tr, pos + 1 + node.content.size);
}
export const stepReel =
  (by: 1 | -1): Command =>
  (state, go) => {
    const { $from } = state.selection;
    const i = $from.index(0);
    const to = i + by;
    if (to < 0 || to >= state.doc.childCount) return true;
    const at = $from.before(1);
    const me = state.doc.child(i);
    const other = state.doc.child(to);
    const inside = $from.pos - at;
    const tr = closeHistory(state.tr);
    tr.delete(at, at + me.nodeSize);
    const goes = by < 0 ? at - other.nodeSize : at + other.nodeSize;
    tr.insert(goes, me);
    return go?.(cursor(tr, goes + inside)), true;
  };
export const double: Command = (state, go) => {
  const { $from } = state.selection;
  if ($from.parent.type !== N.line) return true;
  const twin = N.line.create({ ...$from.parent.attrs, id: newId() }, $from.parent.content);
  const tr = closeHistory(state.tr).insert($from.after(), twin);
  return go?.(cursor(tr, $from.after() + 1 + twin.content.size)), true;
};
export const softBreak: Command = (state, go) => {
  if (state.selection.$from.parent.type === N.line)
    go?.(state.tr.replaceSelectionWith(N.br.create()).scrollIntoView());
  return true;
};
export const setKind =
  (id: string, kind: Kind): Command =>
  (state, go) => {
    const f = findLine(state.doc, id);
    if (f) go?.(closeHistory(state.tr).setNodeMarkup(f.pos, null, { ...f.node.attrs, kind }));
    return !!f;
  };

/** Every reel and line has an id of its own, whatever was copied, split or pasted. */
export const ids = new Plugin({
  appendTransaction(all, _old, state) {
    if (!all.some((t) => t.docChanged)) return null;
    // An unnamed title is known by its reel's id, so the two are counted apart.
    const reels = new Set<string>();
    const lines = new Set<string>();
    let tr: Transaction | null = null;
    state.doc.descendants((n, pos) => {
      if (n.isText || n.type === N.br) return false;
      const id = n.attrs.id as string;
      const seen = n.type === N.reel ? reels : lines;
      if (!id || seen.has(id))
        (tr ??= state.tr).setNodeMarkup(pos, null, { ...n.attrs, id: newId() });
      seen.add(id);
      return n.type === N.reel;
    });
    return tr;
  },
});

/** Text from anywhere. Numbered titles become reels, other lines land after the cursor. False: one plain line. */
export function paste(state: EditorState, text: string): Transaction | null {
  const { reels, loose } = readText(text);
  const { $from } = state.selection;
  const tr = closeHistory(state.tr);
  if (reels.length) {
    const here = $from.node(1);
    const blank = here.childCount === 1 && !here.child(0).content.size;
    const made = reels.map((r) =>
      reelNode(
        {},
        titleNode(r.title),
        r.lines.map(([kind, t]) => lineNode(kind, t)),
      ),
    );
    const at = blank ? $from.before(1) : $from.after(1);
    if (blank) tr.replaceWith(at, $from.after(1), made);
    else tr.insert(at, made);
    return cursor(tr, at + 2);
  }
  if (loose.length < 2) return null;
  const allowed = KINDS[reelAttrs($from.node(1)).kind];
  const marked = loose.some(([kind]) => kind !== "say");
  const own = $from.parent.type === N.line ? lineAttrs($from.parent).kind : "idea";
  const lines = loose.map(([kind, t]) =>
    lineNode(marked && allowed.includes(kind) ? kind : own, t),
  );
  const empty = $from.parent.type === N.line && !$from.parent.content.size;
  const at = empty ? $from.before() : $from.after();
  if (empty) tr.replaceWith(at, $from.after(), lines);
  else tr.insert(at, lines);
  return cursor(tr, at + lines.reduce((a, n) => a + n.nodeSize, 0) - 1);
}
