import { useEffect, useRef, useState, type ReactNode } from "react";

/** A small list under a button. It doesn't take the cursor out of the words until something is picked. */
export function Pop({
  label,
  button,
  children,
  plain,
  quiet,
  on,
  off,
}: {
  label: string;
  button: ReactNode;
  children: ReactNode;
  plain?: boolean;
  quiet?: boolean;
  on?: boolean;
  off?: boolean;
}) {
  const [open, setOpen] = useState(false);
  const box = useRef<HTMLSpanElement>(null);
  useEffect(() => {
    if (!open) return;
    const away = (e: Event) => {
      if (!box.current?.contains(e.target as Node)) setOpen(false);
    };
    document.addEventListener("pointerdown", away, true);
    return () => document.removeEventListener("pointerdown", away, true);
  }, [open]);
  if (off) return <span className={`w-pop${on ? " on" : ""}`}>{button}</span>;
  return (
    <span
      className="w-pop"
      ref={box}
      onKeyDown={(e) => {
        if (e.key !== "Escape" || !open) return;
        e.stopPropagation();
        setOpen(false);
        box.current?.querySelector("button")?.focus();
      }}
    >
      <button
        type="button"
        className={plain ? `w-plain${on ? " on" : ""}` : `btn${quiet ? " quiet" : ""}`}
        aria-label={typeof button === "string" ? undefined : label}
        aria-haspopup="menu"
        aria-expanded={open}
        onMouseDown={(e) => e.preventDefault()}
        onClick={() => setOpen(!open)}
      >
        {button}
      </button>
      {open && (
        <span className="menu-list down" role="menu" onClick={() => setOpen(false)}>
          {children}
        </span>
      )}
    </span>
  );
}
export function Pick({
  children,
  about,
  on,
  onPick,
}: {
  children: ReactNode;
  about?: string;
  on?: boolean;
  onPick: () => void;
}) {
  return (
    <button
      type="button"
      role="menuitem"
      className={`pick${on ? " on" : ""}`}
      onMouseDown={(e) => e.preventDefault()}
      onClick={onPick}
    >
      <span>{children}</span>
      {about && <span className="mt">{about}</span>}
    </button>
  );
}
