import { useState } from "react";
import { Link, Navigate } from "react-router-dom";
import { Icon, Said, Stateful } from "../base/pieces";
import { NoCopy, OldCopy, Saved } from "../base/Trouble";
import { ResultWindow } from "../studio/ResultWindow";
import {
  byFormat,
  byHook,
  didAt,
  numbersOf,
  reportOf,
  toCount,
  winner,
  type OnlineReel,
  type ResultThing,
  type Results as All,
} from "../studio/results";
import type { Formats } from "../studio/formats";
import { useList } from "../studio/things";
import { calendarDay, monthName, useLang, useWords } from "../words";
import { formatsOf } from "../write/formats";
import { mayRun } from "./Team";
import { useTitle } from "./title";

type Win = { reel: OnlineReel; at: "7" | "30"; thing?: ResultThing };
/** What everything online did, and what it teaches the next month. */
export function Results() {
  const { store, list, copy } = useList<All>("results");
  const { list: own } = useList<Formats>("formats");
  const all = useWords();
  const w = all.results;
  const lang = useLang();
  const [win, setWin] = useState<Win | null>(null);
  useTitle(w.title);
  const home = store.home()!;
  if (!mayRun(home.me)) return <Navigate to="/" replace />;
  const brand = (id: string) => home.brands.find((b) => b.id === id)?.name ?? "";
  const n = (x: number) => x.toLocaleString(lang === "fr" ? "fr-FR" : "en-GB");
  const name = (r: OnlineReel) => r.title.trim() || all.month.untitled;
  const numbers = list ? numbersOf(list) : [];
  const count = list ? toCount(list) : [];
  const months = [...new Set(list?.reels.map((r) => r.month))];
  const open = (reel: OnlineReel) => {
    const these = numbers.filter((x) => x.reel === reel.id);
    const thing = these.find((x) => x.at === "30") ?? these[0];
    setWin({ reel, at: thing?.at ?? "7", thing });
  };
  const formats = list ? byFormat(list) : [];
  const firsts = list ? byHook(list).slice(0, 8) : [];
  const formatName = (id: string) =>
    formatsOf(lang).find((f) => f.id === id)?.name ??
    own?.items.find((f) => f.id === id)?.name ??
    id;
  return (
    <div className="mid">
      <header className="top">
        <span className="crumb">
          <b>{w.title}</b>
        </span>
        <Saved />
      </header>
      <main className="page">
        <div className="page-in">
          {!list ? (
            <NoCopy copy={copy} />
          ) : !list.reels.length ? (
            <Stateful title={w.empty}>{w.lead}</Stateful>
          ) : (
            <>
              <OldCopy copy={copy} />
              <section>
                <h2 className="h2">{w.count}</h2>
                {!count.length && <p className="mt">{w.countNone}</p>}
                <ul className="to-list">
                  {count.map(({ reel, at }) => (
                    <li key={reel.id}>
                      <button
                        type="button"
                        aria-label={w.writeOf(name(reel))}
                        onClick={() => setWin({ reel, at })}
                      >
                        <span>
                          <b>
                            <Said>{name(reel)}</Said>
                          </b>
                          <span className="mt">
                            <Said>{`${brand(reel.brand)}, ${w.at[at]}`}</Said>
                          </span>
                        </span>
                        <Icon name="right" />
                      </button>
                    </li>
                  ))}
                </ul>
              </section>
              {months.map((m) => {
                const reels = list.reels.filter((r) => r.month === m);
                const report = reportOf(list, m);
                const title = w.reportOf(
                  brand(reels[0]!.brand),
                  monthName(reels[0]!.month_name, lang, true),
                );
                return (
                  <section key={m} className="ta-g">
                    <div className="side-h">
                      <h2 className="h2">
                        <Said>{title}</Said>
                      </h2>
                      <Link
                        className="btn"
                        to={`/results/${m}`}
                        aria-label={`${w.report}, ${title}`}
                      >
                        {w.report}
                      </Link>
                    </div>
                    {report?.given && (
                      <p className="mt">{w.given(calendarDay(report.given, lang, true))}</p>
                    )}
                    <ul className="to-list">
                      {reels.map((r) => {
                        const won = winner(numbers, r.id);
                        const [d7, d30] = [didAt(numbers, r.id, "7"), didAt(numbers, r.id, "30")];
                        return (
                          <li key={r.id}>
                            <button type="button" onClick={() => open(r)}>
                              <span>
                                <b>
                                  <Said>{name(r)}</Said>
                                </b>
                                <span className="mt">
                                  {won
                                    ? w.won(
                                        w.whichBig[won.hook],
                                        n(Math.max(won.a, won.b)),
                                        n(Math.min(won.a, won.b)),
                                      )
                                    : w.online(calendarDay(r.day, lang, true))}
                                </span>
                              </span>
                              <span className="re-n mt">
                                {d7?.views !== undefined && (
                                  <span>
                                    <b>{n(d7.views)}</b> {w.at[7]}
                                  </span>
                                )}
                                {d30?.views !== undefined && (
                                  <span>
                                    <b>{n(d30.views)}</b> {w.at[30]}
                                  </span>
                                )}
                                {!d7 && !d30 && w.none}
                              </span>
                            </button>
                          </li>
                        );
                      })}
                    </ul>
                  </section>
                );
              })}
              <section className="ta-g">
                <h2 className="h2">{w.works}</h2>
                {!formats.length && !firsts.length && <p className="mt">{w.worksNone}</p>}
                {formats.length > 0 && (
                  <>
                    <h3 className="mt re-h">{w.formats}</h3>
                    <ul className="re-l">
                      {formats.map((f) => (
                        <li key={f.format}>
                          <Said>{formatName(f.format)}</Said>
                          <span className="mt">{w.typical(n(f.views), f.n)}</span>
                        </li>
                      ))}
                    </ul>
                  </>
                )}
                {firsts.length > 0 && (
                  <>
                    <h3 className="mt re-h">{w.firsts}</h3>
                    <ul className="re-l">
                      {firsts.map((f) => (
                        <li key={f.key}>
                          <Said>{f.text}</Said>
                          <span className="mt">
                            {w.typical(n(f.views), 1)}, <Said>{brand(f.reel.brand)}</Said>
                          </span>
                        </li>
                      ))}
                    </ul>
                  </>
                )}
              </section>
            </>
          )}
        </div>
      </main>
      {win && list && (
        <ResultWindow
          key={win.thing?.id ?? win.reel.id}
          list={list}
          {...win}
          onOpen={(thing) => setWin({ ...win, at: thing.at, thing })}
          onClose={() => setWin(null)}
        />
      )}
    </div>
  );
}
