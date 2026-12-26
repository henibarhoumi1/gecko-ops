import { useState, type FormEvent } from "react";
import { useApp } from "../base/context";
import { Bad, Button, Choice, Field, Window } from "../base/pieces";
import { KINDS, type DateRow } from "../day/day";
import { useWords } from "../words";
import { useNo } from "./no";

/** One date: a meeting, a deadline, the day a video goes online. */
export function DateWindow({
  date,
  day,
  may,
  onClose,
  onChange,
}: {
  date?: DateRow;
  day?: string;
  may: boolean;
  onClose: () => void;
  onChange: () => void;
}) {
  const { store } = useApp();
  const w = useWords();
  const c = w.calendar;
  const no = useNo();
  const [d, setD] = useState({
    ...{ title: "", kind: "meeting" as DateRow["kind"], day: day ?? "", at: "", brand: "" },
    ...{ place: "", note: "" },
    ...(date && { ...date, at: date.at ?? "", brand: date.brand ?? "" }),
  });
  const [bad, setBad] = useState("");
  const put = (part: Partial<typeof d>) => (setD({ ...d, ...part }), setBad(""));
  const act = async (what: string, data: Record<string, unknown>, said?: string) => {
    const press = store.press(what, date?.id ?? crypto.randomUUID(), data);
    try {
      await press.answer;
    } catch (e) {
      return setBad(no(e));
    }
    onClose();
    onChange();
    if (said)
      store.say(said, d.title.trim(), () => {
        void store.press("undo", press.id).answer.then(onChange, () => {});
      });
  };
  const save = (e: FormEvent) => {
    e.preventDefault();
    if (!d.title.trim()) return setBad(c.needsName);
    if (!d.day) return setBad(c.needsDay);
    const { title, kind, day, at, brand, place, note } = d;
    void act("date", { title, kind, day, at, brand, place, note }, "date");
  };
  return (
    <Window title={date ? c.edit : c.add} onClose={onClose}>
      <form className="win-in" style={{ padding: 0 }} onSubmit={save}>
        <fieldset className="bare" disabled={!may}>
          <Field
            label={c.name}
            value={d.title}
            maxLength={160}
            data-first
            onChange={(e) => put({ title: e.target.value })}
          />
          <Choice
            label={c.kind}
            value={d.kind}
            onPick={(kind) => put({ kind })}
            options={KINDS.map((k) => ({ value: k, label: c.kinds[k] }))}
          />
          <div className="two">
            <Field
              label={c.day}
              type="date"
              value={d.day}
              onChange={(e) => put({ day: e.target.value })}
            />
            <Field
              label={c.at}
              type="time"
              value={d.at}
              onChange={(e) => put({ at: e.target.value })}
            />
          </div>
          <label className="field">
            <span>{c.brand}</span>
            <select
              className="input"
              value={d.brand}
              onChange={(e) => put({ brand: e.target.value })}
            >
              <option value="">{c.noBrand}</option>
              {store.home()?.brands.map((b) => (
                <option key={b.id} value={b.id}>
                  {b.name}
                </option>
              ))}
            </select>
          </label>
          <Field
            label={c.place}
            value={d.place}
            maxLength={200}
            onChange={(e) => put({ place: e.target.value })}
          />
          <label className="field">
            <span>{c.note}</span>
            <textarea
              className="input"
              dir="auto"
              rows={2}
              maxLength={2000}
              value={d.note}
              onChange={(e) => put({ note: e.target.value })}
            />
          </label>
        </fieldset>
        {bad && <Bad>{bad}</Bad>}
        {may && (
          <div className="win-end">
            {date && (
              <>
                <Button look="quiet" onClick={() => void act("date_drop", {}, "date_drop")}>
                  {c.drop}
                </Button>
                <Button onClick={() => void act("date_done", { done: !date.done })}>
                  {date.done ? c.notDone : c.done}
                </Button>
              </>
            )}
            <span className="sp" />
            <Button look="main" type="submit">
              {c.save}
            </Button>
          </div>
        )}
      </form>
    </Window>
  );
}
