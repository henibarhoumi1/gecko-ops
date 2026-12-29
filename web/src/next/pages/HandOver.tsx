import { useState } from "react";
import type { Final, FullReel, Kept } from "../data/types";
import { Stopped } from "../data/upload";
import { useApp } from "../base/context";
import { Drop } from "../base/Drop";
import { fileName, keepFile } from "../base/keep";
import { Bad, Button, Field, IconButton } from "../base/pieces";
import { useWords } from "../words";
import { useNo } from "./no";

const PICTURE = /^image\/(jpeg|png|webp)$/;
interface Clean {
  id: string;
  file?: File;
  /** Handed over before: it is there already. */
  kept?: Kept;
  name: string;
}

/** They said yes. The clean files go to the client from here, and the balance opens them. */
export function HandOver({ reel, brand }: { reel: FullReel; brand: string }) {
  const { store } = useApp();
  const w = useWords();
  const [again, setAgain] = useState(false);
  if (reel.final && !again)
    return (
      <div className="cut-new">
        <p className="mt">{w.cut.handed}</p>
        <Handed final={reel.final} />
        <div className="w-row">
          <Button onClick={() => store.press("posted", reel.id)}>{w.cut.online}</Button>
          <Button look="quiet" onClick={() => setAgain(true)}>
            {w.files.again}
          </Button>
        </div>
      </div>
    );
  return <Giving reel={reel} brand={brand} onDone={() => setAgain(false)} />;
}

function Giving({ reel, brand, onDone }: { reel: FullReel; brand: string; onDone: () => void }) {
  const { store } = useApp();
  const w = useWords();
  const c = w.cut;
  const f = w.files;
  const no = useNo();
  const before = reel.final ?? {};
  const words = reel.agreed ?? reel.given ?? reel.lines ?? [];
  const [files, setFiles] = useState<Clean[]>(
    () => before.files?.map((k) => ({ id: k.id, kept: k, name: k.name })) ?? [],
  );
  const [cover, setCover] = useState<Clean | null>(
    before.cover ? { id: before.cover.id, kept: before.cover, name: before.cover.name } : null,
  );
  const [caption, setCaption] = useState(
    before.caption ?? words.find((l) => l.kind === "caption")?.text ?? "",
  );
  const [title, setTitle] = useState(before.title ?? "");
  const [link, setLink] = useState(before.link ?? "");
  const [bad, setBad] = useState("");
  const [busy, setBusy] = useState(false);

  /** Two hooks are two files: A, then B. Any other after that has a number. */
  const named = (from: string, i: number) =>
    reel.cut?.b && i < 2
      ? fileName([brand, reel.title, i ? "B" : "A"], from, 0)
      : fileName([brand, reel.title], from, i);
  const add = (all: File[]) => {
    setBad("");
    setFiles((now) => [
      ...now,
      ...all.map((file, i) => ({
        id: crypto.randomUUID(),
        file,
        name: named(file.name, now.length + i),
      })),
    ]);
  };
  const up = async (kind: "final" | "cover", one: Clean): Promise<Kept> => {
    if (one.kept) return one.kept;
    const file = one.file!;
    const named = new File([file], one.name.trim() || file.name, {
      type: file.type,
      lastModified: file.lastModified,
    });
    const id = await store.uploads.send(kind, reel.id, named);
    return { id, name: named.name, size: file.size, type: file.type };
  };
  const give = async () => {
    const at = link.trim();
    if (at && !/^https:\/\/\S+\.\S+/.test(at)) return setBad(c.badLink);
    if (!files.length && !at) return setBad(w.no.needs_content);
    setBad("");
    setBusy(true);
    try {
      const content: Final = {};
      // What has gone up stays up: a second try sends only what is missing.
      for (const one of files) {
        const kept = await up("final", one);
        setFiles((now) => now.map((x) => (x.id === one.id ? { ...x, kept } : x)));
        (content.files ??= []).push(kept);
      }
      if (cover) {
        content.cover = await up("cover", cover);
        setCover({ ...cover, kept: content.cover });
      }
      if (at) content.link = at;
      if (caption.trim()) content.caption = caption.trim();
      if (title.trim()) content.title = title.trim();
      await store.press("deliver", reel.id, { content }).answer;
      onDone();
    } catch (e) {
      setBad(e instanceof Stopped ? f.stopped : no(e));
    }
    setBusy(false);
  };
  return (
    <form className="cut-new" onSubmit={(e) => (e.preventDefault(), void give())}>
      {files.length > 0 && (
        <ul className="clean">
          {files.map((x) => (
            <li key={x.id}>
              {x.kept ? (
                <span>
                  <bdi>{x.name}</bdi>
                </span>
              ) : (
                <input
                  className="input"
                  dir="auto"
                  aria-label={f.name}
                  value={x.name}
                  maxLength={200}
                  disabled={busy}
                  onChange={(e) =>
                    setFiles(files.map((y) => (y === x ? { ...x, name: e.target.value } : y)))
                  }
                />
              )}
              <span className="mt">{f.size(x.file?.size ?? x.kept?.size ?? 0)}</span>
              <IconButton
                icon="x"
                label={f.remove(x.name)}
                disabled={busy}
                onClick={() => setFiles(files.filter((y) => y !== x))}
              />
            </li>
          ))}
        </ul>
      )}
      <Drop
        label={f.drop}
        lead={f.dropLead}
        input={f.choose}
        accept="video/*,image/*,application/zip"
        many
        full={files.length > 0}
        onFiles={add}
      />
      <label className="field">
        <span>{f.caption}</span>
        <textarea
          className="input"
          dir="auto"
          rows={3}
          maxLength={4000}
          value={caption}
          onChange={(e) => setCaption(e.target.value)}
        />
      </label>
      <Field
        label={f.cover}
        value={title}
        maxLength={200}
        onChange={(e) => setTitle(e.target.value)}
      />
      <Drop
        label={cover ? cover.name : f.coverDrop}
        input={f.coverFile}
        accept="image/jpeg,image/png,image/webp"
        full
        onFiles={([file]) => {
          if (!PICTURE.test(file!.type)) return setBad(f.bad);
          setBad("");
          const name = fileName([brand, reel.title, w.files.coverName], file!.name);
          setCover({ id: crypto.randomUUID(), file, name });
        }}
      />
      <Field
        label={f.link}
        placeholder={c.filesHint}
        value={link}
        inputMode="url"
        onChange={(e) => (setLink(e.target.value), setBad(""))}
      />
      {bad && <Bad>{bad}</Bad>}
      <div className="w-row">
        <Button look="main" type="submit" disabled={busy}>
          {busy ? f.sending : c.handOver}
        </Button>
        {reel.final && !busy && (
          <Button look="quiet" onClick={onDone}>
            {w.read.cancel}
          </Button>
        )}
      </div>
    </form>
  );
}

/** What was handed over, for whoever may open it: each file by its name, the caption to copy, the words of the cover. */
export function Handed({ final }: { final: Final }) {
  const { store } = useApp();
  const w = useWords();
  const f = w.files;
  const no = useNo();
  const [bad, setBad] = useState("");
  const [copied, setCopied] = useState(false);
  const files = [...(final.files ?? []), ...(final.cover ? [final.cover] : [])];
  return (
    <div className="handed">
      {files.length > 0 && (
        <ul className="clean">
          {files.map((x) => (
            <li key={x.id}>
              <span>
                <bdi>{x.name}</bdi>
              </span>
              <span className="mt">{f.size(x.size)}</span>
              <Button
                aria-label={f.downloadIt(x.name)}
                onClick={() => {
                  setBad("");
                  keepFile(store, x.id, x.name).catch((e) => setBad(no(e)));
                }}
              >
                {f.download}
              </Button>
            </li>
          ))}
        </ul>
      )}
      {final.link && (
        <a className="btn" href={final.link} target="_blank" rel="noreferrer">
          {w.cut.openFiles}
        </a>
      )}
      {final.title && (
        <p>
          <span className="mt">{f.cover}</span>
          <br />
          <bdi>{final.title}</bdi>
        </p>
      )}
      {final.caption && (
        <div className="caption">
          <span className="mt">{f.caption}</span>
          <p dir="auto">{final.caption}</p>
          <Button
            onClick={() =>
              void navigator.clipboard
                ?.writeText(final.caption!)
                .then(() => (setCopied(true), setTimeout(() => setCopied(false), 2500)))
            }
          >
            {copied ? f.copied : f.copy}
          </Button>
        </div>
      )}
      {bad && <Bad>{bad}</Bad>}
    </div>
  );
}
