import { useEffect, useState, type FormEvent } from "react";
import type { FullReel } from "../data/types";
import { useApp } from "../base/context";
import { Bad, Button, Choice, Field, Window } from "../base/pieces";
import { monthName, useLang, useWords } from "../words";
import { useNo } from "./no";

const NEW = "";
const KINDS = ["reel", "carousel", "photos"] as const;

/** A video for a reel that is still being written, or for one that never had a script. */
export function NewVideo({
  onClose,
  onMade,
}: {
  onClose: () => void;
  onMade: (id: string) => void;
}) {
  const { store } = useApp();
  const w = useWords();
  const r = w.review;
  const lang = useLang();
  const no = useNo();
  const home = store.home()!;
  const [month, setMonth] = useState(home.months[0]?.id ?? "");
  const [which, setWhich] = useState(NEW);
  const [kind, setKind] = useState<FullReel["kind"]>("reel");
  const [name, setName] = useState("");
  const [bad, setBad] = useState("");
  const [busy, setBusy] = useState(false);
  useEffect(() => (month ? store.look(month) : undefined), [store, month]);
  const reels = store.month(month)?.reels ?? [];
  const planned = reels.filter((x) => ["idea", "script", "shoot"].includes(x.step));

  async function go(e: FormEvent) {
    e.preventDefault();
    let id = which;
    if (!id) {
      if (!name.trim()) return setBad(r.needsName);
      id = crypto.randomUUID();
      const pos = `${reels.at(-1)?.pos ?? "m"}m`;
      store.typist.type({ reel: id, month, kind, pos });
      store.typist.type({
        reel: id,
        line: crypto.randomUUID(),
        kind: "title",
        text: name.trim(),
        pos: "a",
      });
      store.typist.flush();
    }
    setBusy(true);
    try {
      await store.press("already", id).answer;
      onMade(id);
    } catch (error) {
      setBad(no(error));
      setBusy(false);
    }
  }
  return (
    <Window title={r.fresh} onClose={onClose}>
      {!month ? (
        <p className="lead">{r.noMonth}</p>
      ) : (
        <form className="win-in" style={{ padding: 0 }} onSubmit={(e) => void go(e)}>
          <p className="mt">{r.freshLead}</p>
          <label className="field">
            <span>{r.month}</span>
            <select
              className="input"
              value={month}
              onChange={(e) => (setMonth(e.target.value), setWhich(NEW))}
            >
              {home.months.map((m) => (
                <option key={m.id} value={m.id}>
                  {home.brands.find((b) => b.id === m.brand)?.name}, {monthName(m.name, lang, true)}
                </option>
              ))}
            </select>
          </label>
          <label className="field">
            <span>{r.which}</span>
            <select className="input" value={which} onChange={(e) => setWhich(e.target.value)}>
              <option value={NEW}>{r.noScript}</option>
              {planned.map((x) => (
                <option key={x.id} value={x.id}>
                  {x.title.trim() || w.month.untitled}
                </option>
              ))}
            </select>
          </label>
          {!which && (
            <>
              <Choice
                label={r.what}
                value={kind}
                onPick={setKind}
                options={KINDS.map((k) => ({ value: k, label: r.kind[k] }))}
              />
              <Field
                label={r.name}
                value={name}
                maxLength={300}
                dir="auto"
                onChange={(e) => (setName(e.target.value), setBad(""))}
              />
            </>
          )}
          {bad && <Bad>{bad}</Bad>}
          <div className="win-end">
            <Button look="main" type="submit" disabled={busy}>
              {r.go}
            </Button>
          </div>
        </form>
      )}
    </Window>
  );
}
