import type { Copy } from "../data/store";
import { useWords, useLang, when } from "../words";
import { useApp } from "./context";
import { Button, Stateful, Waiting } from "./pieces";

/** What stands on a page when there is no copy of it to show: on its way, no signal, or a no. */
export function NoCopy({ copy, back }: { copy: Copy<unknown> | undefined; back?: () => void }) {
  const { store } = useApp();
  const w = useWords();
  const again = <Button onClick={() => void store.refresh()}>{w.states.again}</Button>;
  switch (copy?.trouble) {
    case undefined:
    case "sign_in":
      return <Waiting />;
    case "offline":
      return (
        <Stateful title={w.states.offlineTitle} act={again}>
          {w.states.offline}
        </Stateful>
      );
    case "not_ready":
      return (
        <Stateful title={w.states.notReadyTitle} act={again}>
          {w.states.notReady}
        </Stateful>
      );
    case "not_found":
      return (
        <Stateful
          title={w.states.goneTitle}
          act={back && <Button onClick={back}>{w.states.back}</Button>}
        >
          {w.states.gone}
        </Stateful>
      );
    default:
      return (
        <Stateful title={w.states.brokeTitle} act={again}>
          {w.states.broke}
        </Stateful>
      );
  }
}

/** The page is there, and it is an old copy. */
export function OldCopy({ copy }: { copy: Copy<unknown> | undefined }) {
  const w = useWords();
  const lang = useLang();
  if (copy?.trouble !== "offline" || !copy.at) return null;
  return (
    <p className="strip" role="status">
      {w.states.lastSeen(when(copy.at, lang))}
    </p>
  );
}

/** Saved, saving, or waiting for the signal. */
export function Saved() {
  const { state, store } = useApp();
  const w = useWords();
  const off = state.silent || state.home.trouble === "offline";
  const text =
    off && state.waiting
      ? w.saved.waiting(state.waiting)
      : off
        ? w.saved.offline
        : state.waiting || store.typist.pending.length
          ? w.saved.saving
          : w.saved.saved;
  return (
    <span className={`saved${off ? " off" : ""}`} role="status">
      {text}
    </span>
  );
}
