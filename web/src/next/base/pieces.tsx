import {
  Fragment,
  useEffect,
  useId,
  useRef,
  useState,
  type ButtonHTMLAttributes,
  type InputHTMLAttributes,
  type ReactNode,
} from "react";
import logo from "./logo.svg?raw";
import { useWords, setLang, useLang, type Lang } from "../words";
import type { Reel } from "../data/types";

export const isArabic = (text: string) => /[\u0600-\u06ff]/.test(text);

/** Anything somebody wrote. It runs in its own direction, and Arabic gets its own height. */
export function Said({ children, className = "" }: { children: string; className?: string }) {
  return (
    <span
      dir="auto"
      className={`${className}${isArabic(children) ? " ar" : ""}`.trim() || undefined}
    >
      {children}
    </span>
  );
}

/** Several things on one line, in any script: a name in Arabic doesn't pull the comma to its other side. */
export function Joined({ of }: { of: readonly (string | number | false | null | undefined)[] }) {
  const parts = of.filter(Boolean).map(String);
  return (
    <span>
      {parts.map((text, i) => (
        <Fragment key={i}>
          {i > 0 && ", "}
          <bdi className={isArabic(text) ? "ar" : undefined}>{text}</bdi>
        </Fragment>
      ))}
    </span>
  );
}
export function Logo() {
  const drawing = logo
    .replace(/ role="img" aria-label="[^"]*"/, ' role="img" aria-label="Gecko" class="logo"')
    .replace('viewBox="0 0 2345 1300"', 'viewBox="60 230 2225 980"');
  return <span style={{ display: "flex" }} dangerouslySetInnerHTML={{ __html: drawing }} />;
}

const ICONS = {
  search: "M7 12A5 5 0 1 0 7 2a5 5 0 0 0 0 10ZM10.7 10.7 14 14",
  chart: "M2.5 13.5h11M4.5 11V8M8 11V3.5M11.5 11V6",
  pin: "M8 14s4.75-4.2 4.75-7.6a4.75 4.75 0 0 0-9.5 0C3.25 9.8 8 14 8 14zM8 8a1.75 1.75 0 1 0 0-3.5A1.75 1.75 0 0 0 8 8z",
  lamp: "M5.5 2.5h5l1.75 4.5h-8.5zM8 7v6.5M5.75 13.5h4.5",
  box: "M2.75 5.25 8 2.5l5.25 2.75v5.5L8 13.5l-5.25-2.75zM2.75 5.25 8 8l5.25-2.75M8 8v5.5",
  phone: "M5 2.5h6v11H5zM7.25 11.5h1.5",
  team: "M6 7.5A2.25 2.25 0 1 0 6 3a2.25 2.25 0 0 0 0 4.5zM2 13c0-2.2 1.8-3.75 4-3.75S10 10.8 10 13M10.5 3.2a2.25 2.25 0 0 1 0 4.1M11.75 9.6c1.4.5 2.25 1.8 2.25 3.4",
  left: "M9.75 3.5L5.25 8l4.5 4.5",
  up: "M3.5 9.75L8 5.25l4.5 4.5",
  down: "M3.5 6.25L8 10.75l4.5-4.5",
  camera:
    "M2.5 5h2.75l1-1.5h3.5l1 1.5h2.75v7.5h-11zM8 6.5a2.1 2.1 0 1 0 0 4.2 2.1 2.1 0 0 0 0-4.2z",
  right: "M6.25 3.5l4.5 4.5-4.5 4.5",
  months: "M2.75 4.25h10.5v9H2.75zM2.75 7h10.5M5.5 2.5v2.5M10.5 2.5v2.5",
  plus: "M8 3v10M3 8h10",
  sun: "M8 5.25a2.75 2.75 0 1 0 0 5.5 2.75 2.75 0 0 0 0-5.5zM8 1.5v1.25M8 13.25v1.25M1.5 8h1.25M13.25 8h1.25M3.4 3.4l.9.9M11.7 11.7l.9.9M12.6 3.4l-.9.9M4.3 11.7l-.9.9",
  film: "M4.5 3.25l7.5 4.75-7.5 4.75z",
  reels: "M2.75 3.75h10.5v8.5H2.75zM6.75 6.25v3.5l3-1.75z",
  lead: "M2.75 3.5h10.5L9.25 8.5v4.25l-2.5-1.25v-3z",
  x: "M4.25 4.25l7.5 7.5M11.75 4.25l-7.5 7.5",
  docs: "M4 2.75h5.25L12.25 5.75v7.5H4zM9 2.75V6h3.25M6.25 8.5h4M6.25 10.75h2.5",
  page: "M3 4h10M3 8h10M3 12h6.5",
  two: "M2.75 3.5h10.5v9H2.75zM8 3.5v9",
  undo: "M5.75 3.5 2.75 6.5l3 3M2.75 6.5h6.75a3.25 3.25 0 0 1 0 6.5H7.5",
  redo: "M10.25 3.5l3 3-3 3M13.25 6.5H6.5a3.25 3.25 0 0 0 0 6.5h2",
  check: "M3.5 8.4l3 3 6-6.8",
  who: "M8 3a2.4 2.4 0 1 0 0 4.8A2.4 2.4 0 0 0 8 3zM3.25 13a4.75 4.75 0 0 1 9.5 0",
  money: "M2.25 4.25h11.5v7.5H2.25zM8 6.5a1.5 1.5 0 1 0 0 3 1.5 1.5 0 0 0 0-3zM4.5 8h.1M11.4 8h.1",
  out: "M9.5 2.75h-6v10.5h6M7 8h6.5M11 5.5 13.5 8 11 10.5",
  broke: "M8 2.75 14 13H2zM8 6.75v2.75M8 11.4v.1",
};
export function Icon({ name }: { name: keyof typeof ICONS }) {
  return (
    <svg className="ic" viewBox="0 0 16 16" aria-hidden="true">
      <path d={ICONS[name]} />
    </svg>
  );
}

export type Stage = "draft" | "idea" | "sent" | "back" | "agreed";
/** Where a reel stands, worked out from the row. Nobody types it. */
export function stageOf(r: Pick<Reel, "step" | "stand">): Stage {
  if (r.stand === "sent" && r.step !== "ready") return "sent";
  if (r.stand === "change") return "back";
  if (r.step === "idea") return "draft";
  if (r.step === "script") return "idea";
  return "agreed";
}
/** A small ring that fills up. */
export function Ring({ stage, label }: { stage: Stage; label?: string }) {
  return (
    <svg
      className={`ring r-${stage}`}
      viewBox="0 0 16 16"
      {...(label ? { role: "img", "aria-label": label } : { "aria-hidden": true })}
    >
      {label && <title>{label}</title>}
      {stage === "draft" && <circle cx="8" cy="8" r="5.25" strokeDasharray="2.1 2.02" />}
      {stage === "idea" && (
        <>
          <circle cx="8" cy="8" r="5.25" />
          <path className="f" d="M8 5v3h3a3 3 0 0 0-3-3z" />
        </>
      )}
      {stage === "sent" && (
        <>
          <circle cx="8" cy="8" r="5.25" />
          <path className="f" d="M8 5a3 3 0 0 1 0 6z" />
        </>
      )}
      {stage === "back" && (
        <>
          <circle className="l" cx="8" cy="8" r="5.25" />
          <circle className="f" cx="8" cy="8" r="2" />
        </>
      )}
      {stage === "agreed" && (
        <>
          <circle className="f" cx="8" cy="8" r="6" />
          <path className="w" d="M5.4 8.2l1.8 1.8 3.5-3.9" />
        </>
      )}
    </svg>
  );
}

type ButtonProps = ButtonHTMLAttributes<HTMLButtonElement> & {
  look?: "main" | "plain" | "quiet";
  tall?: boolean;
};
export function Button({ look = "plain", tall, className = "", ...rest }: ButtonProps) {
  const names = ["btn", look !== "plain" && look, tall && "tall", className].filter(Boolean);
  return <button type="button" className={names.join(" ")} {...rest} />;
}
export function IconButton({
  icon,
  label,
  ...rest
}: { icon: keyof typeof ICONS; label: string } & ButtonHTMLAttributes<HTMLButtonElement>) {
  return (
    <button type="button" className="ib" aria-label={label} title={label} {...rest}>
      <Icon name={icon} />
    </button>
  );
}

export function Field({
  label,
  tall,
  bad,
  ...rest
}: { label: string; tall?: boolean; bad?: string } & InputHTMLAttributes<HTMLInputElement>) {
  const id = useId();
  return (
    <label className="field">
      <span>{label}</span>
      <input
        className={`input${tall ? " tall" : ""}`}
        dir="auto"
        aria-invalid={bad ? true : undefined}
        aria-describedby={bad ? id : undefined}
        {...rest}
      />
      {bad && <Bad id={id}>{bad}</Bad>}
    </label>
  );
}
export function Bad({ children, id }: { children: ReactNode; id?: string }) {
  return (
    <p className="bad" role="alert" id={id}>
      {children}
    </p>
  );
}

/** One of a few. Arrows move, like any set of radio buttons. */
export function Choice<T extends string>({
  label,
  value,
  options,
  onPick,
}: {
  label: string;
  value: T;
  options: { value: T; label: string }[];
  onPick: (value: T) => void;
}) {
  const id = useId();
  const box = useRef<HTMLDivElement>(null);
  const move = (by: number) => {
    const i = options.findIndex((o) => o.value === value);
    const at = (i + by + options.length) % options.length;
    onPick(options[at]!.value);
    (box.current?.children[at] as HTMLElement | undefined)?.focus();
  };
  // Nothing chosen yet: the first one can still be reached.
  const none = !options.some((o) => o.value === value);
  return (
    <div className="field">
      <span id={id}>{label}</span>
      <div
        className="seg"
        role="radiogroup"
        aria-labelledby={id}
        ref={box}
        onKeyDown={(e) => {
          const by = { ArrowRight: 1, ArrowDown: 1, ArrowLeft: -1, ArrowUp: -1 }[e.key];
          if (!by) return;
          e.preventDefault();
          move(by);
        }}
      >
        {options.map((o, i) => (
          <button
            key={o.value}
            type="button"
            role="radio"
            aria-checked={o.value === value}
            tabIndex={o.value === value || (none && !i) ? 0 : -1}
            onClick={() => onPick(o.value)}
          >
            <bdi>{o.label}</bdi>
          </button>
        ))}
      </div>
    </div>
  );
}
export function Tick({
  label,
  on,
  onSet,
}: {
  label: string;
  on: boolean;
  onSet: (on: boolean) => void;
}) {
  return (
    <label className="tick">
      <input type="checkbox" checked={on} onChange={(e) => onSet(e.target.checked)} />
      <span>{label}</span>
    </label>
  );
}

/** A window over the page. Escape and a press outside close it, the cursor goes back where it was. */
export function Window({
  title,
  onClose,
  children,
  still,
  wide,
}: {
  title: string;
  onClose: () => void;
  children: ReactNode;
  /** Opened from the keyboard: nothing moves. */
  still?: boolean;
  wide?: boolean;
}) {
  const box = useRef<HTMLDialogElement>(null);
  const id = useId();
  const w = useWords();
  const close = useRef(onClose);
  useEffect(() => {
    close.current = onClose;
  });
  useEffect(() => {
    const d = box.current!;
    const before = document.activeElement as HTMLElement | null;
    if (!d.open) d.showModal();
    (d.querySelector<HTMLElement>("[data-first]") ?? d).focus();
    return () => {
      d.close();
      if (before?.isConnected) before.focus();
    };
  }, []);
  return (
    <dialog
      ref={box}
      className={`win${still ? " still" : ""}${wide ? " wide" : ""}`}
      aria-labelledby={id}
      onCancel={(e) => {
        e.preventDefault();
        close.current();
      }}
      onPointerDown={(e) => e.target === box.current && close.current()}
    >
      <div className="win-in">
        <div className="win-top">
          <h2 className="h1" id={id}>
            <bdi>{title}</bdi>
          </h2>
          <IconButton icon="x" label={w.done.close} onClick={() => close.current()} />
        </div>
        {children}
      </div>
    </dialog>
  );
}

/** A button that opens a short list. */
export function Menu({
  button,
  label,
  side,
  children,
}: {
  button: ReactNode;
  label: string;
  side: "up" | "down";
  children: ReactNode;
}) {
  const [open, setOpen] = useState(false);
  const box = useRef<HTMLDivElement>(null);
  const trigger = useRef<HTMLButtonElement>(null);
  useEffect(() => {
    if (!open) return;
    const away = (e: Event) => {
      if (!box.current?.contains(e.target as Node)) setOpen(false);
    };
    document.addEventListener("pointerdown", away, true);
    return () => document.removeEventListener("pointerdown", away, true);
  }, [open]);
  return (
    <div
      className="menu"
      ref={box}
      onKeyDown={(e) => {
        if (e.key !== "Escape" || !open) return;
        e.stopPropagation();
        setOpen(false);
        trigger.current?.focus();
      }}
      onBlur={(e) => {
        if (e.relatedTarget && !box.current?.contains(e.relatedTarget)) setOpen(false);
      }}
    >
      <button
        type="button"
        className="me"
        aria-label={label}
        aria-expanded={open}
        ref={trigger}
        onClick={() => setOpen(!open)}
      >
        {button}
      </button>
      {open && (
        <div
          className={`menu-list ${side}`}
          onClick={(e) => (e.target as Element).closest("[data-close]") && setOpen(false)}
        >
          {children}
        </div>
      )}
    </div>
  );
}

export function Languages() {
  const lang = useLang();
  const w = useWords();
  return (
    <div className="langs" role="group" aria-label={w.lang.label}>
      {(["fr", "en"] as Lang[]).map((l) => (
        <button key={l} type="button" lang={l} aria-pressed={l === lang} onClick={() => setLang(l)}>
          {w.lang[l]}
        </button>
      ))}
    </div>
  );
}

/** Nothing here, nothing yet, nothing for you: always a title, a sentence, and a way on when there is one. */
export function Stateful({
  title,
  children,
  act,
}: {
  title: string;
  children: ReactNode;
  act?: ReactNode;
}) {
  return (
    <section className="state">
      <h2 className="h1">
        <bdi>{title}</bdi>
      </h2>
      <p className="lead">{children}</p>
      {act}
    </section>
  );
}
/** The shape of a page before its words arrive. */
export function Waiting() {
  const w = useWords();
  return (
    <div className="wait" role="status" aria-label={w.states.loading}>
      {[38, 82, 74, 88, 61].map((width) => (
        <i key={width} style={{ width: `${width}%` }} />
      ))}
    </div>
  );
}
