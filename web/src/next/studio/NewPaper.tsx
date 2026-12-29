import { useState, type FormEvent } from "react";
import { useApp } from "../base/context";
import { Button, Choice, Field, Window } from "../base/pieces";
import { WORDS, monthName, useLang, useWords, type Lang } from "../words";
import { papersOf, plansOf, rulesOf, type Money, type Paper, type Plan } from "./money";
import { planName } from "./MoneyWindows";
import { putThing } from "./things";

const later = (day: string, n: number) => {
  const d = new Date(`${day}T12:00:00Z`);
  d.setUTCDate(d.getUTCDate() + n);
  return d.toISOString().slice(0, 10);
};
export const planLine = (p: Plan, lang: Lang) => ({
  label: planName(p, lang),
  ...{ detail: (lang === "fr" && p.words_fr) || p.words, qty: 1, unit: p.price },
});

/** What every new paper starts with: today, the usual delay, and the studio's own details. */
export function freshPaper(m: Money, p: Pick<Paper, "type" | "lang">): Partial<Paper> {
  const rules = rulesOf(m);
  const [seller, terms] =
    p.lang === "fr"
      ? [rules?.seller, rules?.terms]
      : [rules?.seller_en || rules?.seller, rules?.terms_en || rules?.terms];
  const wait = p.type === "quote" ? (rules?.valid ?? 14) : (rules?.days ?? 7);
  return {
    ...p,
    day: m.today,
    until: later(m.today, wait),
    ...(seller && { seller }),
    ...(terms && p.type === "invoice" && { terms }),
  };
}

/** Enough to begin a quote or an invoice. The rest is written on the paper itself. */
export function NewPaper({
  money,
  type,
  to,
  brand,
  onClose,
  onMade,
}: {
  money: Money;
  type: Paper["type"];
  to?: string;
  brand?: string;
  onClose: () => void;
  onMade: (id: string) => void;
}) {
  const { store } = useApp();
  const all = useWords();
  const w = all.finance;
  const ui = useLang();
  const home = store.home()!;
  const [who, setWho] = useState(to ?? "");
  const [lang, setLang] = useState<Lang>(papersOf(money)[0]?.lang ?? ui);
  const [plan, setPlan] = useState("");
  const [title, setTitle] = useState("");
  const [bad, setBad] = useState("");
  const plans = plansOf(money);
  const names = home.brands.map((b) => b.name);
  const make = (e: FormEvent) => {
    e.preventDefault();
    if (!who.trim()) return setBad(all.studio.bad.needs);
    const p = plans.find((x) => x.id === plan);
    const same = home.brands.find((b) => b.name.toLowerCase() === who.trim().toLowerCase());
    const id = putThing(store, {
      kind: "doc",
      data: {
        ...freshPaper(money, { type, lang }),
        ...{ to: who.trim(), brand: brand ?? same?.id ?? null },
        title: title.trim() || (p ? planName(p, lang) : WORDS[lang].paper[type]),
        ...(p && { lines: [planLine(p, lang)] }),
      },
    });
    onClose();
    onMade(id);
  };
  return (
    <Window title={w.new[type]} onClose={onClose}>
      <form className="sd-form" onSubmit={make}>
        <Field
          label={w.to}
          value={who}
          maxLength={200}
          list="fi-brands"
          autoComplete="off"
          data-first
          bad={bad}
          onChange={(e) => (setWho(e.target.value), setBad(""))}
        />
        <datalist id="fi-brands">
          {names.map((n) => (
            <option key={n} value={n} />
          ))}
        </datalist>
        <Choice
          label={w.lang}
          value={lang}
          options={(["fr", "en"] as const).map((l) => ({ value: l, label: w.langs[l] }))}
          onPick={setLang}
        />
        {plans.length > 0 && (
          <Choice
            label={w.usual}
            value={plan}
            options={plans.map((p) => ({ value: p.id, label: planName(p, ui) }))}
            onPick={(id) => setPlan(id === plan ? "" : id)}
          />
        )}
        <Field
          label={w.paperTitle}
          value={title}
          maxLength={160}
          placeholder={
            plan
              ? planName(
                  plans.find((p) => p.id === plan)!,
                  lang,
                )
              : ""
          }
          onChange={(e) => setTitle(e.target.value)}
        />
        <div className="win-end">
          <Button look="main" type="submit">
            {w.new[type]}
          </Button>
        </div>
      </form>
    </Window>
  );
}

/** An invoice for one payment of a month. It is made once: the next time, it is the same one. */
export function invoiceFor(
  store: ReturnType<typeof useApp>["store"],
  money: Money,
  o: { payment: string; lang?: Lang },
): string | null {
  const pay = money.payments.find((p) => p.id === o.payment);
  if (!pay) return null;
  const papers = papersOf(money);
  const had = papers.find((p) => p.money === pay.id && p.state !== "void");
  if (had) return had.id;
  const last = papers.find((p) => p.brand === pay.brand);
  const lang = o.lang ?? last?.lang ?? "fr";
  const w = WORDS[lang].paper;
  const what = w[pay.label as "deposit"] ?? pay.label;
  const month = monthName(pay.name, lang, true);
  return putThing(store, {
    kind: "doc",
    data: {
      ...freshPaper(money, { type: "invoice", lang }),
      ...{ to: last?.to ?? store.home()?.brands.find((b) => b.id === pay.brand)?.name ?? "" },
      ...{ address: last?.address, contact: last?.contact, brand: pay.brand, month: pay.month },
      ...{ money: pay.id, title: `${what}, ${month}` },
      lines: [{ label: `${what}, ${month}`, qty: 1, unit: pay.amount }],
    },
  });
}
