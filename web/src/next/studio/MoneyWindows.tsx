import { useRef, useState, type FormEvent } from "react";
import { useApp } from "../base/context";
import { Bad, Button, Choice, Field, Window } from "../base/pieces";
import { Stopped } from "../data/upload";
import type { Month } from "../data/types";
import { usualDeposit } from "../offer/address";
import { useNo } from "../pages/no";
import { monthName, useLang, useWords } from "../words";
import { ThingWindow, amountOf, type F, type Values } from "./Fields";
import {
  CATS,
  HOWS,
  plansOf,
  type Line,
  type Money,
  type Plan,
  type Rate,
  type Rules,
} from "./money";

const RECEIPT = "image/jpeg,image/png,image/webp,application/pdf";

/** Something that came in or went out. */
export function LineWindow({
  money,
  line,
  start,
  onClose,
}: {
  money: Money;
  line?: Line;
  start?: Values;
  onClose: () => void;
}) {
  const { store } = useApp();
  const w = useWords().finance;
  const lang = useLang();
  const home = store.home()!;
  const [id] = useState(() => line?.id ?? crypto.randomUUID());
  const brand = (b: string) => home.brands.find((x) => x.id === b)?.name ?? "";
  const fields = (x: Values): F[] => {
    const dir = x.dir === "in" ? "in" : "out";
    const months = home.months.filter((m) => !x.brand || m.brand === x.brand);
    const f = w.field;
    return [
      {
        ...{ k: "dir", label: f.dir, type: "choice" },
        of: (["out", "in"] as const).map((d) => ({ value: d, label: f.dirs[d] })),
      },
      { k: "label", label: f.label, need: true, max: 200, hint: f.labelHint },
      { k: "amount", label: f.amount, type: "num", need: true, half: true },
      { k: "who", label: f.who[dir], max: 160, half: true },
      { k: "day", label: f.day, type: "date", half: true },
      { k: "paid", label: f.paid, type: "date", half: true },
      {
        ...{ k: "cat", label: f.cat, type: "pick", none: "", half: true },
        of: CATS.map((c) => ({ value: c, label: w.cat[c] })),
      },
      {
        ...{ k: "how", label: f.how, type: "pick", none: "", half: true },
        of: HOWS.map((c) => ({ value: c, label: w.how[c] })),
      },
      {
        ...{ k: "brand", label: f.brand, type: "pick", none: f.noBrand, half: true },
        of: home.brands.map((b) => ({ value: b.id, label: b.name })),
      },
      {
        ...{ k: "month", label: f.month, type: "pick", none: f.noMonth, half: true },
        of: months.map((m) => ({
          value: m.id,
          label: `${x.brand ? "" : `${brand(m.brand)}, `}${monthName(m.name, lang, !x.brand)}`,
        })),
      },
      { k: "note", label: f.note, type: "area", rows: 2 },
    ];
  };
  return (
    <ThingWindow
      title={w.line[(line?.dir ?? start?.dir) === "in" ? "in" : "out"]}
      kind="line"
      thing={line}
      id={id}
      start={{ dir: "out", day: money.today, paid: money.today, ...start }}
      fields={fields}
      name="label"
      // A month is somebody's: the brand goes with it.
      fixed={(x) => ({
        ...{ receipt: x.receipt, cost: x.cost, book: x.book },
        brand: home.months.find((m) => m.id === x.month)?.brand ?? (x.brand || null),
      })}
      onClose={onClose}
    >
      {(x, set) => <Receipt on={id} file={x.receipt as string | undefined} set={set} />}
    </ThingWindow>
  );
}

function Receipt({ on, file, set }: { on: string; file?: string; set: (part: Values) => void }) {
  const { store } = useApp();
  const all = useWords();
  const w = all.finance;
  const no = useNo();
  const pick = useRef<HTMLInputElement>(null);
  const [bad, setBad] = useState("");
  const [busy, setBusy] = useState(false);
  const add = async (f: File) => {
    if (!RECEIPT.split(",").includes(f.type)) return setBad(w.receiptNot);
    setBad("");
    setBusy(true);
    try {
      set({ receipt: await store.uploads.send("receipt", on, f) });
    } catch (e) {
      setBad(e instanceof Stopped ? all.files.stopped : no(e));
    }
    setBusy(false);
  };
  return (
    <div className="field">
      <span>{w.receipt}</span>
      <input
        ref={pick}
        type="file"
        accept={RECEIPT}
        hidden
        aria-label={w.addReceipt}
        onChange={(e) => {
          const f = e.target.files?.[0];
          e.target.value = "";
          if (f) void add(f);
        }}
      />
      <span className="fi-acts">
        {file && <OpenReceipt file={file} />}
        <Button disabled={busy} onClick={() => pick.current?.click()}>
          {w.addReceipt}
        </Button>
        {file && (
          <Button look="quiet" onClick={() => set({ receipt: null })}>
            {all.studio.removeIt(w.receipt.toLowerCase())}
          </Button>
        )}
      </span>
      {bad && <Bad>{bad}</Bad>}
    </div>
  );
}
/** The address is asked for at the press: it is good for a short while. */
export function OpenReceipt({ file }: { file: string }) {
  const { store } = useApp();
  const w = useWords().finance;
  const no = useNo();
  const [bad, setBad] = useState("");
  const open = async () => {
    setBad("");
    // Opened before the answer, or a phone takes it for an advertisement.
    const page = window.open("", "_blank");
    try {
      const at = await store.wire.watch(`files/${file}`);
      if (!page) return void location.assign(at);
      page.opener = null;
      page.location.href = at;
    } catch (e) {
      page?.close();
      setBad(no(e));
    }
  };
  return (
    <>
      <Button onClick={() => void open()}>{w.seeReceipt}</Button>
      {bad && <Bad>{bad}</Bad>}
    </>
  );
}

/** What a month costs its client, and how much of it comes first. */
export function PriceWindow({
  month,
  money,
  onClose,
}: {
  month: Month;
  money?: Money;
  onClose: () => void;
}) {
  const { store } = useApp();
  const all = useWords();
  const w = all.finance;
  const lang = useLang();
  const now = month.money ?? [];
  const whole = now.reduce((n, p) => n + p.amount, 0);
  const [price, setPrice] = useState(whole ? String(whole) : "");
  const [first, setFirst] = useState<string | null>(
    whole ? String(now.find((p) => p.opens === "shoot")?.amount ?? 0) : null,
  );
  const [bad, setBad] = useState("");
  const cost = amountOf(price);
  const down = first ?? (cost ? String(usualDeposit(cost)) : "");
  const plans = money ? plansOf(money) : [];
  const save = (e: FormEvent) => {
    e.preventDefault();
    const deposit = down.trim() ? amountOf(down) : 0;
    if (cost === null || deposit === null) return setBad(all.studio.bad.amount);
    if (deposit > cost) return setBad(all.offer.tooMuch);
    const { id } = store.press("month_price", month.id, { price: cost, deposit });
    store.say("studio.saved", "", () => void store.press("undo", id));
    onClose();
  };
  return (
    <Window title={w.priceOf} onClose={onClose}>
      <form className="sd-form" onSubmit={save}>
        {plans.length > 0 && (
          <Choice
            label={w.usual}
            value={plans.find((p) => p.price === cost)?.id ?? ""}
            options={plans.map((p) => ({ value: p.id, label: planName(p, lang) }))}
            onPick={(id) => {
              const p = plans.find((x) => x.id === id)!;
              setPrice(String(p.price));
              setFirst(p.deposit === undefined ? null : String(p.deposit));
              setBad("");
            }}
          />
        )}
        <div className="two">
          <Field
            label={w.price}
            inputMode="decimal"
            value={price}
            data-first
            onChange={(e) => (setPrice(e.target.value), setBad(""))}
          />
          <Field
            label={w.first}
            inputMode="decimal"
            value={down}
            onChange={(e) => (setFirst(e.target.value), setBad(""))}
          />
        </div>
        <p className="mt">
          {w.firstLead} {now.some((p) => p.paid_on) && w.priceLead}
        </p>
        {bad && <Bad>{bad}</Bad>}
        <div className="win-end">
          <Button look="main" type="submit">
            {all.studio.save}
          </Button>
        </div>
      </form>
    </Window>
  );
}
export const planName = (p: Plan, lang: "fr" | "en") => (lang === "fr" && p.name_fr) || p.name;

export function PlanWindow({ plan, onClose }: { plan?: Plan; onClose: () => void }) {
  const w = useWords().finance;
  const f = w.planField;
  return (
    <ThingWindow
      title={w.plan}
      kind="plan"
      thing={plan}
      fields={[
        { k: "name", label: f.name, need: true, max: 120, half: true },
        { k: "name_fr", label: f.name_fr, max: 120, half: true },
        { k: "words", label: f.words, max: 600 },
        { k: "words_fr", label: f.words_fr, max: 600 },
        { k: "price", label: f.price, type: "num", need: true, half: true },
        { k: "deposit", label: f.deposit, type: "num", half: true },
        { k: "reels", label: f.reels, type: "int" },
      ]}
      onClose={onClose}
    />
  );
}
export function RateWindow({ rate, onClose }: { rate?: Rate; onClose: () => void }) {
  const w = useWords().finance;
  const f = w.rateField;
  return (
    <ThingWindow
      title={w.rate}
      kind="rate"
      thing={rate}
      fields={[
        { k: "label", label: f.label, need: true, max: 120 },
        { k: "amount", label: f.amount, type: "num", need: true, half: true },
        {
          ...{ k: "per", label: f.per, type: "pick", none: "", half: true },
          of: (["day", "reel", "shoot", "month"] as const).map((p) => ({
            value: p,
            label: w.per[p],
          })),
        },
      ]}
      name="label"
      onClose={onClose}
    />
  );
}
/** The goal, and what is printed on every new paper. */
export function RulesWindow({ rules, onClose }: { rules?: Rules; onClose: () => void }) {
  const w = useWords().finance;
  const f = w.rulesField;
  return (
    <ThingWindow
      title={w.rules}
      kind="studio"
      thing={rules}
      fields={[
        { k: "goal", label: f.goal, type: "num" },
        { k: "days", label: f.days, type: "int", half: true },
        { k: "valid", label: f.valid, type: "int", half: true },
        { k: "seller", label: f.seller, type: "area", max: 1000 },
        { k: "seller_en", label: f.seller_en, type: "area", max: 1000 },
        { k: "terms", label: f.terms, type: "area", max: 1000 },
        { k: "terms_en", label: f.terms_en, type: "area", max: 1000 },
      ]}
      only
      onClose={onClose}
    >
      <p className="mt">{w.rulesLead}</p>
    </ThingWindow>
  );
}
