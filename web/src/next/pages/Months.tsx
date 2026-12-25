import { useState } from "react";
import { Link } from "react-router-dom";
import { useApp } from "../base/context";
import { Button, Ring, Stateful, isArabic, stageOf } from "../base/pieces";
import { OldCopy, Saved } from "../base/Trouble";
import { monthName, useLang, useWords } from "../words";
import { Bring } from "./Bring";
import { NewMonth } from "./NewMonth";
import { mayRun } from "./Team";
import { useTitle } from "./title";

/** Every running month on one line, with a ring for each reel. */
export function Months() {
  const { store, state } = useApp();
  const w = useWords();
  const lang = useLang();
  const [win, setWin] = useState<{ still: boolean; what?: "bring" } | null>(null);
  const home = store.home()!;
  const may = mayRun(home.me);
  useTitle(w.months.title);
  const add = (look: "main" | "plain") => (
    <Button look={look} onClick={(e) => setWin({ still: e.detail === 0 })}>
      {w.months.new}
    </Button>
  );

  return (
    <div className="mid">
      <header className="top">
        <span className="crumb">
          <b>{w.months.title}</b>
        </span>
        <Saved />
        <span className="sp" />
      </header>
      <main className="page">
        <div className="page-in">
          <OldCopy copy={state.home} />
          {home.months.length === 0 ? (
            <Stateful title={w.months.emptyTitle} act={may && add("main")}>
              {may ? w.months.empty : w.months.emptyEditor}
            </Stateful>
          ) : (
            <>
              <div className="head">
                <h1 className="h1">{w.months.title}</h1>
                {may && add("plain")}
              </div>
              <ul className="list">
                {home.months.map((m) => {
                  const brand = home.brands.find((b) => b.id === m.brand)?.name ?? "";
                  return (
                    <li key={m.id}>
                      <Link className="mo" to={`/months/${m.id}`}>
                        <b>
                          <bdi className={isArabic(brand) ? "ar" : undefined}>{brand}</bdi>
                          <span>, {monthName(m.name, lang, true)}</span>
                        </b>
                        <span className="rings" aria-hidden="true">
                          {m.reels.map((r) => (
                            <Ring key={r.id} stage={stageOf(r)} />
                          ))}
                        </span>
                        <span className="mt">
                          {m.reels.length ? w.months.reels(m.reels.length) : w.months.nothing}
                        </span>
                      </Link>
                    </li>
                  );
                })}
              </ul>
            </>
          )}
          {home.me?.role === "founder" && (
            <p className="after">
              <Button
                look="quiet"
                onClick={(e) => setWin({ still: e.detail === 0, what: "bring" })}
              >
                {w.bring.open}
              </Button>
            </p>
          )}
        </div>
      </main>
      {win?.what === "bring" && <Bring still={win.still} onClose={() => setWin(null)} />}
      {win && !win.what && <NewMonth still={win.still} onClose={() => setWin(null)} />}
    </div>
  );
}
