import { useState, type FormEvent } from "react";
import { Link, Navigate, useNavigate } from "react-router-dom";
import type { Offer } from "../data/types";
import { useApp } from "../base/context";
import { Bad, Button, Choice, Icon, Said, Stateful, Window } from "../base/pieces";
import { OldCopy, Saved } from "../base/Trouble";
import { dinars } from "../offer/address";
import { monthName, nextMonths, useLang, useWords, when, type Lang, type Words } from "../words";
import { ASKED, answered } from "../offer/questions";
import { Answers } from "./Answers";
import { NewOffer } from "./NewOffer";
import { SendOffer } from "./SendOffer";
import { mayRun } from "./Team";
import { useTitle } from "./title";

/** Where a proposal stands, in one sentence. */
const stands = (o: Offer, w: Words, lang: Lang): string => {
  if (o.paid_at) return w.offer.isClient;
  if (o.yes_at) return w.offer.saidYes(o.contact?.name ?? "", when(o.yes_at, lang));
  if (o.closed) return w.offer.closed;
  if (o.seen) return w.offer.opened(o.seen, when(o.seen_at!, lang));
  return w.offer.unopened;
};
/** What moves today comes first: a yes that waits for its deposit, then the ones being read. */
const weight = (o: Offer) =>
  o.yes_at && !o.paid_at ? 0 : o.closed || o.paid_at ? 3 : o.seen ? 1 : 2;

export function Sell() {
  const { store, state } = useApp();
  const w = useWords();
  const lang = useLang();
  const [win, setWin] = useState<
    | { what: "new"; still: boolean; file?: File }
    | { what: "send" | "paid" | "form"; offer: Offer }
    | null
  >(null);
  const home = store.home()!;
  useTitle(w.offer.sell);
  if (!mayRun(home.me)) return <Navigate to="/" replace />;
  const offers = [...(home.offers ?? [])].sort((a, b) => weight(a) - weight(b));
  const add = (look: "main" | "plain") => (
    <Button look={look} onClick={(e) => setWin({ what: "new", still: e.detail === 0 })}>
      <Icon name="plus" />
      {w.offer.new}
    </Button>
  );
  const close = () => setWin(null);
  return (
    <div className="mid">
      <header className="top">
        <span className="crumb">
          <b>{w.offer.sell}</b>
        </span>
        <Saved />
        <span className="sp" />
      </header>
      <main
        className="page"
        onDragOver={(e) => e.preventDefault()}
        onDrop={(e) => {
          e.preventDefault();
          const file = e.dataTransfer.files[0];
          if (file && !win) setWin({ what: "new", still: false, file });
        }}
      >
        <div className="page-in">
          <OldCopy copy={state.home} />
          {!offers.length ? (
            <Stateful title={w.offer.emptyTitle} act={add("main")}>
              {w.offer.empty}
            </Stateful>
          ) : (
            <>
              <div className="head">
                <h1 className="h1">{w.offer.sell}</h1>
                {add("plain")}
              </div>
              <ul className="list">
                {offers.map((o) => (
                  <li key={o.id} className={`of${weight(o) === 0 ? " now" : ""}`} data-offer={o.id}>
                    <div>
                      <b>
                        <Said>{o.name}</Said>
                      </b>
                      <span className="mt">
                        <Said>{o.title}</Said>
                        {o.price > 0 && `, ${dinars(o.price, lang)}`}
                      </span>
                      <span className="say">{stands(o, w, lang)}</span>
                      {o.yes_at && answered(o.form ?? {}) > 0 && (
                        <span className="mt">
                          {w.form.so(answered(o.form ?? {}), ASKED.length)}
                          {", "}
                          {(o.form_done
                            ? w.form.came(when(o.form_done, lang))
                            : w.form.still
                          ).toLowerCase()}
                        </span>
                      )}
                      {o.contact && !o.paid_at && (
                        <span className="mt">
                          <a
                            href={`https://wa.me/${o.contact.phone.replace(/\D/g, "").replace(/^(\d{8})$/, "216$1")}`}
                            target="_blank"
                            rel="noreferrer"
                          >
                            <bdi>{o.contact.phone}</bdi>
                          </a>
                          {o.contact.email && (
                            <>
                              {", "}
                              <a href={`mailto:${o.contact.email}`}>{o.contact.email}</a>
                            </>
                          )}
                        </span>
                      )}
                    </div>
                    <span className="w-row">
                      {o.yes_at && (
                        <Button look="quiet" onClick={() => setWin({ what: "form", offer: o })}>
                          {w.form.read}
                        </Button>
                      )}
                      {o.month && o.paid_at ? (
                        <Link className="btn" to={`/months/${o.month}`}>
                          {w.offer.toMonth}
                        </Link>
                      ) : o.yes_at ? (
                        <Button look="main" onClick={() => setWin({ what: "paid", offer: o })}>
                          {o.deposit ? w.offer.arrived : w.offer.openMonth}
                        </Button>
                      ) : (
                        <>
                          <Button
                            look="quiet"
                            onClick={() =>
                              store.press(o.closed ? "offer_open" : "offer_shut", o.id)
                            }
                          >
                            {o.closed ? w.offer.reopen : w.offer.shut}
                          </Button>
                          {!o.closed && (
                            <Button onClick={() => setWin({ what: "send", offer: o })}>
                              {w.offer.send}
                            </Button>
                          )}
                        </>
                      )}
                    </span>
                  </li>
                ))}
              </ul>
            </>
          )}
        </div>
      </main>
      {win?.what === "new" && <NewOffer still={win.still} dropped={win.file} onClose={close} />}
      {win?.what === "send" && <SendOffer offer={win.offer} onClose={close} />}
      {win?.what === "form" && (
        <Answers offer={offers.find((o) => o.id === win.offer.id) ?? win.offer} onClose={close} />
      )}
      {win?.what === "paid" && <Paid offer={win.offer} onClose={close} />}
    </div>
  );
}

/** The deposit is here. One press makes the month, with its price and its payments, and opens it to whoever said yes. */
function Paid({ offer, onClose }: { offer: Offer; onClose: () => void }) {
  const { store } = useApp();
  const w = useWords();
  const lang = useLang();
  const go = useNavigate();
  const home = store.home()!;
  const taken = (m: string) => home.months.some((x) => x.brand === offer.brand && x.name === m);
  const months = nextMonths(6);
  const start = new Date().getDate() > 14 ? 1 : 0;
  const [month, setMonth] = useState(
    () => months.slice(start).find((m) => !taken(m)) ?? months[start]!,
  );
  const [bad, setBad] = useState("");
  const open = (e: FormEvent) => {
    e.preventDefault();
    if (taken(month)) return setBad(w.newMonth.exists(offer.name, monthName(month, lang, true)));
    const id = crypto.randomUUID();
    const { id: press } = store.press("offer_paid", offer.id, {
      month: id,
      name: month,
      invite: crypto.randomUUID(),
    });
    onClose();
    void go(`/months/${id}`);
    store.say("month", `${offer.name}, ${monthName(month, lang, true)}`, () => {
      store.press("undo", press, { month: id, unpaid: offer.id });
      void go("/sell", { replace: true });
      store.say("undone");
    });
  };
  return (
    <Window title={w.offer.paidTitle(offer.name)} onClose={onClose}>
      <form className="win-in" style={{ padding: 0 }} onSubmit={open}>
        <p className="lead">
          {offer.deposit ? w.offer.paidLead(dinars(offer.deposit, lang)) : w.offer.freeLead}
        </p>
        <Choice
          label={w.newMonth.month}
          value={month}
          onPick={(m) => (setMonth(m), setBad(""))}
          options={months.map((m) => ({ value: m, label: monthName(m, lang) }))}
        />
        {bad && <Bad>{bad}</Bad>}
        <div className="win-end">
          <Button type="submit" look="main">
            {w.offer.openMonth}
          </Button>
        </div>
      </form>
    </Window>
  );
}
