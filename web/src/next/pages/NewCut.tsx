import { useEffect, useRef, useState, type FormEvent } from "react";
import type { FullReel, Kept, Shown } from "../data/types";
import { Stopped } from "../data/upload";
import { useApp } from "../base/context";
import { Drop } from "../base/Drop";
import { Bad, Button, Field, IconButton } from "../base/pieces";
import { Picture, lengthOf } from "../base/film";
import { useWords } from "../words";
import { useNo } from "./no";

const VIDEO = /^video\/(mp4|quicktime|webm)$/;
const PICTURE = /^image\/(jpeg|png|webp)$/;

/** The next version: its files, a word on what moved, and it goes to the client or to the team. */
export function NewCut({
  reel,
  before,
  may,
  onShown,
}: {
  reel: FullReel;
  /** What there is now: the next version starts from it. */
  before?: Shown;
  may: boolean;
  onShown: () => void;
}) {
  const { store } = useApp();
  const w = useWords();
  const c = w.cut;
  const r = w.review;
  const no = useNo();
  const set = reel.kind !== "reel" && !before?.file;
  const [a, setA] = useState<File | null>(null);
  const [b, setB] = useState<File | null>(null);
  const [two, setTwo] = useState(false);
  const [pics, setPics] = useState<Pic[]>(() =>
    (before?.files ?? []).map((kept) => ({ kept, id: kept.id })),
  );
  const [changed, setChanged] = useState("");
  const [bad, setBad] = useState("");
  const [busy, setBusy] = useState(false);
  const hooks = two || !!before?.b;
  const moved = pics.map((p) => p.id).join() !== (before?.files ?? []).map((f) => f.id).join();
  const some = set ? moved && pics.length > 0 : !!a || !!b;

  const take = (f: File, put: (f: File) => void) => {
    if (busy) return;
    if (!VIDEO.test(f.type)) return setBad(c.onlyVideo);
    setBad("");
    put(f);
  };
  const film = async (f: File | null, kept?: { file?: string | null; seconds?: number | null }) => {
    if (!f) return kept?.file ? { file: kept.file, seconds: kept.seconds ?? null } : null;
    const seconds = await lengthOf(f);
    return { file: `files/${await store.uploads.send("preview", reel.id, f)}`, seconds };
  };
  async function made(): Promise<Shown | null> {
    if (set) {
      const files: Kept[] = [];
      // What has gone up stays up: a second try sends only what is missing.
      for (const p of pics) {
        const kept = p.kept ?? {
          id: await store.uploads.send("preview", reel.id, p.file!),
          ...{ name: p.file!.name, size: p.file!.size, type: p.file!.type },
        };
        setPics((now) => now.map((x) => (x.id === p.id ? { ...x, kept } : x)));
        files.push(kept);
      }
      return { files, changed: changed.trim() };
    }
    const first = await film(a, before);
    if (!first) return null;
    const second = hooks ? await film(b, before?.b) : null;
    return { ...first, changed: changed.trim(), ...(second && { b: second }) };
  }
  async function send(what: "send" | "cut_try", e?: FormEvent) {
    e?.preventDefault();
    if (!some) return setBad(set ? r.needsSet : c.needsFile);
    setBusy(true);
    setBad("");
    try {
      const content = await made();
      if (!content) setBad(c.needsFile);
      else {
        await store.press(what, reel.id, { content }).answer;
        if (what === "cut_try") {
          store.say("cut_shown");
          onShown();
        }
        setA(null);
        setB(null);
        setChanged("");
      }
    } catch (error) {
      setBad(error instanceof Stopped ? w.files.stopped : no(error));
    }
    setBusy(false);
  }
  const VIDEOS = "video/mp4,video/quicktime,video/webm";
  return (
    <form className="cut-new" onSubmit={(e) => void send(may ? "send" : "cut_try", e)}>
      {set ? (
        <Pics
          kind={reel.kind}
          pics={pics}
          busy={busy}
          onChange={(next) => (setBad(""), setPics(next))}
          onBad={() => setBad(w.files.bad)}
        />
      ) : (
        <>
          <Drop
            label={a ? a.name : hooks ? r.dropA : before ? c.dropNext : c.drop}
            lead={a ? w.offer.another : hooks && before?.b ? r.stays : c.dropLead}
            input={c.choose}
            accept={VIDEOS}
            full={!!a || hooks}
            onFiles={([f]) => take(f!, setA)}
          />
          {hooks && (
            <Drop
              label={b ? b.name : r.dropB}
              lead={b ? w.offer.another : before?.b ? r.stays : c.dropLead}
              input={r.fileB}
              accept={VIDEOS}
              full
              onFiles={([f]) => take(f!, setB)}
            />
          )}
          {a && !hooks && (
            <Button look="quiet" onClick={() => setTwo(true)}>
              {r.second}
            </Button>
          )}
        </>
      )}
      {some && (
        <>
          {before && (
            <Field
              label={c.changed}
              value={changed}
              maxLength={500}
              onChange={(e) => setChanged(e.target.value)}
            />
          )}
          <Button look="main" type="submit" disabled={busy}>
            {busy ? w.files.sending : may ? c.send : w.post.look}
          </Button>
          {may && reel.stand !== "sent" && (
            <Button disabled={busy} onClick={() => void send("cut_try")}>
              {w.post.look}
            </Button>
          )}
        </>
      )}
      {bad && <Bad>{bad}</Bad>}
    </form>
  );
}

interface Pic {
  id: string;
  file?: File;
  /** It is there already. */
  kept?: Kept;
}
/** The pictures of a set, in their order. Each can move, be changed for another, or go. */
function Pics({
  kind,
  pics,
  busy,
  onChange,
  onBad,
}: {
  kind: FullReel["kind"];
  pics: Pic[];
  busy: boolean;
  onChange: (next: Pic[]) => void;
  onBad: () => void;
}) {
  const w = useWords();
  const r = w.review;
  const swap = useRef<HTMLInputElement>(null);
  const at = useRef(0);
  const fresh = (file: File): Pic => ({ id: crypto.randomUUID(), file });
  const good = (files: File[]) => {
    if (busy) return false;
    const ok = files.every((f) => PICTURE.test(f.type));
    if (!ok) onBad();
    return ok;
  };
  const move = (i: number, by: number) => {
    const next = [...pics];
    next.splice(i + by, 0, ...next.splice(i, 1));
    onChange(next);
  };
  return (
    <>
      <input
        ref={swap}
        type="file"
        hidden
        aria-label={r.swap(at.current + 1)}
        accept="image/jpeg,image/png,image/webp"
        onChange={(e) => {
          const f = e.target.files?.[0];
          e.target.value = "";
          if (f && good([f])) onChange(pics.map((p, i) => (i === at.current ? fresh(f) : p)));
        }}
      />
      {pics.length > 0 && (
        <ol className="set">
          {pics.map((p, i) => (
            <li key={p.id}>
              <button
                type="button"
                className="set-pic"
                aria-label={r.swap(i + 1)}
                disabled={busy}
                onClick={() => {
                  at.current = i;
                  swap.current?.click();
                }}
              >
                {p.file ? (
                  <Local file={p.file} />
                ) : (
                  <Picture file={`files/${p.kept!.id}`} name="" />
                )}
              </button>
              <span className="set-by">
                <IconButton
                  icon="left"
                  label={r.earlier(i + 1)}
                  disabled={busy || i === 0}
                  onClick={() => move(i, -1)}
                />
                <span className="mt">{i + 1}</span>
                <IconButton
                  icon="right"
                  label={r.later(i + 1)}
                  disabled={busy || i === pics.length - 1}
                  onClick={() => move(i, 1)}
                />
                <IconButton
                  icon="x"
                  label={r.out(i + 1)}
                  disabled={busy}
                  onClick={() => onChange(pics.filter((x) => x !== p))}
                />
              </span>
            </li>
          ))}
        </ol>
      )}
      <Drop
        label={pics.length ? r.dropMore : r.dropSet[kind]}
        lead={r.dropLead}
        input={r.chooseSet}
        accept="image/jpeg,image/png,image/webp"
        many
        full={pics.length > 0}
        onFiles={(files) => {
          // Chosen together, they come in the order of their names: 1, 2, 10.
          const sorted = [...files].sort((x, y) =>
            x.name.localeCompare(y.name, undefined, { numeric: true }),
          );
          if (good(sorted)) onChange([...pics, ...sorted.map(fresh)]);
        }}
      />
    </>
  );
}
function Local({ file }: { file: File }) {
  const [src, setSrc] = useState("");
  useEffect(() => {
    if (typeof URL.createObjectURL !== "function") return;
    const url = URL.createObjectURL(file);
    setSrc(url);
    return () => URL.revokeObjectURL(url);
  }, [file]);
  return src ? <img src={src} alt="" /> : <span className="blank" />;
}
