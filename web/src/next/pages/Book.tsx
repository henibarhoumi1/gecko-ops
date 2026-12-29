import { useState } from "react";
import { Navigate, useSearchParams } from "react-router-dom";
import { Face } from "../base/Face";
import { Button, Icon, Said, Stateful } from "../base/pieces";
import { NoCopy, OldCopy, Saved } from "../base/Trouble";
import { dinars } from "../offer/address";
import { BookWindow, writeOn } from "../studio/BookWindow";
import { takenOn, useList, type Book as TheBook, type BookThing } from "../studio/things";
import { useLang, useWords } from "../words";
import { mayRun } from "./Team";
import { useTitle } from "./title";

const KINDS = ["person", "place", "gear"] as const;
type Kind = (typeof KINDS)[number];

/** Who we work with, where we film, and with what. */
export function Book() {
  const all = useWords();
  const w = all.book;
  const lang = useLang();
  const { store, list, copy } = useList<TheBook>("book");
  const [at, setAt] = useSearchParams();
  const [find, setFind] = useState("");
  const [day, setDay] = useState("");
  const [adding, setAdding] = useState(false);
  useTitle(w.title);
  if (!mayRun(store.home()?.me)) return <Navigate to="/" replace />;
  const kind = KINDS.find((k) => k === at.get("see")) ?? "person";
  const see = (k: Kind) => setAt({ see: k }, { replace: true });
  const mine = list?.items.filter((x) => x.kind === kind) ?? [];
  const words = find.trim().toLowerCase();
  const shown = mine
    .filter((x) => {
      const said = [x.name, x.role, x.city, x.from, ...(x.tags ?? [])];
      return !words || said.join(" ").toLowerCase().includes(words);
    })
    // Whoever is free that day comes first.
    .map((x) => ({ x, taken: day ? takenOn(list!, x, day) : null }))
    .sort((a, b) => Number(!!a.taken) - Number(!!b.taken) || a.x.name.localeCompare(b.x.name));
  const open = list?.items.find((x) => x.id === at.get("id"));
  const add = (look: "main" | "plain") => (
    <Button look={look} onClick={() => setAdding(true)}>
      <Icon name="plus" />
      {w.add[kind]}
    </Button>
  );
  const row = ({ x, taken }: { x: BookThing; taken: ReturnType<typeof takenOn> }) => (
    <li key={x.id} className="bk">
      <button type="button" onClick={() => setAt({ see: kind, id: x.id }, { replace: true })}>
        <Face name={x.name} photo={x.photo} big />
        <span>
          <b>
            <Said>{x.name}</Said>
          </b>
          <span className="mt">
            {[x.role, kind === "gear" ? x.from || w.ours : x.city].filter(Boolean).join(", ")}
          </span>
          {taken && <span>{taken.why ? w.takenFor(taken.why) : w.taken}</span>}
        </span>
        <span className="bk-end mt">
          {x.price !== undefined && (
            <span>{w.price(dinars(x.price, lang), x.per ? w.per[x.per] : "")}</span>
          )}
          {!!x.rating && <span>{all.studio.outOf5(x.rating)}</span>}
        </span>
      </button>
      {x.phone && (
        <a
          className="btn"
          href={writeOn(x.phone)}
          target="_blank"
          rel="noreferrer"
          aria-label={w.call(x.name)}
        >
          WhatsApp
        </a>
      )}
    </li>
  );
  return (
    <div className="mid">
      <header className="top">
        <span className="crumb">
          <b>{w.title}</b>
        </span>
        <Saved />
        <span className="sp" />
        {mine.length > 0 && add("plain")}
      </header>
      <main className="page">
        {!list ? (
          <NoCopy copy={copy} />
        ) : (
          <div className="page-in">
            <OldCopy copy={copy} />
            <div className="bk-top">
              <div className="seg" role="group" aria-label={w.what}>
                {KINDS.map((k) => (
                  <button key={k} type="button" aria-pressed={k === kind} onClick={() => see(k)}>
                    {w.tabs[k]} {list.items.filter((x) => x.kind === k).length || ""}
                  </button>
                ))}
              </div>
              <span className="sp" />
              {mine.length > 0 && (
                <>
                  <input
                    className="input slim"
                    type="search"
                    aria-label={all.studio.search}
                    placeholder={all.studio.search}
                    value={find}
                    onChange={(e) => setFind(e.target.value)}
                  />
                  {kind !== "gear" && (
                    <label className="bk-free">
                      <span className="mt">{w.freeOn}</span>
                      <input
                        className="input slim"
                        type="date"
                        value={day}
                        onChange={(e) => setDay(e.target.value)}
                      />
                    </label>
                  )}
                </>
              )}
            </div>
            {!mine.length ? (
              <Stateful title={w.empty[kind]} act={add("main")}>
                {w.emptyLead[kind]}
              </Stateful>
            ) : shown.length ? (
              <ul className="list">{shown.map(row)}</ul>
            ) : (
              <p className="mt">{w.none}</p>
            )}
          </div>
        )}
      </main>
      {list && (adding || open) && (
        <BookWindow
          key={open?.id ?? "new"}
          book={list}
          kind={open?.kind ?? kind}
          thing={open}
          onClose={() => (setAdding(false), see(open?.kind ?? kind))}
        />
      )}
    </div>
  );
}
