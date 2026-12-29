import { useEffect, useLayoutEffect, useRef, useState } from "react";
import type { EditorView } from "prosemirror-view";
import type { Home, About } from "../data/types";
import { useWords } from "../words";
import { cursorLine, setAbout } from "./desk";
import { findLine, lineAttrs, pageOf } from "./schema";

type Name = NonNullable<Home["book"]>[number];

/** The picture the cursor is in, or the one before it: who and where belong to what we see. */
function shotAt(view: EditorView): string | null {
  const id = cursorLine(view.state);
  const f = id && findLine(view.state.doc, id);
  if (!f) return null;
  if (lineAttrs(f.node).kind === "see") return id;
  const page = pageOf(view.state.doc.resolve(f.pos).node(1));
  const at = page.findIndex((l) => l.id === id);
  return (
    page
      .slice(0, at)
      .reverse()
      .find((l) => l.kind === "see")?.id ?? null
  );
}
/** Puts the name where the cursor is, and the person, the place or the thing on the shot. */
export function callIn(view: EditorView, x: Pick<Name, "kind" | "name">) {
  const shot = shotAt(view);
  view.dispatch(view.state.tr.insertText(x.name).scrollIntoView());
  const f = shot && findLine(view.state.doc, shot);
  if (!f) return;
  const about: About = lineAttrs(f.node).about;
  const with_ = (list: string[] | undefined) => [...new Set([...(list ?? []), x.name])];
  if (x.kind === "place") setAbout(view, shot, { where: x.name });
  else if (x.kind === "person") setAbout(view, shot, { who: with_(about.who) });
  else setAbout(view, shot, { bring: with_(about.bring) });
}

/** "@" in the words opens this: the people, places and gear of the book, by name. */
export function Call({
  view,
  names,
  onClose,
}: {
  view: EditorView;
  names: Name[];
  onClose: () => void;
}) {
  const w = useWords();
  const [text, setText] = useState("");
  const [at, setAt] = useState(0);
  const box = useRef<HTMLDivElement>(null);
  const said = text.trim().toLowerCase();
  const shown = names.filter((n) => n.name.toLowerCase().includes(said)).slice(0, 8);
  useLayoutEffect(() => {
    // Under the cursor, and inside the screen.
    const spot = (() => {
      try {
        return view.coordsAtPos(view.state.selection.from);
      } catch {
        return { left: 0, bottom: 0, top: 0 };
      }
    })();
    const el = box.current!;
    const { height, width } = el.getBoundingClientRect();
    const low = spot.bottom + height + 12 > window.innerHeight;
    el.style.top = `${Math.max(8, low ? spot.top - height - 6 : spot.bottom + 6)}px`;
    el.style.left = `${Math.max(8, Math.min(spot.left, window.innerWidth - width - 8))}px`;
  }, [view]);
  const leave = (written?: string) => {
    onClose();
    if (written) view.dispatch(view.state.tr.insertText(written));
    view.focus();
  };
  const pick = (x?: Name) => {
    if (!x) return leave(`@${text}`);
    onClose();
    callIn(view, x);
    view.focus();
  };
  useEffect(() => {
    const away = (e: Event) => !box.current?.contains(e.target as Node) && onClose();
    document.addEventListener("pointerdown", away, true);
    return () => document.removeEventListener("pointerdown", away, true);
  }, [onClose]);
  return (
    <div ref={box} className="menu-list w-call" role="dialog" aria-label={w.book.pickFrom}>
      <input
        className="input"
        dir="auto"
        autoFocus
        aria-label={w.studio.search}
        placeholder={w.studio.search}
        value={text}
        onChange={(e) => {
          setText(e.target.value);
          setAt(0);
        }}
        onKeyDown={(e) => {
          const by = { ArrowDown: 1, ArrowUp: -1 }[e.key];
          if (by && shown.length) setAt((at + by + shown.length) % shown.length);
          else if (e.key === "Enter" || e.key === "Tab") pick(shown[at]);
          else if (e.key === "Escape") leave(`@${text}`);
          else if (e.key === "Backspace" && !text) leave();
          else return;
          e.preventDefault();
          e.stopPropagation();
        }}
      />
      {shown.map((x, i) => (
        <button
          key={x.id}
          type="button"
          className={`pick${i === at ? " on" : ""}`}
          onClick={() => pick(x)}
        >
          <bdi>{x.name}</bdi>
          <span className="mt">{x.role ?? w.book.tabs[x.kind]}</span>
        </button>
      ))}
      {!shown.length && <p className="mt">{w.book.none}</p>}
    </div>
  );
}
