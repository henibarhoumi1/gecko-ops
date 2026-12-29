import { useMemo, useRef, useState } from "react";
import { Link } from "react-router-dom";
import { useApp } from "../base/context";
import { Picture } from "../base/film";
import { light, square } from "../base/photo";
import { Bad, Button, IconButton } from "../base/pieces";
import { Stopped } from "../data/upload";
import { digits } from "../leads/leads";
import { useNo } from "../pages/no";
import { calendarDay, useLang, useWords } from "../words";
import { ThingWindow, type F, type Values } from "./Fields";
import { PER, type Book, type BookThing } from "./things";

type Kind = BookThing["kind"];

/** What is written down about somebody, a place, or gear. */
export function useBookFields(kind: Kind): F[] {
  const w = useWords().book;
  const f = w.field;
  return useMemo(() => {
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
    if (kind === "gear")
      return [
        ...[name, role],
        { k: "from", label: f.from, hint: f.fromHint, max: 120 },
        { k: "phone", label: f.phone, type: "tel", half: true, max: 60 },
        { k: "count", label: f.count, type: "int", half: true },
        ...price,
        { k: "link", label: f.link, type: "link" },
        ...end,
      ];
    const place: F[] = [
      { k: "address", label: f.address, max: 400 },
      { k: "map", label: f.map, type: "link" },
      { k: "contact", label: f.contact, max: 120, half: true },
      { k: "phone", label: f.phone, type: "tel", max: 60, half: true },
      { k: "light", label: f.light, hint: f.lightHint, max: 400 },
    ];
    const person: F[] = [
      { k: "phone", label: f.phone, type: "tel", max: 60, half: true },
      { k: "email", label: f.email, type: "email", max: 160, half: true },
    ];
    return [
      ...[name, role],
      ...(kind === "place" ? place : person),
      { k: "ig", label: f.ig, max: 160, half: true },
      { k: "city", label: f.city, max: 80, half: true },
      ...price,
      { k: "busy", label: f.busy, type: "days" },
      { k: "tags", label: f.tags, type: "tags" },
      ...end,
    ];
  }, [kind, f, w]);
}

/** WhatsApp for a number somebody gave. */
export const writeOn = (phone: string) => `https://wa.me/${digits(phone)}`;

export function BookWindow({
  book,
  kind,
  thing,
  onClose,
}: {
  book: Book;
  kind: Kind;
  thing?: BookThing;
  onClose: () => void;
}) {
  const w = useWords().book;
  const lang = useLang();
  const fields = useBookFields(kind);
  // Photos belong to it before it is written down for the first time.
  const [id] = useState(() => thing?.id ?? crypto.randomUUID());
  const shoots = book.shoots.filter((s) => s.who === id && s.day >= book.today);
  return (
    <ThingWindow
      title={thing ? w.edit[kind] : w.add[kind]}
      kind={kind}
      thing={thing}
      id={id}
      fields={fields}
      fixed={(x) => ({ photo: x.photo, photos: x.photos })}
      onClose={onClose}
    >
      {(x, set) => (
        <>
          <Photos on={id} x={x} set={set} />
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
        </>
      )}
    </ThingWindow>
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
