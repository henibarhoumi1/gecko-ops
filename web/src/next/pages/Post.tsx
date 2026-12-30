import { useEffect, useState } from "react";
import { useSearchParams } from "react-router-dom";
import { useApp } from "../base/context";
import { Face } from "../base/Face";
import { clock } from "../base/film";
import { Button, Icon, Said, Stateful, Waiting } from "../base/pieces";
import { Saved } from "../base/Trouble";
import { COLS, colOf, type Board, type Card } from "../day/board";
import { useAsked } from "../leads/leads";
import { dayName, useLang, useWords } from "../words";
import { CutWindow } from "./CutWindow";
import { NewVideo } from "./NewVideo";
import { mayRun } from "./Team";
import { SpaceLeft } from "./SpaceLeft";
import { useTitle } from "./title";

/** Every video from the shoot to online, in the column of what happened to it last. */
export function Post() {
  const { store } = useApp();
  const w = useWords();
  const p = w.post;
  const lang = useLang();
  const { value, trouble, again } = useAsked<Board>("next_board");
  const [brand, setBrand] = useState("");
  const [who, setWho] = useState("");
  const [adding, setAdding] = useState(false);
  const [params, setParams] = useSearchParams();
  useTitle(p.title);
  const home = store.home();
  const all = value?.reels ?? [];
  const brands = home?.brands.filter((b) => all.some((r) => r.brand === b.id)) ?? [];
  const shown = all.filter(
    (r) => (!brand || r.brand === brand) && (!who || (r.editor ?? "none") === who),
  );
  const open = all.find((r) => r.id === params.get("v"));
  const card = (r: Card) => {
    const editor = value!.people.find((x) => x.id === r.editor);
    const col = colOf(r);
    const working = col !== "client" && col !== "ready" && col !== "done";
    const late = working && !!r.due && r.due < value!.today;
    return (
      <li key={r.id}>
        <button type="button" className="po" onClick={() => setParams({ v: r.id })}>
          <b>
            <Said>{r.title.trim() || w.month.untitled}</Said>
          </b>
          <span className="mt">
            <bdi>{home?.brands.find((b) => b.id === r.brand)?.name}</bdi>
            {r.kind !== "reel" && `, ${w.reel.kind[r.kind].toLowerCase()}`}
          </span>
          {working && r.due && (
            <span className={late ? "late" : "mt"}>
              {(late ? p.late : p.dueOn)(dayName(r.due, lang))}
            </span>
          )}
          <span className="po-end mt">
            {editor && (
              <>
                <Face name={editor.name} photo={editor.photo} />
                <bdi>{editor.name}</bdi>
              </>
            )}
            <span className="sp" />
            {r.notes > 0 && <span>{p.notes(r.notes)}</span>}
            {r.seconds != null && <span>{clock(r.seconds)}</span>}
          </span>
        </button>
      </li>
    );
  };
  return (
    <div className="mid">
      <header className="top">
        <span className="crumb">
          <b>{p.title}</b>
        </span>
        <Saved />
        <span className="sp" />
        {mayRun(home?.me) && <SpaceLeft />}
        {all.length > 0 && (
          <>
            {brands.length > 1 && (
              <select
                className="input slim"
                aria-label={p.brand}
                value={brand}
                onChange={(e) => setBrand(e.target.value)}
              >
                <option value="">{p.everyBrand}</option>
                {brands.map((b) => (
                  <option key={b.id} value={b.id}>
                    {b.name}
                  </option>
                ))}
              </select>
            )}
            <select
              className="input slim"
              aria-label={p.who}
              value={who}
              onChange={(e) => setWho(e.target.value)}
            >
              <option value="">{p.everyone}</option>
              <option value="none">{p.nobody}</option>
              {value!.people.map((x) => (
                <option key={x.id} value={x.id}>
                  {x.name}
                </option>
              ))}
            </select>
          </>
        )}
        {mayRun(home?.me) && (
          <Button onClick={() => setAdding(true)}>
            <Icon name="plus" />
            {w.review.fresh}
          </Button>
        )}
      </header>
      <main className={`page${shown.length ? " flat" : ""}`}>
        {!value ? (
          <div className="page-in">
            {trouble ? (
              <Stateful
                title={trouble === "offline" ? w.states.offlineTitle : w.states.brokeTitle}
                act={<Button onClick={() => void again()}>{w.states.again}</Button>}
              >
                {w.no[trouble as "offline"] ?? w.no.broken}
              </Stateful>
            ) : (
              <Waiting />
            )}
          </div>
        ) : !all.length ? (
          <div className="page-in">
            <Stateful title={p.noneTitle}>{p.none}</Stateful>
          </div>
        ) : !shown.length ? (
          <div className="page-in">
            <p className="mt">{p.noneHere}</p>
          </div>
        ) : (
          <div className="board">
            {COLS.map((c) => {
              const here = shown.filter((r) => colOf(r) === c);
              return (
                <section key={c} aria-label={p.cols[c]} className={here.length ? "" : "none"}>
                  <h2>
                    {p.cols[c]} <span className="mt">{here.length}</span>
                  </h2>
                  <ul>{here.map(card)}</ul>
                </section>
              );
            })}
          </div>
        )}
      </main>
      {adding && (
        <NewVideo
          onClose={() => setAdding(false)}
          onMade={(id) => {
            setAdding(false);
            void again();
            setParams({ v: id });
          }}
        />
      )}
      {open && <Opened key={open.id} card={open} onClose={() => (setParams({}), void again())} />}
    </div>
  );
}

/** The window of a video needs its reel, and that comes with its month. */
export function Opened({ card, onClose }: { card: Card; onClose: () => void }) {
  const { store } = useApp();
  useEffect(() => store.look(card.month), [store, card.month]);
  const reels = store.month(card.month)?.reels;
  const reel = reels?.find((r) => r.id === card.id);
  if (!reels || !reel) return null;
  return (
    <CutWindow reel={reel} all={reels} may={mayRun(store.home()?.me)} link onClose={onClose} />
  );
}
