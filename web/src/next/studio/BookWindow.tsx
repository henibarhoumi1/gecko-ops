import { useRef, useState } from "react";
import { Link } from "react-router-dom";
import { useApp } from "../base/context";
import { Picture } from "../base/film";
import { light, square } from "../base/photo";
import { Bad, Button, IconButton, Said } from "../base/pieces";
import { Stopped } from "../data/upload";
import { here } from "../day/day";
import { digits } from "../leads/leads";
import { useNo } from "../pages/no";
import { calendarDay, monthName, useLang, useWords } from "../words";
import {
  AGE,
  CRAFT,
  GENDER,
  HAS,
  IS,
  PAGES,
  SPEAKS,
  STAND,
  START,
  TYPE,
  isOn,
  twin,
  worked,
} from "./cast";
import { ThingWindow, type F, type Values } from "./Fields";
import { PER, putThing, type Book, type BookThing } from "./things";

type Kind = BookThing["kind"];

const picks = (keys: readonly string[], names: object) =>
  keys.map((value) => ({ value, label: (names as Record<string, string>)[value]! }));

/** What is written down about somebody, a place, or gear. What doesn't concern them isn't asked. */
function useBookFields(book: Book, kind: Kind) {
  const w = useWords().book;
  const c = useWords().cast;
  const f = w.field;
  const g = c.field;
  return (x: Values): F[] => {
    const price: F[] = [
      { k: "price", label: f.price, type: "num", half: true },
      {
        ...{ k: "per", label: f.per, type: "pick", half: true, none: "" },
        of: PER.map((p) => ({ value: p, label: w.per[p] })),
      },
    ];
    const role: F = { k: "role", label: f.role[kind], hint: f.roleHint[kind], max: 120 };
    const end: F[] = [
      { k: "rating", label: f.rating, type: "rate" },
      { k: "note", label: f.note, type: "area" },
    ];
    const name: F = { k: "name", label: f.name, need: true, max: 120 };
    if (kind === "gear") {
      const houses = book.items.filter((y) => y.type === "rental");
      return [
        ...[name, role],
        ...(houses.length
          ? [
              {
                ...{ k: "house", label: g.house, type: "pick" as const, none: g.houseNone },
                of: houses.map((h) => ({ value: h.id, label: h.name })),
              },
            ]
          : []),
        ...(x.house ? [] : [{ k: "from", label: f.from, hint: f.fromHint, max: 120 }]),
        { k: "phone", label: f.phone, type: "tel", half: true, max: 60 },
        { k: "count", label: f.count, type: "int", half: true },
        ...price,
        { k: "link", label: f.link, type: "link" },
        ...end,
      ];
    }
    const stand: F = {
      ...{ k: "stand", label: g.stand, type: "pick", none: "" },
      of: picks(STAND, c.stand),
    };
    const works: F = { k: "works", label: g.works, type: "urls", hint: g.worksHint };
    const after: F[] = [
      { k: "ig", label: f.ig, max: 160, half: true },
      { k: "city", label: f.city, max: 80, half: true },
      ...price,
      ...[works, stand],
      { k: "busy", label: f.busy, type: "days" },
      { k: "tags", label: f.tags, type: "tags" },
      ...end,
    ];
    if (kind === "place")
      return [
        name,
        { k: "type", label: c.facet.type, type: "pick", none: "", of: picks(TYPE, c.type) },
        role,
        { k: "address", label: f.address, max: 400 },
        { k: "map", label: f.map, type: "link" },
        { k: "contact", label: f.contact, max: 120, half: true },
        { k: "phone", label: f.phone, type: "tel", max: 60, half: true },
        { k: "has", label: c.facet.has, type: "some", of: picks(HAS, c.has) },
        { k: "light", label: f.light, hint: f.lightHint, max: 400 },
        { k: "size", label: g.size, max: 60, half: true },
        { k: "hours", label: g.hours, max: 120, half: true },
        { k: "rules", label: g.rules, hint: g.rulesHint, type: "area", rows: 2, max: 1000 },
        ...after,
      ];
    const is = (x.is as string[] | undefined) ?? [];
    const seen = !is.length || is.some((i) => i !== "crew");
    const face: F[] = [
      { k: "gender", label: c.facet.gender, type: "choice", of: picks(GENDER, c.gender) },
      { k: "age", label: c.facet.age, type: "pick", none: "", of: picks(AGE, c.age) },
      { k: "speaks", label: c.facet.speaks, type: "some", of: picks(SPEAKS, c.speaks) },
    ];
    const body: F[] = [
      { k: "height", label: g.height, type: "int", half: true },
      { k: "sizes", label: g.sizes, max: 60, half: true },
    ];
    const creator: F[] = [
      { k: "reach", label: g.reach, type: "int", half: true },
      { k: "rights", label: g.rights, hint: g.rightsHint, max: 300, half: true },
    ];
    return [
      name,
      { k: "is", label: c.facet.is, type: "some", of: picks(IS, c.is) },
      ...(seen ? face : []),
      ...(is.includes("crew")
        ? [{ k: "craft", label: c.facet.craft, type: "some" as const, of: picks(CRAFT, c.craft) }]
        : []),
      role,
      { k: "phone", label: f.phone, type: "tel", max: 60, half: true },
      { k: "email", label: f.email, type: "email", max: 160, half: true },
      ...(is.includes("model") || is.includes("actor") ? body : []),
      ...(is.includes("ugc") ? creator : []),
      ...after,
    ];
  };
}

/** WhatsApp for a number somebody gave. */
export const writeOn = (phone: string) => `https://wa.me/${digits(phone)}`;

export function BookWindow({
  book,
  start,
  thing,
  onOpen,
  onClose,
}: {
  book: Book;
  /** What a new one is already known to be. */
  start?: Partial<BookThing>;
  thing?: BookThing;
  /** Somebody who is in the book already. */
  onOpen: (id: string) => void;
  onClose: () => void;
}) {
  const w = useWords().book;
  const c = useWords().cast;
  const lang = useLang();
  const kind = thing?.kind ?? start?.kind ?? "person";
  const fields = useBookFields(book, kind);
  // Photos belong to it before it is written down for the first time.
  const [id] = useState(() => thing?.id ?? crypto.randomUUID());
  const page = PAGES.find((p) => isOn(p, { ...START.models, ...start, kind } as BookThing))!;
  const shoots = book.shoots.filter((s) => s.who === id && s.day >= book.today);
  const before = thing ? worked(book, thing) : [];
  return (
    <ThingWindow
      title={thing ? w.edit[kind] : start?.type === "rental" ? c.addHouse : c.add[page]}
      kind={kind}
      thing={thing}
      id={id}
      start={start as Values}
      fields={fields}
      fixed={(x) => ({ photo: x.photo, photos: x.photos, pic: x.photo ? null : x.pic })}
      onClose={onClose}
    >
      {(x, set) => {
        const same = twin(book.items, x as Partial<BookThing>, id);
        return (
          <>
            {same && (
              <p className="bk-twin" role="status">
                <Said>{c.twin(same.name)}</Said>{" "}
                <Button onClick={() => onOpen(same.id)}>{c.twinOpen}</Button>
              </p>
            )}
            <Photos on={id} x={x} set={set} />
            {before.length > 0 && (
              <p className="mt">
                {c.shoots(before.length)}, {c.last(calendarDay(before.at(-1)!.day, lang, true))}
              </p>
            )}
            {shoots.length > 0 && (
              <div className="field">
                <span>{w.shoots}</span>
                <ul>
                  {shoots.map((s) => (
                    <li key={s.shoot}>
                      <Link to={`/shoots/${s.shoot}`}>{calendarDay(s.day, lang)}</Link>
                    </li>
                  ))}
                </ul>
              </div>
            )}
            {thing && kind !== "gear" && <Send x={thing} taken={shoots.map((s) => s.shoot)} />}
          </>
        );
      }}
    </ThingWindow>
  );
}

/** From their card onto a shoot, or in front of a client. */
function Send({ x, taken }: { x: BookThing; taken: string[] }) {
  const { store } = useApp();
  const all = useWords();
  const w = all.cast;
  const lang = useLang();
  const home = store.home()!;
  const brand = (b: string) => home.brands.find((y) => y.id === b)?.name ?? "";
  const days = (home.days ?? []).filter(
    (d) => d.state !== "wrapped" && d.day >= here() && !taken.includes(d.id),
  );
  const put = (day: string) => {
    const role = x.role || (x.is ?? []).map((i) => (w.is as Record<string, string>)[i]).join(", ");
    const id = crypto.randomUUID();
    const press = store.press("day_thing", day, {
      ...{ id, kind: "who", name: x.name, book: x.id },
      ...{ role: role || undefined, phone: x.phone },
    });
    store.say("cast.onShoot", x.name, () => void store.press("undo", press.id, { day }));
  };
  const ask = (month: string) => {
    const m = home.months.find((y) => y.id === month)!;
    const data = { who: x.id, words: "", month, brand: m.brand };
    putThing(store, { kind: "ask", data }, "asked", x.name);
  };
  return (
    <div className="two">
      {x.kind === "person" && (
        <label className="field">
          <span>{w.toShoot}</span>
          <select
            className="input"
            value=""
            disabled={!days.length}
            onChange={(e) => e.target.value && put(e.target.value)}
          >
            <option value="">{days.length ? w.pickDay : w.toShootNone}</option>
            {days.map((d) => (
              <option key={d.id} value={d.id}>
                {[calendarDay(d.day, lang), d.title || d.brands.map(brand).join(", ")].join(", ")}
              </option>
            ))}
          </select>
        </label>
      )}
      <label className="field">
        <span>{w.toClient}</span>
        <select
          className="input"
          value=""
          disabled={!home.months.length}
          onChange={(e) => e.target.value && ask(e.target.value)}
        >
          <option value="">{w.pickMonth}</option>
          {home.months.map((m) => (
            <option key={m.id} value={m.id}>
              {brand(m.brand)}, {monthName(m.name, lang, true)}
            </option>
          ))}
        </select>
      </label>
    </div>
  );
}

/** The full pictures, and the small one everybody sees first. */
function Photos({ on, x, set }: { on: string; x: Values; set: (part: Values) => void }) {
  const { store } = useApp();
  const all = useWords();
  const w = all.book;
  const no = useNo();
  const pick = useRef<HTMLInputElement>(null);
  const [bad, setBad] = useState("");
  const [busy, setBusy] = useState(false);
  const photos = (x.photos as string[] | undefined) ?? [];
  const add = async (files: File[]) => {
    setBad("");
    setBusy(true);
    let now = photos;
    let first = x.photo as string | undefined;
    try {
      for (const f of files) {
        const small = await square(f).catch(() => null);
        if (!small) {
          setBad(w.photoNot);
          continue;
        }
        const id = await store.uploads.send("photo", on, await light(f));
        now = [...now, id];
        first ??= small;
        set({ photos: now, photo: first });
      }
    } catch (e) {
      setBad(e instanceof Stopped ? all.files.stopped : no(e));
    }
    setBusy(false);
  };
  /** The small one is made again from the picture that comes first. */
  const lead = async (id: string) => {
    const rest = photos.filter((p) => p !== id);
    set({ photos: [id, ...rest] });
    try {
      const blob = await (await fetch(await store.wire.watch(`files/${id}`))).blob();
      set({ photo: await square(new File([blob], "photo.jpg", { type: blob.type })) });
    } catch {
      // the order is kept, and the small one stays as it was
    }
  };
  return (
    <div className="field">
      <span>{w.photos}</span>
      {photos.length > 0 && (
        <ul className="bk-photos">
          {photos.map((id, i) => (
            <li key={id}>
              <Picture file={`files/${id}`} name={String(x.name ?? "")} />
              <span>
                {i > 0 && (
                  <IconButton icon="left" label={w.photoFirst} onClick={() => void lead(id)} />
                )}
                <IconButton
                  icon="x"
                  label={all.studio.removeIt(`${i + 1}`)}
                  onClick={() => {
                    const rest = photos.filter((p) => p !== id);
                    set({ photos: rest, ...(!rest.length && { photo: null }) });
                  }}
                />
              </span>
            </li>
          ))}
        </ul>
      )}
      <input
        ref={pick}
        type="file"
        accept="image/*"
        multiple
        hidden
        aria-label={w.addPhotos}
        onChange={(e) => {
          const files = [...(e.target.files ?? [])];
          e.target.value = "";
          if (files.length) void add(files);
        }}
      />
      <span>
        <Button disabled={busy} onClick={() => pick.current?.click()}>
          {w.addPhotos}
        </Button>
      </span>
      {bad && <Bad>{bad}</Bad>}
    </div>
  );
}
