import { useEffect, useRef } from "react";
import { useLocation, useNavigationType } from "react-router-dom";

/** Going back finds a page where it was left. A new page starts at its top. */
export function usePlace() {
  const { key, pathname } = useLocation();
  const how = useNavigationType();
  const left = useRef(new Map<string, number>());
  const now = useRef(key);
  // The same page under another tab or a window's question keeps its place.
  const page = pathname.split("/").slice(0, 3).join("/");
  const before = useRef(page);

  useEffect(() => {
    const keep = (e: Event) => {
      const box = e.target;
      if (box instanceof HTMLElement && box.matches(".team > .mid > .page"))
        left.current.set(now.current, box.scrollTop);
    };
    document.addEventListener("scroll", keep, true);
    return () => document.removeEventListener("scroll", keep, true);
  }, []);

  useEffect(() => {
    now.current = key;
    const other = before.current !== page;
    before.current = page;
    const to = how === "POP" ? (left.current.get(key) ?? 0) : 0;
    if (!other || (how === "POP" && !to)) return;
    // What a page asks for arrives after it: it is tried again while it grows.
    const go = () => {
      const box = document.querySelector<HTMLElement>(".team > .mid > .page");
      if (box && box.scrollTop !== to) box.scrollTop = to;
      return !!box && box.scrollTop === to;
    };
    if (go()) return;
    const tries = [60, 200, 500].map((ms) => setTimeout(go, ms));
    const stop = () => tries.forEach(clearTimeout);
    window.addEventListener("wheel", stop, { once: true, passive: true });
    window.addEventListener("touchstart", stop, { once: true, passive: true });
    return () => {
      stop();
      window.removeEventListener("wheel", stop);
      window.removeEventListener("touchstart", stop);
    };
  }, [key, page, how]);
}
