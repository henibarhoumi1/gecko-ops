import { useEffect, useRef, useState, type ReactNode } from "react";
import { Link, Navigate, useNavigate, useParams } from "react-router-dom";
import { useApp } from "../base/context";
import { Bad, Button, IconButton, Icon, Said, Stateful, Window } from "../base/pieces";
import { NoCopy, Saved } from "../base/Trouble";
import { dinars } from "../offer/address";
import { Fields, amountOf, type F, type Values } from "../studio/Fields";
import { planName } from "../studio/MoneyWindows";
import { freshPaper, planLine } from "../studio/NewPaper";
import { PaperSheet, printPaper } from "../studio/PaperSheet";
import {
  papersOf,
  plansOf,
  ratesOf,
  sum,
  totalOf,
  type Cost,
  type Money,
  type Paper,
  type PaperLine,
} from "../studio/money";
import { dropThing, putThing, useList } from "../studio/things";
import { WORDS, monthName, useLang, useWords } from "../words";
import { paidOn, standing } from "./Finance";
import { useNo } from "./no";
import { mayRun } from "./Team";
import { useTitle } from "./title";

/** What somebody writes on a paper, besides its lines. */
const WRITTEN = [
  ...(["address", "contact", "intro", "day", "until", "less"] as const),
  ...(["inside", "outside", "terms", "seller"] as const),
];

/** One quote or invoice: written on one side, seen as it will be printed on the other. */
export function PaperDesk() {
  const { id = "" } = useParams();
  const w = useWords().finance;
  const { store, list, copy } = useList<Money>("money");
  const paper = list && papersOf(list).find((p) => p.id === id);
  useTitle(paper?.number ?? paper?.title ?? w.title);
  if (!mayRun(store.home()?.me)) return <Navigate to="/" replace />;
  return (
    <div className="mid">
      <header className="top">
        <span className="crumb">
          <Link to="/finance?see=papers">{w.tabs.papers}</Link>
          {paper && <b>{paper.number ?? w.paper[paper.type]}</b>}
        </span>
        <Saved />
        <span className="sp" />
        {paper && (
          <Button look={paper.number ? "main" : "plain"} onClick={() => printPaper(paper)}>
            {w.print}
          </Button>
        )}
      </header>
      <main className="page fi-page">
        {!list ? (
          <NoCopy copy={copy} />
        ) : paper ? (
          <Desk key={id} money={list} paper={paper} />
        ) : (
          <Stateful
            title={w.notFound}
            act={
              <Link className="btn" to="/finance?see=papers">
                {w.all}
              </Link>
            }
          >
            {w.notFoundLead}
          </Stateful>
        )}
      </main>
    </div>
  );
}

function Desk({ money, paper }: { money: Money; paper: Paper }) {
  const { store } = useApp();
  const w = useWords().finance;
  const [x, setX] = useState<Paper>(paper);
  const now = useRef(x);
  // What somebody else changed comes in, unless this hand is on it.
  const typing = useRef(false);
  const box = useRef<HTMLDivElement>(null);
  useEffect(() => {
    if (typing.current || box.current?.contains(document.activeElement)) return;
    setX((now.current = paper));
  }, [paper]);
  const saved = useRef(paper);
  useEffect(() => {
    saved.current = paper;
  });
  const set = (part: Partial<Paper>) => {
    typing.current = true;
    setX((now.current = { ...now.current, ...part }));
  };
  /** Says whether everything on the page is saved. */
  const save = (): boolean => {
    if (!typing.current) return true;
    typing.current = false;
    if (saved.current.number) {
      const costs = now.current.costs?.filter((l) => l.label.trim());
      putThing(store, {
        ...{ id: paper.id, kind: "doc", was: saved.current },
        data: { costs: costs?.length ? costs : null },
      });
      return true;
    }
    const p = now.current;
    const lines = p.lines?.filter((l) => l.label.trim() || l.unit);
    // A price nobody has named yet waits for its name.
    if (lines?.some((l) => !l.label.trim())) return !(typing.current = true);
    const named = (all?: Cost[]) => {
      const kept = all?.filter((l) => l.label.trim());
      return kept?.length ? kept : null;
    };
    putThing(store, {
      ...{ id: paper.id, kind: "doc", was: saved.current },
      data: {
        ...Object.fromEntries(WRITTEN.map((k) => [k, p[k]])),
        // A paper is always somebody's and always has a name: an empty box keeps the last one.
        ...{ to: p.to.trim() || saved.current.to, title: p.title.trim() || saved.current.title },
        ...{ lines, more: named(p.more), costs: named(p.costs) },
      },
    });
    return true;
  };
  const flush = useRef(save);
  useEffect(() => {
    flush.current = save;
  });
  useEffect(() => () => void flush.current(), []);
  // A press on a button leaves no box: it is saved a moment later.
  useEffect(() => {
    const t = setTimeout(() => flush.current(), 2500);
    return () => clearTimeout(t);
  }, [x]);
  const shown = paper.number ? paper : x;
  return (
    <div className="fi-desk">
      <div className="fi-form" ref={box} onBlur={save}>
        {paper.number ? (
          <Done money={money} paper={paper} />
        ) : (
          <Draft money={money} x={x} set={set} save={save} paper={paper} />
        )}
        <Costs money={money} x={paper.number ? { ...paper, costs: x.costs } : x} set={set} />
      </div>
      <section aria-label={w.paper[paper.type]}>
        <PaperSheet paper={shown} paid={paidOn(money, paper)} />
      </section>
    </div>
  );
}

function Draft({
  money,
  x,
  set,
  save,
  paper,
}: {
  money: Money;
  x: Paper;
  set: (part: Partial<Paper>) => void;
  save: () => boolean;
  paper: Paper;
}) {
  const { store } = useApp();
  const all = useWords();
  const w = all.finance;
  const ui = useLang();
  const no = useNo();
  const go = useNavigate();
  const [bad, setBad] = useState("");
  const [busy, setBusy] = useState(false);
  const top: F[] = [
    { k: "to", label: w.to, max: 200 },
    { k: "address", label: w.address, type: "area", rows: 2, max: 400 },
    { k: "contact", label: w.contact, max: 200 },
    { k: "title", label: w.paperTitle, max: 160 },
    { k: "intro", label: w.intro, type: "area", rows: 2, max: 1000 },
    { k: "day", label: w.day, type: "date", half: true },
    { k: "until", label: w.until[x.type], type: "date", half: true },
  ];
  const quote: F[] = [
    { k: "inside", label: w.inside, type: "area", rows: 2, max: 1000 },
    { k: "outside", label: w.outside, type: "area", rows: 2, max: 1000 },
  ];
  const end: F[] = [
    ...(x.type === "quote" ? quote : []),
    { k: "terms", label: w.terms[x.type], type: "area", max: 1000 },
    { k: "seller", label: w.seller, type: "area", rows: 2, max: 1000 },
  ];
  const lines = x.lines ?? [];
  const line = (i: number, part: Partial<PaperLine>) =>
    set({ lines: lines.map((l, k) => (k === i ? { ...l, ...part } : l)) });
  const number = async () => {
    if (!save()) return setBad(w.nameLines);
    setBad("");
    setBusy(true);
    const { id, answer } = store.press("doc_number", paper.id);
    try {
      const got = (await answer) as { number?: string } | undefined;
      store.say("studio.numbered", got?.number, () => void store.press("undo", id));
    } catch (e) {
      setBad(no(e));
    }
    setBusy(false);
  };
  return (
    <>
      <Fields fields={top} x={x as unknown as Values} set={(p) => set(p as Partial<Paper>)} />
      <fieldset className="bare">
        <legend className="h2">{w.lines}</legend>
        {lines.map((l, i) => (
          <div className="fi-line" key={i}>
            <input
              className="input"
              dir="auto"
              aria-label={w.lineName}
              placeholder={w.lineName}
              maxLength={200}
              value={l.label}
              onChange={(e) => line(i, { label: e.target.value })}
            />
            <IconButton
              icon="x"
              label={w.removeLine(i + 1)}
              onClick={() => set({ lines: lines.filter((_, k) => k !== i) })}
            />
            <input
              className="input"
              dir="auto"
              aria-label={w.lineDetail}
              placeholder={w.lineDetail}
              maxLength={600}
              value={l.detail ?? ""}
              onChange={(e) => line(i, { detail: e.target.value })}
            />
            <Num label={w.qty} value={l.qty} set={(qty) => line(i, { qty })} />
            <Num label={w.unit} value={l.unit} set={(unit) => line(i, { unit })} />
          </div>
        ))}
        <span className="fi-acts">
          <Button onClick={() => set({ lines: [...lines, { label: "", qty: 1, unit: 0 }] })}>
            <Icon name="plus" />
            {w.addLine}
          </Button>
          <select
            className="input slim"
            aria-label={w.addPlan}
            value=""
            onChange={(e) => {
              const p = plansOf(money).find((y) => y.id === e.target.value);
              if (p) set({ lines: [...lines, planLine(p, x.lang)] });
            }}
          >
            <option value="">{w.addPlan}</option>
            {plansOf(money).map((p) => (
              <option key={p.id} value={p.id}>
                {planName(p, ui)}, {dinars(p.price, ui)}
              </option>
            ))}
          </select>
        </span>
      </fieldset>
      <Num label={w.less} value={x.less ?? 0} set={(n) => set({ less: n || undefined })} shown />
      <Amounts
        title={w.more}
        lead={w.moreHint}
        add={w.addMore}
        all={x.more ?? []}
        set={(more) => set({ more })}
      />
      <Fields fields={end} x={x as unknown as Values} set={(p) => set(p as Partial<Paper>)} />
      <div className="fi-go">
        <p className="mt">{w.numberLead(money.next[x.type])}</p>
        <Button look="main" disabled={busy} onClick={() => void number()}>
          {w.number}
        </Button>
        <Button
          look="quiet"
          onClick={() => {
            dropThing(store, paper, paper.title);
            go("/finance?see=papers");
          }}
        >
          {all.studio.setAside}
        </Button>
        {bad && <Bad>{bad}</Bad>}
      </div>
    </>
  );
}

/** What can still happen to a paper that has its number. */
function Done({ money, paper: p }: { money: Money; paper: Paper }) {
  const { store } = useApp();
  const all = useWords();
  const w = all.finance;
  const lang = useLang();
  const go = useNavigate();
  const [asking, setAsking] = useState(false);
  const at = standing(money, p);
  const total = totalOf(p);
  const say = (data: Partial<Paper>) =>
    putThing(store, { id: p.id, kind: "doc", was: p, data }, "saved", p.number);
  const make = (data: Partial<Paper>) =>
    go(
      `/finance/${putThing(store, {
        kind: "doc",
        data: {
          ...{ to: p.to, address: p.address, contact: p.contact, brand: p.brand, month: p.month },
          ...{ title: p.title, lines: p.lines, less: p.less, more: p.more, costs: p.costs },
          ...{ intro: p.intro, inside: p.inside, outside: p.outside },
          ...freshPaper(money, { type: p.type, lang: p.lang }),
          ...data,
        },
      })}`,
    );
  // The payments it can stand for: its brand's, without another invoice.
  const pays = money.payments.filter(
    (x) =>
      (!p.brand || x.brand === p.brand) &&
      !papersOf(money).some((d) => d.id !== p.id && d.money === x.id && d.state !== "void"),
  );
  const brands = store.home()?.brands;
  const payName = (x: Money["payments"][number]) =>
    [
      brands?.find((b) => b.id === x.brand)?.name,
      monthName(x.name, lang, true),
      `${all.money.label[x.label as "deposit"] ?? x.label} ${dinars(x.amount, lang)}`,
    ]
      .filter(Boolean)
      .join(", ");
  const invoice = (half: boolean) => {
    const first = WORDS[p.lang].paper.deposit;
    make({
      ...{ intro: undefined, inside: undefined, outside: undefined, costs: undefined },
      ...freshPaper(money, { type: "invoice", lang: p.lang }),
      ...(half && {
        ...{ title: `${first}, ${p.title}`, less: undefined, more: undefined },
        lines: [{ label: `${first}, ${p.title}`, qty: 1, unit: sum([total / 2]) }],
      }),
    });
  };
  return (
    <>
      <div>
        <h1 className="h1">
          <Said>{p.title}</Said>
        </h1>
        <p className={at === "late" ? "fi-late" : "mt"}>{w.state[at]}</p>
      </div>
      <p>{w.numbered(p.number!)}</p>
      <span className="fi-acts">
        {p.type === "quote" && p.state === "sent" && (
          <>
            <Button look="main" onClick={() => say({ state: "yes" })}>
              {w.saidYes}
            </Button>
            <Button onClick={() => say({ state: "no" })}>{w.saidNo}</Button>
          </>
        )}
        {p.type === "quote" && p.state !== "sent" && (
          <Button onClick={() => say({ state: "sent" })}>{w.again}</Button>
        )}
        {p.type === "invoice" && p.state !== "void" && !p.money && (
          <Button
            look={p.paid ? "quiet" : "main"}
            onClick={() => say({ paid: p.paid ? undefined : money.today })}
          >
            {p.paid ? w.notYet : w.arrived}
          </Button>
        )}
        {/* The one that takes the place of a cancelled one is for the same payment. */}
        <Button onClick={() => make(p.state === "void" ? { money: p.money } : {})}>{w.copy}</Button>
        {p.type === "invoice" && p.state !== "void" && !paidOn(money, p) && (
          <Button look="quiet" onClick={() => setAsking(true)}>
            {w.cancel}
          </Button>
        )}
      </span>
      {p.type === "quote" && p.state === "yes" && (
        <section>
          <h2 className="h2">{w.toInvoice}</h2>
          <span className="fi-acts">
            <Button onClick={() => invoice(true)}>{w.half(dinars(sum([total / 2]), lang))}</Button>
            <Button onClick={() => invoice(false)}>{w.whole(dinars(total, lang))}</Button>
          </span>
        </section>
      )}
      {p.type === "invoice" && p.state !== "void" && pays.length > 0 && (
        <label className="field">
          <span>{w.payFor}</span>
          <select
            className="input"
            value={p.money ?? ""}
            onChange={(e) => {
              const x = pays.find((y) => y.id === e.target.value);
              say(x ? { money: x.id, month: x.month, brand: x.brand } : { money: undefined });
              // It came in already, so the payment did.
              if (x && p.paid && !x.paid) store.press("paid", x.id);
            }}
          >
            <option value="">{w.payAlone}</option>
            {pays.map((x) => (
              <option key={x.id} value={x.id}>
                {payName(x)}
              </option>
            ))}
          </select>
          <span className="mt">{w.payForHint}</span>
        </label>
      )}
      {asking && (
        <Window title={w.cancelTitle(p.number!)} onClose={() => setAsking(false)}>
          <p className="lead">{w.cancelLead}</p>
          <div className="win-end">
            <Button
              look="main"
              onClick={() => {
                say({ state: "void" });
                setAsking(false);
              }}
            >
              {w.cancelGo}
            </Button>
          </div>
        </Window>
      )}
    </>
  );
}

/** What the job costs the studio, and what that leaves, while the price is still being written. */
function Costs({ money, x, set }: { money: Money; x: Paper; set: (part: Partial<Paper>) => void }) {
  const w = useWords().finance;
  const lang = useLang();
  const costs = x.costs ?? [];
  const left = sum([totalOf(x), -sum(costs.map((c) => c.amount))]);
  return (
    <Amounts
      title={w.costs}
      lead={w.costsLead}
      add={w.addCost}
      all={costs}
      set={(all) => set({ costs: all })}
      start={
        <select
          className="input slim"
          aria-label={w.rates}
          value=""
          onChange={(e) => {
            const r = ratesOf(money).find((y) => y.id === e.target.value);
            if (r) set({ costs: [...costs, { label: r.label, amount: r.amount }] });
          }}
        >
          <option value="">{w.rates}</option>
          {ratesOf(money).map((r) => (
            <option key={r.id} value={r.id}>
              {r.label}, {dinars(r.amount, lang)} {r.per && w.per[r.per]}
            </option>
          ))}
        </select>
      }
    >
      <p className="fi-all" role="status">
        {w.leaves(dinars(left, lang))}
      </p>
    </Amounts>
  );
}

/** A short list of names and amounts. */
function Amounts({
  title,
  lead,
  add,
  all,
  set,
  start,
  children,
}: {
  title: string;
  lead: string;
  add: string;
  all: Cost[];
  set: (all: Cost[]) => void;
  start?: ReactNode;
  children?: ReactNode;
}) {
  const s = useWords().studio;
  const w = useWords().finance;
  const change = (i: number, part: Partial<Cost>) =>
    set(all.map((c, k) => (k === i ? { ...c, ...part } : c)));
  return (
    <fieldset className="bare">
      <legend className="h2">{title}</legend>
      <p className="mt">{lead}</p>
      {all.map((c, i) => (
        <div className="fi-cost" key={i}>
          <input
            className="input"
            dir="auto"
            aria-label={`${title}, ${w.lineName}`}
            placeholder={w.lineName}
            maxLength={200}
            value={c.label}
            onChange={(e) => change(i, { label: e.target.value })}
          />
          <Num
            label={`${title}, ${w.rateField.amount}`}
            value={c.amount}
            set={(amount) => change(i, { amount })}
          />
          <IconButton
            icon="x"
            label={s.removeIt(c.label || String(i + 1))}
            onClick={() => set(all.filter((_, k) => k !== i))}
          />
        </div>
      ))}
      <span className="fi-acts">
        {start}
        <Button onClick={() => set([...all, { label: "", amount: 0 }])}>{add}</Button>
      </span>
      {children}
    </fieldset>
  );
}

/** A number as somebody types it: "1 290,5" stays as it was written, and counts. */
function Num({
  label,
  value,
  set,
  shown,
}: {
  label: string;
  value: number;
  set: (n: number) => void;
  /** With its name above it. */
  shown?: boolean;
}) {
  const [text, setText] = useState(value ? String(value) : "");
  const mine = amountOf(text) ?? 0;
  useEffect(() => {
    if (mine !== value) setText(value ? String(value) : "");
  }, [value]); // eslint-disable-line react-hooks/exhaustive-deps -- only when it changes from outside
  const input = (
    <input
      className="input"
      inputMode="decimal"
      aria-label={shown ? undefined : label}
      placeholder={shown ? undefined : label}
      aria-invalid={(!!text.trim() && amountOf(text) === null) || undefined}
      value={text}
      onChange={(e) => {
        setText(e.target.value);
        set(amountOf(e.target.value) ?? 0);
      }}
    />
  );
  return shown ? (
    <label className="field">
      <span>{label}</span>
      {input}
    </label>
  ) : (
    input
  );
}
