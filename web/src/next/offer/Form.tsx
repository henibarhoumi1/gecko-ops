import { useCallback, useEffect, useRef, useState } from "react";
import { Offline } from "../data/wire";
import { Bad, Button, Icon } from "../base/pieces";
import { useNo } from "../pages/no";
import { useWords } from "../words";
import {
  SHEETS,
  answered,
  asked,
  has,
  keepUnsent,
  unsent,
  type Answers,
  type Kind,
  type Question,
} from "./questions";

const PAUSE = 900; // a breath in the typing
const AGAIN = 6000;

/**
 * The questions, right after the yes or inside a month. Nothing to save: it goes as they type, one sending at a time and always the newest,
 * and waits on the device when there is no signal.
 */
export function Form({
  code,
  save,
  start,
  done,
  onDone,
  kind = "brand",
  title,
  lead,
}: {
  /** What the unsent words are kept under on this device. */
  code: string;
  /** Takes the answers to Gecko. The same function each time. */
  save: (answers: Answers, finish: boolean) => Promise<unknown>;
  kind?: Kind;
  title?: string;
  lead?: string;
  start: Answers;
  done: boolean;
  onDone: () => void;
}) {
  const f = useWords().form;
  const no = useNo();
  const [answers, setAnswers] = useState<Answers>(() => unsent(code) ?? start);
  const [state, setState] = useState<"" | "saving" | "saved" | "waiting">("");
  const [bad, setBad] = useState("");
  const [busy, setBusy] = useState(false);
  const newest = useRef(answers);
  const line = useRef<Promise<unknown>>(Promise.resolve());
  const timer = useRef<ReturnType<typeof setTimeout>>(undefined);

  const send = useCallback(
    (finish = false): Promise<void> => {
      clearTimeout(timer.current);
      const go = async () => {
        const what = newest.current;
        if (!finish && !unsent(code)) return; // an earlier sending took it along
        setState("saving");
        try {
          await save(what, finish);
          if (newest.current === what) {
            keepUnsent(code, null);
            setState("saved");
          }
        } catch (e) {
          setState("waiting");
          if (finish || !(e instanceof Offline)) throw e;
          timer.current = setTimeout(() => void send().catch(() => {}), AGAIN);
        }
      };
      const mine = line.current.then(go, go);
      line.current = mine.catch(() => {});
      return mine;
    },
    [code, save],
  );
  useEffect(() => {
    const now = () => void send().catch((e: unknown) => setBad(no(e)));
    const leaving = () => document.visibilityState === "hidden" && now();
    if (unsent(code)) now(); // typed before the page was closed
    window.addEventListener("online", now);
    document.addEventListener("visibilitychange", leaving);
    return () => {
      window.removeEventListener("online", now);
      document.removeEventListener("visibilitychange", leaving);
      now();
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [send, code]);

  const put = (id: string, value: string | string[]) => {
    const next = { ...newest.current, [id]: value };
    if (!has(value)) delete next[id];
    newest.current = next;
    setAnswers(next);
    keepUnsent(code, next);
    setBad("");
    clearTimeout(timer.current);
    timer.current = setTimeout(() => void send().catch((e: unknown) => setBad(no(e))), PAUSE);
  };
  const finish = async () => {
    if (!answered(answers, kind)) return setBad(f.empty);
    setBusy(true);
    setBad("");
    try {
      await send(true);
      onDone();
    } catch (e) {
      setBad(no(e));
    }
    setBusy(false);
  };
  return (
    <form className="fm" onSubmit={(e) => (e.preventDefault(), void finish())} noValidate>
      <h1 className="h1 big">{title ?? f.title}</h1>
      <p className="lead">{lead ?? f.lead}</p>
      {SHEETS[kind].map((g) => (
        <section key={g.id} aria-label={f.group[g.id]}>
          <h2 className="h1">{f.group[g.id]}</h2>
          {g.asks.map((q: Question) => (
            <Ask key={q.id} q={q} value={answers[q.id]} onPut={(v) => put(q.id, v)} />
          ))}
        </section>
      ))}
      <div className="fm-end">
        <p className="mt" role="status">
          {f.count(answered(answers, kind), asked(kind).length)}
          {state && `. ${f[state]}`}
        </p>
        {bad && <Bad>{bad}</Bad>}
        {done ? (
          <p className="fm-sent">
            <Icon name="check" />
            {f.sent}
          </p>
        ) : (
          <Button type="submit" look="main" tall disabled={busy}>
            {busy ? f.sending : f.send}
          </Button>
        )}
      </div>
    </form>
  );
}

function Ask({
  q,
  value,
  onPut,
}: {
  q: Question;
  value: string | string[] | undefined;
  onPut: (v: string | string[]) => void;
}) {
  const f = useWords().form;
  const label = f.ask[q.id as keyof typeof f.ask];
  if (q.keys) {
    const on = Array.isArray(value) ? value : value ? [value] : [];
    const press = (k: string) =>
      onPut(on.includes(k) ? on.filter((x) => x !== k) : q.as === "one" ? [k] : [...on, k]);
    return (
      <div className="field" role="group" aria-label={label}>
        <span>{label}</span>
        <div className="seg">
          {q.keys.map((k) => (
            <button key={k} type="button" aria-pressed={on.includes(k)} onClick={() => press(k)}>
              {f.pick[q.id]![k]}
            </button>
          ))}
        </div>
      </div>
    );
  }
  const same = {
    className: "input",
    dir: "auto",
    value: (value as string | undefined) ?? "",
    placeholder: f.hint[q.id],
  };
  return (
    <label className="field">
      <span>{label}</span>
      {q.as === "line" ? (
        <input {...same} maxLength={500} onChange={(e) => onPut(e.target.value)} />
      ) : (
        <textarea {...same} rows={3} maxLength={5000} onChange={(e) => onPut(e.target.value)} />
      )}
    </label>
  );
}
