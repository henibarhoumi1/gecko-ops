import { useEffect, useLayoutEffect, useMemo, useReducer, useRef, useState } from "react";
import { createPortal } from "react-dom";
import { baseKeymap } from "prosemirror-commands";
import { history, redo, redoDepth, undo, undoDepth } from "prosemirror-history";
import { keymap } from "prosemirror-keymap";
import { EditorState } from "prosemirror-state";
import { EditorView } from "prosemirror-view";
import type { Month } from "../data/types";
import { useApp } from "../base/context";
import { useWords } from "../words";
import {
  back,
  carry,
  clear,
  cycle,
  double,
  enter,
  ids,
  paste,
  remove,
  softBreak,
  step,
  stepReel,
} from "./keys";
import { DeskContext, editors, type Desk as DeskOf } from "./desk";
import { docOf, lineAttrs, pageOf, reelAttrs, schema } from "./schema";
import { Slots } from "./views";
import { Sync } from "./sync";
import { finder } from "./finder";
import { Foot, Head, LineAround, Under } from "./Around";
import { Call } from "./Call";
import { mmss, timeline } from "./page";
import type { CSSProperties, ReactNode } from "react";

const plugins = [
  keymap({
    Enter: enter,
    Backspace: back,
    "Shift-Backspace": back,
    Delete: remove,
    Tab: cycle(1),
    "Shift-Tab": cycle(-1),
    "Shift-Enter": softBreak,
    "Alt-ArrowUp": step(-1),
    "Alt-ArrowDown": step(1),
    "Alt-Shift-ArrowUp": stepReel(-1),
    "Alt-Shift-ArrowDown": stepReel(1),
    "Mod-d": double,
    "Mod-z": undo,
    "Shift-Mod-z": redo,
    "Mod-y": redo,
  }),
  keymap(baseKeymap),
  history({ newGroupDelay: 600 }),
  ids,
  finder,
];

/**
 * The page of a month. The words live in the editor. Everything typed goes out line by line, and what comes from elsewhere
 * is put in without moving the cursor. Around each reel and line, React draws what belongs there.
 */
export function Desk({
  month,
  two,
  onReady,
  before,
  panel,
  after,
  past,
  aloud,
  cut,
}: {
  month: Month;
  two: boolean;
  onReady?: (view: EditorView | null) => void;
  before?: ReactNode;
  panel: ReactNode;
  after: ReactNode;
  past: (reel: string) => void;
  aloud: (reel: string) => void;
  cut: (reel: string) => void;
}) {
  const { store } = useApp();
  const w = useWords();
  const host = useRef<HTMLDivElement>(null);
  const [, draw] = useReducer((n: number) => n + 1, 0);
  const [slots] = useState(() => new Slots(() => queueMicrotask(draw)));
  const [desk, setDesk] = useState<{ view: EditorView; state: EditorState; sync: Sync } | null>(
    null,
  );
  const may = useRef(month.may);
  const [calling, setCalling] = useState(false);
  const label = w.write.toolbar;

  useLayoutEffect(() => {
    const first = store.month(month.id)!;
    const sync = new Sync(month.id, {
      type: (op) => store.typist.type(op),
      restore: (reel) => void store.press("restore", reel),
      drop: (reel) => void store.press("drop", reel),
    });
    sync.know(first.reels);
    const view: EditorView = new EditorView(host.current!, {
      state: EditorState.create({ doc: docOf(first.reels), plugins }),
      nodeViews: slots.views,
      editable: () => may.current,
      attributes: { role: "textbox", "aria-multiline": "true", spellcheck: "false" },
      handlePaste(v, e) {
        const html = e.clipboardData?.getData("text/html") ?? "";
        const text = e.clipboardData?.getData("text/plain") ?? "";
        if (html.includes("data-pm-slice") || !text) return false;
        const room = clear(v.state);
        if (room) v.dispatch(room);
        const tr =
          paste(v.state, text) ??
          v.state.tr.insertText(text.replace(/\s*\n\s*/g, " ").trim()).scrollIntoView();
        v.dispatch(tr);
        return true;
      },
      // Typing or cutting over several reels: each keeps its own.
      handleTextInput(v, _from, _to, text) {
        const room = clear(v.state);
        if (room) v.dispatch(room.insertText(text));
        if (room) return true;
        // "@" at the start of a word calls somebody, a place, or a thing from the book.
        const { parent, parentOffset } = v.state.selection.$from;
        const before = parent.textBetween(Math.max(0, parentOffset - 1), parentOffset, " ", " ");
        const line = parent.type === schema.nodes.line;
        if (text === "@" && line && /^\s?$/.test(before) && store.home()?.book?.length) {
          setCalling(true);
          return true;
        }
        // "/" on an empty line opens the list of what a line can be.
        const { $from } = v.state.selection;
        const kind =
          text === "/" && !$from.parent.content.size && $from.parent.type === schema.nodes.line
            ? slots.lines.get(lineAttrs($from.parent).id)?.kind.querySelector("button")
            : null;
        kind?.click();
        return !!kind;
      },
      handleDOMEvents: {
        cut(v, e) {
          const room = v.editable && clear(v.state);
          if (!room || !e.clipboardData) return false;
          const { dom, text } = v.serializeForClipboard(v.state.selection.content());
          e.preventDefault();
          e.clipboardData.clearData();
          e.clipboardData.setData("text/html", dom.innerHTML);
          e.clipboardData.setData("text/plain", text);
          v.dispatch(room);
          return true;
        },
      },
      clipboardTextSerializer: (slice) =>
        slice.content.textBetween(0, slice.content.size, "\n", "\n"),
      dispatchTransaction(tr) {
        const next = view.state.apply(tr);
        view.updateState(next);
        if (tr.docChanged && tr.getMeta("from") !== "elsewhere") sync.push(next.doc);
        setDesk({ view, state: next, sync });
      },
    });
    editors.set(view.dom, view);
    const still = dragging(view, slots);
    setDesk({ view, state: view.state, sync });
    onReady?.(view);
    return () => {
      store.typist.flush();
      onReady?.(null);
      still();
      view.destroy();
    };
    // One editor for one month. What the month becomes later comes in below.
  }, [store, slots, month.id, onReady]);

  useLayoutEffect(() => {
    may.current = month.may;
    desk?.view.setProps({
      attributes: {
        role: "textbox",
        "aria-multiline": "true",
        "aria-label": label,
        spellcheck: "false",
      },
    });
  }, [desk?.view, month.may, label]);

  // Something came from elsewhere, or a press moved a reel. Never in the middle of a composed letter.
  useEffect(() => {
    if (!desk || desk.view.isDestroyed) return;
    const take = () => {
      const now = store.month(month.id);
      if (!now || desk.view.isDestroyed) return;
      const tr = desk.sync.pull(desk.view.state, now.reels);
      if (tr) desk.view.dispatch(tr);
    };
    if (!desk.view.composing) return take();
    const dom = desk.view.dom;
    const later = () => setTimeout(take, 60);
    dom.addEventListener("compositionend", later, { once: true });
    return () => dom.removeEventListener("compositionend", later);
  }, [store, month, desk]);

  // Side by side, a picture stands beside everything heard and read over it. The page says which rows that is.
  useLayoutEffect(() => {
    desk?.state.doc.forEach((reel) => {
      let row = 4; // after the status, the title and the time
      let see: { at: HTMLElement; from: number; beat: boolean } | null = null;
      const close = () => {
        if (!see) return;
        row = Math.max(row, see.from + 1);
        see.at.style.setProperty("--row", `${see.from} / ${row}`);
        see = null;
      };
      reel.forEach((line, _p, i) => {
        const a = lineAttrs(line);
        const at = i ? slots.lines.get(a.id)?.dom : undefined;
        if (!at) return;
        const over = a.kind === "say" || a.kind === "screen" || a.kind === "sound";
        const first = over && see?.from === row && see.beat;
        at.toggleAttribute("data-lead", !!first);
        if (!over) close();
        if (a.kind === "see") return void (see = { at, from: row, beat: !!a.about.beat });
        at.style.setProperty("--row", String(row++));
      });
      close();
    });
  }, [desk, slots]);

  const value = useMemo<DeskOf | null>(
    () =>
      desk && {
        store,
        month,
        view: desk.view,
        state: desk.state,
        still: !month.may,
        past,
        aloud,
        cut,
      },
    [store, month, desk, past, aloud, cut],
  );
  const around: ReactNode[] = [];
  if (value) {
    const known = new Map(month.reels.map((r) => [r.id, r]));
    value.state.doc.forEach((node, _pos, i) => {
      const { id } = reelAttrs(node);
      const at = slots.reels.get(id);
      const reel = known.get(id);
      if (at) {
        around.push(
          createPortal(<Head node={node} reel={reel} n={i + 1} />, at.head, `${id} head`),
          createPortal(<Under node={node} />, at.under, `${id} under`),
          createPortal(<Foot node={node} reel={reel} />, at.foot, `${id} foot`),
        );
      }
      const count: Record<string, number> = {};
      const time = timeline(pageOf(node));
      node.forEach((line, _p, k) => {
        if (!k) return;
        const a = lineAttrs(line);
        const n = (count[a.kind] = (count[a.kind] ?? 0) + 1);
        const spot = slots.lines.get(a.id);
        if (spot)
          around.push(
            <LineAround
              key={a.id}
              line={line}
              reel={reel}
              page={pageOf(node)}
              n={n}
              spot={spot}
              block={time.blocks.find((b) => b.see === a.id)}
              timed={reelAttrs(node).kind === "reel"}
            />,
          );
      });
    });
  }

  return (
    <DeskContext.Provider value={value}>
      <main className="page" data-two={two || undefined}>
        {before}
        <div
          className="write"
          ref={host}
          style={{ "--name": JSON.stringify(w.write.name) } as CSSProperties}
        />
        {value && around}
        {value && calling && (
          <Call
            view={value.view}
            names={store.home()?.book ?? []}
            onClose={() => setCalling(false)}
          />
        )}
        {after}
      </main>
      {value && panel}
    </DeskContext.Provider>
  );
}

/** A line is dragged by its kind, and lands where the bar is. The editor doesn't hear what happens around the words, so this listens by itself. */
function dragging(view: EditorView, slots: Slots): () => void {
  const page = view.dom;
  let from: HTMLElement | null = null;
  const id = (dom?: Element) => [...slots.lines].find(([, x]) => x.dom === dom)?.[0];
  const start = (e: DragEvent) => {
    const grip = (e.target as Element).closest?.("[draggable=true]");
    if (!view.editable || !grip || !e.dataTransfer) return;
    from = grip.closest<HTMLElement>("[data-line]");
    if (!from) return;
    e.dataTransfer.effectAllowed = "move";
    e.dataTransfer.setData("application/x-gecko-line", "1");
    e.dataTransfer.setDragImage(from, 0, 12);
    e.stopPropagation();
  };
  const move = (e: DragEvent) => {
    if (!from) return;
    e.preventDefault();
    e.stopPropagation();
    over(page, e);
  };
  const drop = (e: DragEvent) => {
    if (!from) return;
    e.preventDefault();
    e.stopPropagation();
    const spot = over(page, e);
    const line = id(from);
    const to = id(spot?.line);
    end();
    const tr = line && to && spot ? carry(view.state, line, to, spot.after) : null;
    if (tr) view.dispatch(tr);
    view.focus();
  };
  const end = () => {
    from = null;
    over(page);
  };
  const all = { dragstart: start, dragover: move, drop, dragend: end } as const;
  for (const [name, f] of Object.entries(all))
    page.addEventListener(name, f as EventListener, true);
  return () => {
    for (const [name, f] of Object.entries(all))
      page.removeEventListener(name, f as EventListener, true);
  };
}

/** The bar between two lines while one is dragged. Without an event it goes away. */
function over(page: HTMLElement, e?: DragEvent) {
  page.querySelectorAll("[data-drop]").forEach((x) => x.removeAttribute("data-drop"));
  const line = (e?.target as Element | undefined)?.closest?.<HTMLElement>("[data-line]");
  if (!e || !line) return null;
  const r = line.getBoundingClientRect();
  const after = e.clientY > r.top + r.height / 2;
  line.dataset.drop = after ? "after" : "before";
  return { line, after };
}

export const canUndo = (s: EditorState) => undoDepth(s) > 0;
export const canRedo = (s: EditorState) => redoDepth(s) > 0;
export { undo, redo, mmss };
