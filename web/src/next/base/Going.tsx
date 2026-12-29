import { useEffect, useSyncExternalStore } from "react";
import { useApp } from "./context";
import { useWords } from "../words";

/** The files on their way up, in a corner, while everybody goes on working. */
export function Going() {
  const { store } = useApp();
  const f = useWords().files;
  const all = useSyncExternalStore(store.uploads.subscribe, store.uploads.get, store.uploads.get);
  const busy = all.length > 0;
  // A file dropped beside its place would open instead of the app.
  useEffect(() => {
    const catchIt = (e: DragEvent) => e.preventDefault();
    window.addEventListener("dragover", catchIt);
    window.addEventListener("drop", catchIt);
    return () => {
      window.removeEventListener("dragover", catchIt);
      window.removeEventListener("drop", catchIt);
    };
  }, []);
  useEffect(() => {
    if (!busy) return;
    const ask = (e: BeforeUnloadEvent) => e.preventDefault();
    window.addEventListener("beforeunload", ask);
    return () => window.removeEventListener("beforeunload", ask);
  }, [busy]);
  if (!busy) return null;
  return (
    <section className="going" aria-label={f.going}>
      {all.map((u) => (
        <div key={u.id}>
          <p>
            <bdi>{u.name}</bdi>
            <button type="button" className="btn quiet" onClick={u.stop}>
              {f.stop}
            </button>
          </p>
          <progress max={u.total} value={u.sent} aria-label={u.name} />
          <p className="mt">{f.sent(f.size(u.sent), f.size(u.total))}</p>
          {u.waiting && <p role="status">{f.waiting}</p>}
        </div>
      ))}
    </section>
  );
}
