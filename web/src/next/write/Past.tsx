import { useEffect, useState } from "react";
import type { GivenLine } from "../data/types";
import { Refused, Offline } from "../data/wire";
import { Button, Said, Waiting, Window } from "../base/pieces";
import { useLang, useWords, whenBig } from "../words";
import { putBack, setWords, useDesk } from "./desk";
import { changes, shown } from "./page";
import { findLine, findReel, pageOf } from "./schema";

interface History {
  versions: {
    v: number;
    at: string;
    who: string;
    content: GivenLine[];
    given: boolean;
    kept: boolean;
  }[];
  lines: { n: number; line: string; text: string; at: string; who: string }[];
}
/** Everything a reel has been, newest first, and a way back to each. */
export function Past({ reel, onClose }: { reel: string; onClose: () => void }) {
  const { store, state, view, still } = useDesk();
  const w = useWords();
  const lang = useLang();
  const [got, setGot] = useState<History | string>();
  useEffect(() => {
    let here = true;
    store.typist.flush();
    store.wire
      .call<History>("next_past", { p_reel: reel })
      .then((x) => here && setGot(x))
      .catch((e: unknown) => {
        if (!here) return;
        setGot(e instanceof Offline ? "offline" : e instanceof Refused ? e.code : "broken");
      });
    return () => void (here = false);
  }, [store, reel]);
  const f = findReel(state.doc, reel);
  const now = f ? shown(pageOf(f.node), "all") : [];
  const rows =
    typeof got === "object"
      ? [
          ...got.versions.map((x) => ({ at: x.at, key: `v${x.v}`, v: x })),
          ...got.lines.map((x) => ({ at: x.at, key: `l${x.n}`, l: x })),
        ].sort((a, b) => (a.at < b.at ? 1 : -1))
      : [];
  return (
    <Window title={w.write.pastTitle} onClose={onClose}>
      {got === undefined ? (
        <Waiting />
      ) : typeof got === "string" ? (
        <p className="lead">{w.no[got as "broken"] ?? w.no.broken}</p>
      ) : !rows.length ? (
        <p className="lead">{w.write.pastEmpty}</p>
      ) : (
        <ul className="w-past">
          {rows.map((r) => {
            const v = "v" in r ? r.v : undefined;
            const l = "l" in r ? r.l : undefined;
            const scope = v?.content.some((x) => !["title", "idea", "hook"].includes(x.kind))
              ? "all"
              : "idea";
            const same = v && !changes(v.content, scope === "all" ? now : shown(now, "idea")).size;
            const there = l && findLine(state.doc, l.line);
            // What this one said where it differs from the page today, and its first words if it doesn't.
            const other = v?.content.filter((x) => now.find((n) => n.id === x.id)?.text !== x.text);
            const show = v ? (other!.length ? other! : v.content).slice(0, 4) : [];
            return (
              <li key={r.key}>
                <b>
                  {v
                    ? (v.kept ? w.write.pastFixed : w.write.pastSent)(v.who)
                    : w.write.pastWords(l!.who)}
                </b>
                <span className="mt">{whenBig(r.at, lang)}</span>
                {(v ? show.map((x) => x.text) : [l!.text]).map((t, i) => (
                  <p key={i}>
                    <Said>{t}</Said>
                  </p>
                ))}
                {same ? (
                  <span className="mt">{w.write.sameAsNow}</span>
                ) : (
                  !still &&
                  (v ? scope === "all" : there) && (
                    <Button
                      onClick={() => {
                        if (v) putBack(view, reel, v.content);
                        else setWords(view, l!.line, l!.text);
                        store.say("restored");
                        onClose();
                      }}
                    >
                      {w.write.bringBack}
                    </Button>
                  )
                )}
              </li>
            );
          })}
        </ul>
      )}
    </Window>
  );
}
