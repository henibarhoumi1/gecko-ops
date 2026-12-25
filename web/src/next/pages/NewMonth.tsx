import { useState, type FormEvent } from "react";
import { useNavigate } from "react-router-dom";
import { useApp } from "../base/context";
import { Bad, Button, Choice, Field, Window } from "../base/pieces";
import { monthName, nextMonths, useLang, useWords } from "../words";

const NEW = "new";

/** A brand and a month. The rest comes with the plan, later. */
export function NewMonth({ onClose, still }: { onClose: () => void; still?: boolean }) {
  const { store } = useApp();
  const w = useWords();
  const lang = useLang();
  const go = useNavigate();
  const home = store.home()!;
  const months = nextMonths(6);
  const [brand, setBrand] = useState(home.brands[0]?.id ?? NEW);
  const [name, setName] = useState("");
  // After the middle of a month, people plan the next one.
  const [month, setMonth] = useState(months[new Date().getDate() > 14 ? 1 : 0]!);
  const [bad, setBad] = useState("");

  function open(e: FormEvent) {
    e.preventDefault();
    const typed = name.trim();
    // The same name typed again is the same brand.
    const same = home.brands.find((b) => b.name.toLowerCase() === typed.toLowerCase());
    const id = brand === NEW ? same?.id : brand;
    const called = id ? home.brands.find((b) => b.id === id)!.name : typed;
    if (!called) return setBad(w.newMonth.needsBrand);
    if (home.months.some((m) => m.brand === id && m.name === month))
      return setBad(w.newMonth.exists(called, monthName(month, lang, lang === "fr")));
    const at = crypto.randomUUID();
    const to = id ?? crypto.randomUUID();
    const press = store.press("month", at, { brand: to, brand_name: called, name: month });
    onClose();
    void go(`/months/${at}`);
    store.say("month", `${called}, ${monthName(month, lang)}`, () => {
      store.press("undo", press.id, { month: at, ...(!id && { new_brand: to }) });
      void go("/", { replace: true });
      store.say("undone");
    });
  }
  return (
    <Window title={w.newMonth.title} onClose={onClose} still={still}>
      <form className="win-in" style={{ padding: 0 }} onSubmit={open}>
        {home.brands.length > 0 && (
          <Choice
            label={w.newMonth.brand}
            value={brand}
            onPick={(b) => (setBrand(b), setBad(""))}
            options={[
              ...home.brands.map((b) => ({ value: b.id, label: b.name })),
              { value: NEW, label: w.newMonth.another },
            ]}
          />
        )}
        {brand === NEW && (
          <Field
            label={w.newMonth.brandName}
            value={name}
            maxLength={160}
            autoComplete="off"
            data-first
            onChange={(e) => (setName(e.target.value), setBad(""))}
          />
        )}
        <Choice
          label={w.newMonth.month}
          value={month}
          onPick={(m) => (setMonth(m), setBad(""))}
          options={months.map((m) => ({ value: m, label: monthName(m, lang) }))}
        />
        {bad && <Bad>{bad}</Bad>}
        <div className="win-end">
          <Button type="submit" look="main">
            {w.newMonth.go}
          </Button>
        </div>
      </form>
    </Window>
  );
}
