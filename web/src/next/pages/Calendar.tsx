import { useMemo, useState } from "react";
import { Link } from "react-router-dom";
import { useApp } from "../base/context";
import { Button, Icon, IconButton, Said, Stateful, Waiting } from "../base/pieces";
import { Saved } from "../base/Trouble";
import { here, monthBy, weeks, type Calendar as All, type DateRow } from "../day/day";
import { useAsked } from "../leads/leads";
import type { Tasks } from "../studio/tasks";
import { useList } from "../studio/things";
import { calendarDay, monthName, useLang, useWords } from "../words";
import { DateWindow } from "./DateWindow";
import { mayRun } from "./Team";
import { useTitle } from "./title";

const MOST = 4;

/** A month at a time: the shoots, the dates somebody wrote, and how many leads each day holds. */
export function Calendar() {
  const { store } = useApp();
  const w = useWords();
  const c = w.calendar;
  const lang = useLang();
  const [month, setMonth] = useState(() => here().slice(0, 7));
  const grid = useMemo(() => weeks(month), [month]);
  const { value, trouble, again } = useAsked<All>("next_calendar", {
    p_from: grid[0]![0]!,
    p_to: grid.at(-1)![6]!,
  });
  const { list: tasks } = useList<Tasks>("tasks");
  const [win, setWin] = useState<{ date?: DateRow; day?: string } | null>(null);
  const [whole, setWhole] = useState<string | null>(null);
  useTitle(c.title);
  const home = store.home();
  const may = mayRun(home?.me);
  const brand = (id: string | null) => home?.brands.find((b) => b.id === id)?.name ?? "";
  const today = value?.today ?? here();
  const names = grid[0]!.map((d) => calendarDay(d, lang).split(/[ ,]/)[0]!);

  const things = (day: string) => [
    ...(value?.days ?? [])
      .filter((d) => d.day === day)
      .map((d) => (
        <Link key={d.id} className="ca-i shoot" to={`/shoots/${d.id}`}>
          {d.at && <time>{d.at}</time>}{" "}
          <Said>{c.shoot(d.title || d.brands.map(brand).filter(Boolean).join(", "))}</Said>
        </Link>
      )),
    ...(value?.shoots ?? [])
      .filter((s) => s.day === day)
      .map((s) => (
        <Link key={s.month} className="ca-i shoot" to={`/months/${s.month}`}>
          {s.at && <time>{s.at}</time>} <Said>{c.shoot(brand(s.brand))}</Said>
        </Link>
      )),
    ...(value?.cuts ?? [])
      .filter((x) => x.day === day)
      .map((x) => (
        <Link key={x.id} className="ca-i deadline" to={`/post?v=${x.id}`}>
          <Said>{w.post.dueChip(x.title.trim() || w.month.untitled)}</Said>
        </Link>
      )),
    ...(value?.dates ?? [])
      .filter((d) => d.day === day)
      .map((d) => (
        <button
          key={d.id}
          type="button"
          className={`ca-i ${d.kind}${d.done ? " done" : ""}`}
          onClick={() => setWin({ date: d })}
        >
          {d.at && <time>{d.at}</time>} <Said>{d.title}</Said>
          {d.brand && (
            <span className="mt">
              {" "}
              <Said>{brand(d.brand)}</Said>
            </span>
          )}
        </button>
      )),
    ...(tasks?.items ?? [])
      .filter((t) => t.day === day && !t.nudge)
      .map((t) => (
        <Link key={t.id} className={`ca-i task${t.done ? " done" : ""}`} to={`/tasks?id=${t.id}`}>
          {t.at && <time>{t.at}</time>} <Said>{t.title}</Said>
        </Link>
      )),
  ];
  return (
    <div className="mid">
      <header className="top">
        <span className="crumb">
          <b>{c.title}</b>
        </span>
        <Saved />
        <span className="sp" />
        {may && (
          <Button onClick={() => setWin({ day: today })}>
            <Icon name="plus" />
            {c.add}
          </Button>
        )}
      </header>
      <main className="page cal">
        <div className="ca-top">
          <h1 className="h1" aria-live="polite">
            {monthName(month, lang)}
          </h1>
          <span className="sp" />
          <Button look="quiet" onClick={() => setMonth(today.slice(0, 7))}>
            {c.back}
          </Button>
          <IconButton icon="left" label={c.before} onClick={() => setMonth(monthBy(month, -1))} />
          <IconButton icon="right" label={c.after} onClick={() => setMonth(monthBy(month, 1))} />
        </div>
        {!value && trouble ? (
          <Stateful
            title={trouble === "offline" ? w.states.offlineTitle : w.states.brokeTitle}
            act={<Button onClick={() => void again()}>{w.states.again}</Button>}
          >
            {w.no[trouble as "offline"] ?? w.no.broken}
          </Stateful>
        ) : !value ? (
          <Waiting />
        ) : (
          <div className="ca" role="table" aria-label={monthName(month, lang)}>
            <div role="row" className="ca-names">
              {names.map((n) => (
                <span key={n} role="columnheader" className="mt">
                  {n}
                </span>
              ))}
            </div>
            {grid.map((week) => (
              <div role="row" key={week[0]} className="ca-week">
                {week.map((day) => {
                  const all = things(day);
                  const leads = value.leads?.filter((l) => l.day === day).length ?? 0;
                  const shown = whole === day || all.length <= MOST ? all : all.slice(0, MOST - 1);
                  const cls = [
                    ...(day.slice(0, 7) !== month ? ["out"] : []),
                    ...(day === today ? ["now"] : []),
                    ...(all.length || leads ? [] : ["none"]),
                  ].join(" ");
                  return (
                    <div role="cell" key={day} className={`ca-d ${cls}`}>
                      <div className="ca-n">
                        {may ? (
                          <button
                            type="button"
                            aria-label={c.on(calendarDay(day, lang, true))}
                            onClick={() => setWin({ day })}
                          >
                            <b>{Number(day.slice(8))}</b>
                          </button>
                        ) : (
                          <b>{Number(day.slice(8))}</b>
                        )}
                        <span className="ca-name">{calendarDay(day, lang)}</span>
                        {leads > 0 && (
                          <Link className="mt" to="/leads">
                            {w.today.leadsOn(leads)}
                          </Link>
                        )}
                      </div>
                      {shown}
                      {shown.length < all.length && (
                        <button type="button" className="ca-i mt" onClick={() => setWhole(day)}>
                          {c.more(all.length - shown.length)}
                        </button>
                      )}
                    </div>
                  );
                })}
              </div>
            ))}
          </div>
        )}
      </main>
      {win && (
        <DateWindow
          key={win.date?.id ?? win.day}
          date={win.date}
          day={win.day}
          may={may}
          onClose={() => setWin(null)}
          onChange={() => void again()}
        />
      )}
    </div>
  );
}
