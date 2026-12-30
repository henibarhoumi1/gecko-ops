import { useMemo, useState, type ReactNode } from "react";
import { Link } from "react-router-dom";
import type { MonthRow, Reel } from "../data/types";
import { useApp } from "../base/context";
import { Face } from "../base/Face";
import { Icon, Joined, Said } from "../base/pieces";
import { OldCopy, Saved } from "../base/Trouble";
import type { DayRow } from "../shoot/day";
import { between, here, plus, type Calendar, type DateRow } from "../day/day";
import { colOf, type Board } from "../day/board";
import { useAsked, type Web } from "../leads/leads";
import { calendarDay, dayName, monthName, useLang, useWords, type Lang } from "../words";
import { monthOf, movesOf, isLate, toCome, type Money } from "../studio/money";
import { Nudges } from "../studio/Nudges";
import { byDay, groupOf, isLateTask, type Tasks } from "../studio/tasks";
import { useList } from "../studio/things";
import { dinars } from "../offer/address";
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
const number = (n: number, lang: Lang) =>
  Math.round(n).toLocaleString(lang === "fr" ? "fr-FR" : "en-GB");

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
  const { value: web } = useAsked<Web>(runs ? "next_web" : null);
  const { list: tasks } = useList<Tasks>("tasks");
  const [win, setWin] = useState<DateRow | null>(null);
  const { list: books } = useList<Money>("money", runs);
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
  const late: Move[] = [];
  if (web?.waiting)
    moves.push({
      ...{ key: "web", text: w.web.waiting(web.waiting), under: w.web.under },
      to: "/leads",
    });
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
        under: <Joined of={[filmed(d), d.at, d.place]} />,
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
        under: <Joined of={[brand(s.brand), s.at, s.place]} />,
      });
  }
  for (const d of value?.dates ?? [])
    if (!d.done && d.day <= today)
      (d.day < today ? late : moves).push({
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
      (x.day < today ? late : moves).push({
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
  for (const x of [...(tasks?.items ?? [])].sort(byDay)) {
    const lateNow = isLateTask(x, today);
    if (x.done || !(lateNow || (groupOf(x, today) === "today" && (!x.who || x.who === me.id))))
      continue;
    const who = x.who !== me.id && tasks!.people.find((p) => p.id === x.who)?.name;
    const when = lateNow
      ? t.late(dayName(x.day!, lang))
      : [t.forToday, x.at].filter(Boolean).join(", ");
    (lateNow ? late : moves).push({
      ...{ key: `task ${x.id}`, text: <Said>{x.title}</Said>, to: `/tasks?id=${x.id}` },
      under: <Joined of={[when, who, brand(x.brand)]} />,
    });
  }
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

  // Whoever else has something in hand: their tasks, and the videos they cut.
  const others = (tasks?.people ?? [])
    .filter((p) => p.id !== me.id)
    .map((p) => {
      const has = tasks!.items.filter((x) => x.who === p.id && !x.done);
      const cuts = (board?.reels ?? []).filter(
        (r) => r.editor === p.id && ["todo", "doing", "change"].includes(colOf(r)),
      );
      const n =
        has.filter((x) => isLateTask(x, today)).length +
        cuts.filter((r) => r.due && r.due < today).length;
      return { ...p, tasks: has.length, videos: cuts.length, late: n };
    })
    .filter((p) => p.tasks + p.videos);
  const next = (home.days ?? [])
    .filter((d) => d.state !== "wrapped" && d.day >= today)
    .sort((a, b) => a.day.localeCompare(b.day))[0];

  const theirs = home.months.flatMap((m) => {
    const all = m.reels.filter((r) => r.turn === "client");
    return all.length
      ? [{ m, n: all.length, old: Math.max(...all.map((r) => days(r.since))) }]
      : [];
  });
  theirs.sort((a, b) => b.old - a.old);
  const withThem = theirs.reduce((n, x) => n + x.n, 0);
  const owed = value?.owed ?? [];
  const total = books ? toCome(books) : owed.reduce((n, x) => n + Number(x.amount), 0);
  const counts = [
    { n: mine, what: t.count.move },
    { n: withThem, what: t.count.client, to: "/months" },
    { n: edit, what: t.count.edit, to: "/post" },
    ...(value?.owed ? [{ n: total, what: t.count.owed, to: "/finance" }] : []),
  ];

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
            {counts.map(({ n, what, to }) => (
              <div key={what}>
                <dd>{number(n, lang)}</dd>
                <dt className="mt">{to ? <Link to={to}>{what}</Link> : what}</dt>
              </div>
            ))}
          </dl>
          <div className="to-two">
            <section aria-labelledby="to-now">
              {late.length > 0 && (
                <>
                  <h2 className="h2">{w.desk.late}</h2>
                  <Moves all={late} onDate={setWin} />
                </>
              )}
              <h2 className="h2" id="to-now">
                {t.now}
              </h2>
              {moves.length ? (
                <Moves all={moves} onDate={setWin} />
              ) : (
                <p className="mt">{t.nothing}</p>
              )}
              {runs && <Nudges />}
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
              {runs && (tasks?.people.length ?? 0) > 1 && (
                <>
                  <h2 className="h2">{w.desk.others}</h2>
                  {!others.length && <p className="mt">{w.desk.othersNone}</p>}
                  <ul className="to-list">
                    {others.map((p) => (
                      <li key={p.id}>
                        <Link to={p.tasks ? `/tasks?who=${p.id}` : "/post"}>
                          <span>
                            <b>
                              <bdi>{p.name}</bdi>
                            </b>
                            <span className="mt">
                              {[
                                p.tasks > 0 && w.desk.tasks(p.tasks),
                                p.videos > 0 && w.desk.videos(p.videos),
                                p.late > 0 && w.desk.lateN(p.late),
                              ]
                                .filter(Boolean)
                                .join(", ")}
                            </span>
                          </span>
                          <Icon name="right" />
                        </Link>
                      </li>
                    ))}
                  </ul>
                </>
              )}
            </section>
            <aside>
              {runs && (
                <>
                  <h2 className="h2">{w.desk.next}</h2>
                  {next ? (
                    <Link className="to-next" to={`/shoots/${next.id}`}>
                      <b>{t.shootIn(between(today, next.day))}</b>
                      <span className="mt">
                        <Joined
                          of={[calendarDay(next.day, lang), next.at, filmed(next), next.place]}
                        />
                      </span>
                    </Link>
                  ) : (
                    <p className="mt">{w.desk.nextNone}</p>
                  )}
                </>
              )}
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
              {runs && <MonthMoney />}
              {web && (
                <>
                  <h2 className="h2">{w.web.title}</h2>
                  <p className="mt">{w.web.visits(web.today, web.week)}</p>
                  {web.talks > 0 && <p className="mt">{w.web.talks(web.talks)}</p>}
                </>
              )}
              {owed.length > 0 && (
                <>
                  <h2 className="h2">{t.money}</h2>
                  <ul className="to-week">
                    {owed.map((x, i) => (
                      <li key={i}>
                        <Link to={`/months/${x.month}`}>
                          <bdi>{brand(x.brand)}</bdi>, {dinars(Number(x.amount), lang)}
                        </Link>
                        <span className="mt">
                          <Said>{w.money.label[x.label as "deposit"] ?? x.label}</Said>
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

/** What waits, each with the page where it is done. */
function Moves({ all, onDate }: { all: Move[]; onDate: (d: DateRow) => void }) {
  return (
    <ul className="to-list">
      {all.map((m) => {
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
              <button type="button" onClick={() => onDate(m.date!)}>
                {inside}
              </button>
            )}
          </li>
        );
      })}
    </ul>
  );
}
/** This month in four numbers. The rest is in Finance. */
function MonthMoney() {
  const { list } = useList<Money>("money");
  const w = useWords().desk;
  const lang = useLang();
  if (!list) return null;
  const all = movesOf(list);
  const m = monthOf(all, list.today.slice(0, 7));
  const late = all.filter((x) => x.dir === "in" && isLate(x, list.today)).length;
  const rows = [
    [m.in, w.in],
    [m.owed, w.owed],
    [m.out, w.out],
    [m.due, w.due],
  ] as const;
  return (
    <>
      <h2 className="h2">
        <Link to="/finance">{w.month}</Link>
      </h2>
      <dl className="to-money">
        {rows.map(([n, what]) => (
          <div key={what}>
            <dt className="mt">{what}</dt>
            <dd>{dinars(n, lang)}</dd>
          </div>
        ))}
      </dl>
      {late > 0 && (
        <p>
          <Link to="/finance">{w.payLate(late)}</Link>
        </p>
      )}
    </>
  );
}
