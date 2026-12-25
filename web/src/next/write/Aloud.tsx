import { useEffect, useRef, useState } from "react";
import { closeHistory } from "prosemirror-history";
import { Button, Window, isArabic } from "../base/pieces";
import { useWords } from "../words";
import { useDesk } from "./desk";
import { md5 } from "./md5";
import { spoken } from "./page";
import { findLine, findReel, pageOf } from "./schema";

const round = (n: number) => Math.round(n * 10) / 10;

/** Big letters, one line at a time. Space at the end of each, and its real seconds take the place of the guess. */
export function Aloud({ reel, onClose }: { reel: string; onClose: () => void }) {
  const { view } = useDesk();
  const w = useWords().write;
  // The words as they were when the reading began.
  const [lines] = useState(() => {
    const f = findReel(view.state.doc, reel);
    const page = f ? pageOf(f.node) : [];
    return page.filter((l) => (l.kind === "say" || l.kind === "hook") && spoken(l.text) > 0);
  });
  const [times, setTimes] = useState<number[] | null>(null);
  const since = useRef(0);
  const at = times?.length ?? -1;
  const done = at >= lines.length;

  const press = useRef(() => {});
  useEffect(() => {
    press.current = () => {
      if (done) return;
      const now = performance.now();
      const took = Math.max(0.3, round((now - since.current) / 1000));
      since.current = now;
      setTimes(times ? [...times, took] : []);
    };
  });
  useEffect(() => {
    const key = (e: KeyboardEvent) => {
      if (e.key !== " ") return;
      // Here Space only means "next", even with a button in focus.
      e.preventDefault();
      e.stopPropagation();
      if (e.type === "keydown" && !e.repeat) press.current();
    };
    document.addEventListener("keydown", key, true);
    document.addEventListener("keyup", key, true);
    return () => {
      document.removeEventListener("keydown", key, true);
      document.removeEventListener("keyup", key, true);
    };
  }, []);
  const again = () => {
    since.current = performance.now();
    setTimes(times!.slice(0, -1));
  };
  const keep = () => {
    const tr = closeHistory(view.state.tr);
    lines.forEach((l, i) => {
      const f = findLine(tr.doc, l.id);
      if (!f) return;
      const aloud = { sec: times![i]!, of: md5(l.text) };
      const about = { ...(f.node.attrs.about as object), aloud };
      tr.setNodeMarkup(f.pos, null, { ...f.node.attrs, about });
    });
    view.dispatch(tr);
    onClose();
  };
  const line = lines[Math.max(0, at)];
  const sum = (x: number[]) => w.seconds(round(x.reduce((a, b) => a + b, 0)));
  return (
    <Window title={w.aloud} onClose={onClose} wide>
      <div className="w-aloud">
        {!lines.length ? (
          <p>{w.aloudNone}</p>
        ) : done ? (
          <>
            <p>{w.aloudDone(sum(times!), sum(lines.map((l) => spoken(l.text))))}</p>
            <div className="w-row">
              <Button look="main" onClick={keep}>
                {w.aloudKeep}
              </Button>
              <Button onClick={() => setTimes(null)}>{w.aloudAgain}</Button>
            </div>
          </>
        ) : (
          <>
            <p dir="auto" className={isArabic(line!.text) ? "ar" : undefined}>
              {line!.text}
            </p>
            <span className="mt">
              {at < 0 ? w.aloudStart : `${w.kind[line!.kind]}, ${at + 1} / ${lines.length}`}
            </span>
            {at > 0 && (
              <div className="w-row">
                <Button look="quiet" onClick={again}>
                  {w.aloudBack}
                </Button>
              </div>
            )}
          </>
        )}
      </div>
    </Window>
  );
}
