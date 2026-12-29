import { useCallback, useEffect, useState } from "react";
import type { Month, MonthForm } from "../data/types";
import { Offline } from "../data/wire";
import { useApp } from "../base/context";
import { Bad, Button, Icon, Said, Waiting } from "../base/pieces";
import { Form } from "../offer/Form";
import { answered, asked, unsent, type Answers, type Kind } from "../offer/questions";
import { useWords } from "../words";
import { useNo } from "./no";

/** On the client's month: Gecko has questions, and this is where they are. */
export function TellCard({
  asks,
  brand,
  onOpen,
}: {
  asks: MonthForm;
  brand: string;
  onOpen: () => void;
}) {
  const { store } = useApp();
  const f = useWords().form;
  const all = asked(asks.kind).length;
  const n = answered((!store.looking && unsent(asks.month)) || asks.form, asks.kind);
  const done = !!asks.form_done;
  return (
    <section className="cl-tell">
      <h2 className="h1">
        <Said>{f.tell(brand)}</Said>
      </h2>
      <p className="mt">{done ? f.stepDone : n ? f.count(n, all) : f.tellCard(all)}</p>
      <Button look={done ? "plain" : "main"} tall onClick={onOpen}>
        {done ? f.tellSee : n ? f.tellOn : f.stepGo}
      </Button>
    </section>
  );
}

/** The questions themselves. What the server has is asked for each time: another device may have written since. */
export function TellUs({ month, kind, onBack }: { month: Month; kind: Kind; onBack: () => void }) {
  const { store } = useApp();
  const w = useWords();
  const f = w.form;
  const no = useNo();
  const [start, setStart] = useState<{ form: Answers; done: boolean }>();
  const [bad, setBad] = useState("");
  const { id } = month;
  const look = useCallback(async () => {
    setBad("");
    try {
      const x = await store.wire.call<MonthForm>("next_form", { p_month: id });
      setStart({ form: x.form, done: !!x.form_done });
    } catch (e) {
      // No signal, but what was typed here is still on this device.
      const kept = unsent(id);
      if (e instanceof Offline && kept) setStart({ form: kept, done: false });
      else setBad(no(e));
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps -- `no` is new each time, and says the same
  }, [store, id]);
  useEffect(() => void look(), [look]);
  const save = useCallback(
    (p_data: Answers, p_done: boolean) =>
      store.wire.call("next_form_save", { p_month: id, p_data, p_done }),
    [store, id],
  );
  // The month behind shows how far they are.
  useEffect(() => () => void store.refresh(), [store]);
  return (
    <>
      <Button look="quiet" className="cl-back" onClick={onBack}>
        <Icon name="left" />
        {f.tellBack}
      </Button>
      {start ? (
        <fieldset className="fm-all" disabled={store.looking}>
          <Form
            code={id}
            save={save}
            kind={kind}
            title={f.tell(month.brand.name)}
            lead={f.tellLead[kind]}
            start={start.form}
            done={start.done}
            onDone={() => {
              setStart((x) => x && { ...x, done: true });
              void store.refresh();
            }}
          />
        </fieldset>
      ) : bad ? (
        <>
          <Bad>{bad}</Bad>
          <Button tall onClick={() => void look()}>
            {w.states.again}
          </Button>
        </>
      ) : (
        <Waiting />
      )}
    </>
  );
}
