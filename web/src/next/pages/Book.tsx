import { useState } from "react";
import { Link, Navigate, useParams, useSearchParams } from "react-router-dom";
import { useApp } from "../base/context";
import { Face } from "../base/Face";
import { useNarrow } from "../base/narrow";
import { Button, Icon, Said, Stateful, Tick } from "../base/pieces";
import { NoCopy, OldCopy, Saved } from "../base/Trouble";
import { dinars } from "../offer/address";
import { BookWindow, writeOn } from "../studio/BookWindow";
import {
  FACETS,
  GENDER,
  PAGES,
  START,
  choices,
  cityName,
  fits,
  inOrder,
  isOn,
  missing,
  onScreen,
  worked,
  type Facet,
  type Filter,
  type Page,
} from "../studio/cast";
import { putThing, takenOn, useList, type Book as TheBook, type BookThing } from "../studio/things";
import { useLang, useWords, type Words } from "../words";
import { mayRun } from "./Team";
import { useTitle } from "./title";

const big = (t: string) => t.charAt(0).toUpperCase() + t.slice(1);
/** The name of one choice. A city or a tag is its own name. */
export const nameOf = (w: Words["cast"], facet: Facet, v: string) =>
  facet === "city" || facet === "tags" ? big(v) : ((w[facet] as Record<string, string>)[v] ?? v);
/** What somebody is, in the words of a card. */
export const kindOf = (w: Words["cast"], x: BookThing) =>
  [
    ...(x.role
      ? [x.role]
      : (x.is ?? []).filter((i) => i !== "crew").map((i) => nameOf(w, "is", i))),
    ...(x.role ? [] : (x.craft ?? []).map((c) => nameOf(w, "craft", c))),
    x.type && !x.role && nameOf(w, "type", x.type),
  ]
    .filter(Boolean)
    .join(", ");

/** Who we work with, where we film, and with what. Each kind has its page, and its own ways to look. */
export function Book() {
  const { page: at } = useParams();
  const { store, list, copy } = useList<TheBook>("book");
  const page = PAGES.find((p) => p === at);
  if (!mayRun(store.home()?.me)) return <Navigate to="/" replace />;
  if (!page) return <Navigate to="/book/models" replace />;
  return (
    <div className="mid">
      {list ? (
        <Shelf key={page} page={page} book={list} />
      ) : (
        <>
          <header className="top">
            <Saved />
          </header>
          <main className="page">
            <NoCopy copy={copy} />
          </main>
        </>
      )}
    </div>
  );
}

function Shelf({ page, book }: { page: Page; book: TheBook }) {
  const { state } = useApp();
  const all = useWords();
  const w = all.cast;
  const [at, setAt] = useSearchParams();
  const [adding, setAdding] = useState<Partial<BookThing> | null>(null);
  const [wide, setWide] = useState(false);
  const narrow = useNarrow();
  useTitle(w.pages[page]);
  const put = (part: Record<string, string>) => {
    const next = new URLSearchParams(at);
    for (const [k, v] of Object.entries(part))
      if (v) next.set(k, v);
      else next.delete(k);
    setAt(next, { replace: true });
  };
  const facets = FACETS[page];
  const filter: Filter = {
    ...{ words: at.get("q") ?? "", day: at.get("day") ?? "" },
    ...{ most: Number(at.get("most")) || undefined, least: Number(at.get("least")) || undefined },
    ...{ known: at.has("known"), todo: at.has("todo") },
    at: Object.fromEntries(facets.map((f) => [f, at.get(f) ?? ""])),
  };
  const mine = book.items.filter((x) => isOn(page, x));
  const some = mine.filter((x) => fits(book, x, filter));
  const shown = inOrder(book, some, filter.day);
  const todo = mine.filter((x) => missing(x).length).length;
  const filtering = [...at.keys()].some((k) => k !== "id");
  const open = book.items.find((x) => x.id === at.get("id"));
  const elsewhere = filter.words?.trim()
    ? book.items.filter((x) => !isOn(page, x) && fits(book, x, { words: filter.words, at: {} }))
    : [];
  const [first, more] = [facets.slice(0, 3), facets.slice(3)];
  const pick = (f: Facet) => {
    const n = choices(book, page, f, filter);
    const now = filter.at[f] ?? "";
    if (!n.size && !now) return null;
    const called = (v: string) => (f === "city" && cityName(book, v)) || nameOf(w, f, v);
    const names = [...n].map(([v, count]) => ({ v, name: called(v), count }));
    const order = Object.keys((w as unknown as Record<string, object>)[f] ?? {});
    names.sort((a, b) =>
      order.length ? order.indexOf(a.v) - order.indexOf(b.v) : a.name.localeCompare(b.name),
    );
    return (
      <label key={f} className="bk-pick">
        <span className="mt">{w.facet[f]}</span>
        <select className="input slim" value={now} onChange={(e) => put({ [f]: e.target.value })}>
          <option value="">{w.any}</option>
          {now && !n.has(now) && <option value={now}>{called(now)}</option>}
          {names.map((x) => (
            <option key={x.v} value={x.v}>
              {x.name} ({x.count})
            </option>
          ))}
        </select>
      </label>
    );
  };
  const add = (look: "main" | "plain") => (
    <Button look={look} aria-label={w.add[page]} onClick={() => setAdding(START[page])}>
      <Icon name="plus" />
      {narrow && look === "plain" ? all.studio.add : w.add[page]}
    </Button>
  );
  const house = page === "gear" && (
    <Button onClick={() => setAdding({ kind: "place", type: "rental" })}>{w.addHouse}</Button>
  );
  return (
    <>
      <header className="top">
        <span className="crumb">
          <b>{w.pages[page]}</b>
        </span>
        <Saved />
        <span className="sp" />
        {mine.length > 0 && house}
        {mine.length > 0 && add("plain")}
      </header>
      <main className="page">
        <div className="page-in bk-wide">
          <OldCopy copy={state.lists.book} />
          {!mine.length ? (
            <Stateful
              title={w.empty[page]}
              act={
                <span className="fi-acts">
                  {add("main")}
                  {house}
                </span>
              }
            >
              {w.lead[page]}
            </Stateful>
          ) : (
            <>
              <div className="bk-look">
                <label className="bk-pick bk-find">
                  <span className="mt">{all.studio.search}</span>
                  <input
                    className="input slim"
                    type="search"
                    value={filter.words}
                    onChange={(e) => put({ q: e.target.value })}
                  />
                </label>
                {first.map(pick)}
                {page !== "gear" && (
                  <label className="bk-pick">
                    <span className="mt">{all.book.freeOn}</span>
                    <input
                      className="input slim"
                      type="date"
                      value={filter.day}
                      onChange={(e) => put({ day: e.target.value })}
                    />
                  </label>
                )}
                {wide && more.map(pick)}
                {wide && (
                  <>
                    <label className="bk-pick">
                      <span className="mt">{w.most}</span>
                      <input
                        className="input slim"
                        inputMode="numeric"
                        value={at.get("most") ?? ""}
                        onChange={(e) => put({ most: e.target.value.replace(/\D/g, "") })}
                      />
                    </label>
                    <label className="bk-pick">
                      <span className="mt">{all.book.field.rating}</span>
                      <select
                        className="input slim"
                        value={at.get("least") ?? ""}
                        onChange={(e) => put({ least: e.target.value })}
                      >
                        <option value="">{w.any}</option>
                        {["3", "4", "5"].map((n) => (
                          <option key={n} value={n}>
                            {w.least} {n}
                          </option>
                        ))}
                      </select>
                    </label>
                    <Tick
                      label={w.known}
                      on={!!filter.known}
                      onSet={(on) => put({ known: on ? "1" : "" })}
                    />
                  </>
                )}
                <Button look="quiet" aria-expanded={wide} onClick={() => setWide(!wide)}>
                  {wide ? w.fewer : w.more}
                </Button>
              </div>
              <p className="bk-n mt">
                <span role="status">{w.found(shown.length)}</span>
                {todo > 0 && (
                  <button
                    type="button"
                    aria-pressed={!!filter.todo}
                    onClick={() => put({ todo: filter.todo ? "" : "1" })}
                  >
                    {w.todo(todo)}
                  </button>
                )}
                {filtering && (
                  <button type="button" onClick={() => setAt({}, { replace: true })}>
                    {w.clear}
                  </button>
                )}
              </p>
              {!shown.length && <p>{w.none}</p>}
              <ul className="bk-grid">
                {shown.map((x) => (
                  <Card
                    key={x.id}
                    x={x}
                    book={book}
                    day={filter.day}
                    todo={!!filter.todo}
                    onOpen={() => put({ id: x.id })}
                  />
                ))}
              </ul>
            </>
          )}
          {elsewhere.length > 0 && (
            <section className="bk-also">
              <h2 className="h2">{w.also}</h2>
              <ul>
                {elsewhere.slice(0, 8).map((x) => {
                  const there = PAGES.find((p) => isOn(p, x))!;
                  return (
                    <li key={x.id}>
                      <Link to={`/book/${there}?id=${x.id}`}>
                        <Said>{x.name}</Said>
                      </Link>{" "}
                      <span className="mt">{w.pages[there]}</span>
                    </li>
                  );
                })}
              </ul>
            </section>
          )}
        </div>
      </main>
      {(adding || open) && (
        <BookWindow
          key={open?.id ?? "new"}
          book={book}
          start={adding ?? undefined}
          thing={adding ? undefined : open}
          onOpen={(id) => {
            setAdding(null);
            put({ id });
          }}
          onClose={() => {
            setAdding(null);
            put({ id: "" });
          }}
        />
      )}
    </>
  );
}

/** One card: the face or the room, what decides, and nothing else. */
function Card({
  x,
  book,
  day,
  todo,
  onOpen,
}: {
  x: BookThing;
  book: TheBook;
  day?: string;
  todo: boolean;
  onOpen: () => void;
}) {
  const { store } = useApp();
  const all = useWords();
  const w = all.cast;
  const lang = useLang();
  const taken = day ? takenOn(book, x, day) : null;
  const times = worked(book, x).length;
  const miss = missing(x);
  const about = [
    ...[kindOf(w, x), x.age && nameOf(w, "age", x.age), x.city, x.from],
    x.reach && w.reach(x.reach.toLocaleString(lang === "fr" ? "fr-FR" : "en-GB")),
  ];
  return (
    <li className={`bk-card${x.stand === "no" ? " off" : ""}`}>
      <button type="button" onClick={onOpen}>
        <Pic x={x} />
        <span>
          <b>
            <Said>{x.name}</Said>
          </b>
          <span className="mt">
            <Said>{about.filter(Boolean).join(", ")}</Said>
          </span>
          {taken && (
            <span className="bk-taken">
              {taken.why ? all.book.takenFor(taken.why) : all.book.taken}
            </span>
          )}
          {x.stand === "no" && <span className="mt">{w.stand.no}</span>}
          <span className="bk-line mt">
            {x.price !== undefined && (
              <span>{all.book.price(dinars(x.price, lang), x.per ? all.book.per[x.per] : "")}</span>
            )}
            {!!x.rating && <span>{all.studio.outOf5(x.rating)}</span>}
            {times > 0 && <span>{w.shoots(times)}</span>}
          </span>
          {todo && miss.length > 0 && (
            <span className="mt">
              {w.misses} {miss.map((m) => w.miss[m]).join(", ")}
            </span>
          )}
        </span>
      </button>
      {onScreen(x) && !x.gender && (
        <div className="seg" role="group" aria-label={`${w.facet.gender}, ${x.name}`}>
          {GENDER.map((g) => (
            <button
              key={g}
              type="button"
              aria-pressed={false}
              onClick={() =>
                putThing(
                  store,
                  { id: x.id, kind: x.kind, was: x, data: { gender: g } },
                  "saved",
                  x.name,
                )
              }
            >
              {w.gender[g]}
            </button>
          ))}
        </div>
      )}
      {x.phone && (
        <a
          className="btn"
          href={writeOn(x.phone)}
          target="_blank"
          rel="noreferrer"
          aria-label={all.book.call(x.name)}
        >
          WhatsApp
        </a>
      )}
    </li>
  );
}
/** Their small picture, the one that stands on another site, or a letter. */
function Pic({ x }: { x: BookThing }) {
  const [broke, setBroke] = useState(false);
  if (x.photo) return <img className="bk-pic" src={x.photo} alt="" />;
  if (x.pic && !broke)
    return (
      <img
        className="bk-pic"
        src={x.pic}
        alt=""
        loading="lazy"
        referrerPolicy="no-referrer"
        onError={() => setBroke(true)}
      />
    );
  return (
    <span className="bk-pic">
      <Face name={x.name} />
    </span>
  );
}
