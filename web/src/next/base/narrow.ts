import { useSyncExternalStore } from "react";

const query = () => globalThis.matchMedia?.("(max-width: 720px)");
const listen = (tell: () => void) => {
  const q = query();
  q?.addEventListener("change", tell);
  return () => q?.removeEventListener("change", tell);
};

/** A phone, or a window as small as one. */
export const useNarrow = () => useSyncExternalStore(listen, () => !!query()?.matches);
