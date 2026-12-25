import { useEffect, useState } from "react";
import type { Problem } from "../data/types";
import { useApp } from "../base/context";
import { Bad, Waiting, Window } from "../base/pieces";
import { useLang, useWords, whenBig } from "../words";
import { useNo } from "./no";

/** What broke, for whom, and the presses before it. For the founder. */
export function Problems({ onClose, still }: { onClose: () => void; still?: boolean }) {
  const { store } = useApp();
  const w = useWords();
  const lang = useLang();
  const no = useNo();
  const [list, setList] = useState<Problem[] | null>(null);
  const [bad, setBad] = useState("");
  useEffect(() => {
    let here = true;
    store.wire.call<Problem[]>("next_problems").then(
      (x) => here && setList(x),
      (e: unknown) => here && setBad(no(e)),
    );
    return () => void (here = false);
    // Asked once, when the window opens.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [store]);
  return (
    <Window title={w.problems.title} onClose={onClose} still={still}>
      <p className="mt">{w.problems.lead}</p>
      {bad && <Bad>{bad}</Bad>}
      {!list && !bad && <Waiting />}
      {list?.length === 0 && <p>{w.problems.empty}</p>}
      {!!list?.length && (
        <ul className="list">
          {list.map((p) => (
            <li className="ev" key={p.id}>
              <b>{p.what}</b>
              <span className="mt">
                {[p.who, whenBig(p.at, lang), p.page].filter(Boolean).join(", ")}
              </span>
              {p.presses.length > 0 && (
                <span className="mt">
                  {w.problems.before}: {p.presses.map((x) => x.what).join(", ")}
                </span>
              )}
            </li>
          ))}
        </ul>
      )}
    </Window>
  );
}
