import { useEffect, useState } from "react";
import { useLocation, useNavigate } from "react-router-dom";
import { Refused } from "../data/wire";
import { isSecret } from "../data/secret";
import { useApp } from "../base/context";
import { Bad, Button } from "../base/pieces";
import { setLang, useWords, type Words } from "../words";
import { Alone } from "./App";
import { useNo } from "./no";
import { useTitle } from "./title";

type Wrong = keyof Words["open"]["wrong"];

/** What a client sees after pressing the link in WhatsApp. Nothing is used up until they press the button. */
export function OpenLink() {
  const { store, state } = useApp();
  const w = useWords();
  const no = useNo();
  const go = useNavigate();
  const { hash, search } = useLocation();
  const secret = hash.slice(1);
  const [busy, setBusy] = useState(false);
  const [bad, setBad] = useState("");
  const [wrong, setWrong] = useState<Wrong | null>(isSecret(secret) ? null : "link_unknown");
  const me = store.home()?.me;
  useTitle();

  // The message came in one language, so the page does too. They can change it.
  useEffect(() => {
    const l = new URLSearchParams(search).get("l");
    if (l === "fr" || l === "en") setLang(l);
  }, [search]);

  async function open() {
    setBusy(true);
    setBad("");
    try {
      if (me) await store.forget();
      await store.wire.openLink(secret);
      go("/", { replace: true }); // and the secret leaves the address bar with it
    } catch (error) {
      if (error instanceof Refused && error.code in w.open.wrong) setWrong(error.code as Wrong);
      else if (error instanceof Refused && error.code === "not_ready") setBad(w.open.notYet);
      else setBad(no(error));
      setBusy(false);
    }
  }

  if (state.phase === "starting") return null;
  if (wrong)
    return (
      <Alone wide>
        <h1 className="h1">{w.open.wrong[wrong]}</h1>
        <p className="lead">
          {w.open.wrongLead[wrong]} {wrong !== "link_replaced" && !me && w.open.ask}
        </p>
        {me && (
          <div className="acts">
            <Button look="main" tall onClick={() => go("/", { replace: true })}>
              {me.side === "client" ? w.open.toMonth : w.states.back}
            </Button>
          </div>
        )}
      </Alone>
    );
  return (
    <Alone wide>
      <h1 className="h1 big">{me && !busy ? w.open.already(me.name) : w.open.title}</h1>
      <p className="lead">{me && !busy ? w.open.alreadyLead : w.open.lead}</p>
      {bad && <Bad>{bad}</Bad>}
      <div className="acts">
        <Button look="main" tall disabled={busy} onClick={() => void open()}>
          {busy ? w.open.going : me ? w.open.anyway : w.open.go}
        </Button>
        {me && !busy && (
          <Button tall onClick={() => go("/", { replace: true })}>
            {w.open.stay}
          </Button>
        )}
      </div>
    </Alone>
  );
}
