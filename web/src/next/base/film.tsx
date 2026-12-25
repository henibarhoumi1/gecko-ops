import { forwardRef, useCallback, useEffect, useImperativeHandle, useRef, useState } from "react";
import { useApp } from "./context";
import { useWords } from "../words";

/** "0:07", "1:05". Where a note stands in a video. */
export const clock = (s: number) =>
  `${Math.floor(s / 60)}:${String(Math.floor(s % 60)).padStart(2, "0")}`;

export interface FilmHandle {
  /** Stops, and says where. */
  hold(): number;
  go(second: number): void;
}
/** A video from a shelf that hands out addresses for an hour. When one has run out, it asks for another and goes on from there. */
export const Film = forwardRef<FilmHandle, { file: string }>(function Film({ file }, ref) {
  const { store } = useApp();
  const w = useWords();
  const box = useRef<HTMLVideoElement>(null);
  const [src, setSrc] = useState("");
  const [bad, setBad] = useState(false);
  const from = useRef(0);
  const tries = useRef(0);
  const ask = useCallback(() => {
    let timer: ReturnType<typeof setTimeout> | undefined;
    let here = true;
    setBad(false);
    // Sent a moment ago, the server may not have it yet. It gets a few seconds before anybody is told.
    const go = (left: number) =>
      store.wire.watch(file).then(
        (url) => here && setSrc(url),
        () => {
          if (!here) return;
          if (left) timer = setTimeout(() => void go(left - 1), 900);
          else setBad(true);
        },
      );
    void go(4);
    return () => {
      here = false;
      clearTimeout(timer);
    };
  }, [store, file]);
  useEffect(() => {
    from.current = 0;
    tries.current = 0;
    return ask();
  }, [ask]);
  useImperativeHandle(ref, () => ({
    hold() {
      box.current?.pause();
      return box.current?.currentTime ?? 0;
    },
    go(second) {
      const v = box.current;
      if (!v) return;
      v.currentTime = second;
      v.scrollIntoView?.({ block: "nearest", behavior: "smooth" });
    },
  }));
  if (bad)
    return (
      <div className="film none">
        <p>{w.cut.cantPlay}</p>
        <button
          type="button"
          className="btn"
          onClick={() => {
            tries.current = 0;
            ask();
          }}
        >
          {w.states.again}
        </button>
      </div>
    );
  return (
    <video
      ref={box}
      className="film"
      src={src || undefined}
      controls
      playsInline
      preload="metadata"
      controlsList="nodownload noremoteplayback"
      disablePictureInPicture
      onContextMenu={(e) => e.preventDefault()}
      onLoadedMetadata={(e) => {
        if (from.current) e.currentTarget.currentTime = from.current;
      }}
      onTimeUpdate={(e) => (from.current = e.currentTarget.currentTime)}
      onError={() => {
        if (!src) return;
        if (tries.current++ > 0) setBad(true);
        else ask();
      }}
    />
  );
});

/** How long a video on this computer lasts, or nothing if the browser can't read it. */
export function lengthOf(file: File): Promise<number | null> {
  return new Promise((done) => {
    if (typeof URL.createObjectURL !== "function") return done(null);
    const v = document.createElement("video");
    const url = URL.createObjectURL(file);
    const end = (x: number | null) => (clearTimeout(late), URL.revokeObjectURL(url), done(x));
    const late = setTimeout(() => end(null), 8000);
    v.preload = "metadata";
    v.onloadedmetadata = () =>
      end(Number.isFinite(v.duration) ? Math.round(v.duration * 100) / 100 : null);
    v.onerror = () => end(null);
    v.src = url;
  });
}
