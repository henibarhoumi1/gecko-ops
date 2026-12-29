import { useState } from "react";
import { useSearchParams } from "react-router-dom";
import type { Month } from "../data/types";
import { useApp } from "../base/context";
import { Bad, Button, Choice, Window } from "../base/pieces";
import { answered, asked, type Kind } from "../offer/questions";
import { useLang, useWords, when } from "../words";
import { Answers } from "./Answers";
import { useNo } from "./no";

/** Gecko's side of the questions: put them in a client's month, see how far they are, read the answers. */
export function AskForm({ month }: { month: Month }) {
  const { store } = useApp();
  const w = useWords();
  const f = w.form;
  const lang = useLang();
  const no = useNo();
  const [params, setParams] = useSearchParams();
  const [picking, setPicking] = useState<{ still: boolean } | null>(null);
  const [kind, setKind] = useState<Kind>("brand");
  const [reading, setReading] = useState(false);
  const [busy, setBusy] = useState(false);
  const [bad, setBad] = useState("");
  const asks = store.home()?.forms?.find((x) => x.month === month.id);
  const n = asks ? answered(asks.form, asks.kind) : 0;
  const ask = async (p_kind: Kind | null) => {
    setBusy(true);
    setBad("");
    try {
      await store.wire.call("next_form_ask", { p_month: month.id, p_kind });
      await store.refresh();
      setPicking(null);
    } catch (e) {
      setBad(no(e));
    }
    setBusy(false);
  };
  const open = !!asks && n > 0 && (reading || params.has("answers"));
  return (
    <section>
      <div className="side-h">
        <h2 className="h2">{f.askTitle}</h2>
        {!asks ? (
          <Button onClick={(e) => setPicking({ still: e.detail === 0 })}>{f.askGo}</Button>
        ) : n ? (
          <Button onClick={() => setReading(true)}>{f.read}</Button>
        ) : (
          <Button look="quiet" disabled={busy} onClick={() => void ask(null)}>
            {f.askBack}
          </Button>
        )}
      </div>
      <p className="mt">
        {!asks
          ? f.askNone
          : !n
            ? f.askWait
            : `${f.so(n, asked(asks.kind).length)}. ${asks.form_done ? f.came(when(asks.form_done, lang)) : f.still}.`}
      </p>
      {bad && !picking && <Bad>{bad}</Bad>}
      {picking && (
        <Window title={f.askTitle} still={picking.still} onClose={() => setPicking(null)}>
          <Choice
            label={f.askWhich}
            value={kind}
            onPick={setKind}
            options={(["brand", "kitchen"] as const).map((k) => ({
              value: k,
              label: f.askKind[k],
            }))}
          />
          <p className="mt">{f.askCount(asked(kind).length)}</p>
          {bad && <Bad>{bad}</Bad>}
          <div className="win-end">
            <Button look="main" disabled={busy} onClick={() => void ask(kind)}>
              {f.askSend}
            </Button>
          </div>
        </Window>
      )}
      {open && (
        <Answers
          of={{ ...asks, name: month.brand.name }}
          onClose={() => {
            setReading(false);
            if (params.has("answers")) setParams({}, { replace: true });
          }}
        />
      )}
    </section>
  );
}
