import { useSearchParams } from "react-router-dom";

/**
 * What is open on a page, in its address: the phone's own way back closes it, instead of leaving the app. Closing it by its
 * button doesn't put it back in the way.
 */
export function useOpen(kind: string) {
  const [params, set] = useSearchParams();
  const at = params.get("open") ?? "";
  const id = at.startsWith(`${kind}.`) ? at.slice(kind.length + 1) : null;
  const open = (to: string | null, instead = !to) => {
    const next = new URLSearchParams(params);
    if (to) next.set("open", `${kind}.${to}`);
    else next.delete("open");
    set(next, { replace: instead });
    document.scrollingElement?.scrollTo?.(0, 0);
  };
  return [id, open] as const;
}
