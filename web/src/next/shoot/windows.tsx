import { useState, type FormEvent } from "react";
import { useApp } from "../base/context";
import { Bad, Button, Choice, Field, Said, Tick, Window } from "../base/pieces";
import { dinars } from "../offer/address";
import { takenOn, useList, type Book } from "../studio/things";
import { LENSES, LIGHTS } from "../write/formats";
import { monthName, useLang, useWords } from "../words";
import type { Day, Thing, ThingKind } from "./day";
import { dayPress, dropThing, nextPos, putThing } from "./use";

type Shut = { onClose: () => void };
const TEXTS = ["title", "day", "at", "until", "place", "address", "map", "note"] as const;

/** The day itself: when, where, and what is good to know. Without a day, it plans a new one. */
export function FactsWindow({
  day,
  onClose,
  onMade,
}: Shut & { day?: Day; onMade?: (id: string) => void }) {
  const { store, list } = useList<Book>("book");
  const words = useWords();
  const w = words.shoots;
  const places = list?.items.filter((p) => p.kind === "place") ?? [];
  const [x, setX] = useState(
    () =>
      Object.fromEntries(TEXTS.map((k) => [k, day?.[k] ?? ""])) as Record<
        (typeof TEXTS)[number],
        string
      >,
  );
  const [bad, setBad] = useState<"day" | "map" | null>(null);
  /** A place from the book brings its address and its map. */
  const put = (k: (typeof TEXTS)[number], v: string) => {
    const p = k === "place" && places.find((y) => y.name === v);
    setX({ ...x, [k]: v, ...(p && { address: p.address ?? "", map: p.map ?? "" }) });
  };
  const field = (k: (typeof TEXTS)[number], more: object = {}) => ({
    value: x[k],
    onChange: (e: { target: { value: string } }) => {
      put(k, e.target.value);
      setBad(null);
    },
    ...more,
  });
  const known = places.find((p) => p.name === x.place);
  // On the day itself, a place is taken by this very shoot.
  const same = day?.day === x.day && day?.place === x.place;
  const taken = known && x.day && !same && takenOn(list!, known, x.day) ? known.name : "";
  const save = (e: FormEvent) => {
    e.preventDefault();
    if (!x.day) return setBad("day");
    if (x.map.trim() && !/^https:\/\/[^\s"<>]+$/.test(x.map.trim())) return setBad("map");
    const data = Object.fromEntries(
      TEXTS.map((k) => [k, x[k].trim() || (k === "at" || k === "until" ? null : "")]),
    );
    const id = day?.id ?? crypto.randomUUID();
    const before = day && Object.fromEntries(TEXTS.map((k) => [k, day[k]]));
    dayPress(
      store,
      id,
      "day",
      data,
      before ? { what: "day", data: before } : { what: "day_drop", data: {} },
      "saved",
    );
    onClose();
    if (!day) onMade?.(id);
  };
  return (
    <Window title={day ? w.facts : w.new} onClose={onClose}>
      <form className="sd-form" onSubmit={save}>
        {!day && <p className="mt">{w.newLead}</p>}
        <Field
          label={w.day}
          type="date"
          bad={bad === "day" ? w.needsDay : ""}
          data-first
          {...field("day")}
        />
        <div className="two">
          <Field label={w.from} type="time" {...field("at")} />
          <Field label={w.until} type="time" {...field("until")} />
        </div>
        <Field label={w.name} maxLength={120} placeholder={w.namePlace} {...field("title")} />
        <Field label={w.place} maxLength={200} list="sd-places" {...field("place")} />
        <datalist id="sd-places">
          {places.map((p) => (
            <option key={p.id} value={p.name} />
          ))}
        </datalist>
        {taken && (
          <p className="sd-warn" role="status">
            {words.book.busyWarn(taken)}
          </p>
        )}
        <Field label={w.address} maxLength={400} {...field("address")} />
        <Field
          label={w.map}
          type="url"
          maxLength={1000}
          placeholder="https://"
          bad={bad === "map" ? w.mapBad : ""}
          {...field("map")}
        />
        <label className="field">
          <span>{w.note}</span>
          <textarea
            className="input"
            dir="auto"
            rows={3}
            maxLength={4000}
            placeholder={w.notePlace}
            {...field("note")}
          />
        </label>
        <div className="win-end">
          <Button look="main" type="submit">
            {w.save}
          </Button>
        </div>
      </form>
    </Window>
  );
}

/** Which reels are filmed that day, from any brand. */
export function ReelsWindow({ day, onClose }: Shut & { day: Day }) {
  const { store } = useApp();
  const all = useWords();
  const w = all.shoots;
  const lang = useLang();
  const home = store.home()!;
  const now = day.script.map((r) => r.id);
  const [ids, setIds] = useState(now);
  const months = home.months
    .map((m) => ({
      m,
      reels: m.reels.filter(
        (r) =>
          r.kind !== "carousel" &&
          (now.includes(r.id) || ["idea", "script", "shoot"].includes(r.step)),
      ),
    }))
    .filter((x) => x.reels.length);
  const save = () => {
    if (ids.join() !== now.join())
      dayPress(
        store,
        day.id,
        "day_reels",
        { reels: ids },
        { what: "day_reels", data: { reels: now } },
        "saved",
      );
    onClose();
  };
  return (
    <Window title={w.pick} onClose={onClose}>
      <p className="mt">{months.length ? w.pickLead : w.pickNone}</p>
      {months.map(({ m, reels }) => (
        <fieldset className="bare sd-pick" key={m.id}>
          <legend className="h2">
            <bdi>{home.brands.find((b) => b.id === m.brand)?.name}</bdi>,{" "}
            {monthName(m.name, lang, true)}
          </legend>
          {reels.map((r) => (
            <label className="tick" key={r.id}>
              <input
                type="checkbox"
                checked={ids.includes(r.id)}
                onChange={(e) =>
                  setIds(e.target.checked ? [...ids, r.id] : ids.filter((x) => x !== r.id))
                }
              />
              <span>
                <Said>{r.title.trim() || all.month.untitled}</Said>
                {(r.step === "idea" || r.step === "script") && (
                  <span className="mt"> {w.noYes}</span>
                )}
              </span>
            </label>
          ))}
        </fieldset>
      ))}
      <div className="win-end sd-stick">
        <Button look="main" onClick={save}>
          {w.pickDone(ids.length)}
        </Button>
      </div>
    </Window>
  );
}

/** One thing of the day: somebody, an hour, gear, what to bring, a shot or a cost. */
export function ThingWindow({
  day,
  kind,
  thing,
  onClose,
}: Shut & { day: Day; kind: ThingKind; thing?: Thing }) {
  const { store, list } = useList<Book>("book");
  const lang = useLang();
  const [paid, setPaid] = useState(true);
  const all = useWords();
  const w = all.shoots;
  const f = w.field;
  const home = store.home()!;
  const [x, setX] = useState<Partial<Thing>>(() => thing ?? { what: "broll" });
  const [amount, setAmount] = useState(thing?.amount !== undefined ? String(thing.amount) : "");
  const [bad, setBad] = useState("");
  const set = (part: Partial<Thing>) => (setX({ ...x, ...part }), setBad(""));
  const people = list?.items.filter((p) => p.kind === "person") ?? [];
  const who = people.find((p) => p.id === x.book);
  const fromBook = (id: string) => {
    const p = people.find((y) => y.id === id);
    set({ book: p?.id, name: p?.name ?? "", role: p?.role ?? "", phone: p?.phone ?? "" });
  };
  const text = (
    k: "name" | "role" | "phone" | "text" | "where" | "label" | "at",
    label: string,
    more: object = {},
  ) => (
    <Field
      label={label}
      maxLength={500}
      value={x[k] ?? ""}
      onChange={(e) => set({ [k]: e.target.value })}
      {...more}
    />
  );
  const save = (e: FormEvent) => {
    e.preventDefault();
    const main =
      kind === "who" ? x.name : kind === "cost" ? x.label : kind === "slot" ? x.at : x.text;
    if (!main?.trim()) return setBad("words");
    const n = Number(amount.replace(/\s/g, "").replace(",", "."));
    if (kind === "cost" && (!amount.trim() || !(n >= 0) || n > 1_000_000)) return setBad("amount");
    const said = Object.fromEntries(
      Object.entries(x).map(([k, v]) => [k, typeof v === "string" ? v.trim() : v]),
    );
    const made: Partial<Thing> = {
      ...said,
      ...{ id: thing?.id ?? crypto.randomUUID(), kind, brand: x.brand || null },
      ...{ pos: thing?.pos ?? nextPos(day, kind), at: x.at || null },
      ...(kind === "cost" && { amount: n }),
      ...(kind !== "shot" && { what: undefined }),
    };
    putThing(store, day.id, made, thing);
    if (kind === "who" && !thing && who?.price && paid) {
      const cost = { label: who.name, amount: who.price, pos: nextPos(day, "cost"), brand: null };
      const id = crypto.randomUUID();
      putThing(store, day.id, { id, kind: "cost", ...cost }, undefined, false);
    }
    onClose();
  };
  const brands = (label: string, none: string) => (
    <label className="field">
      <span>{label}</span>
      <select
        className="input"
        value={x.brand ?? ""}
        onChange={(e) => set({ brand: e.target.value || null })}
      >
        <option value="">{none}</option>
        {day.brands.map((b) => (
          <option key={b} value={b}>
            {home.brands.find((y) => y.id === b)?.name}
          </option>
        ))}
      </select>
    </label>
  );
  const needs = bad === "words" ? f.words : "";
  return (
    <Window
      title={kind === "cost" ? w.addCost : kind === "shot" ? w.addShot : w.add[kind]}
      onClose={onClose}
    >
      <form className="sd-form" onSubmit={save}>
        {kind === "who" && (
          <>
            {!thing && people.length > 0 && (
              <label className="field">
                <span>{all.book.pickFrom}</span>
                <select
                  className="input"
                  value={x.book ?? ""}
                  onChange={(e) => fromBook(e.target.value)}
                >
                  <option value="">{all.book.pickNone}</option>
                  {people.map((p) => (
                    <option key={p.id} value={p.id}>
                      {p.role ? `${p.name}, ${p.role}` : p.name}
                    </option>
                  ))}
                </select>
              </label>
            )}
            {who && takenOn(list!, who, day.day) && !thing && (
              <p className="sd-warn" role="status">
                {all.book.busyWarn(who.name)}
              </p>
            )}
            {text("name", f.name, { "data-first": true, bad: needs })}
            {text("role", f.role)}
            <div className="two">
              {text("phone", f.phone, { type: "tel" })}
              {text("at", f.at, { type: "time" })}
            </div>
            <Tick label={f.show} on={!!x.show} onSet={(show) => set({ show })} />
            {!thing && !!who?.price && (
              <Tick label={all.book.alsoCost(dinars(who.price, lang))} on={paid} onSet={setPaid} />
            )}
          </>
        )}
        {kind === "slot" && (
          <>
            {text("at", f.at, { type: "time", "data-first": true, bad: needs })}
            {text("text", f.slot)}
            {brands(f.brand, f.brandAll)}
          </>
        )}
        {(kind === "gear" || kind === "bring") && (
          <>
            {text("text", f[kind], { "data-first": true, bad: needs })}
            {kind === "bring" && brands(f.brand, f.brandAll)}
          </>
        )}
        {kind === "cost" && (
          <>
            {text("label", f.label, { "data-first": true, bad: needs })}
            <Field
              label={f.amount}
              inputMode="decimal"
              value={amount}
              bad={bad === "amount" ? f.amountBad : ""}
              onChange={(e) => (setAmount(e.target.value), setBad(""))}
            />
            {brands(f.whose, f.whoseAll)}
          </>
        )}
        {kind === "shot" && (
          <>
            <Choice
              label={f.kind}
              value={x.what!}
              options={(["broll", "photo"] as const).map((v) => ({ value: v, label: w.what[v] }))}
              onPick={(what) => set({ what })}
            />
            {text("text", f.shot, { "data-first": true, bad: needs })}
            {brands(f.brand, f.brandAll)}
            {text("where", f.where)}
            <div className="two">
              <label className="field">
                <span>{f.light}</span>
                <select
                  className="input"
                  value={x.light ?? ""}
                  onChange={(e) => set({ light: e.target.value || undefined })}
                >
                  <option value="">{w.any}</option>
                  {LIGHTS.map((l) => (
                    <option key={l} value={l}>
                      {all.write.light[l]}
                    </option>
                  ))}
                </select>
              </label>
              <label className="field">
                <span>{f.lens}</span>
                <select
                  className="input"
                  value={x.lens ?? ""}
                  onChange={(e) => set({ lens: Number(e.target.value) || undefined })}
                >
                  <option value="">{w.any}</option>
                  {LENSES.map((l) => (
                    <option key={l} value={l}>
                      {all.write.mm(l)}
                    </option>
                  ))}
                </select>
              </label>
            </div>
            <Tick label={f.nice} on={!!x.nice} onSet={(nice) => set({ nice })} />
          </>
        )}
        <div className="win-end">
          {thing && (
            <Button look="quiet" onClick={() => (dropThing(store, day.id, thing), onClose())}>
              {w.remove}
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

/** What was filmed goes to the edit. Reels with a shot missing are left out, unless somebody says otherwise. */
export function WrapWindow({
  day,
  missing,
  onClose,
}: Shut & { day: Day; missing: (reel: string) => number }) {
  const { store } = useApp();
  const all = useWords();
  const w = all.shoots;
  const reels = day.script.filter((r) => ["idea", "script", "shoot"].includes(r.step ?? ""));
  const [ids, setIds] = useState(() => reels.filter((r) => !missing(r.id)).map((r) => r.id));
  const wrap = () => {
    const { state, began, wrapped } = day;
    dayPress(
      store,
      day.id,
      "day_state",
      { state: "wrapped", filmed: ids, at_time: new Date().toISOString() },
      { what: "day_state", data: { state, began, wrapped } },
      "wrapped",
    );
    onClose();
  };
  return (
    <Window title={w.wrapUp} onClose={onClose}>
      {reels.length > 0 && <p className="mt">{w.wrapLead}</p>}
      <div className="sd-form">
        {reels.map((r) => (
          <label className="tick" key={r.id}>
            <input
              type="checkbox"
              checked={ids.includes(r.id)}
              onChange={(e) =>
                setIds(e.target.checked ? [...ids, r.id] : ids.filter((x) => x !== r.id))
              }
            />
            <span>
              <Said>{r.title.trim() || all.month.untitled}</Said>
              {missing(r.id) > 0 && <span className="mt"> {w.wrapMissing(missing(r.id))}</span>}
            </span>
          </label>
        ))}
      </div>
      <div className="win-end">
        <Button look="main" data-first onClick={wrap}>
          {w.wrapGo}
        </Button>
      </div>
    </Window>
  );
}

export function NoteWindow({
  day,
  shot,
  about,
  onClose,
}: Shut & { day: string; shot: string; about: string }) {
  const { store } = useApp();
  const w = useWords().shoots;
  const [text, setText] = useState("");
  const [bad, setBad] = useState(false);
  const save = (e: FormEvent) => {
    e.preventDefault();
    if (!text.trim()) return setBad(true);
    const data = { shot, text: text.trim(), at_time: new Date().toISOString() };
    dayPress(
      store,
      day,
      "shot_note",
      data,
      (id) => ({ what: "shot_note", data: { id, shot, gone: true } }),
      "noteSaved",
    );
    onClose();
  };
  return (
    <Window title={w.toEdit} onClose={onClose}>
      <form className="sd-form" onSubmit={save}>
        <label className="field">
          <span dir="auto">{w.noteFor(about)}</span>
          <textarea
            className="input"
            dir="auto"
            rows={4}
            maxLength={2000}
            data-first
            value={text}
            onChange={(e) => (setText(e.target.value), setBad(false))}
          />
          {bad && <Bad>{w.field.words}</Bad>}
        </label>
        <div className="win-end">
          <Button look="main" type="submit">
            {w.noteAdd}
          </Button>
        </div>
      </form>
    </Window>
  );
}
