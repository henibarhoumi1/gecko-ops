import { Offline, Refused, isKnown } from "../data/wire";
import { useApp } from "../base/context";
import { useWords } from "../words";

/** The sentence for whatever went wrong. A fault of ours also reports itself. */
export function useNo(): (error: unknown) => string {
  const { store } = useApp();
  const w = useWords();
  return (error) => {
    if (error instanceof Offline) return w.no.offline;
    if (error instanceof Refused && isKnown(error.code))
      return w.no[error.code as keyof typeof w.no] ?? w.no.broken;
    store.report(error);
    return w.no.broken;
  };
}
