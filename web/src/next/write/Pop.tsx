import { useEffect, useLayoutEffect, useRef, useState, type ReactNode } from "react";

/** A small list under a button. It doesn't take the cursor out of the words until something is picked. */
export function Pop({
  label,
  button,
  children,
  plain,
  quiet,
  on,
  off,
  drag,
}: {
  label: string;
  button: ReactNode;
  children: ReactNode;
  plain?: boolean;
  quiet?: boolean;
  on?: boolean;
  off?: boolean;
  drag?: boolean;
}) {
  const [open, setOpen] = useState(false);
  const box = useRef<HTMLSpanElement>(null);
  const list = useRef<HTMLSpanElement>(null);
  // Near the bottom of the page it opens upwards.
  useLayoutEffect(() => {
    const at = open && list.current?.getBoundingClientRect();
    const page = box.current?.closest(".page")?.getBoundingClientRect();
    if (at && page && at.bottom > page.bottom && at.top - at.height > page.top)
      list.current!.classList.add("over");
  }, [open]);
  useEffect(() => {
    if (!open) return;
    const away = (e: Event) => {
      if (!box.current?.contains(e.target as Node)) setOpen(false);
    };
    // The cursor is still in the words, so the keys of an open list are heard before the page hears them.
    const key = (e: KeyboardEvent) => {
      const list = [...(box.current?.querySelectorAll<HTMLElement>("[role=menuitem]") ?? [])];
      const at = list.indexOf(document.activeElement as HTMLElement);
      if (e.key === "Escape") {
        setOpen(false);
        if (at >= 0) box.current?.querySelector("button")?.focus();
      } else if (e.key === "ArrowDown") list[(at + 1) % list.length]?.focus();
      else if (e.key === "ArrowUp") list.at(at <= 0 ? -1 : at - 1)?.focus();
      else if (e.key === "Tab") return setOpen(false);
      else return;
      e.preventDefault();
      e.stopPropagation();
    };
    document.addEventListener("pointerdown", away, true);
    document.addEventListener("keydown", key, true);
    return () => {
      document.removeEventListener("pointerdown", away, true);
      document.removeEventListener("keydown", key, true);
    };
  }, [open]);
  if (off) return <span className={`w-pop${on ? " on" : ""}`}>{button}</span>;
  return (
    <span className="w-pop" ref={box} draggable={drag}>
      <button
        type="button"
        className={plain ? `w-plain${on ? " on" : ""}` : `btn${quiet ? " quiet" : ""}`}
        aria-label={typeof button === "string" ? undefined : label}
        aria-haspopup="menu"
        aria-expanded={open}
        onMouseDown={(e) => drag || e.preventDefault()}
        onClick={() => setOpen(!open)}
      >
        {button}
      </button>
      {open && (
        <span ref={list} className="menu-list down" role="menu" onClick={() => setOpen(false)}>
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
