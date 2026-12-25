import { useEffect, useState } from "react";
import { Link, useNavigate, useParams } from "react-router-dom";
import type { LogLine, Month, Person, Reel } from "../data/types";
import { useApp } from "../base/context";
import { Button, Ring, Stateful, isArabic, stageOf } from "../base/pieces";
import { NoCopy, OldCopy, Saved } from "../base/Trouble";
import { dayName, monthName, useLang, useWords, whenBig, type Words } from "../words";
import { Invite } from "./Invite";
import { mayRun } from "./Team";
import { useTitle } from "./title";

/** One month of one brand, as Gecko sees it. */
export function MonthPage() {
  const { id = "" } = useParams();
  const { store, state } = useApp();
  const w = useWords();
  const lang = useLang();
  const go = useNavigate();
  useEffect(() => store.look(id), [store, id]);

  const month = store.month(id);
  const row = store.home()?.months.find((m) => m.id === id);
  const name = month?.name ?? row?.name;
  const brand =
    month?.brand.name ?? store.home()?.brands.find((b) => b.id === row?.brand)?.name ?? "";
  const title = name ? monthName(name, lang) : "";
  useTitle(title, brand);

  return (
    <div className="mid">
      <header className="top">
        <span className="crumb">
          {title ? (
            <>
              <bdi>{brand}</bdi>
              <em>/</em>
              <b>{title}</b>
            </>
          ) : (
            <Link to="/">{w.months.title}</Link>
          )}
        </span>
        <Saved />
        <span className="sp" />
      </header>
      {month ? (
        <Full month={month} title={title} />
      ) : (
        <main className="page">
          <div className="page-in">
            <NoCopy copy={state.months[id]} back={() => void go("/")} />
          </div>
        </main>
      )}
    </div>
  );
}

function Full({ month, title }: { month: Month; title: string }) {
  const { store, state } = useApp();
  const w = useWords();
  const lang = useLang();
  const may = mayRun(store.home()?.me);
  return (
    <div className="split">
      <main className="page">
        <div className="page-in">
          <OldCopy copy={state.months[month.id]} />
          {month.reels.length === 0 ? (
            <Stateful title={w.month.emptyTitle(monthName(month.name, lang, true))}>
              {w.month.empty}
            </Stateful>
          ) : (
            <>
              <h1 className="h1">{title}</h1>
              <ol className="list" style={{ marginTop: 12 }}>
                {month.reels.map((r, i) => (
                  <ReelRow key={r.id} reel={r} n={i + 1} />
                ))}
              </ol>
            </>
          )}
        </div>
      </main>
      <aside className="side" aria-label={w.month.details}>
        {may && month.people && <People month={month} people={month.people} />}
        <section>
          <div className="side-h">
            <h2 className="h2">{w.month.log}</h2>
          </div>
          {month.log?.length ? (
            <ul>
              {month.log.map((l) => (
                <Line key={l.id} line={l} />
              ))}
            </ul>
          ) : (
            <p className="mt">{w.month.logEmpty}</p>
          )}
        </section>
      </aside>
    </div>
  );
}

export const reelWord = (r: Reel, w: Words) => {
  const stage = stageOf(r);
  return stage === "agreed" && r.step !== "idea" && r.step !== "script"
    ? w.reel[r.step]
    : w.reel[stage as "draft" | "idea" | "sent" | "back"];
};

function ReelRow({ reel, n }: { reel: Reel; n: number }) {
  const w = useWords();
  const stage = stageOf(reel);
  const title = reel.title.trim();
  return (
    <li className="re">
      <span className="no">{n}</span>
      <span dir="auto" className={`name${title ? "" : " none"}${isArabic(title) ? " ar" : ""}`}>
        {title || w.month.untitled}
      </span>
      <span className={`where${stage === "back" ? " now" : ""}`}>
        {reelWord(reel, w)}
        <Ring stage={stage} />
      </span>
    </li>
  );
}

function People({ month, people }: { month: Month; people: Person[] }) {
  const w = useWords();
  const [win, setWin] = useState<{ person?: Person; still: boolean } | null>(null);
  return (
    <section>
      <div className="side-h">
        <h2 className="h2">{w.month.people}</h2>
        <Button onClick={(e) => setWin({ still: e.detail === 0 })}>{w.invite.go}</Button>
      </div>
      {people.length === 0 && <p className="mt">{w.month.nobody}</p>}
      <ul className="list">
        {people.map((p) => (
          <PersonRow key={p.id} person={p} onLink={(still) => setWin({ person: p, still })} />
        ))}
      </ul>
      {win && (
        <Invite
          brand={month.brand}
          person={win.person}
          still={win.still}
          onClose={() => setWin(null)}
        />
      )}
    </section>
  );
}

function PersonRow({ person: p, onLink }: { person: Person; onLink: (still: boolean) => void }) {
  const w = useWords();
  const lang = useLang();
  const live = p.link && (!p.link.until || new Date(p.link.until) > new Date());
  const link = !live
    ? p.in
      ? w.person.in
      : w.person.noLink
    : p.link!.until
      ? w.person.link(dayName(p.link!.until, lang))
      : w.person.waiting;
  const limits = [!p.decides && w.person.reads, !p.money && w.person.noMoney].filter(Boolean);
  return (
    <li className="pe">
      <b dir="auto">{p.name}</b>
      <span className="mt">
        {link}
        {limits.length > 0 && (
          <>
            <br />
            {limits.join(", ")}
          </>
        )}
      </span>
      <Button aria-label={w.person.newLinkFor(p.name)} onClick={(e) => onLink(e.detail === 0)}>
        {w.person.newLink}
      </Button>
    </li>
  );
}

function Line({ line }: { line: LogLine }) {
  const w = useWords();
  const lang = useLang();
  const who = line.me ? w.log.you : line.who;
  const name = line.name ?? "";
  const text =
    line.what === "month"
      ? w.log.month(who)
      : line.what === "invite"
        ? w.log.invite(who, name)
        : line.what === "link"
          ? w.log.link(who, name)
          : line.what === "opened"
            ? w.log.opened(who)
            : w.log.other(who);
  return (
    <li className={`ev${line.undone ? " off" : ""}`}>
      <span dir="auto">{text}</span>
      <span className="mt">
        {whenBig(line.at, lang)}
        {line.undone && `, ${w.log.undone}`}
      </span>
    </li>
  );
}
