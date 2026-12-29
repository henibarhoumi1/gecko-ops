import { useMemo, useState, type ReactNode } from "react";
import { Link } from "react-router-dom";
import type { MonthRow, Reel } from "../data/types";
import { useApp } from "../base/context";
import { Face } from "../base/Face";
import { Icon, Said } from "../base/pieces";
import { OldCopy, Saved } from "../base/Trouble";
import type { DayRow } from "../shoot/day";
import { between, here, plus, type Calendar, type DateRow } from "../day/day";
import { colOf, type Board } from "../day/board";
import { useAsked } from "../leads/leads";
import { calendarDay, dayName, monthName, useLang, useWords } from "../words";
import { DateWindow } from "./DateWindow";
import { mayRun } from "./Team";
import { useTitle } from "./title";

interface Move {
  key: string;
  text: ReactNode;
  under: ReactNode;
  to?: string;
  date?: DateRow;
}
const days = (since: string) => Math.floor((Date.now() - +new Date(since)) / 864e5);
const number = (n: number) => Math.round(n).toLocaleString("fr-FR");

/** The first page. Nobody types what stands here: it is read off the months, the leads and the calendar. */
export function Today() {
  const { store, state } = useApp();
  const w = useWords();
  const t = w.today;
  const lang = useLang();
  const home = store.home()!;
  const me = home.me!;
  const runs = mayRun(me);
  const [from] = useState(() => here());
  const span = useMemo(() => ({ p_from: plus(from, -60), p_to: plus(from, 14) }), [from]);
  const { value, again } = useAsked<Calendar>("next_calendar", span);
  const { value: board } = useAsked<Board>("next_board");
  const [win, setWin] = useState<DateRow | null>(null);
  useTitle(t.title);
  const today = value?.today ?? from;
  const brand = (id: string | null) => home.brands.find((b) => b.id === id)?.name ?? "";
  const named = (m: MonthRow) => (
    <>
      <bdi>{brand(m.brand)}</bdi>, {monthName(m.name, lang, true)}
    </>
  );

  // Money and answers first, then what has a day, then the work itself.
  const moves: Move[] = [];
  const per = (
    key: string,
    say: (n: number) => string,
    is: (r: Reel) => boolean,
    only = true,
    to?: string,
  ): number => {
    let all = 0;
    for (const m of home.months) {
      const n = m.reels.filter((r) => r.turn === "gecko" && is(r)).length;
      all += n;
      if (n && only)
        moves.push({
          key: `${key} ${m.id}`,
          text: say(n),
          under: named(m),
          to: to ?? `/months/${m.id}`,
        });
    }
    return all;
  };
  for (const o of home.offers ?? [])
    if (o.yes_at && !o.paid_at && !o.closed)
      moves.push({
        ...{ key: o.id, text: <Said>{t.yes(o.name)}</Said>, to: "/sell" },
        under: o.form_done ? t.yesForm : t.yesDo,
      });
  // Answers that came in the last days, until there is something newer to look at.
  for (const f of home.forms ?? []) {
    const m = home.months.find((x) => x.id === f.month);
    if (m && f.form_done && days(f.form_done) < 4)
      moves.push({
        ...{ key: `form ${m.id}`, text: <Said>{t.told(brand(m.brand))}</Said>, under: t.toldDo },
        to: `/months/${m.id}?answers`,
      });
  }
  for (const x of home.ideas ?? []) {
    const m = home.months.find((y) => y.id === x.month);
    if (m)
      moves.push({
        ...{ key: `ideas ${m.id}`, text: t.ideas(x.n), under: named(m) },
        to: `/months/${m.id}?ideas`,
      });
  }
  /** Who is filmed that day, or the name somebody gave it. */
  const filmed = (d: DayRow) => d.title || d.brands.map(brand).filter(Boolean).join(", ");
  const back = per("back", t.answered, (r) => r.stand === "change");
  for (const d of value?.days ?? []) {
    const n = between(today, d.day);
    if (d.state !== "wrapped" && n >= 0 && n <= 4)
      moves.push({
        ...{ key: `day ${d.id}`, text: t.shootIn(n), to: `/shoots/${d.id}` },
        under: <Said>{[filmed(d), d.at, d.place].filter(Boolean).join(", ")}</Said>,
      });
  }
  for (const a of home.asks ?? [])
    if (a.state)
      moves.push({
        ...{ key: `ask ${a.id}`, to: `/months/${a.month}` },
        text: (a.state === "yes" ? w.book.todayYes : w.book.todayNo)(a.by ?? "", a.name),
        under: <Said>{brand(a.brand)}</Said>,
      });
  for (const s of value?.shoots ?? []) {
    const n = between(today, s.day);
    if (n >= 0 && n <= 4)
      moves.push({
        ...{ key: `shoot ${s.month}`, text: t.shootIn(n), to: `/months/${s.month}` },
        under: <Said>{[brand(s.brand), s.at, s.place].filter(Boolean).join(", ")}</Said>,
      });
  }
  for (const d of value?.dates ?? [])
    if (!d.done && d.day <= today)
      moves.push({
        ...{ key: d.id, text: <Said>{d.title}</Said>, date: d },
        under: (
          <>
            {d.day < today
              ? t.late(dayName(d.day, lang))
              : [t.forToday, d.at].filter(Boolean).join(", ")}
            {d.brand && (
              <>
                {", "}
                <bdi>{brand(d.brand)}</bdi>
              </>
            )}
          </>
        ),
      });
  // Everybody's for whoever runs the studio, their own for an editor.
  for (const x of value?.cuts ?? [])
    if (x.day <= plus(today, 1) && (runs || x.mine))
      moves.push({
        ...{ key: `cut ${x.id}`, to: `/post?v=${x.id}` },
        text: <Said>{w.post.dueNow(x.title.trim() || w.month.untitled)}</Said>,
        under: (
          <>
            {x.day < today
              ? t.late(dayName(x.day, lang))
              : x.day === today
                ? t.forToday
                : t.tomorrow}
            {", "}
            <bdi>{brand(x.brand)}</bdi>
          </>
        ),
      });
  const check = runs ? (board?.reels.filter((r) => colOf(r) === "check") ?? []) : [];
  if (check.length)
    moves.push({
      ...{ key: "check", text: w.post.toCheck(check.length), to: "/post" },
      under: <Said>{check.map((r) => r.title.trim() || w.month.untitled).join(", ")}</Said>,
    });
  if (home.due)
    moves.push({ key: "leads", text: t.leads(home.due), under: t.leadsDo, to: "/leads" });
  if (runs && !home.months.length)
    moves.push({ key: "first", text: w.months.emptyTitle, under: w.months.empty, to: "/months" });
  const making = (step: Reel["step"]) => (r: Reel) => r.step === step && r.stand === "making";
  const give = per("give", t.toGive, making("ready"), true, "/post");
  const edit = per("edit", t.toEdit, making("edit"), true, "/post");
  const film = per("film", t.toFilm, making("shoot"));
  const write = per(
    "write",
    t.toWrite,
    (r) => (r.step === "idea" || r.step === "script") && r.stand === "making",
  );
  const mine = back + give + edit + film + write + (home.due ?? 0);

  const theirs = home.months.flatMap((m) => {
    const all = m.reels.filter((r) => r.turn === "client");
    return all.length
      ? [{ m, n: all.length, old: Math.max(...all.map((r) => days(r.since))) }]
      : [];
  });
  theirs.sort((a, b) => b.old - a.old);
  const withThem = theirs.reduce((n, x) => n + x.n, 0);
  const owed = value?.owed ?? [];
  const total = owed.reduce((n, x) => n + Number(x.amount), 0);
  const counts = [
    [mine, t.count.move],
    [withThem, t.count.client],
    [edit, t.count.edit],
    ...(value?.owed ? [[total, t.count.owed] as const] : []),
  ] as const;

  const week = Array.from({ length: 7 }, (_, i) => plus(today, i + (moves.length ? 1 : 0)))
    .map((day) => ({
      day,
      dates: value?.dates.filter((d) => d.day === day && !d.done) ?? [],
      days: value?.days?.filter((d) => d.day === day) ?? [],
      shoots: value?.shoots.filter((s) => s.day === day) ?? [],
      cuts: value?.cuts.filter((c) => c.day === day) ?? [],
      leads: value?.leads?.filter((l) => l.day === day).length ?? 0,
    }))
    .filter((x) => x.dates.length || x.days.length || x.shoots.length || x.cuts.length || x.leads);

  return (
    <div className="mid">
      <header className="top">
        <span className="crumb">
          <b>{t.title}</b>
        </span>
        <Saved />
      </header>
      <main className="page">
        <div className="page-in to">
          <OldCopy copy={state.home} />
          <div className="to-head">
            <Face name={me.name} photo={me.photo} big />
            <div>
              <h1 className="h1 big">
                <Said>{t.hello(new Date().getHours(), me.name.split(" ")[0]!)}</Said>
              </h1>
              <p className="mt">{calendarDay(today, lang)}</p>
            </div>
          </div>
          <dl className="to-n">
            {counts.map(([n, what]) => (
              <div key={what}>
                <dd>{number(n)}</dd>
                <dt className="mt">{what}</dt>
              </div>
            ))}
          </dl>
          <div className="to-two">
            <section aria-labelledby="to-now">
              <h2 className="h2" id="to-now">
                {t.now}
              </h2>
              {moves.length ? (
                <ul className="to-list">
                  {moves.map((m) => {
                    const inside = (
                      <>
                        <span>
                          <b>{m.text}</b>
                          <span className="mt">{m.under}</span>
                        </span>
                        <Icon name="right" />
                      </>
                    );
                    return (
                      <li key={m.key}>
                        {m.to ? (
                          <Link to={m.to}>{inside}</Link>
                        ) : (
                          <button type="button" onClick={() => setWin(m.date!)}>
                            {inside}
                          </button>
                        )}
                      </li>
                    );
                  })}
                </ul>
              ) : (
                <p className="mt">{t.nothing}</p>
              )}
              <h2 className="h2">{t.theirs}</h2>
              {theirs.length ? (
                <ul className="to-list">
                  {theirs.map(({ m, n, old }) => (
                    <li key={m.id}>
                      <Link to={`/months/${m.id}`}>
                        <span>
                          <b>{named(m)}</b>
                          <span className="mt">
                            {t.sent(n)}, {t.since(old)}
                          </span>
                        </span>
                        <Icon name="right" />
                      </Link>
                    </li>
                  ))}
                </ul>
              ) : (
                <p className="mt">{t.theirsNone}</p>
              )}
            </section>
            <aside>
              <h2 className="h2">
                <Link to="/calendar">{t.week}</Link>
              </h2>
              {week.length ? (
                <ul className="to-week">
                  {week.map((x) => (
                    <li key={x.day}>
                      <span className="mt">
                        {x.day === plus(today, 1) ? t.tomorrow : calendarDay(x.day, lang)}
                      </span>
                      {x.days.map((d) => (
                        <Link key={d.id} to={`/shoots/${d.id}`}>
                          {d.at} <Said>{w.calendar.shoot(filmed(d))}</Said>
                        </Link>
                      ))}
                      {x.shoots.map((s) => (
                        <Link key={s.month} to={`/months/${s.month}`}>
                          {s.at} <Said>{w.calendar.shoot(brand(s.brand))}</Said>
                        </Link>
                      ))}
                      {x.cuts.map((c) => (
                        <Link key={c.id} to={`/post?v=${c.id}`}>
                          <Said>{w.post.dueChip(c.title.trim() || w.month.untitled)}</Said>
                        </Link>
                      ))}
                      {x.dates.map((d) => (
                        <button key={d.id} type="button" onClick={() => setWin(d)}>
                          {d.at} <Said>{d.title}</Said>
                        </button>
                      ))}
                      {x.leads > 0 && <Link to="/leads">{t.leadsOn(x.leads)}</Link>}
                    </li>
                  ))}
                </ul>
              ) : (
                <p className="mt">{t.weekNone}</p>
              )}
              {owed.length > 0 && (
                <>
                  <h2 className="h2">{t.money}</h2>
                  <ul className="to-week">
                    {owed.map((x, i) => (
                      <li key={i}>
                        <Link to={`/months/${x.month}`}>
                          <bdi>{brand(x.brand)}</bdi>, {number(Number(x.amount))} DT
                        </Link>
                        <span className="mt">
                          <Said>{x.label}</Said>
                          {x.opens && `, ${t.opens[x.opens]}`}
                        </span>
                      </li>
                    ))}
                  </ul>
                </>
              )}
            </aside>
          </div>
        </div>
      </main>
      {win && (
        <DateWindow
          date={win}
          may={runs}
          onClose={() => setWin(null)}
          onChange={() => void again()}
        />
      )}
    </div>
  );
}
