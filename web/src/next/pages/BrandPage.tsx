import { useRef, useState, type ReactNode } from "react";
import { Link, Navigate, useParams } from "react-router-dom";
import { originFor } from "@/lib/hosts";
import { useApp } from "../base/context";
import { Face } from "../base/Face";
import { keepFile } from "../base/keep";
import { square } from "../base/photo";
import { Bad, Button, Field, Icon, Said, Window } from "../base/pieces";
import { NoCopy, OldCopy, Saved } from "../base/Trouble";
import { instagram } from "../leads/leads";
import { dinars } from "../offer/address";
import { writeOn } from "../studio/BookWindow";
import type { BrandPage as Page, Facts } from "../studio/brands";
import { ThingWindow, type F, type Values } from "../studio/Fields";
import { Nudges } from "../studio/Nudges";
import { TaskRow, TaskWindow } from "../studio/TaskPart";
import { byDay, type Task, type Tasks } from "../studio/tasks";
import { useList } from "../studio/things";
import { monthName, useLang, useWords, whenBig, type Words } from "../words";
import { Answers } from "./Answers";
import { PaperName } from "./Papers";
import { mayRun } from "./Team";
import { useNo } from "./no";
import { useTitle } from "./title";

type Win = "who" | "name" | "task" | { task: Task } | { form: Page["forms"][number] };

/** One brand, whole: who they are, what we made, what they paid, and all that happened since their first message. */
export function BrandPage() {
  const { brand } = useParams();
  const { store, list, copy } = useList<Page>(`brand ${brand}`);
  const { list: tasks } = useList<Tasks>("tasks");
  const all = useWords();
  const w = all.brands;
  const lang = useLang();
  const no = useNo();
  const [win, setWin] = useState<Win | null>(null);
  const [bad, setBad] = useState("");
  useTitle(list?.name ?? w.title);
  if (!mayRun(store.home()?.me)) return <Navigate to="/" replace />;
  const top = (
    <header className="top">
      <span className="crumb">
        <Link to="/brands">{w.title}</Link>
        {list && (
          <b>
            <Said>{list.name}</Said>
          </b>
        )}
      </span>
      <Saved />
    </header>
  );
  if (!list)
    return (
      <div className="mid">
        {top}
        <main className="page">
          <NoCopy copy={copy} />
        </main>
      </div>
    );
  const old = store.home()?.old?.find((x) => x.brand === brand);
  const written = list.items[0];
  const facts: Facts = { ...list.facts, ...written };
  const month = (id: string | null | undefined) => {
    const m = list.months.find((x) => x.id === id);
    return m ? monthName(m.name, lang) : "";
  };
  const theirs = (tasks?.items ?? []).filter((t) => t.brand === brand && !t.done).sort(byDay);
  const lines: [string, ReactNode][] = [
    ...((["who", "about", "voice", "dos", "donts", "city", "address", "note"] as const)
      .filter((k) => facts[k])
      .map((k) => [w.field[k], <Said key={k}>{facts[k]!}</Said>]) as [string, ReactNode][]),
    ...(facts.email
      ? ([[w.field.email, <a href={`mailto:${facts.email}`}>{facts.email}</a>]] as [
          string,
          ReactNode,
        ][])
      : []),
    ...((
      [
        ["ig", facts.ig && instagram(facts.ig)],
        ["site", facts.site],
      ] as const
    )
      .filter(([, to]) => to)
      .map(([k, to]) => [
        w.field[k],
        <a key={k} href={to} target="_blank" rel="noreferrer">
          <bdi>{facts[k]!.replace(/^https?:\/\/(www\.)?/, "")}</bdi>
        </a>,
      ]) as [string, ReactNode][]),
  ];
  return (
    <div className="mid">
      {top}
      <main className="page">
        <div className="page-in to">
          <OldCopy copy={copy} />
          <div className="to-head">
            <Face name={list.name} photo={facts.logo} big />
            <div>
              <h1 className="h1 big">
                <Said>{list.name}</Said>
              </h1>
              <p className="mt">
                <button type="button" className="link" onClick={() => setWin("name")}>
                  {w.rename}
                </button>
              </p>
            </div>
            <span className="sp" />
            {old && (
              <a
                className="btn"
                href={`${originFor("team")}/clients/${encodeURIComponent(old.client)}/review`}
              >
                {w.oldPortal}
              </a>
            )}
            {facts.phone && (
              <a className="btn" href={writeOn(facts.phone)} target="_blank" rel="noreferrer">
                {all.nudge.go}
              </a>
            )}
          </div>
          <div className="to-two">
            <div>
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
                <Button onClick={() => setWin("who")}>{lines.length ? w.change : w.write}</Button>
              </section>
              <Nudges only={(x) => x.brand === brand} />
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
              <section>
                <h2 className="h2">{w.monthsOf}</h2>
                {!list.months.length && <p className="mt">{w.monthsNone}</p>}
                <ul className="to-list">
                  {list.months.map((m) => (
                    <li key={m.id}>
                      <Link to={`/months/${m.id}`}>
                        <span>
                          <b>{monthName(m.name, lang)}</b>
                          <span className="mt">
                            {[
                              all.months.reels(m.reels),
                              m.live > 0 && w.live(m.live),
                              m.paid > 0 && w.paid(dinars(m.paid, lang)),
                              m.due > 0 && w.due(dinars(m.due, lang)),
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
              </section>
              <section>
                <h2 className="h2">{w.log}</h2>
                <ul>
                  {list.log.map((x) => (
                    <Happened key={x.id} x={x} words={all} month={month(x.month)} />
                  ))}
                </ul>
              </section>
            </div>
            <aside className="br-side">
              {list.offers.length > 0 && (
                <section>
                  <h2 className="h2">{w.offers}</h2>
                  <ul className="to-week">
                    {list.offers.map((o) => (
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
                  {list.lead && (
                    <p>
                      <Link to={`/leads?l=${list.lead.id}`}>{w.openLead}</Link>
                    </p>
                  )}
                </section>
              )}
              {list.docs.length + list.papers.length > 0 && (
                <section>
                  <h2 className="h2">{w.papers}</h2>
                  <ul className="to-week">
                    {list.docs.map((d) => (
                      <li key={d.id}>
                        <Link to={`/finance/${d.id}`}>
                          <Said>{[d.number ?? w.draft, d.title].join(", ")}</Said>
                        </Link>
                        <span className="mt">{dinars(d.total, lang)}</span>
                      </li>
                    ))}
                    {list.papers.map((p) => (
                      <li key={p.id}>
                        <PaperName paper={p} />
                      </li>
                    ))}
                  </ul>
                </section>
              )}
              {list.forms.some((f) => f.form_at || f.form_done) && (
                <section>
                  <h2 className="h2">{w.answers}</h2>
                  <ul className="to-week">
                    {list.forms
                      .filter((f) => f.form_at || f.form_done)
                      .map((f) => (
                        <li key={f.month}>
                          <button type="button" onClick={() => setWin({ form: f })}>
                            {w.answersAt(month(f.month))}
                          </button>
                        </li>
                      ))}
                  </ul>
                </section>
              )}
              {list.files.length > 0 && (
                <section>
                  <h2 className="h2">{w.files}</h2>
                  <ul className="to-week">
                    {list.files.map((f) => (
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
                        <span className="mt">
                          {all.files.size(f.size)}, {month(f.month)}
                        </span>
                      </li>
                    ))}
                  </ul>
                  {bad && <Bad>{bad}</Bad>}
                </section>
              )}
              <section>
                <h2 className="h2">{w.people}</h2>
                {!list.people.length && <p className="mt">{w.peopleNone}</p>}
                <ul className="to-week">
                  {list.people.map((p) => (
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
              </section>
            </aside>
          </div>
        </div>
      </main>
      {win === "who" && (
        <WhoWindow id={brand!} written={written} facts={facts} onClose={() => setWin(null)} />
      )}
      {win === "name" && <NameWindow id={brand!} name={list.name} onClose={() => setWin(null)} />}
      {tasks && (win === "task" || (win && typeof win === "object" && "task" in win)) && (
        <TaskWindow
          list={tasks}
          task={win === "task" ? undefined : win.task}
          start={{ brand: brand! }}
          boss
          onClose={() => setWin(null)}
        />
      )}
      {win && typeof win === "object" && "form" in win && (
        <Answers of={{ ...win.form, name: list.name }} onClose={() => setWin(null)} />
      )}
    </div>
  );
}

function Happened({ x, words: w, month }: { x: Page["log"][number]; words: Words; month: string }) {
  const lang = useLang();
  const who = x.me ? w.log.you : x.who;
  const known = w.log[x.what as "month"] as ((who: string, name: string) => string) | undefined;
  const said = x.lead
    ? [`${who}: ${w.leads.logOf[x.what] ?? x.what}`, x.text].filter(Boolean).join(". ")
    : (known ?? w.log.other)(who, x.name ?? "");
  return (
    <li className={`ev${x.undone ? " off" : ""}`}>
      <span>
        <Said>{said}</Said>
      </span>
      <span className="mt">
        {[whenBig(x.at, lang), month, x.undone && w.log.undone].filter(Boolean).join(", ")}
      </span>
    </li>
  );
}

function WhoWindow({
  id,
  written,
  facts,
  onClose,
}: {
  id: string;
  written?: Page["items"][number];
  facts: Facts;
  onClose: () => void;
}) {
  const w = useWords().brands;
  const f = w.field;
  const fields: F[] = [
    { k: "who", label: f.who, max: 120, half: true },
    { k: "phone", label: f.phone, type: "tel", max: 60, half: true },
    { k: "email", label: f.email, type: "email", max: 160, half: true },
    { k: "ig", label: f.ig, max: 160, half: true },
    { k: "site", label: f.site, type: "link", half: true },
    { k: "city", label: f.city, max: 80, half: true },
    { k: "address", label: f.address, max: 400 },
    { k: "about", label: f.about, type: "area", rows: 2, max: 2000 },
    { k: "voice", label: f.voice, type: "area", max: 2000 },
    { k: "dos", label: f.dos, type: "area", max: 2000 },
    { k: "donts", label: f.donts, type: "area", max: 2000 },
    { k: "note", label: f.note, type: "area" },
  ];
  return (
    <ThingWindow
      title={w.who}
      kind="brand"
      only
      id={id}
      thing={written}
      start={facts as Values}
      fields={fields}
      name="none"
      fixed={(x) => ({ brand: id, logo: x.logo })}
      onClose={onClose}
    >
      {(x, set) => <Logo logo={x.logo as string | undefined} set={(logo) => set({ logo })} />}
    </ThingWindow>
  );
}
function Logo({ logo, set }: { logo?: string; set: (logo: string | null) => void }) {
  const all = useWords();
  const w = all.brands;
  const pick = useRef<HTMLInputElement>(null);
  const [bad, setBad] = useState("");
  const take = async (file?: File) => {
    if (!file) return;
    const small = await square(file, true).catch(() => null);
    if (small) set(small);
    setBad(small ? "" : all.face.notOne);
  };
  return (
    <div className="field">
      <span>{w.logo}</span>
      <span className="fi-acts">
        {logo && <img className="face big" src={logo} alt="" />}
        <Button onClick={() => pick.current?.click()}>{w.logoPick}</Button>
        {logo && (
          <Button look="quiet" onClick={() => set(null)}>
            {w.logoDrop}
          </Button>
        )}
      </span>
      <input
        ref={pick}
        type="file"
        accept="image/*"
        hidden
        aria-label={w.logoPick}
        onChange={(e) => void take(e.target.files?.[0])}
      />
      {bad && <Bad>{bad}</Bad>}
    </div>
  );
}
function NameWindow({ id, name, onClose }: { id: string; name: string; onClose: () => void }) {
  const { store } = useApp();
  const all = useWords();
  const w = all.brands;
  const no = useNo();
  const [text, setText] = useState(name);
  const [bad, setBad] = useState("");
  const save = async () => {
    if (text.trim() === name) return onClose();
    const press = store.press("brand_name", id, { name: text.trim() });
    try {
      await press.answer;
    } catch (e) {
      return setBad(no(e));
    }
    store.say("studio.saved", text.trim(), () => void store.press("undo", press.id));
    onClose();
  };
  return (
    <Window title={w.rename} onClose={onClose}>
      <form className="sd-form" onSubmit={(e) => (e.preventDefault(), void save())}>
        <Field
          label={w.name}
          value={text}
          maxLength={160}
          bad={bad}
          data-first
          onChange={(e) => (setText(e.target.value), setBad(""))}
        />
        <div className="win-end">
          <span className="sp" />
          <Button look="main" type="submit">
            {all.studio.save}
          </Button>
        </div>
      </form>
    </Window>
  );
}
