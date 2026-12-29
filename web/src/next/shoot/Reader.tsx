import { useEffect, useRef, useState } from "react";
import { useApp } from "../base/context";
import { Button, Icon, IconButton, Said } from "../base/pieces";
import type { Line } from "../data/types";
import { useWords } from "../words";
import type { Mark, Shot } from "./day";
import { memo, useHow, useNameOf } from "./use";

const SIZES = [24, 30, 38, 48, 60, 76];
const KEEP = "gecko-next-letters";

/** The words of one shot, big enough to read from behind the camera. A press on a line changes it, in the script itself. */
export function Reader({
  shots,
  at,
  marks,
  onAt,
  onMark,
  onClose,
}: {
  shots: Shot[];
  at: string;
  marks: Map<string, Mark>;
  onAt: (id: string) => void;
  onMark: (shot: Shot, state: "got" | "again") => void;
  onClose: () => void;
}) {
  const w = useWords();
  const s = w.shoots;
  const how = useHow();
  const nameOf = useNameOf();
  const box = useRef<HTMLDialogElement>(null);
  const [size, setSize] = useState(() => Math.min(SIZES.length - 1, Number(memo.get(KEEP) ?? 2)));
  const [line, setLine] = useState<Line | null>(null);
  const i = Math.max(
    0,
    shots.findIndex((x) => x.id === at),
  );
  const shot = shots[i]!;
  const go = (by: number) => {
    const to = shots[i + by];
    if (!to) return;
    setLine(null);
    onAt(to.id);
  };
  const letters = (by: number) => {
    const n = Math.min(SIZES.length - 1, Math.max(0, size + by));
    setSize(n);
    memo.set(KEEP, String(n));
  };
  useEffect(() => {
    const d = box.current!;
    const before = document.activeElement as HTMLElement | null;
    if (!d.open) d.showModal();
    return () => {
      d.close();
      if (before?.isConnected) before.focus();
    };
  }, []);
  // The screen stays on while somebody reads from it, where the device can do that.
  useEffect(() => {
    let lock: { release(): Promise<void> } | undefined;
    let shut = false;
    const ask = () =>
      void navigator.wakeLock
        ?.request("screen")
        .then((l) => (shut ? void l.release() : (lock = l)))
        .catch(() => {});
    const back = () => document.visibilityState === "visible" && ask();
    ask();
    document.addEventListener("visibilitychange", back);
    return () => {
      shut = true;
      document.removeEventListener("visibilitychange", back);
      void lock?.release().catch(() => {});
    };
  }, []);
  const mark = marks.get(shot.id);
  const got = mark?.state === "got";
  return (
    <dialog
      ref={box}
      className="reader"
      aria-label={s.read}
      onCancel={(e) => (e.preventDefault(), line ? setLine(null) : onClose())}
      onKeyDown={(e) => {
        if (line || e.target instanceof HTMLTextAreaElement) return;
        if (e.key === "ArrowRight") go(1);
        if (e.key === "ArrowLeft") go(-1);
      }}
    >
      <header className="rd-top">
        <span className="mt">
          {s.progress(i + 1, shots.length)}
          {shot.reel && (
            <>
              {", "}
              <bdi>{shot.reel.title.trim() || w.month.untitled}</bdi>
            </>
          )}
        </span>
        <span className="sp" />
        <button
          type="button"
          className="ib"
          aria-label={s.smaller}
          disabled={!size}
          onClick={() => letters(-1)}
        >
          <span aria-hidden="true">A</span>
        </button>
        <button
          type="button"
          className="ib rd-big"
          aria-label={s.bigger}
          disabled={size === SIZES.length - 1}
          onClick={() => letters(1)}
        >
          <span aria-hidden="true">A</span>
        </button>
        <IconButton icon="x" label={w.done.close} onClick={onClose} />
      </header>
      <div className="rd-in" style={{ fontSize: SIZES[size] }}>
        <p className="rd-see">
          <Said>{nameOf(shot)}</Said>
          {how(shot) && <span className="mt">{how(shot)}</span>}
        </p>
        {!shot.lines.length && <p className="rd-see mt">{s.nothingSaid}</p>}
        {shot.lines.map((l) =>
          line?.id === l.id ? (
            <LineEdit key={l.id} line={l} reel={shot.reel!.id} onClose={() => setLine(null)} />
          ) : (
            <button
              key={l.id}
              type="button"
              className={`rd-line ${l.kind}`}
              title={s.line}
              onClick={() => setLine(l)}
            >
              {l.kind !== "say" && <span className="mt">{w.write.kind[l.kind as "hook"]}</span>}
              <Said>{l.text}</Said>
            </button>
          ),
        )}
      </div>
      <footer className="rd-end">
        <Button tall aria-label={s.previous} disabled={!i} onClick={() => go(-1)}>
          <Icon name="left" />
        </Button>
        <Button tall onClick={() => onMark(shot, "again")}>
          {s.again}
          {!!mark?.takes && <span className="count">{mark.takes}</span>}
        </Button>
        <Button
          tall
          look={got ? "plain" : "main"}
          aria-pressed={got}
          onClick={() => onMark(shot, "got")}
        >
          {got && <Icon name="check" />}
          {s.got}
        </Button>
        <Button tall aria-label={s.next} disabled={i === shots.length - 1} onClick={() => go(1)}>
          <Icon name="right" />
        </Button>
      </footer>
    </dialog>
  );
}

function LineEdit({ line, reel, onClose }: { line: Line; reel: string; onClose: () => void }) {
  const { store } = useApp();
  const w = useWords().shoots;
  const [text, setText] = useState(line.text);
  const save = () => {
    const now = text.trim();
    if (now && now !== line.text) {
      const base = { line: line.id, reel, base: line.rev };
      store.typist.type({ ...base, text: now });
      store.typist.flush();
      store.say("shoots.saved_line", undefined, () => {
        store.typist.type({ ...base, base: line.rev + 1, text: line.text });
        store.typist.flush();
      });
    }
    onClose();
  };
  return (
    <div className="rd-edit">
      <textarea
        className="input"
        dir="auto"
        aria-label={w.line}
        autoFocus
        rows={3}
        value={text}
        onChange={(e) => setText(e.target.value)}
      />
      <Button look="main" onClick={save}>
        {w.lineSave}
      </Button>
    </div>
  );
}
