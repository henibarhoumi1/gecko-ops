import { useEffect, useRef, useState, type FormEvent } from "react";
import type { FullReel, Month } from "../data/types";
import { useApp } from "../base/context";
import { Button, Said } from "../base/pieces";
import { Film, clock, type FilmHandle } from "../base/film";
import { useWords } from "../words";
import { Notes, Spot } from "./CutWindow";

interface Mine {
  id: string;
  text: string;
  spot: number | null;
}
/** What somebody has written and not sent yet stays on this device, even if the page closes. */
function kept(key: string): Mine[] {
  try {
    return (JSON.parse(localStorage.getItem(key) ?? "[]") as Mine[]) ?? [];
  } catch {
    return [];
  }
}

/** A video, for the client: watch it, stop it where something should change, say it, or say yes. */
export function ClientCut({
  month,
  reel,
  onNext,
}: {
  month: Month;
  reel: FullReel;
  onNext: () => void;
}) {
  const { store } = useApp();
  const w = useWords();
  const c = w.cut;
  const film = useRef<FilmHandle>(null);
  const cut = reel.cut!;
  const key = `gecko-notes-${reel.id}-${cut.v}`;
  const [mine, setMine] = useState<Mine[]>(() => kept(key));
  const [text, setText] = useState("");
  const [spot, setSpot] = useState<number | null>(null);
  const [writing, setWriting] = useState(false);
  const asks = reel.step === "edit" && reel.stand === "sent" && reel.turn === "client" && month.may;
  useEffect(() => {
    try {
      if (mine.length) localStorage.setItem(key, JSON.stringify(mine));
      else localStorage.removeItem(key);
    } catch {
      // storage is closed: the notes live as long as the page
    }
  }, [mine, key]);

  const stop = () => {
    const at = film.current?.hold() ?? 0;
    setSpot(at > 0.3 ? Math.round(at * 10) / 10 : null);
    setWriting(true);
  };
  const add = (e: FormEvent) => {
    e.preventDefault();
    if (text.trim())
      setMine((all) =>
        [...all, { id: crypto.randomUUID(), text: text.trim(), spot }].sort(
          (a, b) => (a.spot ?? -1) - (b.spot ?? -1),
        ),
      );
    setText("");
    setWriting(false);
  };
  const say = (what: "yes" | "answer", data: Record<string, unknown>) => {
    store.press(what, reel.id, data, String(reel.table));
    setMine([]);
    store.say("answered");
    onNext();
  };
  return (
    <div className="cc">
      {cut.file && <Film ref={film} file={cut.file} />}
      {cut.v > 1 && (
        <p className="mt">
          {c.version(cut.v)}
          {cut.changed && (
            <>
              {": "}
              <Said>{cut.changed}</Said>
            </>
          )}
        </p>
      )}
      {asks && (
        <>
          {mine.length > 0 && (
            <ul className="cc-mine">
              {mine.map((n) => (
                <li key={n.id}>
                  <Spot at={n.spot} film={film} />
                  <Said>{n.text}</Said>
                  <Button
                    look="quiet"
                    aria-label={c.remove(n.text)}
                    onClick={() => setMine(mine.filter((x) => x !== n))}
                  >
                    {c.removeIt}
                  </Button>
                </li>
              ))}
            </ul>
          )}
          {writing ? (
            <form className="cr-e" onSubmit={add}>
              <p className="cc-at">
                {spot === null ? c.onWhole : c.onSpot(clock(spot))}
                {spot !== null && (
                  <Button look="quiet" onClick={() => setSpot(null)}>
                    {c.notASpot}
                  </Button>
                )}
              </p>
              <textarea
                className="input"
                dir="auto"
                rows={3}
                autoFocus
                maxLength={2000}
                value={text}
                aria-label={c.what}
                onChange={(e) => setText(e.target.value)}
              />
              <Button look="main" type="submit">
                {c.add1}
              </Button>
              <Button look="quiet" onClick={() => setWriting(false)}>
                {w.read.cancel}
              </Button>
            </form>
          ) : (
            <div className="cr-f">
              {mine.length ? (
                <Button
                  look="main"
                  tall
                  onClick={() =>
                    say("answer", {
                      items: mine.map((n) => ({ ...n, kind: "note" })),
                      if_done: false,
                    })
                  }
                >
                  {c.sendMine(mine.length)}
                </Button>
              ) : (
                <Button look="main" tall onClick={() => say("yes", {})}>
                  {c.yes}
                </Button>
              )}
              <Button tall onClick={stop}>
                {mine.length ? c.another : c.change}
              </Button>
              <p className="mt">{mine.length ? c.once : c.lead}</p>
            </div>
          )}
        </>
      )}
      {reel.step === "ready" && <Files reel={reel} />}
      <Notes notes={reel.notes ?? []} film={film} />
    </div>
  );
}

function Files({ reel }: { reel: FullReel }) {
  const { store } = useApp();
  const c = useWords().cut;
  if (!reel.final) return <p className="mt">{c.soon}</p>;
  if (reel.final.locked) return <p className="mt">{c.balance}</p>;
  return (
    <div className="cr-f">
      <a className="btn main tall" href={reel.final.link} target="_blank" rel="noreferrer">
        {c.openFiles}
      </a>
      <Button tall onClick={() => store.press("posted", reel.id)}>
        {c.posted}
      </Button>
    </div>
  );
}
