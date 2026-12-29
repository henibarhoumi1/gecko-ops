import { forwardRef, useImperativeHandle, useRef, useState } from "react";
import type { Cut, CutNote, FullReel, Shown } from "../data/types";
import { Film, Picture, clock, type FilmHandle } from "../base/film";
import { Button } from "../base/pieces";
import { useWords, type Words } from "../words";

/** Somewhere in a version: a file of it, a second of it, or neither for the whole. */
export interface Place {
  on: string | null;
  spot: number | null;
}
export interface LookHandle {
  /** Stops, and says where. */
  hold(): Place;
  go(at: Place): void;
  play(): void;
}
const idOf = (file: string) => file.replace(/^files\//, "");

/** The same place in another version: the second hook there, or the picture that stands where this one stood. */
export function samePlace(at: Place, from: Shown, to: Shown): Place {
  const n = from.files?.findIndex((f) => f.id === at.on) ?? -1;
  if (n >= 0) return { on: to.files?.[n]?.id ?? null, spot: null };
  const b = from.b && at.on === idOf(from.b.file);
  return { on: b && to.b ? idOf(to.b.file) : null, spot: at.spot };
}

/** "0:07", "B, 0:07", "Slide 2". Nothing for the whole. */
export function placeName(
  at: Place,
  shown: Shown | undefined,
  kind: FullReel["kind"],
  w: Words,
): string {
  const n = shown?.files?.findIndex((f) => f.id === at.on) ?? -1;
  if (n >= 0) return w.review.picture(kind, n + 1);
  if (shown?.b) {
    const b = at.on !== null && at.on === idOf(shown.b.file);
    if (b || at.spot !== null)
      return at.spot === null
        ? w.review.hook[b ? "b" : "a"]
        : w.review.at(clock(at.spot), b ? "b" : "a");
  }
  return at.spot === null ? "" : clock(at.spot);
}
export const noteName = (n: CutNote, cuts: readonly Cut[], kind: FullReel["kind"], w: Words) =>
  placeName(
    { on: n.on ?? null, spot: n.spot },
    cuts.find((c) => c.v === n.v),
    kind,
    w,
  );

/** What there is to look at: a video, its second hook beside it, or a set of pictures one after the other. */
export const Look = forwardRef<LookHandle, { shown: Shown; kind: FullReel["kind"] }>(function Look(
  { shown, kind },
  ref,
) {
  const w = useWords();
  const r = w.review;
  const film = useRef<FilmHandle>(null);
  const strip = useRef<HTMLDivElement>(null);
  const [second, setSecond] = useState(false);
  const [n, setN] = useState(0);
  const files = shown.files ?? [];
  const to = (i: number) => {
    const at = Math.max(0, Math.min(files.length - 1, i));
    setN(at);
    strip.current?.children[at]?.scrollIntoView?.({ block: "nearest", inline: "center" });
  };
  const later = useRef<number | null>(null);
  useImperativeHandle(ref, () => ({
    hold() {
      if (files.length) return { on: files[n]!.id, spot: null };
      const at = film.current?.hold() ?? 0;
      return {
        on: second ? idOf(shown.b!.file) : null,
        spot: at > 0.3 ? Math.round(at * 10) / 10 : null,
      };
    },
    go(at) {
      if (files.length) return to(files.findIndex((f) => f.id === at.on));
      const b = !!shown.b && at.on === idOf(shown.b.file);
      // The other video isn't on the page yet: it goes there once it is.
      if (b !== second) later.current = at.spot ?? 0;
      else if (at.spot !== null) film.current?.go(Number(at.spot));
      setSecond(b);
    },
    play: () => film.current?.play(0),
  }));
  if (files.length)
    return (
      <div className="pics">
        <div
          ref={strip}
          className="pic-row"
          role="group"
          aria-label={r.pictures}
          tabIndex={0}
          onScroll={(e) => {
            const box = e.currentTarget;
            const at = Math.round(box.scrollLeft / Math.max(1, box.clientWidth));
            if (Math.abs(box.scrollLeft - at * box.clientWidth) < 4) setN(at);
          }}
        >
          {files.map((f, i) => (
            <figure key={f.id}>
              <Picture file={`files/${f.id}`} name={r.picture(kind, i + 1)} />
            </figure>
          ))}
        </div>
        <div className="pics-by">
          <Button look="quiet" disabled={n === 0} onClick={() => to(n - 1)}>
            {r.before}
          </Button>
          <span className="mt">{r.of(n + 1, files.length)}</span>
          <Button look="quiet" disabled={n === files.length - 1} onClick={() => to(n + 1)}>
            {r.after}
          </Button>
        </div>
      </div>
    );
  const file = second ? shown.b?.file : shown.file;
  if (!file) return null;
  return (
    <div className="look-at">
      {shown.b && (
        <span className="w-two hooks" role="group" aria-label={r.hook.a}>
          {[false, true].map((x) => (
            <button
              key={String(x)}
              type="button"
              aria-pressed={second === x}
              onClick={() => setSecond(x)}
            >
              {r.hook[x ? "b" : "a"]}
            </button>
          ))}
        </span>
      )}
      <Film
        key={file}
        ref={(h) => {
          film.current = h;
          if (h && later.current !== null) {
            h.go(later.current);
            later.current = null;
          }
        }}
        file={file}
      />
    </div>
  );
});
