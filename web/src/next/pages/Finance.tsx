import { useState } from "react";
import { Link, Navigate, useNavigate, useSearchParams } from "react-router-dom";
import { useApp } from "../base/context";
import { Button, Icon, Joined, Said, Stateful } from "../base/pieces";
import { NoCopy, OldCopy, Saved } from "../base/Trouble";
import { dinars } from "../offer/address";
import { LineWindow, PlanWindow, RateWindow, RulesWindow, planName } from "../studio/MoneyWindows";
import { NewPaper } from "../studio/NewPaper";
import {
  csv,
  isLate,
  leaves,
  linesOf,
  monthOf,
  laterOf,
  movesOf,
  papersOf,
  plansOf,
  ratesOf,
  rulesOf,
  saveFile,
  sum,
  totalOf,
  type Money,
  type Move,
  type Paper,
  type Plan,
  type Rate,
} from "../studio/money";
import { putThing, useList } from "../studio/things";
import { calendarDay, dayName, monthName, useLang, useWords } from "../words";
import { mayRun } from "./Team";
import { useTitle } from "./title";

const TABS = ["now", "moves", "papers", "prices"] as const;
type Tab = (typeof TABS)[number];

/** The studio's money: what is late, what moved, the papers, and the prices. */
export function Finance() {
  const w = useWords().finance;
  const { store, list, copy } = useList<Money>("money");
  const [at, setAt] = useSearchParams();
  const [adding, setAdding] = useState(false);
  useTitle(w.title);
  if (!mayRun(store.home()?.me)) return <Navigate to="/" replace />;
  const tab = TABS.find((t) => t === at.get("see")) ?? "now";
  const see = (t: Tab) => setAt(t === "now" ? {} : { see: t }, { replace: true });
  return (
    <div className="mid">
      <header className="top">
        <span className="crumb">
          <b>{w.title}</b>
        </span>
        <Saved />
        <span className="sp" />
        {list && (tab === "now" || tab === "moves") && (
          <Button onClick={() => setAdding(true)}>
            <Icon name="plus" />
            {w.add}
          </Button>
        )}
      </header>
      <main className="page">
        {!list ? (
          <NoCopy copy={copy} />
        ) : (
          <div className="page-in">
            <OldCopy copy={copy} />
            <div className="bk-top">
              <div className="seg" role="group" aria-label={w.what}>
                {TABS.map((t) => (
                  <button key={t} type="button" aria-pressed={t === tab} onClick={() => see(t)}>
                    {w.tabs[t]}
                  </button>
                ))}
              </div>
            </div>
            {tab === "now" && <Now money={list} />}
            {tab === "moves" && <Moves money={list} />}
            {tab === "papers" && <Papers money={list} />}
            {tab === "prices" && <Prices money={list} />}
          </div>
        )}
      </main>
      {list && adding && <LineWindow money={list} onClose={() => setAdding(false)} />}
    </div>
  );
}

/** What an amount is for, in words, whoever wrote it down. */
export function useMoveWords() {
  const { store } = useApp();
  const all = useWords();
  const w = all.finance;
  const lang = useLang();
  const home = store.home()!;
  const brand = (id: string | null) => home.brands.find((b) => b.id === id)?.name ?? "";
  const month = (id: string | null) => {
    const m = home.months.find((x) => x.id === id);
    return m ? monthName(m.name, lang, true) : "";
  };
  return {
    brand,
    title: (x: Move) =>
      x.from === "payment" ? (all.money.label[x.label as "deposit"] ?? x.label) : x.label,
    about: (x: Move) =>
      [
        ...[x.number, x.who, brand(x.brand)],
        x.from === "cost" ? w.forShoot(x.name ?? "") : month(x.month),
        x.cat && x.from === "line" && w.cat[x.cat],
      ].filter(Boolean),
  };
}

/** The press that says an amount moved, or didn't after all. */
function usePay(money: Money) {
  const { store } = useApp();
  const words = useMoveWords();
  return (x: Move) => {
    const paid = x.paid ? null : money.today;
    const name = words.title(x);
    if (x.from === "payment") {
      const { id } = store.press(x.paid ? "unpaid" : "paid", x.id);
      store.say("studio.saved", name, () => {
        store.press(x.paid ? "paid" : "unpaid", x.id, { of: id });
      });
    } else if (x.from === "cost")
      putThing(
        store,
        {
          kind: "line",
          data: {
            ...{ dir: "out", label: x.label, amount: x.amount, cost: x.id, cat: "shoot" },
            ...{ day: x.day, paid, brand: x.brand },
          },
        },
        "saved",
        name,
      );
    else {
      const was = money.items.find((i) => i.id === x.id)!;
      putThing(store, { id: x.id, kind: was.kind, was, data: { paid } }, "saved", name);
    }
  };
}

function Now({ money }: { money: Money }) {
  const { store } = useApp();
  const w = useWords().finance;
  const lang = useLang();
  const words = useMoveWords();
  const pay = usePay(money);
  const moves = movesOf(money);
  const now = monthOf(moves, money.today.slice(0, 7));
  const goal = rulesOf(money)?.goal;
  const months = store.home()!.months.filter((m) => leaves(money, m.id).price > 0);
  if (!moves.length) return <Stateful title={w.empty}>{w.emptyLead}</Stateful>;
  const list = (dir: Move["dir"]) => {
    const all = moves.filter((x) => x.dir === dir && !x.paid);
    if (!all.length) return <p className="mt">{dir === "in" ? w.owedNone : w.toPayNone}</p>;
    return (
      <>
        <ul className="list">
          {all.map((x) => (
            <li key={x.id} className="fi">
              <span>
                <b>
                  <Said>{words.title(x)}</Said>
                </b>
                <span className="mt">
                  <Joined of={words.about(x)} />
                </span>
                <span className={isLate(x, money.today) ? "fi-late" : "mt"}>
                  {(isLate(x, money.today) ? w.late : w.due)(dayName(`${x.day}T12:00`, lang))}
                </span>
              </span>
              <b className="fi-n">{dinars(x.amount, lang)}</b>
              <Button onClick={() => pay(x)}>{dir === "in" ? w.arrived : w.itsPaid}</Button>
            </li>
          ))}
        </ul>
        {all.length > 1 && (
          <p className="fi-all">{w.total(dinars(sum(all.map((x) => x.amount)), lang))}</p>
        )}
      </>
    );
  };
  return (
    <div className="fi-now">
      <section>
        <h2 className="h2">{monthName(money.today.slice(0, 7), lang)}</h2>
        <dl className="to-n">
          <div>
            <dd>{dinars(now.in, lang)}</dd>
            <dt className="mt">{w.in}</dt>
          </div>
          <div>
            <dd>{dinars(now.out, lang)}</dd>
            <dt className="mt">{w.out}</dt>
          </div>
          <div>
            <dd>{dinars(now.kept, lang)}</dd>
            <dt className="mt">
              {w.kept} {!!goal && w.goal(dinars(goal, lang))}
            </dt>
          </div>
        </dl>
        {!!goal && (
          <meter
            className="fi-goal"
            min={0}
            max={goal}
            value={Math.max(0, Math.min(goal, now.kept))}
            aria-label={`${w.kept} ${w.goal(dinars(goal, lang))}`}
          />
        )}
        {(now.owed > 0 || now.due > 0) && <p className="mt">{w.end(dinars(now.end, lang))}</p>}
      </section>
      <section>
        <h2 className="h2">{w.owed}</h2>
        {list("in")}
        {laterOf(money) > 0 && <p className="mt">{w.laterIn(dinars(laterOf(money), lang))}</p>}
      </section>
      <section>
        <h2 className="h2">{w.toPay}</h2>
        {list("out")}
      </section>
      {months.length > 0 && (
        <section>
          <h2 className="h2">{w.months}</h2>
          <p className="mt">{w.monthsLead}</p>
          <ul className="to-list">
            {months.map((m) => {
              const x = leaves(money, m.id);
              return (
                <li key={m.id}>
                  <Link to={`/months/${m.id}`}>
                    <span>
                      <b>
                        <Said>{words.brand(m.brand)}</Said>
                      </b>
                      <span className="mt">
                        {monthName(m.name, lang)}, {dinars(x.price, lang)}
                      </span>
                    </span>
                    <b className="fi-n">{dinars(x.left, lang)}</b>
                  </Link>
                </li>
              );
            })}
          </ul>
        </section>
      )}
    </div>
  );
}

/** Everything that moved, the latest first, and the file for the accountant. */
function Moves({ money }: { money: Money }) {
  const w = useWords().finance;
  const lang = useLang();
  const words = useMoveWords();
  const pay = usePay(money);
  const [ym, setYm] = useState("");
  const [find, setFind] = useState("");
  const [open, setOpen] = useState<string | null>(null);
  const all = movesOf(money).reverse();
  const line = linesOf(money).find((l) => l.id === open);
  const months = [...new Set(all.map((x) => x.day.slice(0, 7)))];
  const like = find.trim().toLowerCase();
  const shown = all.filter(
    (x) =>
      (!ym || x.day.startsWith(ym)) &&
      (!like || `${words.title(x)} ${words.about(x).join(" ")}`.toLowerCase().includes(like)),
  );
  if (!all.length) return <Stateful title={w.empty}>{w.emptyLead}</Stateful>;
  const c = w.column;
  const save = () => {
    const rows = all
      .filter((x) => x.paid && (!ym || x.day.startsWith(ym)))
      .reverse()
      .map((x) => [
        ...[x.day, words.title(x), x.who ?? "", words.brand(x.brand)],
        ...[x.cat ? w.cat[x.cat] : "", x.dir === "in" ? x.amount : ""],
        ...[x.dir === "out" ? x.amount : "", x.how ? w.how[x.how] : ""],
        ...[x.number ?? x.ref ?? "", x.receipt ? c.yes : ""],
      ]);
    const head = [c.day, c.label, c.who, c.brand, c.kind, c.in, c.out, c.how, c.ref, c.receipt];
    saveFile(`gecko-${ym || "all"}-${lang}.csv`, csv([head, ...rows], lang));
  };
  const savePapers = () => {
    const rows = papersOf(money)
      .filter((p) => p.type === "invoice" && p.number && (!ym || p.day!.startsWith(ym)))
      .sort((a, b) => a.number!.localeCompare(b.number!))
      .map((p) => [
        ...[p.number!, p.day!, p.to, p.title, totalOf(p), p.until ?? "", paidOn(money, p) ?? ""],
        w.state[p.state === "void" ? "void" : paidOn(money, p) ? "paid" : "sent"],
      ]);
    const head = [c.number, c.day, c.who, c.title, c.total, c.until, c.paid, c.state];
    saveFile(`gecko-invoices-${ym || "all"}-${lang}.csv`, csv([head, ...rows], lang));
  };
  return (
    <>
      <div className="bk-top">
        <select
          className="input slim"
          aria-label={w.whichMonth}
          value={ym}
          onChange={(e) => setYm(e.target.value)}
        >
          <option value="">{w.allMonths}</option>
          {months.map((m) => (
            <option key={m} value={m}>
              {monthName(m, lang)}
            </option>
          ))}
        </select>
        <input
          className="input slim"
          type="search"
          aria-label={w.find}
          placeholder={w.find}
          value={find}
          onChange={(e) => setFind(e.target.value)}
        />
      </div>
      {!shown.length && <p className="mt">{w.none}</p>}
      <ul className="list">
        {shown.map((x) => (
          <li key={x.id} className="fi">
            <span>
              <b>
                {x.line ? (
                  <button type="button" className="fi-open" onClick={() => setOpen(x.id)}>
                    <Said>{words.title(x)}</Said>
                  </button>
                ) : x.from === "paper" ? (
                  <Link to={`/finance/${x.id}`}>
                    <Said>{words.title(x)}</Said>
                  </Link>
                ) : (
                  <Said>{words.title(x)}</Said>
                )}
              </b>
              <span className="mt">
                <Joined of={words.about(x)} />
              </span>
              <span className={isLate(x, money.today) ? "fi-late" : "mt"}>
                {x.paid
                  ? w.paidOn(calendarDay(x.day, lang, true))
                  : (isLate(x, money.today) ? w.late : w.due)(dayName(`${x.day}T12:00`, lang))}
                {x.line &&
                  x.dir === "out" &&
                  x.paid &&
                  !x.receipt &&
                  `, ${w.noReceipt.toLowerCase()}`}
              </span>
            </span>
            <b className="fi-n">
              {x.dir === "out" && <span aria-hidden="true">-</span>}
              <span className="sr">{x.dir === "out" ? w.out : w.in} </span>
              {dinars(x.amount, lang)}
            </b>
            <Button look="quiet" onClick={() => pay(x)}>
              {x.paid ? w.notYet : x.dir === "in" ? w.arrived : w.itsPaid}
            </Button>
          </li>
        ))}
      </ul>
      <section className="fi-save">
        <h2 className="h2">{w.save}</h2>
        <p className="mt">{w.saveLead}</p>
        <span className="fi-acts">
          <Button onClick={save}>{w.saveMoves}</Button>
          <Button onClick={savePapers}>{w.savePapers}</Button>
        </span>
      </section>
      {line && <LineWindow money={money} line={line} onClose={() => setOpen(null)} />}
    </>
  );
}
export const paidOn = (m: Money, p: Paper) =>
  p.paid ?? m.payments.find((x) => x.id === p.money)?.paid ?? null;
/** Where a paper stands, in one word. */
export function standing(m: Money, p: Paper) {
  if (!p.number) return "draft";
  if (p.state === "void" || p.state === "yes" || p.state === "no") return p.state;
  if (paidOn(m, p)) return "paid";
  return p.type === "invoice" && p.until && p.until < m.today ? "late" : "sent";
}

function Papers({ money }: { money: Money }) {
  const w = useWords().finance;
  const lang = useLang();
  const go = useNavigate();
  const [fresh, setFresh] = useState<Paper["type"] | null>(null);
  const all = papersOf(money).sort(
    (a, b) => Number(!!a.number) - Number(!!b.number) || (b.day ?? "").localeCompare(a.day ?? ""),
  );
  const add = (look: "main" | "plain") => (
    <span className="fi-acts">
      {(["quote", "invoice"] as const).map((t) => (
        <Button key={t} look={t === "quote" ? look : "plain"} onClick={() => setFresh(t)}>
          <Icon name="plus" />
          {w.new[t]}
        </Button>
      ))}
    </span>
  );
  return (
    <>
      {!all.length ? (
        <Stateful title={w.papersEmpty} act={add("main")}>
          {w.papersLead}
        </Stateful>
      ) : (
        <>
          {add("plain")}
          <ul className="to-list">
            {all.map((p) => {
              const at = standing(money, p);
              return (
                <li key={p.id}>
                  <Link to={`/finance/${p.id}`}>
                    <span>
                      <b>
                        <Said>{p.title}</Said>
                      </b>
                      <span className="mt">
                        <Joined
                          of={[p.number ?? w.paper[p.type], p.to, p.day && dayName(p.day, lang)]}
                        />
                      </span>
                      <span className={at === "late" ? "fi-late" : "mt"}>{w.state[at]}</span>
                    </span>
                    <b className="fi-n">{dinars(totalOf(p), lang)}</b>
                  </Link>
                </li>
              );
            })}
          </ul>
        </>
      )}
      {fresh && (
        <NewPaper
          money={money}
          type={fresh}
          onClose={() => setFresh(null)}
          onMade={(id) => go(`/finance/${id}`)}
        />
      )}
    </>
  );
}

function Prices({ money }: { money: Money }) {
  const w = useWords().finance;
  const lang = useLang();
  const [plan, setPlan] = useState<Plan | "new" | null>(null);
  const [rate, setRate] = useState<Rate | "new" | null>(null);
  const [rules, setRules] = useState(false);
  const mine = rulesOf(money);
  const facts = mine && [
    [w.rulesField.goal, mine.goal === undefined ? w.noGoal : dinars(mine.goal, lang)],
    [w.rulesField.days, mine.days === undefined ? "" : w.days(mine.days)],
    [w.rulesField.valid, mine.valid === undefined ? "" : w.days(mine.valid)],
    [w.seller, (lang === "fr" ? mine.seller : (mine.seller_en ?? mine.seller)) ?? ""],
    [w.terms.invoice, (lang === "fr" ? mine.terms : (mine.terms_en ?? mine.terms)) || w.noTerms],
  ];
  return (
    <div className="fi-now">
      <section>
        <div className="side-h">
          <h2 className="h2">{w.plans}</h2>
          <Button onClick={() => setPlan("new")}>{w.addPlanNew}</Button>
        </div>
        <ul className="to-list">
          {plansOf(money)
            .sort((a, b) => a.price - b.price)
            .map((p) => (
              <li key={p.id}>
                <button type="button" onClick={() => setPlan(p)}>
                  <span>
                    <b>
                      <Said>{planName(p, lang)}</Said>
                    </b>
                    <span className="mt">
                      <Said>{((lang === "fr" && p.words_fr) || p.words) ?? ""}</Said>
                    </span>
                  </span>
                  <b className="fi-n">{dinars(p.price, lang)}</b>
                </button>
              </li>
            ))}
        </ul>
      </section>
      <section>
        <div className="side-h">
          <h2 className="h2">{w.rates}</h2>
          <Button onClick={() => setRate("new")}>{w.addRate}</Button>
        </div>
        <p className="mt">{w.ratesLead}</p>
        <ul className="to-list">
          {ratesOf(money).map((r) => (
            <li key={r.id}>
              <button type="button" onClick={() => setRate(r)}>
                <b>
                  <Said>{r.label}</Said>
                </b>
                <span className="fi-n">
                  {dinars(r.amount, lang)} {r.per && w.per[r.per]}
                </span>
              </button>
            </li>
          ))}
        </ul>
      </section>
      <section>
        <div className="side-h">
          <h2 className="h2">{w.rules}</h2>
          <Button onClick={() => setRules(true)}>{w.editRules}</Button>
        </div>
        <dl className="lp-facts">
          {facts?.map(([name, said]) => (
            <div key={name}>
              <dt className="mt">{name}</dt>
              <dd className="a4-text">
                <Said>{said!}</Said>
              </dd>
            </div>
          ))}
        </dl>
      </section>
      {plan && (
        <PlanWindow plan={plan === "new" ? undefined : plan} onClose={() => setPlan(null)} />
      )}
      {rate && (
        <RateWindow rate={rate === "new" ? undefined : rate} onClose={() => setRate(null)} />
      )}
      {rules && <RulesWindow rules={mine} onClose={() => setRules(false)} />}
    </div>
  );
}
