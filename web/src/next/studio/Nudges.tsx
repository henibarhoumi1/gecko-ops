import { useState } from "react";
import { useApp } from "../base/context";
import { Bad, Button, Field, Icon, Said, Window, isArabic } from "../base/pieces";
import { digits } from "../leads/leads";
import { useWords } from "../words";
import type { Money } from "./money";
import { nudgeText, nudgesOf, type Nudge, type Tongue } from "./nudge";
import type { Tasks } from "./tasks";
import { putThing, useList } from "./things";

const TONGUE = "gecko-next-tongue";
/** Whoever hasn't answered for two days, each with a message that is written already. */
export function Nudges({ only }: { only?: (x: Nudge) => boolean }) {
  const { store, list: tasks } = useList<Tasks>("tasks");
  const { list: money } = useList<Money>("money");
  const all = useWords();
  const w = all.nudge;
  const [open, setOpen] = useState<Nudge | null>(null);
  const home = store.home()!;
  const those = nudgesOf(home, tasks, money).filter((x) => !only || only(x));
  const what = (x: Nudge) =>
    x.kind === "reels" ? w.reels(x.n!) : x.kind === "pay" ? w.pay : x.seen ? w.offer : w.offerNew;
  if (!those.length && !open) return null;
  return (
    <section>
      <h2 className="h2">{w.title}</h2>
      <p className="mt">{w.lead}</p>
      <ul className="to-list">
        {those.map((x) => (
          <li key={x.key}>
            <button type="button" aria-label={w.goTo(x.name)} onClick={() => setOpen(x)}>
              <span>
                <b>
                  <Said>{x.name}</Said>
                </b>
                <span className="mt">
                  {what(x)}, {all.today.since(x.days)}
                </span>
              </span>
              <Icon name="right" />
            </button>
          </li>
        ))}
      </ul>
      {open && <NudgeWindow x={open} onClose={() => setOpen(null)} />}
    </section>
  );
}

function NudgeWindow({ x, onClose }: { x: Nudge; onClose: () => void }) {
  const { store } = useApp();
  const all = useWords();
  const w = all.nudge;
  const [tongue, setTongue] = useState<Tongue>(
    () => (localStorage.getItem(TONGUE) as Tongue | null) ?? "fr",
  );
  const [text, setText] = useState(() => nudgeText(x, tongue, location.origin));
  const [phone, setPhone] = useState(x.phone ?? "");
  const [bad, setBad] = useState("");
  const number = digits(phone);
  const pick = (t: Tongue) => {
    localStorage.setItem(TONGUE, t);
    setTongue(t);
    setText(nudgeText(x, t, location.origin));
  };
  // It is written down as something done today, so nobody writes to them twice.
  const went = () => {
    const today = store.list<Tasks>("tasks")!.today;
    const me = store.home()!.me!;
    putThing(
      store,
      {
        kind: "task",
        data: {
          ...{ title: w.did(x.name), nudge: x.key, brand: x.brand, who: me.id },
          ...{ day: today, done: today, by: me.name },
        },
      },
      "wrote",
      x.name,
    );
    onClose();
  };
  return (
    <Window title={w.goTo(x.name)} onClose={onClose}>
      <div className="sd-form">
        <div className="langs" role="group" aria-label={all.leads.language}>
          {(["tn", "fr", "en"] as const).map((t) => (
            <button key={t} type="button" aria-pressed={t === tongue} onClick={() => pick(t)}>
              {all.leads.langs[t]}
            </button>
          ))}
        </div>
        <label className="field">
          <span>{w.text}</span>
          <textarea
            className={`input${isArabic(text) ? " ar" : ""}`}
            dir="auto"
            rows={6}
            value={text}
            onChange={(e) => setText(e.target.value)}
          />
        </label>
        <Field
          label={w.number}
          type="tel"
          value={phone}
          onChange={(e) => (setPhone(e.target.value), setBad(""))}
        />
        {bad && <Bad>{bad}</Bad>}
        <div className="win-end">
          <span className="sp" />
          {number.length < 8 ? (
            <Button look="main" onClick={() => setBad(w.need)}>
              {w.send}
            </Button>
          ) : (
            <a
              className="btn main"
              href={`https://wa.me/${number}?text=${encodeURIComponent(text)}`}
              target="_blank"
              rel="noreferrer"
              onClick={went}
            >
              {w.send}
            </a>
          )}
        </div>
      </div>
    </Window>
  );
}
