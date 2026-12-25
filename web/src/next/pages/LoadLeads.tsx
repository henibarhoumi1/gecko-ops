import { useCallback, useEffect, useRef, useState } from "react";
import { useApp } from "../base/context";
import { Bad, Button, Window } from "../base/pieces";
import { readList } from "../leads/leads";
import { useWords } from "../words";
import { useNo } from "./no";

const PART = 40;

/** A whole list, from a file. It stays in the app: it goes nowhere else. */
export function LoadLeads({
  file: dropped,
  onClose,
  onLoaded,
}: {
  file?: File;
  onClose: () => void;
  onLoaded: () => void;
}) {
  const { store } = useApp();
  const w = useWords();
  const l = w.leads;
  const no = useNo();
  const pick = useRef<HTMLInputElement>(null);
  const [say, setSay] = useState("");
  const [bad, setBad] = useState("");
  const [busy, setBusy] = useState(false);
  const [over, setOver] = useState(false);
  const take = useCallback(
    async (file?: File) => {
      if (!file) return;
      setBad("");
      const list = readList(await file.text());
      if (!list) return setBad(l.loadBad);
      setBusy(true);
      let [fresh, known] = [0, 0];
      try {
        for (let i = 0; i < list.length; i += PART) {
          setSay(l.loading(Math.min(i + PART, list.length), list.length));
          const leads = list.slice(i, i + PART);
          const said = (await store.press("leads", crypto.randomUUID(), { leads }).answer) as {
            new: number;
            known: number;
          };
          fresh += said.new;
          known += said.known;
        }
        setSay(l.loaded(fresh, known));
      } catch (e) {
        setSay("");
        setBad(no(e));
      }
      setBusy(false);
      onLoaded();
    },
    [store, l, no, onLoaded],
  );
  const first = useRef(dropped);
  useEffect(() => {
    const file = first.current;
    first.current = undefined;
    void take(file);
  }, [take]);
  return (
    <Window title={l.loadTitle} onClose={onClose}>
      <p className="lead">{l.loadLead}</p>
      <input
        ref={pick}
        type="file"
        accept="application/json,.json"
        hidden
        aria-label={l.loadDrop}
        onChange={(e) => void take(e.target.files?.[0])}
      />
      <button
        type="button"
        className={`dropper${over ? " over" : ""}`}
        data-first
        disabled={busy}
        onClick={() => pick.current?.click()}
        onDragOver={(e) => (e.preventDefault(), setOver(true))}
        onDragLeave={() => setOver(false)}
        onDrop={(e) => {
          e.preventDefault();
          setOver(false);
          void take(e.dataTransfer.files[0]);
        }}
      >
        <b role="status">{say || l.loadDrop}</b>
      </button>
      {bad && <Bad>{bad}</Bad>}
      <div className="win-end">
        <Button look={say && !busy ? "main" : "plain"} onClick={onClose}>
          {w.done.close}
        </Button>
      </div>
    </Window>
  );
}
