import { useEffect, useState } from "react";
import { Link, Navigate, useParams } from "react-router-dom";
import type { FullReel, Month, Shoot } from "../data/types";
import { Face } from "../base/Face";
import { useApp } from "../base/context";
import { useOpen } from "../base/open";
import { Button, Icon, Languages, Logo, Menu, Said, Window, isArabic } from "../base/pieces";
import { writeTo } from "../base/studio";
import { STAGES, roomOf, type Stage } from "../day/rooms";
import { NoCopy, OldCopy } from "../base/Trouble";
import { calendarDay, dayName, monthName, useLang, useWords, type Words } from "../words";
import { HelpCard } from "./Help";
import { MoneyPart, PaperRead } from "./MoneyPart";
import { ClientReel } from "./ClientReel";
import { AskCards } from "../studio/Asks";
import { GeckoRefs } from "./Refs";
import { ClientNav, ClientPart, partsOf } from "./ClientParts";
import { TellCard, TellUs } from "./TellUs";
import { useTitle } from "./title";

/** A client's month: what needs their yes first, then the month as a list, in plain words. */
export function ClientMonth() {
  const { id, part } = useParams();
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
  // An address of a page this month doesn't have yet opens the month.
  const shown = month && partsOf(month).find((p) => p === part);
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
          <>
            <ClientNav month={month} part={shown} />
            {home?.host && !shown && (
              <p className="host">
                <Face name={home.host.name} photo={home.host.photo} />
                <Said>{w.face.host(home.host.name)}</Said>
              </p>
            )}
            {shown ? (
              <ClientPart key={shown} month={month} part={shown} />
            ) : (
              <Inside month={month} name={me.name} />
            )}
          </>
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
  const { store } = useApp();
  const w = useWords();
  const lang = useLang();
  const title = monthName(month.name, lang);
  const [reading, go] = useOpen("reel");
  const [telling, tell] = useOpen("form");
  const [paper, show] = useOpen("paper");
  const asks = month.may ? store.home()?.forms?.find((f) => f.month === month.id) : undefined;
  const ready = (r: FullReel) =>
    r.turn === "client" &&
    r.stand === "sent" &&
    (r.step === "idea" || r.step === "script" || (r.step === "edit" && !!r.cut));
  const readable = (r: FullReel) => ready(r) || !!r.cut || !!r.agreed;
  const waiting = month.reels.filter((r) => r.turn === "client").length;
  const reel = month.reels.find((r) => r.id === reading && readable(r));
  if (reel) {
    const next = month.reels.find((r) => r.id !== reel.id && ready(r));
    return (
      <ClientReel
        // A newer version starts a new reading.
        key={`${reel.id} ${reel.table} ${reel.cut?.v}`}
        month={month}
        reel={reel}
        next={!!next}
        onBack={() => go(null)}
        onNext={() => go(next?.id ?? null, true)}
      />
    );
  }
  if (telling && asks) return <TellUs month={month} kind={asks.kind} onBack={() => tell(null)} />;
  if (paper && month.docs?.some((d) => d.id === paper))
    return <PaperRead month={month} id={paper} onBack={() => show(null)} />;
  const card = asks && (
    <TellCard asks={asks} brand={month.brand.name} onOpen={() => tell(month.id)} />
  );
  // Who and where: with the rest when it was answered, before it while it waits.
  const asking = month.asks?.some((a) => !a.state);
  const around = (
    <>
      {!asking && <AskCards month={month} />}
      <GeckoRefs month={month} reel={null} />
      {month.shoot && <TheShoot shoot={month.shoot} />}
      {month.money?.some((p) => !p.paid_on) && <MoneyPart month={month} onRead={show} />}
      <p className="cl-wa">
        <a
          className="btn"
          href={writeTo(w.client.writeText(month.brand.name, title))}
          target="_blank"
          rel="noreferrer"
        >
          {w.client.write}
        </a>
      </p>
    </>
  );
  if (!month.reels.length)
    return (
      <>
        <h1 className="h1 big">{w.client.emptyTitle(title)}</h1>
        <p className="lead">{w.client.empty}</p>
        {asking && <AskCards month={month} />}
        {card}
        <HelpCard month={month} />
        {around}
      </>
    );
  return (
    <>
      <h1 className="h1 big">
        {waiting
          ? w.client.waitingTitle(waiting)
          : asking
            ? w.book.clientTitle
            : w.client.nothingTitle}
      </h1>
      <p className="lead">
        <Said>{w.client.hello(name, month.brand.name)}</Said>
      </p>
      {!asks?.form_done && card}
      {month.reels.some(ready) && (
        <Button
          look={asks && !asks.form_done ? "plain" : "main"}
          tall
          className="cl-go"
          onClick={() => go(month.reels.find(ready)!.id)}
        >
          {w.read.open}
        </Button>
      )}
      {asking && <AskCards month={month} />}
      <HelpCard month={month} />
      <TheRoad month={month} />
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
                {r.agreed && r.agreed_at && (
                  <span className="mt">{w.client.yesOn(dayName(r.agreed_at, lang))}</span>
                )}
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
      {around}
    </>
  );
}

/** Where the whole project is, room by room. */
function TheRoad({ month }: { month: Month }) {
  const w = useWords().client;
  const n = (k: Stage) =>
    month.reels.filter((r) => roomOf(r) === k).length + (k === "creative" ? month.more : 0);
  return (
    <section>
      <h2 className="h2">{w.road}</h2>
      <ul className="sp-steps">
        {STAGES.map((k) => (
          <li key={k} className={n(k) ? "" : "none"}>
            <p>
              <b>{n(k)}</b> <span>{w.stage[k]}</span>
            </p>
          </li>
        ))}
      </ul>
    </section>
  );
}

/** The next date, and what to prepare. Once the day has passed, there is nothing left to prepare. */
function TheShoot({ shoot }: { shoot: Shoot }) {
  const w = useWords();
  const lang = useLang();
  const now = new Date();
  const today = [now.getFullYear(), now.getMonth() + 1, now.getDate()]
    .map((n) => String(n).padStart(2, "0"))
    .join("-");
  if (shoot.day < today) return null;
  return (
    <section className="cl-shoot">
      <h2 className="h2">{w.shoot.title}</h2>
      <p className="day">{w.shoot.when(calendarDay(shoot.day, lang), shoot.at ?? "")}</p>
      {shoot.place && <Said>{shoot.place}</Said>}
      {shoot.ready.length > 0 && (
        <>
          <h3 className="mt">{w.shoot.forYou}</h3>
          <ul>
            {shoot.ready.map((x, i) => (
              <li key={i}>
                <Said>{x}</Said>
              </li>
            ))}
          </ul>
        </>
      )}
    </section>
  );
}

const clientWord = (r: FullReel, w: Words): string => {
  if (r.step === "live") return w.client.live;
  if (r.stand === "change") return w.client.answered;
  if (r.turn === "client") {
    if (r.step === "edit") return r.kind === "reel" ? w.client.toWatch : w.review.toSee;
    return r.step === "ready" ? w.client.toTake : w.client.toRead;
  }
  if (r.step === "idea" || r.step === "script") return w.client.written;
  // Filmed before its words were agreed: nobody said yes to anything yet.
  return r.step === "edit" && !r.agreed ? w.review.editing : w.client.yes;
};
