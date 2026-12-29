import { useRef, useState } from "react";
import type { FullReel, Shown } from "../data/types";
import { Button, Said } from "../base/pieces";
import { useWords } from "../words";
import { Look, noteName, samePlace, type LookHandle } from "./LookAt";

/** Two versions next to each other, with what was asked on each. */
export function Beside({ reel, tried }: { reel: FullReel; tried?: { n: number; shown: Shown } }) {
  const w = useWords();
  const r = w.review;
  const cuts = reel.cuts ?? [];
  const all = [
    ...(tried ? [{ id: "try", name: r.tried(tried.n), shown: tried.shown, v: 0 }] : []),
    ...cuts.map((c) => ({ id: String(c.v), name: w.cut.version(c.v), shown: c as Shown, v: c.v })),
  ];
  // The one before on the left, the latest on the right: as they are read.
  const [picked, setPicked] = useState([all[1]!.id, all[0]!.id]);
  const looks = [useRef<LookHandle>(null), useRef<LookHandle>(null)];
  const [playing, setPlaying] = useState(false);
  const films = !cuts[0]?.files;
  return (
    <div className="beside">
      {films && (
        <Button
          onClick={() => {
            for (const l of looks)
              if (playing) l.current?.hold();
              else l.current?.play();
            setPlaying(!playing);
          }}
        >
          {playing ? r.stopBoth : r.playBoth}
        </Button>
      )}
      <div className="beside-two">
        {picked.map((id, i) => {
          const one = all.find((x) => x.id === id)!;
          const notes = (reel.notes ?? []).filter((n) => n.v === one.v);
          return (
            <section key={i}>
              <select
                className="input slim"
                aria-label={i ? r.right : r.left}
                value={id}
                onChange={(e) => setPicked(picked.map((x, k) => (k === i ? e.target.value : x)))}
              >
                {all.map((x) => (
                  <option key={x.id} value={x.id}>
                    {x.name}
                  </option>
                ))}
              </select>
              <Look key={id} ref={looks[i]} shown={one.shown} kind={reel.kind} />
              {one.shown.changed && (
                <p className="mt">
                  <Said>{one.shown.changed}</Said>
                </p>
              )}
              {notes.length > 0 && (
                <>
                  <h3 className="mt">{r.asked}</h3>
                  <ul className="beside-notes">
                    {notes.map((n) => (
                      <li key={n.id}>
                        <button
                          type="button"
                          className="spot"
                          onClick={() => {
                            // The same second on both: what they asked, and what came of it.
                            const at = { on: n.on ?? null, spot: n.spot };
                            looks.forEach((l, k) => {
                              const there = all.find((x) => x.id === picked[k])!.shown;
                              l.current?.go(samePlace(at, one.shown, there));
                            });
                          }}
                        >
                          {noteName(n, cuts, reel.kind, w) || w.cut.whole}
                        </button>
                        <Said>{n.text}</Said>
                      </li>
                    ))}
                  </ul>
                </>
              )}
            </section>
          );
        })}
      </div>
    </div>
  );
}
