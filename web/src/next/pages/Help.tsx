import { useState, type FormEvent } from "react";
import type { Month } from "../data/types";
import { useApp } from "../base/context";
import { Bad, Button, Field, Said, Window } from "../base/pieces";
import { dinars } from "../offer/address";
import { WORDS, useLang, useWords } from "../words";
import { useNo } from "./no";

/** On a client's month: their part of the day, and that helping is welcome. There is nothing to press, on purpose. */
export function HelpCard({ month }: { month: Month }) {
  const s = useWords().shelf;
  const lang = useLang();
  const h = month.help;
  if (!h) return null;
  return (
    <section className="cl-help">
      <h2 className="h1">{s.help}</h2>
      <p className="cl-help-t">
        <Said>{h[lang] || h.en || h.fr || s.helpText}</Said>
      </p>
      <p className="cl-help-n">
        <Said>{s.helpPart(month.brand.name)}</Said>
        <b>{dinars(h.amount, lang)}</b>
      </p>
      <p className="mt">{s.helpFree}</p>
    </section>
  );
}

/** Gecko's side of it. */
export function HelpPart({ month }: { month: Month }) {
  const { store } = useApp();
  const w = useWords();
  const s = w.shelf;
  const lang = useLang();
  const no = useNo();
  const h = month.help;
  const [win, setWin] = useState<{ still: boolean } | null>(null);
  const [amount, setAmount] = useState("");
  const [fr, setFr] = useState("");
  const [en, setEn] = useState("");
  const [bad, setBad] = useState("");
  const [busy, setBusy] = useState(false);
  const open = (still: boolean) => {
    setAmount(h ? String(Number(h.amount)) : "");
    setFr(h?.fr ?? WORDS.fr.shelf.helpText);
    setEn(h?.en ?? WORDS.en.shelf.helpText);
    setBad("");
    setWin({ still });
  };
  const keep = async (p_data: { amount: number; fr: string; en: string } | null) => {
    setBusy(true);
    setBad("");
    try {
      await store.wire.call("next_help_save", { p_month: month.id, ...(p_data && { p_data }) });
      await store.refresh();
      setWin(null);
    } catch (e) {
      setBad(no(e));
    }
    setBusy(false);
  };
  const save = (e: FormEvent) => {
    e.preventDefault();
    const n = Number(amount.replace(/\s/g, "").replace(",", "."));
    if (!(n > 0 && n < 1e6)) return setBad(s.helpNeeds);
    void keep({ amount: n, fr: fr.trim(), en: en.trim() });
  };
  return (
    <section>
      <div className="side-h">
        <h2 className="h2">{s.help}</h2>
        <Button
          aria-label={h ? `${s.edit}, ${s.help}` : undefined}
          onClick={(e) => open(e.detail === 0)}
        >
          {h ? s.edit : s.helpGo}
        </Button>
      </div>
      <p className="mt">{h ? `${dinars(h.amount, lang)}. ${s.seen}.` : s.helpNone}</p>
      {win && (
        <Window title={s.help} still={win.still} onClose={() => setWin(null)}>
          <form className="win-in" style={{ padding: 0 }} onSubmit={save}>
            <Field
              label={s.helpAmount}
              inputMode="decimal"
              value={amount}
              autoComplete="off"
              data-first
              onChange={(e) => (setAmount(e.target.value), setBad(""))}
            />
            {(
              [
                [s.helpFr, fr, setFr],
                [s.helpEn, en, setEn],
              ] as const
            ).map(([label, value, set]) => (
              <label className="field" key={label}>
                <span>{label}</span>
                <textarea
                  className="input"
                  rows={5}
                  maxLength={1000}
                  value={value}
                  onChange={(e) => set(e.target.value)}
                />
              </label>
            ))}
            <p className="mt">{s.helpNote}</p>
            {bad && <Bad>{bad}</Bad>}
            <div className="win-end">
              {h && (
                <Button look="quiet" disabled={busy} onClick={() => void keep(null)}>
                  {s.remove}
                </Button>
              )}
              <span className="sp" />
              <Button type="submit" look="main" disabled={busy}>
                {s.helpShow}
              </Button>
            </div>
          </form>
        </Window>
      )}
    </section>
  );
}
