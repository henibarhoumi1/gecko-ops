import { useEffect, useRef, useState, type KeyboardEvent } from "react";
import type { EditorView } from "prosemirror-view";
import { Button, IconButton } from "../base/pieces";
import { useWords } from "../words";
import { finding, look, replace } from "./finder";

/** Find, and write something else in its place. Every reel of the month at once. */
export function Find({
  view,
  may,
  onClose,
}: {
  view: EditorView;
  may: boolean;
  onClose: () => void;
}) {
  const w = useWords().take;
  const [words, setWords] = useState("");
  const [by, setBy] = useState("");
  const box = useRef<HTMLInputElement>(null);
  const [{ at, n }, setSeen] = useState({ at: 0, n: 0 });
  /** What the page answered, and the one the hand is on comes into sight. */
  const see = () => {
    const f = finding.getState(view.state)!;
    setSeen({ at: f.at, n: f.hits.length });
    view.dom.querySelector(".w-hit.on")?.scrollIntoView({ block: "center" });
  };
  useEffect(() => {
    box.current?.focus();
    return () => {
      if (!view.isDestroyed) view.dispatch(look(view.state, { words: "", at: 0 }));
    };
  }, [view]);
  const find = (text: string) => {
    setWords(text);
    view.dispatch(look(view.state, { words: text, at: 0 }));
    see();
  };
  const go = (by: number) => {
    view.dispatch(look(view.state, { at: finding.getState(view.state)!.at + by }));
    see();
  };
  const put = (all: boolean) => {
    view.dispatch(replace(view.state, by, all));
    see();
  };
  const key = (e: KeyboardEvent) => {
    if (e.key === "Escape") {
      onClose();
      view.focus();
    } else if (e.key === "Enter") {
      e.preventDefault();
      if (e.target === box.current) go(e.shiftKey ? -1 : 1);
      else if (n) put(false);
    }
  };
  return (
    <div className="w-find" role="search" aria-label={w.find} onKeyDown={key}>
      <input
        ref={box}
        className="input slim"
        dir="auto"
        aria-label={w.find}
        placeholder={w.find}
        value={words}
        onChange={(e) => find(e.target.value)}
      />
      <span className="mt" role="status">
        {words && (n ? w.nth(at + 1, n) : w.nowhere)}
      </span>
      <IconButton icon="up" label={w.before} disabled={!n} onClick={() => go(-1)} />
      <IconButton icon="down" label={w.after} disabled={!n} onClick={() => go(1)} />
      {may && (
        <>
          <input
            className="input slim"
            dir="auto"
            aria-label={w.by}
            placeholder={w.by}
            value={by}
            onChange={(e) => setBy(e.target.value)}
          />
          <Button disabled={!n} onClick={() => put(false)}>
            {w.one}
          </Button>
          <Button disabled={!n} onClick={() => put(true)}>
            {w.all}
          </Button>
        </>
      )}
      <IconButton icon="x" label={w.close} onClick={() => (onClose(), view.focus())} />
    </div>
  );
}
