import { useEffect, useRef, useState, type ReactNode } from "react";
import { Link, NavLink, Navigate, useParams } from "react-router-dom";
import { useApp } from "../base/context";
import { Face } from "../base/Face";
import { square } from "../base/photo";
import { Bad, Button, Field, Said, Window } from "../base/pieces";
import { NoCopy, OldCopy, Saved } from "../base/Trouble";
import { writeOn } from "../studio/BookWindow";
import type { BrandPage as Page, Facts } from "../studio/brands";
import { ThingWindow, type F, type Values } from "../studio/Fields";
import { useList } from "../studio/things";
import { monthName, useLang, useWords, whenBig, type Words } from "../words";
import { Creative, Documents, Money, Overview, Pre, Production, Videos } from "./ClientRooms";
import { NewMonth } from "./NewMonth";
import { mayRun } from "./Team";
import { useNo } from "./no";
import { useTitle } from "./title";

const PARTS = [
  ...(["overview", "creative", "pre", "production", "post", "finance", "documents"] as const),
];
type Part = (typeof PARTS)[number];

/** One client, whole: a space with a room for each part of the work, and one project at a time in the rooms that need it. */
export function BrandPage() {
  const { brand, part } = useParams();
  const { store, list, copy } = useList<Page>(`brand ${brand}`);
  const all = useWords();
  const w = all.brands;
  const s = all.space;
  const lang = useLang();
  const [win, setWin] = useState<"who" | "name" | "project" | null>(null);
  const [picked, setPicked] = useState("");
  const now = PARTS.find((p) => p === part) ?? "overview";
  const rooms = useRef<HTMLElement>(null);
  useTitle(
    now === "overview" ? (list?.name ?? w.title) : s.part[now],
    now === "overview" ? undefined : list?.name,
  );
  // The newest project is the one people work on.
  const months = [...(list?.months ?? [])].sort((a, b) => b.at.localeCompare(a.at));
  const at = months.find((m) => m.id === picked)?.id ?? months[0]?.id;
  useEffect(() => (at ? store.look(at) : undefined), [store, at]);
  // On a phone the rooms are a line to slide: the open one comes into sight.
  useEffect(() => {
    const row = rooms.current;
    const here = row?.querySelector<HTMLElement>("[aria-current]");
    if (row && here) row.scrollLeft = here.offsetLeft - row.clientWidth / 2 + here.offsetWidth / 2;
  }, [now, list]);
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
  const written = list.items[0];
  const facts: Facts = { ...list.facts, ...written };
  const month = at ? store.month(at) : undefined;
  const room = { id: brand!, page: list, facts, month, onWho: () => setWin("who") };
  const show: Record<Part, ReactNode> = {
    overview: (
      <Overview
        {...room}
        months={months}
        log={<Log page={list} />}
        onNew={() => setWin("project")}
      />
    ),
    creative: <Creative {...room} />,
    pre: <Pre {...room} />,
    production: <Production {...room} />,
    post: <Videos {...room} />,
    finance: <Money {...room} />,
    documents: <Documents {...room} />,
  };
  const one = now !== "overview" && now !== "documents" && now !== "production";
  return (
    <div className="mid">
      {top}
      <main className="page">
        <div className="page-in to sp-in">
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
            {facts.phone && (
              <a className="btn" href={writeOn(facts.phone)} target="_blank" rel="noreferrer">
                {all.nudge.go}
              </a>
            )}
          </div>
          <nav className="sp-rooms" aria-label={s.rooms} ref={rooms}>
            {PARTS.map((p) => (
              <NavLink key={p} end to={`/brands/${brand}${p === "overview" ? "" : `/${p}`}`}>
                {s.part[p]}
              </NavLink>
            ))}
          </nav>
          {one && months.length > 0 && (
            <div className="sp-which">
              {months.length > 1 ? (
                <select
                  className="input slim"
                  aria-label={s.which}
                  value={at}
                  onChange={(e) => setPicked(e.target.value)}
                >
                  {months.map((m) => (
                    <option key={m.id} value={m.id}>
                      {monthName(m.name, lang)}
                    </option>
                  ))}
                </select>
              ) : (
                <b>{monthName(months[0]!.name, lang)}</b>
              )}
              <Link className="btn" to={`/months/${at}`}>
                {s.open}
              </Link>
            </div>
          )}
          {one && !months.length ? (
            <div className="sp-none">
              <p className="lead" style={{ marginBottom: 14 }}>
                {s.none}
              </p>
              <Button look="main" onClick={() => setWin("project")}>
                {all.months.new}
              </Button>
            </div>
          ) : (
            show[now]
          )}
        </div>
      </main>
      {win === "who" && (
        <WhoWindow id={brand!} written={written} facts={facts} onClose={() => setWin(null)} />
      )}
      {win === "project" && <NewMonth of={brand} onClose={() => setWin(null)} />}
      {win === "name" && <NameWindow id={brand!} name={list.name} onClose={() => setWin(null)} />}
    </div>
  );
}

function Log({ page }: { page: Page }) {
  const all = useWords();
  const lang = useLang();
  const name = (id: string | null | undefined) => {
    const m = page.months.find((x) => x.id === id);
    return m ? monthName(m.name, lang) : "";
  };
  return (
    <section>
      <h2 className="h2">{all.brands.log}</h2>
      <ul>
        {page.log.map((x) => (
          <Happened key={x.id} x={x} words={all} month={name(x.month)} />
        ))}
      </ul>
    </section>
  );
}

function Happened({ x, words: w, month }: { x: Page["log"][number]; words: Words; month: string }) {
  const lang = useLang();
  const who = x.me ? w.log.you : x.who;
  const known = w.log[x.what as "month"] as ((who: string, name: string) => string) | undefined;
  const said = x.lead
    ? [`${who}${lang === "fr" ? "\u00a0" : ""}: ${w.leads.logOf[x.what] ?? x.what}`, x.text]
        .filter(Boolean)
        .join(". ")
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
