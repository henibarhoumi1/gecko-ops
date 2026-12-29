import { useState } from "react";
import { Link, useNavigate } from "react-router-dom";
import { useApp } from "../base/context";
import { Button, Icon, Said, Stateful } from "../base/pieces";
import { OldCopy, Saved } from "../base/Trouble";
import { here } from "../day/day";
import type { DayRow } from "../shoot/day";
import { FactsWindow } from "../shoot/windows";
import { calendarDay, useLang, useWords } from "../words";
import { useTitle } from "./title";

/** Every shoot day: what is coming, then what was. */
export function Shoots() {
  const { store, state } = useApp();
  const all = useWords();
  const w = all.shoots;
  const lang = useLang();
  const go = useNavigate();
  const [fresh, setFresh] = useState(false);
  useTitle(w.title);
  const home = store.home()!;
  const days = home.days ?? [];
  const today = here();
  const ahead = days.filter((d) => d.day >= today || d.state === "on").reverse();
  const before = days.filter((d) => !ahead.includes(d));
  const brands = (d: DayRow) =>
    d.brands.map((id) => home.brands.find((b) => b.id === id)?.name ?? "").join(", ");
  const row = (d: DayRow) => (
    <li key={d.id}>
      <Link to={`/shoots/${d.id}`}>
        <span>
          <b>
            {calendarDay(d.day, lang)}
            {d.at && `, ${d.at}`}
          </b>
          <span className="mt">
            <Said>
              {[d.title, brands(d), d.place, d.reels && all.months.reels(d.reels)]
                .filter(Boolean)
                .join(", ")}
            </Said>
          </span>
        </span>
        <span className="mt">{w.state[d.state]}</span>
      </Link>
    </li>
  );
  const plan = (
    <Button look={days.length ? "plain" : "main"} onClick={() => setFresh(true)}>
      <Icon name="plus" />
      {w.new}
    </Button>
  );
  return (
    <div className="mid">
      <header className="top">
        <span className="crumb">
          <b>{w.title}</b>
        </span>
        <Saved />
        <span className="sp" />
        {days.length > 0 && plan}
      </header>
      <main className="page">
        <div className="page-in">
          <OldCopy copy={state.home} />
          {!days.length ? (
            <Stateful title={w.empty} act={plan}>
              {w.emptyLead}
            </Stateful>
          ) : (
            <>
              {ahead.length > 0 && <h1 className="h2">{w.coming}</h1>}
              <ul className="to-list">{ahead.map(row)}</ul>
              {before.length > 0 && <h2 className="h2 sd-before">{w.before}</h2>}
              <ul className="to-list">{before.map(row)}</ul>
            </>
          )}
        </div>
      </main>
      {fresh && (
        <FactsWindow onClose={() => setFresh(false)} onMade={(id) => void go(`/shoots/${id}`)} />
      )}
    </div>
  );
}
