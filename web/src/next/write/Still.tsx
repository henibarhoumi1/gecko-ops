import { useRef, useState } from "react";
import { useApp } from "../base/context";
import { Picture } from "../base/film";
import { light } from "../base/photo";
import { Bad, Button } from "../base/pieces";
import { Stopped } from "../data/upload";
import { useNo } from "../pages/no";
import { useWords } from "../words";

/** A picture of how a shot should look, beside it. */
export function Still({
  reel,
  file,
  name,
  still,
  set,
}: {
  reel: string;
  file?: string;
  name: string;
  /** Nobody changes anything here. */
  still: boolean;
  set: (file: string | undefined) => void;
}) {
  const { store } = useApp();
  const all = useWords();
  const w = all.take;
  const no = useNo();
  const pick = useRef<HTMLInputElement>(null);
  const [bad, setBad] = useState("");
  const [busy, setBusy] = useState(false);
  const add = async (f?: File) => {
    if (!f) return;
    setBad("");
    setBusy(true);
    try {
      const small = await light(f).catch(() => null);
      if (!small) setBad(all.book.photoNot);
      else set(await store.uploads.send("still", reel, small));
    } catch (e) {
      setBad(e instanceof Stopped ? all.files.stopped : no(e));
    }
    setBusy(false);
  };
  return (
    <div className="w-still">
      {file && <Picture file={`files/${file}`} name={w.stillOf(name)} />}
      {!file && <p className="mt">{w.stillLead}</p>}
      {!still && (
        <span className="fi-acts">
          <Button disabled={busy} onClick={() => pick.current?.click()}>
            {w.stillAdd}
          </Button>
          {file && (
            <Button look="quiet" onClick={() => set(undefined)}>
              {w.stillDrop}
            </Button>
          )}
        </span>
      )}
      <input
        ref={pick}
        type="file"
        accept="image/*"
        hidden
        aria-label={w.stillAdd}
        onChange={(e) => {
          const f = e.target.files?.[0];
          e.target.value = "";
          void add(f);
        }}
      />
      {bad && <Bad>{bad}</Bad>}
    </div>
  );
}
