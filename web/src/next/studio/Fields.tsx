import { useState, type FormEvent, type ReactNode } from "react";
import { useApp } from "../base/context";
import { Bad, Button, Choice, Field, Icon, Tick, Window } from "../base/pieces";
import { linkFrom } from "../base/plays";
import { useWords } from "../words";
import { dropThing, putThing, type Stay, type Thing } from "./things";

type Plain = "text" | "area" | "num" | "int" | "date" | "time" | "tel" | "email" | "link";
type Kind = Plain | "pick" | "choice" | "tick" | "tags" | "urls" | "some" | "rate" | "days";
/** One field of a thing the studio keeps. */
export interface F {
  k: string;
  label: string;
  type?: Kind;
  of?: { value: string; label: string }[];
  /** What an empty list reads. Without it, one of them is always chosen. */
  none?: string;
  need?: boolean;
  /** Two of these stand side by side. */
  half?: boolean;
  hint?: string;
  max?: number;
  rows?: number;
}
export type Values = Record<string, unknown>;

/** "1 290,5" is a number too. */
export const amountOf = (x: string) => {
  const t = x.replace(/[\s\u00a0\u202f]/g, "").replace(",", ".");
  return t && /^\d+(\.\d{1,3})?$/.test(t) ? Number(t) : null;
};
const text = (v: unknown) => (v === null || v === undefined ? "" : String(v));

/** What was typed, ready to be written down, or which field isn't right and why. */
export function readFields(
  fields: F[],
  x: Values,
  w: { needs: string; amount: string; link: string },
): { data: Values } | { bad: string; why: string } {
  const data: Values = {};
  for (const f of fields) {
    const v = x[f.k];
    const s = text(v).trim();
    const empty = Array.isArray(v) ? !v.length : !s || v === false;
    if (empty) {
      if (f.need) return { bad: f.k, why: w.needs };
      data[f.k] = null;
    } else if (f.type === "num" || f.type === "int") {
      const n = amountOf(s);
      if (n === null || (f.type === "int" && !Number.isInteger(n)))
        return { bad: f.k, why: w.amount };
      data[f.k] = n;
    } else if (f.type === "urls") {
      const links = (v as string[]).map((t) => linkFrom(t)?.replace(/^http:/, "https:"));
      if (links.some((l) => !l)) return { bad: f.k, why: w.link };
      data[f.k] = links;
    } else if (f.type === "link") {
      const link = linkFrom(s)?.replace(/^http:/, "https:");
      if (!link) return { bad: f.k, why: w.link };
      data[f.k] = link;
    } else data[f.k] = typeof v === "string" ? s : v;
  }
  return { data };
}

export function Fields({
  fields,
  x,
  set,
  bad,
}: {
  fields: F[];
  x: Values;
  set: (part: Values) => void;
  bad?: { bad: string; why: string } | null;
}) {
  const one = (f: F, first: boolean): ReactNode => {
    const why = bad?.bad === f.k ? bad.why : "";
    const value = text(x[f.k]);
    const on = (e: { target: { value: string } }) => set({ [f.k]: e.target.value });
    if (f.type === "tick")
      return <Tick key={f.k} label={f.label} on={!!x[f.k]} onSet={(v) => set({ [f.k]: v })} />;
    if (f.type === "rate")
      return (
        <Rate
          key={f.k}
          label={f.label}
          n={Number(x[f.k]) || 0}
          set={(n) => set({ [f.k]: n || null })}
        />
      );
    if (f.type === "some")
      return (
        <Some
          key={f.k}
          label={f.label}
          of={f.of!}
          all={(x[f.k] as string[]) ?? []}
          set={(v) => set({ [f.k]: v })}
        />
      );
    if (f.type === "tags" || f.type === "urls")
      return (
        <Tags
          key={f.k}
          label={f.label}
          hint={f.hint}
          bad={why}
          all={(x[f.k] as string[]) ?? []}
          set={(v) => set({ [f.k]: v })}
        />
      );
    if (f.type === "days")
      return (
        <Days
          key={f.k}
          label={f.label}
          all={(x[f.k] as Stay[]) ?? []}
          set={(v) => set({ [f.k]: v })}
        />
      );
    if (f.type === "choice")
      return (
        <Choice
          key={f.k}
          label={f.label}
          value={value}
          options={f.of!}
          onPick={(v) => set({ [f.k]: v })}
        />
      );
    if (f.type === "pick" || f.type === "area")
      return (
        <label className="field" key={f.k}>
          <span>{f.label}</span>
          {f.type === "pick" ? (
            <select className="input" value={value} onChange={on}>
              {f.none !== undefined && <option value="">{f.none}</option>}
              {f.of!.map((o) => (
                <option key={o.value} value={o.value}>
                  {o.label}
                </option>
              ))}
            </select>
          ) : (
            <textarea
              className="input"
              dir="auto"
              rows={f.rows ?? 3}
              maxLength={f.max ?? 4000}
              value={value}
              onChange={on}
            />
          )}
          {f.hint && <span className="mt">{f.hint}</span>}
          {why && <Bad>{why}</Bad>}
        </label>
      );
    const type =
      { date: "date", time: "time", tel: "tel", email: "email" }[f.type as "date"] ?? "text";
    return (
      <Field
        key={f.k}
        label={f.label}
        type={type}
        inputMode={f.type === "num" ? "decimal" : f.type === "int" ? "numeric" : undefined}
        maxLength={f.max ?? 500}
        placeholder={f.hint}
        value={value}
        bad={why}
        onChange={on}
        {...(first && { "data-first": true })}
      />
    );
  };
  // Halves go two by two.
  const rows: ReactNode[] = [];
  for (let i = 0; i < fields.length; i++) {
    const [a, b] = [fields[i]!, fields[i + 1]];
    if (a.half && b?.half) {
      rows.push(
        <div className="two" key={a.k}>
          {one(a, !i)}
          {one(b, false)}
        </div>,
      );
      i++;
    } else rows.push(one(a, !i));
  }
  return <>{rows}</>;
}

/** One to five. The same press again takes it off. */
function Rate({ label, n, set }: { label: string; n: number; set: (n: number) => void }) {
  const w = useWords().studio;
  return (
    <div className="field">
      <span>{label}</span>
      <div className="seg" role="group" aria-label={label}>
        {[1, 2, 3, 4, 5].map((i) => (
          <button
            key={i}
            type="button"
            aria-pressed={i === n}
            aria-label={w.outOf5(i)}
            onClick={() => set(i === n ? 0 : i)}
          >
            {i}
          </button>
        ))}
      </div>
    </div>
  );
}
/** Any of a few. */
function Some({
  label,
  of,
  all,
  set,
}: {
  label: string;
  of: { value: string; label: string }[];
  all: string[];
  set: (x: string[]) => void;
}) {
  return (
    <div className="field">
      <span>{label}</span>
      <div className="seg" role="group" aria-label={label}>
        {of.map((o) => (
          <button
            key={o.value}
            type="button"
            aria-pressed={all.includes(o.value)}
            onClick={() =>
              set(all.includes(o.value) ? all.filter((y) => y !== o.value) : [...all, o.value])
            }
          >
            {o.label}
          </button>
        ))}
      </div>
    </div>
  );
}
function Tags({
  label,
  hint,
  bad,
  all,
  set,
}: {
  label: string;
  hint?: string;
  bad?: string;
  all: string[];
  set: (x: string[]) => void;
}) {
  const w = useWords().studio;
  const [text, setText] = useState("");
  const add = () => {
    const t = text.trim();
    if (t && !all.includes(t)) set([...all, t]);
    setText("");
  };
  return (
    <div className="field">
      <span>{label}</span>
      {all.length > 0 && (
        <div className="w-names">
          {all.map((x) => (
            <span key={x}>
              <bdi>{x}</bdi>
              <button
                type="button"
                aria-label={w.removeIt(x)}
                onClick={() => set(all.filter((y) => y !== x))}
              >
                <Icon name="x" />
              </button>
            </span>
          ))}
        </div>
      )}
      <input
        className="input"
        dir="auto"
        aria-label={label}
        placeholder={hint ?? w.tagHint}
        value={text}
        onChange={(e) => setText(e.target.value)}
        onBlur={add}
        onKeyDown={(e) => e.key === "Enter" && (e.preventDefault(), add())}
      />
      {bad && <Bad>{bad}</Bad>}
    </div>
  );
}
/** Days somebody isn't free. One day, or from one to another. */
function Days({ label, all, set }: { label: string; all: Stay[]; set: (x: Stay[]) => void }) {
  const w = useWords().studio;
  const change = (i: number, part: Partial<Stay>) =>
    set(all.map((x, k) => (k === i ? { ...x, ...part } : x)));
  return (
    <div className="field">
      <span>{label}</span>
      {all.map((x, i) => (
        <div className="st-stay" key={i}>
          <input
            className="input"
            type="date"
            aria-label={w.from}
            value={x.from}
            onChange={(e) =>
              change(i, { from: e.target.value, to: x.to < e.target.value ? e.target.value : x.to })
            }
          />
          <input
            className="input"
            type="date"
            aria-label={w.to}
            min={x.from}
            value={x.to}
            onChange={(e) => change(i, { to: e.target.value })}
          />
          <input
            className="input"
            dir="auto"
            aria-label={w.why}
            placeholder={w.why}
            maxLength={200}
            value={x.why ?? ""}
            onChange={(e) => change(i, { why: e.target.value })}
          />
          <button
            type="button"
            className="ib"
            aria-label={w.removeIt(x.from)}
            onClick={() => set(all.filter((_, k) => k !== i))}
          >
            <Icon name="x" />
          </button>
        </div>
      ))}
      <span>
        <Button onClick={() => set([...all, { from: "", to: "" }])}>{w.addDays}</Button>
      </span>
    </div>
  );
}

/** A window to write something down or change it. It says what is missing, and what was done can be taken back. */
export function ThingWindow({
  title,
  kind,
  thing,
  id,
  start,
  fields,
  name = "name",
  fixed,
  toast = "saved",
  only,
  children,
  onClose,
  onSaved,
}: {
  title: string;
  kind: string;
  thing?: Thing;
  /** For a new one, when something already belongs to it. */
  id?: string;
  start?: Values;
  fields: F[] | ((x: Values) => F[]);
  /** The field it is known by. */
  name?: string;
  /** What goes with it and isn't asked. */
  fixed?: (x: Values) => Values;
  toast?: string;
  /** There is one of them, so it can't be set aside. */
  only?: boolean;
  children?: ReactNode | ((x: Values, set: (part: Values) => void) => ReactNode);
  onClose: () => void;
  onSaved?: (id: string) => void;
}) {
  const { store } = useApp();
  const w = useWords().studio;
  const [x, setX] = useState<Values>(() => ({ ...start, ...thing }));
  const [bad, setBad] = useState<{ bad: string; why: string } | null>(null);
  const set = (part: Values) => (setX((now) => ({ ...now, ...part })), setBad(null));
  const list = typeof fields === "function" ? fields(x) : fields;
  const save = (e: FormEvent) => {
    e.preventDefault();
    const stays = list.filter((f) => f.type === "days").map((f) => f.k);
    // A row nobody filled in is no row.
    const clean = { ...x };
    for (const k of stays) clean[k] = ((x[k] as Stay[]) ?? []).filter((s) => s.from);
    const got = readFields(list, clean, w.bad);
    if ("bad" in got) return setBad(got);
    const data = { ...got.data, ...fixed?.(clean) };
    const made = putThing(
      store,
      { id: thing?.id ?? id, kind, was: thing, data },
      toast,
      text(data[name]),
    );
    onClose();
    onSaved?.(made);
  };
  return (
    <Window title={title} onClose={onClose}>
      <form className="sd-form" onSubmit={save}>
        <Fields fields={list} x={x} set={set} bad={bad} />
        {typeof children === "function" ? children(x, set) : children}
        <div className="win-end">
          {thing && !only && (
            <Button
              look="quiet"
              onClick={() => {
                dropThing(store, thing, text((thing as unknown as Values)[name]));
                onClose();
              }}
            >
              {w.setAside}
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
