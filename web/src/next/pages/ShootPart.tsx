import { useState, type FormEvent } from "react";
import type { Month, Shoot } from "../data/types";
import { useApp } from "../base/context";
import { Button, Field, Said, Window } from "../base/pieces";
import { calendarDay, useLang, useWords } from "../words";

/** When this month is filmed, and what the client has ready. What is written here is what the client reads. */
export function ShootPart({ month, may }: { month: Month; may: boolean }) {
  const w = useWords().shoot;
  const lang = useLang();
  const [open, setOpen] = useState<{ still: boolean } | null>(null);
  const { shoot } = month;
  return (
    <section>
      <div className="side-h">
        <h2 className="h2">{w.title}</h2>
        {may && (
          <Button onClick={(e) => setOpen({ still: e.detail === 0 })}>
            {shoot ? w.change : w.set}
          </Button>
        )}
      </div>
      {shoot ? (
        <div className="sh">
          <b>{w.when(calendarDay(shoot.day, lang), shoot.at ?? "")}</b>
          {shoot.place && <Said>{shoot.place}</Said>}
          {shoot.ready.map((x, i) => (
            <Said key={i} className="mt">
              {x}
            </Said>
          ))}
        </div>
      ) : (
        <p className="mt">{w.none}</p>
      )}
      {open && <Edit month={month} still={open.still} onClose={() => setOpen(null)} />}
    </section>
  );
}

function Edit({ month, still, onClose }: { month: Month; still: boolean; onClose: () => void }) {
  const { store } = useApp();
  const w = useWords().shoot;
  const before: Shoot | null = month.shoot ?? null;
  const [day, setDay] = useState(before?.day ?? "");
  const [at, setAt] = useState(before?.at ?? "");
  const [place, setPlace] = useState(before?.place ?? "");
  const [ready, setReady] = useState(before?.ready.join("\n") ?? "");
  const [bad, setBad] = useState("");
  const send = (data: Record<string, unknown>) => {
    const { id } = store.press("shoot", month.id, data);
    store.say("shoot", undefined, () => void store.press("undo", id, { shoot: before }));
    onClose();
  };
  const save = (e: FormEvent) => {
    e.preventDefault();
    if (!day) return setBad(w.needsDay);
    const list = ready
      .split("\n")
      .map((x) => x.trim())
      .filter(Boolean);
    send({ day, at: at || null, place: place.trim(), ready: list });
  };
  return (
    <Window title={w.title} onClose={onClose} still={still}>
      <form className="win-in" style={{ padding: 0 }} onSubmit={save}>
        <div className="sh-when">
          <Field
            label={w.day}
            type="date"
            value={day}
            bad={bad}
            data-first
            onChange={(e) => (setDay(e.target.value), setBad(""))}
          />
          <Field label={w.at} type="time" value={at} onChange={(e) => setAt(e.target.value)} />
        </div>
        <Field
          label={w.place}
          placeholder={w.placeHint}
          value={place}
          maxLength={200}
          onChange={(e) => setPlace(e.target.value)}
        />
        <label className="field">
          <span>{w.ready}</span>
          <textarea
            className="input"
            dir="auto"
            rows={5}
            maxLength={2000}
            value={ready}
            onChange={(e) => setReady(e.target.value)}
          />
          <span className="mt">{w.readyHint}</span>
        </label>
        <div className="win-end">
          {before && (
            <Button look="quiet" onClick={() => send({ day: null })}>
              {w.clear}
            </Button>
          )}
          <Button look="main" type="submit">
            {w.save}
          </Button>
        </div>
      </form>
    </Window>
  );
}
