import { useEffect, useRef, useState, type CSSProperties } from "react";
import { Button, IconButton } from "../base/pieces";
import { useWords } from "../words";
import { opens, where, type Page } from "./links";

/** One page of the document, with its links where they are drawn. */
function Sheet({
  page,
  src,
  name,
  lazy,
  onOpen,
}: {
  page: Page;
  src?: string;
  name: string;
  lazy?: boolean;
  onOpen?: () => void;
}) {
  const p = useWords().lead;
  return (
    <div className="sheet" style={{ aspectRatio: `${page.w} / ${page.h}` }}>
      <img
        src={src}
        width={page.w}
        height={page.h}
        alt={name}
        loading={lazy ? "lazy" : undefined}
        decoding="async"
        draggable={false}
        onClick={onOpen}
      />
      {page.links
        ?.filter((l) => opens(l.url))
        .map((l, i) => (
          <a
            key={i}
            href={l.url}
            target="_blank"
            rel="noopener noreferrer"
            aria-label={p.linkTo(where(l.url))}
            style={{
              left: `${l.x * 100}%`,
              top: `${l.y * 100}%`,
              width: `${l.w * 100}%`,
              height: `${l.h * 100}%`,
            }}
          />
        ))}
    </div>
  );
}

/** The document in the page, and over the whole screen. */
export function Sheets({ pages, files }: { pages: Page[]; files: string[] }) {
  const p = useWords().lead;
  const [full, setFull] = useState<number | null>(null);
  return (
    <>
      <div className="ld-acts">
        <Button onClick={() => setFull(0)}>{p.full}</Button>
        <a className="btn" href={files[0]} download>
          {p.keep}
        </a>
        {pages.some((s) => s.links?.length) && <span className="mt">{p.linkHint}</span>}
      </div>
      <div className="ld-pages">
        {pages.map((page, i) => (
          <Sheet
            key={i}
            page={page}
            src={files[i + 1]}
            name={p.page(i + 1, pages.length)}
            lazy={i > 1}
            onOpen={() => setFull(i)}
          />
        ))}
      </div>
      {full !== null && (
        <Full pages={pages} files={files} from={full} onClose={() => setFull(null)} />
      )}
    </>
  );
}

/**
 * One page at a time, as large as the screen. On a phone held upright a wide page lies on its side, as a video does:
 * turning the phone turns it upright. Pages go by with a swipe, the arrows or the buttons, and two fingers zoom as anywhere.
 */
function Full({
  pages,
  files,
  from,
  onClose,
}: {
  pages: Page[];
  files: string[];
  from: number;
  onClose: () => void;
}) {
  const w = useWords();
  const p = w.lead;
  const box = useRef<HTMLDialogElement>(null);
  const row = useRef<HTMLDivElement>(null);
  const [at, setAt] = useState(from);
  const now = useRef(from);
  const wide = pages.every((s) => s.w > s.h);
  const [side, setSide] = useState(false);
  const show = (n: number, how: ScrollBehavior = "smooth") => {
    const to = Math.max(0, Math.min(pages.length - 1, n));
    row.current?.children[to]?.scrollIntoView?.({ behavior: how, block: "start", inline: "start" });
  };

  useEffect(() => {
    const d = box.current!;
    const before = document.activeElement as HTMLElement | null;
    if (!d.open) d.showModal();
    row.current?.focus();
    return () => {
      d.close();
      if (before?.isConnected) before.focus({ preventScroll: true });
    };
  }, []);
  useEffect(() => {
    // A finger, on a screen that is taller than wide.
    const upright = window.matchMedia?.("(orientation: portrait) and (pointer: coarse)");
    const turn = () => setSide(wide && !!upright?.matches);
    turn();
    upright?.addEventListener?.("change", turn);
    return () => upright?.removeEventListener?.("change", turn);
  }, [wide]);
  // The same page stays in front when the phone turns or the window changes size.
  useEffect(() => {
    const stay = () => show(now.current, "instant");
    stay();
    window.addEventListener("resize", stay);
    return () => window.removeEventListener("resize", stay);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [side]);

  const passed = () => {
    const r = row.current!;
    const n = Math.round(side ? r.scrollTop / r.clientHeight : r.scrollLeft / r.clientWidth);
    if (!Number.isFinite(n) || n === now.current) return;
    now.current = n;
    setAt(n);
  };
  return (
    <dialog
      ref={box}
      className={`full${side ? " side" : ""}`}
      aria-label={p.full}
      onCancel={(e) => (e.preventDefault(), onClose())}
      onKeyDown={(e) => {
        const by = {
          ArrowRight: 1,
          ArrowDown: 1,
          PageDown: 1,
          ArrowLeft: -1,
          ArrowUp: -1,
          PageUp: -1,
        }[e.key];
        if (!by) return;
        e.preventDefault();
        show(now.current + by, "instant");
      }}
    >
      <div className="full-row" ref={row} tabIndex={-1} onScroll={passed}>
        {pages.map((page, i) => (
          <div key={i} style={{ "--r": page.w / page.h } as CSSProperties} inert={i !== at}>
            <Sheet
              page={page}
              src={files[i + 1]}
              name={p.page(i + 1, pages.length)}
              lazy={i > from + 1}
            />
          </div>
        ))}
      </div>
      <span className="full-x">
        <IconButton icon="x" label={w.done.close} onClick={onClose} />
      </span>
      <span className="full-n" aria-hidden="true">
        {at + 1} / {pages.length}
      </span>
      <span className="full-by">
        <IconButton icon="left" label={p.before} disabled={!at} onClick={() => show(at - 1)} />
        <IconButton
          icon="right"
          label={p.after}
          disabled={at === pages.length - 1}
          onClick={() => show(at + 1)}
        />
      </span>
    </dialog>
  );
}
