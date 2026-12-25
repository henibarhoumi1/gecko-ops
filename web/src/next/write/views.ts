// The shells of a reel, a title and a line. ProseMirror owns the words, React draws everything around them into the slots.
import type { Node } from "prosemirror-model";
import type { NodeView } from "prosemirror-view";
import { isArabic } from "../base/pieces";
import { lineAttrs, plain, reelAttrs } from "./schema";

export interface ReelSlots {
  head: HTMLElement;
  under: HTMLElement;
  foot: HTMLElement;
}
export interface LineSlots {
  kind: HTMLElement;
  beside: HTMLElement;
  below: HTMLElement;
}
const box = (name: string, editable = false) => {
  const e = document.createElement("div");
  e.className = name;
  if (!editable) e.contentEditable = "false";
  return e;
};

/** Where each reel and line is on the page. `changed` runs when one comes, goes, or takes another's place. */
export class Slots {
  reels = new Map<string, ReelSlots & { dom: HTMLElement }>();
  lines = new Map<string, LineSlots & { dom: HTMLElement }>();
  constructor(readonly changed: () => void) {}
  views = {
    reel: (n: Node) => new ReelView(n, this),
    title: (n: Node) => new TitleView(n),
    line: (n: Node) => new LineView(n, this),
  };
}

abstract class Shell implements NodeView {
  abstract dom: HTMLElement;
  abstract contentDOM: HTMLElement;
  /** Clicks and keys on what React drew are React's. */
  stopEvent(e: Event) {
    const t = e.target as globalThis.Node;
    return t !== this.dom && !this.contentDOM.contains(t);
  }
  ignoreMutation(m: { type: string; target: globalThis.Node }) {
    if (m.type === "selection") return false;
    return m.type === "attributes" || !this.contentDOM.contains(m.target);
  }
}

class ReelView extends Shell {
  dom = document.createElement("section");
  head = box("w-head");
  contentDOM = box("w-body", true);
  under = box("w-under");
  foot = box("w-foot");
  constructor(
    private node: Node,
    private slots: Slots,
  ) {
    super();
    this.dom.className = "w-reel";
    this.dom.dataset.reel = "";
    this.dom.append(this.head, this.under, this.contentDOM, this.foot);
    const { id } = reelAttrs(node);
    slots.reels.set(id, { dom: this.dom, head: this.head, under: this.under, foot: this.foot });
    slots.changed();
  }
  update(n: Node) {
    if (n.type !== this.node.type) return false;
    if (n.attrs.id !== this.node.attrs.id) return false;
    this.node = n;
    return true;
  }
  destroy() {
    const { id } = reelAttrs(this.node);
    if (this.slots.reels.get(id)?.dom === this.dom) this.slots.reels.delete(id);
    this.slots.changed();
  }
}

class TitleView extends Shell {
  dom = document.createElement("h3");
  contentDOM = this.dom;
  constructor(private node: Node) {
    super();
    this.dom.dir = "auto";
    this.dom.dataset.title = "";
    this.update(node);
  }
  update(n: Node) {
    if (n.type !== this.node.type) return false;
    this.node = n;
    this.dom.className = `w-title${n.content.size ? "" : " empty"}${isArabic(plain(n)) ? " ar" : ""}`;
    return true;
  }
}

class LineView extends Shell {
  dom = box("w-line", true);
  kind = box("w-kind");
  contentDOM = box("w-text", true);
  beside = box("w-beside");
  below = box("w-below");
  constructor(
    private node: Node,
    private slots: Slots,
  ) {
    super();
    this.dom.dataset.line = "";
    this.contentDOM.dir = "auto";
    this.dom.append(this.kind, this.contentDOM, this.beside, this.below);
    const { id } = lineAttrs(node);
    slots.lines.set(id, {
      dom: this.dom,
      kind: this.kind,
      beside: this.beside,
      below: this.below,
    });
    slots.changed();
    this.update(node);
  }
  update(n: Node) {
    if (n.type !== this.node.type || n.attrs.id !== this.node.attrs.id) return false;
    this.node = n;
    const a = lineAttrs(n);
    this.dom.dataset.kind = a.kind;
    this.dom.classList.toggle("beat", a.kind === "see" && !!a.about.beat);
    this.contentDOM.className = `w-text${n.content.size ? "" : " empty"}${isArabic(plain(n)) ? " ar" : ""}`;
    if (a.about.dir) this.contentDOM.dataset.hint = a.about.dir;
    else delete this.contentDOM.dataset.hint;
    return true;
  }
  destroy() {
    const { id } = lineAttrs(this.node);
    if (this.slots.lines.get(id)?.dom === this.dom) this.slots.lines.delete(id);
    this.slots.changed();
  }
}
