import { useEffect, useState } from "react";
import { Link, Navigate, useParams } from "react-router-dom";
import type { FullReel, Month, Reel } from "../data/types";
import { useApp } from "../base/context";
import { Button, Icon, Languages, Logo, Menu, Said, Window, isArabic } from "../base/pieces";
import { NoCopy, OldCopy } from "../base/Trouble";
import { monthName, useLang, useWords, type Words } from "../words";
import { ClientReel } from "./ClientReel";
import { useTitle } from "./title";

/** A client's month: what needs their yes first, then the month as a list, in plain words. */
export function ClientMonth() {
  const { id } = useParams();
  const { store, state } = useApp();
  const w = useWords();
  const lang = useLang();
  const [leaving, setLeaving] = useState(false);
  const home = store.home()!;
  const me = home.me!;
  const at = id ?? home.months[0]?.id;
  useEffect(() => (at ? store.look(at) : undefined), [store, at]);
  const month = at ? store.month(at) : undefined;
  const brand = (b: string) => home.brands.find((x) => x.id === b)?.name ?? "";
  useTitle(month && monthName(month.name, lang), month?.brand.name);

  // An old address, or a month that was taken back: the first one is where they belong.
  if (id && state.months[id]?.trouble === "not_found") return <Navigate to="/" replace />;

  return (
    <div className="cl">
      <header className="cl-top">
        <Logo />
        {home.months.length > 1 && (
          <nav aria-label={w.client.months}>
            {home.months.map((m) => (
              <Link
                key={m.id}
                to={`/months/${m.id}`}
                aria-current={m.id === at ? "page" : undefined}
              >
                {home.brands.length > 1 && <bdi>{brand(m.brand)}, </bdi>}
                {monthName(m.name, lang, home.brands.length > 1)}
              </Link>
            ))}
          </nav>
        )}
        <span className="sp" />
        <Menu
          side="down"
          label={w.nav.you}
          button={
            <>
              <span>
                <bdi>{me.name}</bdi>
              </span>
              <i aria-hidden="true">{[...me.name][0]?.toUpperCase()}</i>
            </>
          }
        >
          <div style={{ padding: "2px 2px 4px" }}>
            <Languages />
          </div>
          <hr />
          <button type="button" className="pick" data-close onClick={() => setLeaving(true)}>
            {w.me.out}
            <Icon name="out" />
          </button>
        </Menu>
      </header>
      <main className="cl-page">
        <OldCopy copy={(at && state.months[at]) || state.home} />
        {!at ? (
          <>
            <h1 className="h1 big">{w.client.noneTitle}</h1>
            <p className="lead">{w.client.none}</p>
          </>
        ) : month ? (
          <Inside month={month} name={me.name} />
        ) : (
          <NoCopy copy={state.months[at]} />
        )}
      </main>
      {leaving && (
        <Window title={w.me.outClientTitle} onClose={() => setLeaving(false)}>
          <p className="lead">{w.me.outClient}</p>
          <div className="win-end">
            <Button onClick={() => void store.leave()}>{w.me.out}</Button>
            <Button look="main" data-first onClick={() => setLeaving(false)}>
              {w.open.stay}
            </Button>
          </div>
        </Window>
      )}
    </div>
  );
}

function Inside({ month, name }: { month: Month; name: string }) {
  const w = useWords();
  const lang = useLang();
  const title = monthName(month.name, lang);
  const [reading, setReading] = useState<string | null>(null);
  const ready = (r: FullReel) =>
    r.turn === "client" && r.stand === "sent" && (r.step === "idea" || r.step === "script");
  const readable = (r: FullReel) => ready(r) || !!r.agreed;
  const go = (id: string | null) => {
    setReading(id);
    document.scrollingElement?.scrollTo?.(0, 0);
  };
  const waiting = month.reels.filter((r) => r.turn === "client").length;
  const reel = month.reels.find((r) => r.id === reading && readable(r));
  if (reel) {
    const next = month.reels.find((r) => r.id !== reel.id && ready(r));
    return (
      <ClientReel
        // A newer version starts a new reading.
        key={`${reel.id} ${reel.table}`}
        month={month}
        reel={reel}
        next={!!next}
        onBack={() => go(null)}
        onNext={() => go(next?.id ?? null)}
      />
    );
  }
  if (!month.reels.length)
    return (
      <>
        <h1 className="h1 big">{w.client.emptyTitle(title)}</h1>
        <p className="lead">{w.client.empty}</p>
      </>
    );
  return (
    <>
      <h1 className="h1 big">{waiting ? w.client.waitingTitle(waiting) : w.client.nothingTitle}</h1>
      <p className="lead">
        <Said>{w.client.hello(name, month.brand.name)}</Said>
      </p>
      {month.reels.some(ready) && (
        <Button look="main" tall className="cl-go" onClick={() => go(month.reels.find(ready)!.id)}>
          {w.read.open}
        </Button>
      )}
      <h2 className="h2">{w.client.list(title)}</h2>
      <ul className="list">
        {month.reels.map((r) => {
          const mine = r.turn === "client";
          return (
            <li className="re" key={r.id}>
              <span
                dir="auto"
                className={`name${r.title.trim() ? "" : " none"}${isArabic(r.title) ? " ar" : ""}`}
              >
                {r.title.trim() || w.month.untitled}
              </span>
              {readable(r) ? (
                <button
                  type="button"
                  className={`where${mine ? " now" : ""}`}
                  aria-label={`${clientWord(r, w)}, ${r.title}`}
                  onClick={() => go(r.id)}
                >
                  {clientWord(r, w)}
                </button>
              ) : (
                <span className={`where${mine ? " now" : ""}`}>{clientWord(r, w)}</span>
              )}
            </li>
          );
        })}
        {month.more > 0 && (
          <li className="re">
            <span className="name">{w.client.more(month.more)}</span>
            <span className="where">{w.client.written}</span>
          </li>
        )}
      </ul>
    </>
  );
}

const clientWord = (r: Reel, w: Words): string => {
  if (r.step === "live") return w.client.live;
  if (r.stand === "change") return w.client.answered;
  if (r.turn === "client") {
    if (r.step === "edit") return w.client.toWatch;
    return r.step === "ready" ? w.client.toTake : w.client.toRead;
  }
  return r.step === "idea" || r.step === "script" ? w.client.written : w.client.yes;
};
