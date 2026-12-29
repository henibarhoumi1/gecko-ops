import { useEffect, useRef, useState, type FormEvent } from "react";
import type { FullReel, Month } from "../data/types";
import { useApp } from "../base/context";
import { Button, Said } from "../base/pieces";
import { useWords } from "../words";
import { Beside } from "./Beside";
import { Notes, Spot } from "./CutWindow";
import { Look, placeName, type LookHandle, type Place } from "./LookAt";
import { Handed } from "./HandOver";

interface Mine extends Place {
  id: string;
  text: string;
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
  const film = useRef<LookHandle>(null);
  const cut = reel.cut!;
  const cuts = reel.cuts ?? [cut];
  const set = !!cut.files;
  const [beside, setBeside] = useState(false);
  const name = (at: Place) => placeName(at, cut, reel.kind, w);
  const key = `gecko-notes-${reel.id}-${cut.v}`;
  const [mine, setMine] = useState<Mine[]>(() => kept(key));
  const [text, setText] = useState("");
  const [place, setPlace] = useState<Place>({ on: null, spot: null });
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
    setPlace(film.current?.hold() ?? { on: null, spot: null });
    setWriting(true);
  };
  const add = (e: FormEvent) => {
    e.preventDefault();
    if (text.trim())
      setMine((all) =>
        [...all, { id: crypto.randomUUID(), text: text.trim(), ...place }].sort(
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
      {cuts.length > 1 && (
        <Button look="quiet" className="beside-go" onClick={() => setBeside(!beside)}>
          {beside ? w.review.one : w.review.beside}
        </Button>
      )}
      {beside ? <Beside reel={reel} /> : <Look ref={film} shown={cut} kind={reel.kind} />}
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
      {asks && !beside && (
        <>
          {mine.length > 0 && (
            <ul className="cc-mine">
              {mine.map((n) => (
                <li key={n.id}>
                  <Spot name={name(n)} onGo={() => film.current?.go(n)} />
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
                {!name(place)
                  ? set
                    ? w.review.onAll
                    : c.onWhole
                  : place.spot === null
                    ? w.review.onPicture(name(place))
                    : c.onSpot(name(place))}
                {name(place) && (
                  <Button look="quiet" onClick={() => setPlace({ on: null, spot: null })}>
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
                      items: mine.map(({ on, ...n }) => ({ ...n, line: on, kind: "note" })),
                      if_done: false,
                    })
                  }
                >
                  {c.sendMine(mine.length)}
                </Button>
              ) : (
                <Button look="main" tall onClick={() => say("yes", {})}>
                  {set ? w.review.yes : c.yes}
                </Button>
              )}
              <Button tall onClick={stop}>
                {mine.length ? c.another : c.change}
              </Button>
              <p className="mt">{mine.length ? c.once : set ? w.review.lead : c.lead}</p>
            </div>
          )}
        </>
      )}
      {reel.step === "ready" && <Files reel={reel} />}
      {!beside && <Notes notes={reel.notes ?? []} cuts={cuts} kind={reel.kind} film={film} />}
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
      <Handed final={reel.final} />
      <Button tall onClick={() => store.press("posted", reel.id)}>
        {c.posted}
      </Button>
    </div>
  );
}
