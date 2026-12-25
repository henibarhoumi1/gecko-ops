// A month is a list of reels, a reel is a title and free lines. Every line has its own id and a kind. The text is plain:
// what surrounds it (the shot, who, where) sits in `about`, beside the words and never inside them.
import { Fragment, Schema, type Node } from "prosemirror-model";
import type { About, FullReel, Kind } from "../data/types";
import type { PageLine, ReelKind } from "./page";

export const schema = new Schema({
  nodes: {
    doc: { content: "reel+" },
    reel: {
      content: "title line*",
      attrs: {
        id: { default: "" },
        kind: { default: "reel" },
        format: { default: null },
        seconds: { default: null },
        job: { default: null },
        code: { default: null },
      },
      isolating: true,
      defining: true,
      toDOM: () => ["section", 0],
      parseDOM: [{ tag: "section[data-reel]" }],
    },
    title: {
      content: "text*",
      marks: "",
      defining: true,
      attrs: { id: { default: "" } },
      toDOM: () => ["h3", 0],
      parseDOM: [{ tag: "h3[data-title]" }],
    },
    line: {
      content: "(text|br)*",
      marks: "",
      defining: true,
      attrs: { id: { default: "" }, kind: { default: "say" }, about: { default: {} } },
      toDOM: (n) => ["div", { "data-line": n.attrs.kind as string }, 0],
      parseDOM: [
        {
          tag: "div[data-line]",
          getAttrs: (e) => ({ kind: (e as HTMLElement).dataset.line, about: {} }),
        },
      ],
    },
    br: {
      inline: true,
      selectable: false,
      toDOM: () => ["br"],
      parseDOM: [{ tag: "br" }],
      leafText: () => "\n",
    },
    text: {},
  },
});
const N = schema.nodes;
export const newId = (): string => crypto.randomUUID();

export interface ReelAttrs {
  id: string;
  kind: ReelKind;
  format: string | null;
  seconds: number | null;
  job: string | null;
  code: string | null;
}
export interface LineAttrs {
  id: string;
  kind: Kind;
  about: About;
}
export const reelAttrs = (n: Node) => n.attrs as ReelAttrs;
export const lineAttrs = (n: Node) => n.attrs as LineAttrs;

export function words(text: string): Fragment {
  const out: Node[] = [];
  text.split("\n").forEach((part, i) => {
    if (i) out.push(N.br.create());
    if (part) out.push(schema.text(part));
  });
  return Fragment.fromArray(out);
}
export const plain = (n: Node) => n.textContent;

export const lineNode = (kind: Kind, text = "", about: About = {}, id = newId()) =>
  N.line.create({ id, kind, about }, words(text));
export const titleNode = (text = "", id = newId()) =>
  N.title.create({ id }, text ? schema.text(text.replace(/\n/g, " ")) : null);
export const reelNode = (attrs: Partial<ReelAttrs>, title: Node, lines: Node[] = []) =>
  N.reel.create({ id: newId(), ...attrs }, [title, ...lines]);

export function docOf(reels: readonly FullReel[]): Node {
  return N.doc.create(
    null,
    reels.map((r) => {
      const lines = r.lines ?? [];
      const title = lines.find((l) => l.kind === "title");
      return reelNode(
        {
          id: r.id,
          kind: r.kind,
          format: r.format ?? null,
          seconds: r.seconds ?? null,
          job: r.job ?? null,
          code: r.code ?? null,
        },
        // A reel nobody named yet: its title is known by the reel, so it is the same one on every device.
        titleNode(title?.text, title?.id ?? r.id),
        lines.filter((l) => l.kind !== "title").map((l) => lineNode(l.kind, l.text, l.about, l.id)),
      );
    }),
  );
}

const pages = new WeakMap<Node, PageLine[]>();
/** The lines of a reel as the screen holds them, its title first. */
export function pageOf(reel: Node): PageLine[] {
  let page = pages.get(reel);
  if (!page) {
    page = [];
    reel.forEach((n) => {
      const a = n.attrs as Partial<LineAttrs>;
      page!.push({
        id: a.id!,
        kind: n.type === N.title ? "title" : a.kind!,
        text: plain(n),
        about: a.about ?? {},
      });
    });
    pages.set(reel, page);
  }
  return page;
}

export interface Found {
  node: Node;
  pos: number;
  index: number;
}
export function findReel(doc: Node, id: string | null): Found | null {
  let out: Found | null = null;
  doc.forEach((node, pos, index) => {
    if (node.attrs.id === id) out = { node, pos, index };
  });
  return out;
}
export function findLine(doc: Node, id: string | null): (Found & { reel: Node }) | null {
  let out: (Found & { reel: Node }) | null = null;
  doc.forEach((reel, at) =>
    reel.forEach((node, inside, index) => {
      if (node.attrs.id === id) out = { node, pos: at + 1 + inside, index, reel };
    }),
  );
  return out;
}
