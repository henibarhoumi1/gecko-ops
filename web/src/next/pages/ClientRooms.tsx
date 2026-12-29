import { useState, type ReactNode } from "react";
import { Link } from "react-router-dom";
import { originFor } from "@/lib/hosts";
import { useApp } from "../base/context";
import { keepFile } from "../base/keep";
import { Bad, Button, Icon, Ring, Said, Waiting, stageOf } from "../base/pieces";
import { COLS, colOf, type Board, type Card } from "../day/board";
import { here } from "../day/day";
import type { Month, MonthRow, Reel } from "../data/types";
import { instagram, useAsked } from "../leads/leads";
import { dinars } from "../offer/address";
import type { DayRow } from "../shoot/day";
import { AskPart } from "../studio/Asks";
import type { BrandPage as Page, Facts } from "../studio/brands";
import { movesOf, sum, type Money as Books, type Move } from "../studio/money";
import { Nudges } from "../studio/Nudges";
import { TaskRow, TaskWindow } from "../studio/TaskPart";
import { byDay, type Task, type Tasks } from "../studio/tasks";
import { useList } from "../studio/things";
import { calendarDay, dayName, monthName, useLang, useWords, type Words } from "../words";
import { Answers } from "./Answers";
import { AskForm } from "./AskForm";
import { ClientPeople } from "./ClientPeople";
import { useMoveWords } from "./Finance";
import { HelpPart } from "./Help";
import { MoneyDesk } from "./MoneyPart";
import { MonthPapers, PaperName } from "./Papers";
import { Opened } from "./Post";
import { MonthRefs } from "./Refs";
import { ShootPart } from "./ShootPart";
import { useNo } from "./no";

/** What every room of a client's space is given. The month is the project that is open, once it is read. */
interface Room {
  id: string;
  page: Page;
  facts: Facts;
  month?: Month;
  onWho: () => void;
}

/** Where a reel stands, in the words the rooms have. */
const roomOf = (r: Reel) =>
  r.step === "idea" || r.step === "script"
    ? "creative"
    : r.step === "shoot"
      ? "production"
      : r.step === "edit"
        ? "post"
        : r.step;
const STAGES = ["creative", "production", "post", "ready", "live"] as const;
const WAY = {
  creative: "/creative",
  production: "/production",
  post: "/post",
  ready: "/post",
  live: "/post",
};

const reelWord = (r: Reel, w: Words) => {
  const stage = stageOf(r);
  return stage === "agreed" && r.step !== "idea" && r.step !== "script"
    ? w.reel[r.step]
    : w.reel[stage as "draft" | "idea" | "sent" | "back"];
};

function useDays(id: string) {
  const { store } = useApp();
  const days = (store.home()?.days ?? []).filter((d) => d.brands.includes(id));
  const ahead = days
    .filter((d) => d.state !== "wrapped" && d.day >= here())
    .sort((a, b) => a.day.localeCompare(b.day));
  return { days, ahead };
}

function DayLine({ d }: { d: DayRow }) {
  const all = useWords();
  const lang = useLang();
  return (
    <li>
      <Link to={`/shoots/${d.id}`}>
        <span>
          <b>
            {calendarDay(d.day, lang)}
            {d.at && `, ${d.at}`}
          </b>
          <span className="mt">
            <Said>
              {[d.title, d.place, d.reels && all.months.reels(d.reels)].filter(Boolean).join(", ")}
            </Said>
          </span>
        </span>
        <span className="mt">{all.shoots.state[d.state]}</span>
      </Link>
    </li>
  );
}

function ReelLines({ month, reels }: { month: Month; reels: Reel[] }) {
  const w = useWords();
  return (
    <ul className="to-list">
      {reels.map((r) => (
        <li key={r.id}>
          <Link to={`/months/${month.id}`}>
            <span className="sp-reel">
              <Ring stage={stageOf(r)} />
              <span>
                <b>
                  <Said>{r.title?.trim() || w.month.untitled}</Said>
                </b>
                <span className="mt">
                  {[r.kind !== "reel" && w.reel.kind[r.kind], reelWord(r, w)]
                    .filter(Boolean)
                    .join(", ")}
                </span>
              </span>
            </span>
            <Icon name="right" />
          </Link>
        </li>
      ))}
    </ul>
  );
}

/** Everything about them on one page: where each project stands, what comes next, and the portal as they see it. */
export function Overview({
  id,
  page,
  facts,
  months,
  month,
  log,
  onWho,
}: Room & { months: Page["months"]; log: ReactNode }) {
  const { store } = useApp();
  const { list: tasks } = useList<Tasks>("tasks");
  const all = useWords();
  const w = all.brands;
  const s = all.space;
  const lang = useLang();
  const [win, setWin] = useState<"task" | { task: Task } | null>(null);
  const { ahead } = useDays(id);
  const home = store.home()!;
  const old = home.old?.find((x) => x.brand === id);
  const rows = home.months.filter((m) => m.brand === id);
  const reels = rows.flatMap((m) => m.reels);
  const n = (k: (typeof STAGES)[number]) => reels.filter((r) => roomOf(r) === k).length;
  const waits =
    reels.filter((r) => r.turn === "client").length +
    (home.asks?.filter((a) => a.brand === id && !a.state).length ?? 0);
  const due = sum(months.map((m) => m.due));
  const theirs = (tasks?.items ?? []).filter((t) => t.brand === id && !t.done).sort(byDay);
  return (
    <>
      {months.length > 0 && (
        <dl className="to-n sp-n">
          {STAGES.filter((k) => k !== "ready" || n(k) > 0).map((k) => (
            <div key={k}>
              <dd>{n(k)}</dd>
              <dt className="mt">{s.count[k]}</dt>
            </div>
          ))}
        </dl>
      )}
      <ul className="sp-next">
        {waits > 0 && <li>{s.waits(waits)}</li>}
        {ahead[0] && (
          <li>
            <Link to={`/shoots/${ahead[0].id}`}>
              {s.next(calendarDay(ahead[0].day, lang, true))}
            </Link>
          </li>
        )}
        {due > 0 && (
          <li>
            <Link to={`/brands/${id}/finance`}>{s.due(dinars(due, lang))}</Link>
          </li>
        )}
      </ul>
      <div className="to-two">
        <div>
          <Nudges only={(x) => x.brand === id} />
          <section>
            <h2 className="h2">{s.stands}</h2>
            {!months.length && <p className="mt">{w.monthsNone}</p>}
            <ul className="sp-road">
              {months.map((m) => (
                <Road key={m.id} id={id} m={m} row={rows.find((x) => x.id === m.id)} />
              ))}
            </ul>
          </section>
          <section>
            <h2 className="h2">{w.tasks}</h2>
            {tasks && theirs.length > 0 ? (
              <ul>
                {theirs.map((t) => (
                  <TaskRow key={t.id} t={t} list={tasks} onOpen={() => setWin({ task: t })} />
                ))}
              </ul>
            ) : (
              <p className="mt">{w.tasksNone}</p>
            )}
            <Button onClick={() => setWin("task")}>
              <Icon name="plus" />
              {all.tasks.add}
            </Button>
          </section>
          {log}
        </div>
        <aside className="br-side">
          <div className="card sp-portal">
            <h2 className="h2">{s.portal}</h2>
            <p className="mt">{s.portalLead}</p>
            {month?.people && <ClientPeople month={month} people={month.people} />}
            {!month && <Who page={page} />}
            {old && (
              <a
                className="link"
                href={`${originFor("team")}/clients/${encodeURIComponent(old.client)}/review`}
              >
                {w.oldPortal}
              </a>
            )}
          </div>
          <About facts={facts} onWho={onWho} />
        </aside>
      </div>
      {tasks && win && (
        <TaskWindow
          list={tasks}
          task={win === "task" ? undefined : win.task}
          start={{ brand: id }}
          boss
          onClose={() => setWin(null)}
        />
      )}
    </>
  );
}

/** One project on one line: how many of its reels are in each room. */
function Road({ id, m, row }: { id: string; m: Page["months"][number]; row?: MonthRow }) {
  const all = useWords();
  const s = all.space;
  const lang = useLang();
  const reels = row?.reels ?? [];
  return (
    <li>
      <Link to={`/months/${m.id}`} className="sp-name">
        <b>{monthName(m.name, lang)}</b>
        <span className="mt">
          {[
            m.reels ? all.months.reels(m.reels) : all.months.nothing,
            m.paid > 0 && all.brands.paid(dinars(m.paid, lang)),
            m.due > 0 && all.brands.due(dinars(m.due, lang)),
          ]
            .filter(Boolean)
            .join(", ")}
        </span>
      </Link>
      {reels.length > 0 && (
        <ul className="sp-steps">
          {STAGES.map((k) => {
            const n = reels.filter((r) => roomOf(r) === k).length;
            return (
              <li key={k} className={n ? "" : "none"}>
                <Link to={`/brands/${id}${WAY[k]}`}>
                  <b>{n}</b> <span>{s.count[k]}</span>
                </Link>
              </li>
            );
          })}
        </ul>
      )}
    </li>
  );
}

function Who({ page }: { page: Page }) {
  const w = useWords().brands;
  if (!page.people.length) return <p className="mt">{w.peopleNone}</p>;
  return (
    <ul className="to-week">
      {page.people.map((p) => (
        <li key={p.id}>
          <bdi>{p.name}</bdi>
          <span className="mt">
            {[p.decides ? w.decides : w.reads, p.money && w.money, !p.in && w.notIn]
              .filter(Boolean)
              .join(", ")}
          </span>
        </li>
      ))}
    </ul>
  );
}

function About({ facts, onWho }: { facts: Facts; onWho: () => void }) {
  const w = useWords().brands;
  const links = [
    ["ig", facts.ig && instagram(facts.ig)],
    ["site", facts.site],
  ] as const;
  const lines: [string, ReactNode][] = [
    ...(["who", "about", "voice", "dos", "donts", "city", "address", "note"] as const)
      .filter((k) => facts[k])
      .map((k): [string, ReactNode] => [w.field[k], <Said key={k}>{facts[k]!}</Said>]),
    ...(facts.email
      ? [
          [w.field.email, <a href={`mailto:${facts.email}`}>{facts.email}</a>] as [
            string,
            ReactNode,
          ],
        ]
      : []),
    ...links
      .filter(([, to]) => to)
      .map(([k, to]): [string, ReactNode] => [
        w.field[k],
        <a key={k} href={to} target="_blank" rel="noreferrer">
          <bdi>{facts[k]!.replace(/^https?:\/\/(www\.)?/, "")}</bdi>
        </a>,
      ]),
  ];
  return (
    <section>
      <h2 className="h2">{w.who}</h2>
      {lines.length > 0 ? (
        <dl className="lp-facts">
          {lines.map(([what, said]) => (
            <div key={what}>
              <dt className="mt">{what}</dt>
              <dd>{said}</dd>
            </div>
          ))}
        </dl>
      ) : (
        <p className="mt">{w.whoLead}</p>
      )}
      <Button onClick={onWho}>{lines.length ? w.change : w.write}</Button>
    </section>
  );
}

/** Ideas and scripts, what there is to look at, and how this brand speaks. */
export function Creative({ id, facts, month, onWho }: Room) {
  const { store } = useApp();
  const all = useWords();
  const s = all.space;
  if (!month) return <Waiting />;
  const reels = month.reels.filter((r) => roomOf(r) === "creative");
  const fresh = store.home()?.ideas?.find((x) => x.month === month.id)?.n ?? 0;
  const voice = (["voice", "dos", "donts"] as const).filter((k) => facts[k]);
  return (
    <div className="to-two" data-room={id}>
      <div>
        <section>
          <div className="side-h">
            <h2 className="h2">{s.ideas}</h2>
            {month.reels.length > 0 && (
              <Link className="btn" to={`/months/${month.id}/scripts`}>
                {s.print}
              </Link>
            )}
          </div>
          {fresh > 0 && (
            <p>
              <Link to={`/months/${month.id}?ideas`}>{s.theirIdeas(fresh)}</Link>
            </p>
          )}
          {reels.length ? (
            <ReelLines month={month} reels={reels} />
          ) : (
            <p className="mt">{month.reels.length ? s.ideasNone : all.months.nothing}</p>
          )}
        </section>
        <MonthRefs month={month} />
      </div>
      <aside className="br-side">
        <section>
          <h2 className="h2">{s.voice}</h2>
          {voice.length > 0 ? (
            <dl className="lp-facts">
              {voice.map((k) => (
                <div key={k}>
                  <dt className="mt">{all.brands.field[k]}</dt>
                  <dd>
                    <Said>{facts[k]!}</Said>
                  </dd>
                </div>
              ))}
            </dl>
          ) : (
            <p className="mt">{s.voiceNone}</p>
          )}
          <Button onClick={onWho}>{all.brands.change}</Button>
        </section>
        <AskForm month={month} />
      </aside>
    </div>
  );
}

/** Before the camera: the day, who and where, and what is ready to be filmed. */
export function Pre({ id, month }: Room) {
  const all = useWords();
  const s = all.space;
  const { ahead } = useDays(id);
  if (!month) return <Waiting />;
  const reels = month.reels.filter((r) => r.step === "shoot");
  return (
    <div className="to-two">
      <div>
        <section>
          <div className="side-h">
            <h2 className="h2">{s.plan}</h2>
            <Link className="btn" to="/shoots">
              {s.toShoots}
            </Link>
          </div>
          {ahead.length ? (
            <ul className="to-list">
              {ahead.map((d) => (
                <DayLine key={d.id} d={d} />
              ))}
            </ul>
          ) : (
            <p className="mt">{s.planNone}</p>
          )}
        </section>
        <section>
          <h2 className="h2">{s.toFilm}</h2>
          {reels.length ? (
            <ReelLines month={month} reels={reels} />
          ) : (
            <p className="mt">{s.toFilmNone}</p>
          )}
        </section>
      </div>
      <aside className="br-side">
        <ShootPart month={month} may />
        <AskPart month={month} />
        <HelpPart month={month} />
      </aside>
    </div>
  );
}

/** Every shoot day with them, the next one first. */
export function Production({ id }: Room) {
  const s = useWords().space;
  const { days, ahead } = useDays(id);
  const before = days.filter((d) => !ahead.includes(d));
  return (
    <section>
      <div className="side-h">
        <h2 className="h2">{s.days}</h2>
        <Link className="btn" to="/shoots">
          {s.toShoots}
        </Link>
      </div>
      {!days.length && <p className="mt">{s.daysNone}</p>}
      <ul className="to-list">
        {[...ahead, ...before].map((d) => (
          <DayLine key={d.id} d={d} />
        ))}
      </ul>
    </section>
  );
}

/** Their videos by where they stand, the files they were given, and what it all did online. */
export function Videos({ page, month }: Room) {
  const { store } = useApp();
  const all = useWords();
  const s = all.space;
  const p = all.post;
  const lang = useLang();
  const no = useNo();
  const { value, again } = useAsked<Board>("next_board");
  const [open, setOpen] = useState<Card | null>(null);
  const [bad, setBad] = useState("");
  if (!value || !month) return <Waiting />;
  const cards = value.reels.filter((r) => r.month === month.id);
  const files = page.files.filter((f) => f.month === month.id);
  const live = month.reels.some((r) => r.step === "live");
  return (
    <div className="to-two">
      <div>
        <section>
          <h2 className="h2">{s.videos}</h2>
          {!cards.length && <p className="mt">{s.videosNone}</p>}
          {COLS.map((c) => {
            const those = cards.filter((r) => colOf(r) === c);
            return (
              those.length > 0 && (
                <div key={c} className="sp-col">
                  <h3 className="mt">
                    {p.cols[c]}, {those.length}
                  </h3>
                  <ul className="to-list">
                    {those.map((r) => (
                      <li key={r.id}>
                        <button type="button" onClick={() => setOpen(r)}>
                          <span>
                            <b>
                              <Said>{r.title.trim() || all.month.untitled}</Said>
                            </b>
                            <span className="mt">
                              {[
                                value.people.find((x) => x.id === r.editor)?.name,
                                c !== "done" && r.due && p.dueOn(dayName(r.due, lang)),
                                r.notes > 0 && p.notes(r.notes),
                              ]
                                .filter(Boolean)
                                .join(", ")}
                            </span>
                          </span>
                          <Icon name="right" />
                        </button>
                      </li>
                    ))}
                  </ul>
                </div>
              )
            );
          })}
        </section>
      </div>
      <aside className="br-side">
        <section>
          <h2 className="h2">{all.brands.files}</h2>
          {!files.length && <p className="mt">{s.filesNone}</p>}
          <ul className="to-week">
            {files.map((f) => (
              <li key={f.id}>
                <button
                  type="button"
                  aria-label={all.files.downloadIt(f.name)}
                  onClick={() => {
                    setBad("");
                    keepFile(store, f.id, f.name).catch((e) => setBad(no(e)));
                  }}
                >
                  <bdi>{f.name}</bdi>
                </button>
                <span className="mt">{all.files.size(f.size)}</span>
              </li>
            ))}
          </ul>
          {bad && <Bad>{bad}</Bad>}
        </section>
        {live && (
          <section>
            <h2 className="h2">{s.results}</h2>
            <Link className="btn" to={`/results/${month.id}`}>
              {s.resultsGo}
            </Link>
          </section>
        )}
      </aside>
      {open && <Opened card={open} onClose={() => (setOpen(null), void again())} />}
    </div>
  );
}

/** What this client owes, what they paid, and what their project leaves. */
export function Money({ id, page, month }: Room) {
  const all = useWords();
  const s = all.space;
  const lang = useLang();
  const { list } = useList<Books>("money");
  const words = useMoveWords();
  if (!list || !month) return <Waiting />;
  const moves = movesOf(list).filter((x) => x.brand === id);
  const total = (paid: boolean) =>
    sum(moves.filter((x) => x.dir === "in" && x.paid === paid).map((x) => x.amount));
  const said = (x: Move) =>
    (!x.paid ? s.expected : x.dir === "in" ? s.arrived : s.left)(dayName(`${x.day}T12:00`, lang));
  return (
    <>
      <dl className="to-n sp-n">
        <div>
          <dd>{dinars(total(true), lang)}</dd>
          <dt className="mt">{s.paidAll}</dt>
        </div>
        <div>
          <dd>{dinars(total(false), lang)}</dd>
          <dt className="mt">{s.dueAll}</dt>
        </div>
      </dl>
      <div className="to-two">
        <section>
          <div className="side-h">
            <h2 className="h2">{s.money}</h2>
            <Link className="btn" to="/finance">
              {s.toFinance}
            </Link>
          </div>
          {!moves.length && <p className="mt">{s.moneyNone}</p>}
          <ul className="list">
            {[...moves].reverse().map((x) => (
              <li key={x.id} className="fi">
                <span>
                  <b>
                    <Said>{words.title(x)}</Said>
                  </b>
                  <span className="mt">{said(x)}</span>
                </span>
                <b className="fi-n">
                  {x.dir === "out" && "− "}
                  {dinars(x.amount, lang)}
                </b>
              </li>
            ))}
          </ul>
        </section>
        <aside className="br-side">
          <MoneyDesk month={month} />
          <Bills page={page} />
        </aside>
      </div>
    </>
  );
}

function Bills({ page }: { page: Page }) {
  const w = useWords().brands;
  const lang = useLang();
  if (!page.docs.length) return null;
  return (
    <section>
      <h2 className="h2">{w.papers}</h2>
      <ul className="to-week">
        {page.docs.map((d) => (
          <li key={d.id}>
            <Link to={`/finance/${d.id}`}>
              <Said>{[d.number ?? w.draft, d.title].join(", ")}</Said>
            </Link>
            <span className="mt">{dinars(d.total, lang)}</span>
          </li>
        ))}
      </ul>
    </section>
  );
}

/** Proposals, quotes, invoices, the strategy and the papers, and what they answered about themselves. */
export function Documents({ page, month }: Room) {
  const all = useWords();
  const w = all.brands;
  const lang = useLang();
  const [form, setForm] = useState<Page["forms"][number] | null>(null);
  const name = (id: string) => {
    const m = page.months.find((x) => x.id === id);
    return m ? monthName(m.name, lang) : "";
  };
  const forms = page.forms.filter((f) => f.form_at || f.form_done);
  return (
    <div className="to-two">
      <div>
        <section>
          <div className="side-h">
            <h2 className="h2">{w.offers}</h2>
            <Link className="btn" to="/sell">
              {all.offer.sell}
            </Link>
          </div>
          {!page.offers.length && <p className="mt">{w.offersNone}</p>}
          <ul className="to-week">
            {page.offers.map((o) => (
              <li key={o.id}>
                <a href={`/for/${o.code}`} target="_blank" rel="noreferrer">
                  <Said>{o.title}</Said>
                </a>
                <span className="mt">
                  {dinars(o.price, lang)}, {o.yes_at ? w.said : w.opened(o.seen)}
                </span>
              </li>
            ))}
          </ul>
          {page.lead && (
            <p>
              <Link to={`/leads?l=${page.lead.id}`}>{w.openLead}</Link>
            </p>
          )}
        </section>
        {month ? (
          <MonthPapers month={month} />
        ) : (
          <ul className="to-week">
            {page.papers.map((p) => (
              <li key={p.id}>
                <PaperName paper={p} />
              </li>
            ))}
          </ul>
        )}
      </div>
      <aside className="br-side">
        <Bills page={page} />
        {forms.length > 0 && (
          <section>
            <h2 className="h2">{w.answers}</h2>
            <ul className="to-week">
              {forms.map((f) => (
                <li key={f.month}>
                  <button type="button" onClick={() => setForm(f)}>
                    {w.answersAt(name(f.month))}
                  </button>
                </li>
              ))}
            </ul>
          </section>
        )}
      </aside>
      {form && <Answers of={{ ...form, name: page.name }} onClose={() => setForm(null)} />}
    </div>
  );
}
