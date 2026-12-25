// Between the page on the screen and the month everybody shares. What somebody types here becomes small changes, line by
// line. What comes from elsewhere is put on the page without moving anybody's cursor.
import type { Node } from "prosemirror-model";
import { TextSelection, type EditorState, type Transaction } from "prosemirror-state";
import type { FullReel } from "../data/types";
import type { Op } from "../data/typist";
import { places } from "./order";
import { docOf, findLine, pageOf, reelAttrs } from "./schema";

interface Kept {
  reel: string;
  kind: string;
  text: string;
  about: string;
  pos: string;
  rev: number;
}
interface KeptReel {
  pos: string;
  about: string;
}
export interface Out {
  type: (op: Op) => void;
  /** A reel left the page, or came back with an undo. */
  drop: (reel: string) => void;
  restore: (reel: string) => void;
}
const EXTRA = ["format", "seconds", "job", "code"] as const;
const extraOf = (x: Record<(typeof EXTRA)[number], unknown>) =>
  JSON.stringify(EXTRA.map((k) => x[k] ?? null));
/** The same thing always reads the same, whatever order its parts came in. */
const flat = (about: object) =>
  JSON.stringify(
    Object.entries(about)
      .filter(([, v]) => v !== undefined && v !== null)
      .sort(([a], [b]) => (a < b ? -1 : 1)),
  );

export class Sync {
  #lines = new Map<string, Kept>();
  #reels = new Map<string, KeptReel>();
  /** Taken off the page here. An undo brings one back before the server has said so. */
  #gone = new Map<string, KeptReel>();
  #back = new Set<string>();

  constructor(
    private month: string,
    private out: Out,
  ) {}

  /** Remembers what the month holds, so that only what a person changes goes out. */
  know(reels: readonly FullReel[]): void {
    const lines = new Map<string, Kept>();
    const all = new Map<string, KeptReel>();
    for (const r of reels) {
      all.set(r.id, {
        pos: r.pos ?? "m",
        about: extraOf({ format: r.format, seconds: r.seconds, job: r.job, code: r.code }),
      });
      for (const l of r.lines ?? [])
        lines.set(l.id, {
          reel: r.id,
          kind: l.kind,
          text: l.text,
          about: flat(l.about),
          pos: l.pos,
          rev: l.rev,
        });
      this.#back.delete(r.id);
    }
    // Brought back here, and the month hasn't heard it yet: it stays.
    for (const id of this.#back) {
      const before = this.#reels.get(id);
      if (before) all.set(id, before);
      for (const [line, k] of this.#lines) if (k.reel === id) lines.set(line, k);
    }
    this.#lines = lines;
    this.#reels = all;
  }

  /** Somebody changed the page. */
  push(doc: Node): void {
    const { type, drop, restore } = this.out;
    const month = this.month;
    const seen = new Set<string>();
    const here = new Set<string>();
    const list: { id: string; pos?: string }[] = [];
    doc.forEach((r) => {
      const id = reelAttrs(r).id;
      here.add(id);
      const back = this.#gone.get(id);
      if (back && !this.#reels.has(id)) {
        this.#gone.delete(id);
        this.#back.add(id);
        this.#reels.set(id, back);
        restore(id);
      }
      list.push({ id, pos: this.#reels.get(id)?.pos });
    });
    const moved = places(list);
    doc.forEach((r) => {
      const a = reelAttrs(r);
      const was = this.#reels.get(a.id);
      const pos = moved.get(a.id) ?? was!.pos;
      const extra = extraOf(a);
      if (!was || was.pos !== pos || was.about !== extra) {
        const op: Op = { reel: a.id, month, pos };
        if (!was) op.kind = a.kind;
        if (!was || was.about !== extra) for (const k of EXTRA) op[k] = a[k];
        type(op);
        this.#reels.set(a.id, { pos, about: extra });
      }
      const page = pageOf(r);
      const put = places(
        page.slice(1).map((l) => {
          const k = this.#lines.get(l.id);
          return { id: l.id, pos: k?.reel === a.id ? k.pos : undefined };
        }),
      );
      for (const l of page) {
        seen.add(l.id);
        const old = this.#lines.get(l.id);
        const k = old?.kind === "gone" ? undefined : old;
        if (!k && l.kind === "title" && !l.text && l.id === a.id) continue; // still no name
        const now: Kept = {
          reel: a.id,
          kind: l.kind,
          text: l.text,
          about: flat(l.about),
          pos: put.get(l.id) ?? k?.pos ?? "0",
          rev: old?.rev ?? 0,
        };
        const op: Op = { line: l.id, reel: a.id, base: now.rev };
        let touched = !k;
        if (!k || k.kind !== now.kind) touched = !!(op.kind = now.kind);
        if (!k || k.pos !== now.pos) touched = !!(op.pos = now.pos);
        if (!k || k.text !== now.text) {
          op.text = now.text;
          touched = true;
        }
        if (now.about !== (k?.about ?? "[]")) {
          const before = Object.keys(Object.fromEntries(JSON.parse(k?.about ?? "[]") as []));
          op.about = {
            ...Object.fromEntries(before.map((x) => [x, null])),
            ...Object.fromEntries(JSON.parse(now.about) as [string, unknown][]),
          };
          touched = true;
        }
        if (k && k.reel !== a.id) op.moves = touched = true;
        if (!touched) continue;
        if (!k) op.gone = false; // brought back by an undo, perhaps
        type(op);
        this.#lines.set(l.id, now);
      }
    });
    for (const [id, was] of this.#reels)
      if (!here.has(id)) {
        this.#reels.delete(id);
        this.#back.delete(id);
        this.#gone.set(id, was);
        drop(id);
      }
    // A line that went. One that left with its reel stays with it, for when it comes back.
    for (const [id, k] of this.#lines)
      if (!seen.has(id) && this.#reels.has(k.reel) && k.kind !== "gone") {
        type({ line: id, reel: k.reel, base: k.rev, gone: true });
        this.#lines.set(id, { ...k, kind: "gone" });
      }
  }

  /** The month moved on elsewhere. Gives the change to make on this page, or nothing. */
  pull(state: EditorState, reels: readonly FullReel[]): Transaction | null {
    this.know(reels);
    const kept: Node[] = [];
    state.doc.forEach((r) => {
      if (this.#back.has(reelAttrs(r).id)) kept.push(r);
    });
    if (!reels.length && !kept.length) return null;
    let next = docOf(reels.length ? reels : []);
    if (kept.length) {
      const all: Node[] = [];
      next.forEach((r) => void all.push(r));
      next = next.type.create(null, [...all, ...kept]);
    }
    if (next.eq(state.doc)) return null;
    const tr = state.tr;
    const same =
      next.childCount === state.doc.childCount &&
      Array.from({ length: next.childCount }).every(
        (_, i) => next.child(i).attrs.id === state.doc.child(i).attrs.id,
      );
    if (same) {
      let at = 0;
      state.doc.forEach((old, _pos, i) => {
        const to = next.child(i);
        if (!old.eq(to)) this.#reel(tr, old, to, at);
        at += old.nodeSize;
      });
    } else {
      const { $from } = state.selection;
      const line = $from.parent.attrs.id as string;
      const inside = $from.parentOffset;
      tr.replaceWith(0, state.doc.content.size, next.content);
      const found = findLine(tr.doc, line);
      if (found)
        tr.setSelection(
          TextSelection.create(tr.doc, found.pos + 1 + Math.min(inside, found.node.content.size)),
        );
    }
    return tr.setMeta("addToHistory", false).setMeta("from", "elsewhere");
  }
  /** One reel, line by line when it still has the same ones, so a cursor in it stays where it is. */
  #reel(tr: Transaction, old: Node, to: Node, from: number): void {
    const map = (p: number) => tr.mapping.map(p, -1);
    const same =
      old.childCount === to.childCount &&
      Array.from({ length: old.childCount }).every(
        (_, i) => old.child(i).attrs.id === to.child(i).attrs.id,
      );
    if (!old.hasMarkup(to.type, to.attrs)) tr.setNodeMarkup(map(from), null, to.attrs);
    if (!same) {
      const { $from } = tr.selection;
      const line = $from.parent.attrs.id as string;
      const inside = $from.parentOffset;
      tr.replaceWith(map(from) + 1, map(from) + 1 + old.content.size, to.content);
      const found = findLine(tr.doc, line);
      if (found)
        tr.setSelection(
          TextSelection.create(tr.doc, found.pos + 1 + Math.min(inside, found.node.content.size)),
        );
      return;
    }
    let p = from + 1;
    old.forEach((a, _o, i) => {
      const b = to.child(i);
      if (!a.eq(b)) {
        if (!a.hasMarkup(b.type, b.attrs)) tr.setNodeMarkup(map(p), null, b.attrs);
        const s = a.content.findDiffStart(b.content);
        if (s !== null) {
          // Only the part that differs, so a cursor before or after it doesn't move.
          const e = a.content.findDiffEnd(b.content)!;
          const over = Math.max(0, s - Math.min(e.a, e.b));
          const start = map(p) + 1;
          tr.replace(start + s, start + e.a + over, b.slice(s, e.b + over));
        }
      }
      p += a.nodeSize;
    });
  }
}
