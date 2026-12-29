import { useEffect, useState } from "react";
import { useApp } from "../base/context";
import type { Space } from "../data/wire";
import { useWords } from "../words";

/** How full the files' storage is. It turns into a warning before it is a problem. */
export function SpaceLeft() {
  const { store } = useApp();
  const f = useWords().files;
  const [space, setSpace] = useState<Space | null>(null);
  useEffect(() => {
    let here = true;
    store.wire.space().then(
      (x) => here && setSpace(x),
      () => {}, // no signal, or not ready: the line isn't there, and nothing else changes
    );
    return () => void (here = false);
  }, [store]);
  if (!space) return null;
  const left = Math.max(0, space.all - space.used);
  const low = left < space.all / 10;
  return (
    <span className={low ? "late" : "mt"} title={space.store === "shelf" ? f.shelf : undefined}>
      {low ? f.spaceLow(f.size(left)) : f.space(f.size(space.used), f.size(space.all))}
    </span>
  );
}
