import { useEffect, useId, useRef, useState, type InputHTMLAttributes } from "react";
import { Bad } from "../base/pieces";
import { useNo } from "../pages/no";
import { useWords } from "../words";

const REST = 700;

/** A field that keeps itself: a moment after the last letter, or when the hand leaves it. It says when it is kept, and why when it isn't. */
export function Auto({
  label,
  value,
  onSave,
  check,
  bare,
  ...rest
}: {
  label: string;
  value: string;
  onSave: (value: string) => Promise<unknown>;
  /** Why it can't be kept as it stands, or nothing. */
  check?: (value: string) => string;
  /** The label is for the ear only: a row says it already. */
  bare?: boolean;
} & Omit<InputHTMLAttributes<HTMLInputElement>, "value" | "onChange">) {
  const d = useWords().delivery;
  const no = useNo();
  const id = useId();
  const [text, setText] = useState(value);
  const [state, setState] = useState<"" | "saving" | "saved">("");
  const [bad, setBad] = useState("");
  const kept = useRef(value);
  const latest = useRef(value);
  const timer = useRef<ReturnType<typeof setTimeout>>(undefined);
  // Changed somewhere else, and nobody is writing here: show it.
  useEffect(() => {
    if (latest.current === kept.current) {
      latest.current = value;
      setText(value);
    }
    kept.current = value;
  }, [value]);

  const save = async (left: boolean) => {
    clearTimeout(timer.current);
    const now = latest.current.trim();
    if (now === kept.current) return setBad("");
    const why = check?.(now) ?? "";
    // Halfway through a link is not a mistake yet.
    if (why) return void (left && setBad(why));
    setBad("");
    setState("saving");
    try {
      await onSave(now);
      kept.current = now;
      setState("saved");
    } catch (e) {
      setState("");
      setBad(no(e));
    }
  };
  const run = useRef(save);
  run.current = save;
  // Leaving the page doesn't lose the last word.
  useEffect(() => () => void run.current(false), []);
  return (
    <div className="field">
      <label htmlFor={`${id}in`} className={bare ? "sr" : undefined}>
        {label}
      </label>
      <input
        id={`${id}in`}
        className="input"
        dir="auto"
        autoComplete="off"
        {...rest}
        value={text}
        aria-invalid={bad ? true : undefined}
        aria-describedby={bad ? id : undefined}
        onChange={(e) => {
          setText(e.target.value);
          latest.current = e.target.value;
          setState("");
          clearTimeout(timer.current);
          timer.current = setTimeout(() => void run.current(false), REST);
        }}
        onBlur={() => void save(true)}
        onKeyDown={(e) => e.key === "Enter" && void save(true)}
      />
      {bad ? (
        <Bad id={id}>{bad}</Bad>
      ) : (
        <span className="dv-k" role="status">
          {state && d[state]}
        </span>
      )}
    </div>
  );
}
