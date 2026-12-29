import { useState } from "react";
import { Link, useNavigate } from "react-router-dom";
import type { Month } from "../data/types";
import { useApp } from "../base/context";
import { Button, Icon, Said } from "../base/pieces";
import { dinars } from "../offer/address";
import { PriceWindow } from "../studio/MoneyWindows";
import { invoiceFor } from "../studio/NewPaper";
import { PaperSheet, printPaper } from "../studio/PaperSheet";
import { leaves, papersOf, type Money } from "../studio/money";
import { useList } from "../studio/things";
import { calendarDay, useLang, useWords } from "../words";

function Payments({
  month,
  may,
  office,
}: {
  month: Month;
  may?: boolean;
  /** The studio's own list, once it is here: the invoices are in it. */
  office?: Money;
}) {
  const { store } = useApp();
  const all = useWords();
  const w = all.money;
  const lang = useLang();
  const go = useNavigate();
  const paper = (id: string) =>
    office && papersOf(office).find((p) => p.money === id && p.state !== "void");
  return (
    <ul className="list">
      {month.money?.map((p) => {
        const had = paper(p.id);
        return (
          <li key={p.id} className="pe">
            <b>
              {w.label[p.label as "deposit"] ?? p.label}, {dinars(p.amount, lang)}
            </b>
            <span className="mt">
              {p.paid_on
                ? w.paid(calendarDay(p.paid_on, lang, true))
                : p.opens
                  ? w.opens[p.opens]
                  : w.waits}
            </span>
            {may && (
              <span className="fi-acts">
                <Button
                  look={p.paid_on ? "quiet" : "plain"}
                  onClick={() => store.press(p.paid_on ? "unpaid" : "paid", p.id)}
                >
                  {p.paid_on ? w.notYet : w.arrived}
                </Button>
                {had ? (
                  <Link className="btn quiet" to={`/finance/${had.id}`}>
                    {had.number ?? all.finance.paper.invoice}
                  </Link>
                ) : office ? (
                  <Button
                    look="quiet"
                    onClick={() => {
                      const id = invoiceFor(store, office, { payment: p.id });
                      if (id) go(`/finance/${id}`);
                    }}
                  >
                    {all.finance.invoiceIt}
                  </Button>
                ) : null}
              </span>
            )}
          </li>
        );
      })}
    </ul>
  );
}

/** What was agreed to be paid, and what has arrived. Marking it is all it takes: the shoot or the files open by themselves. */
export function MoneyPart({
  month,
  onRead,
  titled,
}: {
  month: Month;
  onRead?: (id: string) => void;
  /** The page says it already. */
  titled?: boolean;
}) {
  const w = useWords();
  const lang = useLang();
  const docs = month.docs ?? [];
  if (!month.money?.length && !docs.length) return null;
  return (
    <section>
      {!titled && (
        <div className="side-h">
          <h2 className="h2">{w.money.title}</h2>
        </div>
      )}
      <Payments month={month} />
      {onRead && docs.length > 0 && (
        <ul className="to-list">
          {docs.map((d) => (
            <li key={d.id}>
              <button type="button" onClick={() => onRead(d.id)}>
                <span>
                  <b>
                    {w.finance.paper[d.type]} <bdi>{d.number}</bdi>
                  </b>
                  <span className="mt">
                    <Said>{d.title}</Said>
                  </span>
                </span>
                <b className="fi-n">{dinars(d.total, lang)}</b>
              </button>
            </li>
          ))}
        </ul>
      )}
    </section>
  );
}

/** The same for Gecko, with the price, the invoices, and what the month leaves. */
export function MoneyDesk({ month }: { month: Month }) {
  const all = useWords();
  const w = all.finance;
  const lang = useLang();
  const { list } = useList<Money>("money");
  const [pricing, setPricing] = useState(false);
  const x = list && leaves(list, month.id);
  const row = (name: string, n: number, always = false) =>
    (always || n !== 0) && (
      <div>
        <dt className="mt">{name}</dt>
        <dd>{dinars(n, lang)}</dd>
      </div>
    );
  return (
    <section>
      <div className="side-h">
        <h2 className="h2">{all.money.title}</h2>
        <Button onClick={() => setPricing(true)}>
          {month.money?.length ? w.setPrice : w.price}
        </Button>
      </div>
      {!!month.money?.length && <Payments month={month} may office={list} />}
      {x && x.price > 0 && (
        <dl className="fi-left">
          {row(w.price, x.price, true)}
          {row(w.extra, x.extra)}
          {row(w.shoots, -x.shoot)}
          {row(w.others, -x.costs)}
          {row(w.left, x.left, true)}
        </dl>
      )}
      {pricing && <PriceWindow month={month} money={list} onClose={() => setPricing(false)} />}
    </section>
  );
}

/** A quote or an invoice, as the client reads it. */
export function PaperRead({ month, id, onBack }: { month: Month; id: string; onBack: () => void }) {
  const w = useWords();
  const paper = month.docs?.find((d) => d.id === id);
  if (!paper) return null;
  return (
    <>
      <p className="fi-acts fi-back">
        <Button look="quiet" onClick={onBack}>
          <Icon name="left" />
          {w.finance.back}
        </Button>
        <Button look="main" onClick={() => printPaper(paper)}>
          {w.finance.print}
        </Button>
      </p>
      <PaperSheet paper={paper} />
    </>
  );
}
