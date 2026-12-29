import { useState, type FormEvent } from "react";
import { useApp } from "../base/context";
import { Bad, Button, Field, Said } from "../base/pieces";
import type { Board, Card } from "../day/board";
import { here, plus } from "../day/day";
import { useWords } from "../words";
import { useNo } from "./no";

/** Gecko's side of a video: whose hands, by when, and what somebody thought before the client saw it. */
export function CutPlan({
  card,
  board,
  may,
  onChange,
  onSent,
}: {
  card: Card;
  board: Board;
  may: boolean;
  onChange: () => void;
  onSent: () => void;
}) {
  const { store } = useApp();
  const w = useWords();
  const p = w.post;
  const no = useNo();
  const [bad, setBad] = useState("");
  const [why, setWhy] = useState<string | null>(null);
  const name = (id: string | null) => board.people.find((x) => x.id === id)?.name ?? "";
  const press = async (what: string, data: Record<string, unknown>) => {
    setBad("");
    try {
      const said = (await store.press(what, card.id, data).answer) as { seat?: boolean } | null;
      if (said?.seat) store.say("cut_seat", name(String(data.editor)));
      onChange();
      return true;
    } catch (e) {
      setBad(no(e));
      return false;
    }
  };
  const working = card.step === "edit" && card.stand !== "sent";
  const t = card.try;
  const tell = async (e: FormEvent) => {
    e.preventDefault();
    if (await press("cut_back", { try: t!.id, text: why!.trim() })) {
      setWhy(null);
      store.say("cut_told");
    }
  };
  return (
    <section className="plan">
      {card.step === "edit" &&
        (may ? (
          <div className="two">
            <label className="field">
              <span>{p.who}</span>
              <select
                className="input"
                value={card.editor ?? ""}
                onChange={(e) => {
                  const editor = e.target.value;
                  // Nobody chose a day yet: the usual one, which can be changed beside it.
                  const due = plus(here(), store.home()?.settings?.edit_days ?? 3);
                  void press("cut_plan", { editor, ...(editor && !card.due && { due }) });
                }}
              >
                <option value="">{p.nobody}</option>
                {board.people.map((x) => (
                  <option key={x.id} value={x.id}>
                    {x.name}
                  </option>
                ))}
              </select>
            </label>
            <Field
              key={card.due}
              label={p.due}
              type="date"
              defaultValue={card.due ?? ""}
              // A day is typed in three parts: it counts once it is whole, or empty.
              onBlur={(e) => {
                const due = e.target.value;
                if (due !== (card.due ?? "")) void press("cut_plan", { due });
              }}
            />
          </div>
        ) : (
          card.editor && <p className="mt">{p.started(name(card.editor))}</p>
        ))}
      {working && card.mine && !t && (
        <Button onClick={() => void press("cut_start", { on: !card.started })}>
          {card.started ? p.stop : p.start}
        </Button>
      )}
      {working && t && (
        <>
          <p className="mt">{p.isTry(t.n)}</p>
          {t.back ? (
            <p>
              <Said>{p.back(t.back)}</Said>
            </p>
          ) : !may ? (
            <p>{p.waits}</p>
          ) : why === null ? (
            <div className="w-row">
              <Button
                look="main"
                onClick={() =>
                  void press("send", { content: t.content }).then((ok) => ok && onSent())
                }
              >
                {p.good}
              </Button>
              <Button onClick={() => setWhy("")}>{p.notYet}</Button>
            </div>
          ) : (
            <form className="win-in" style={{ padding: 0 }} onSubmit={(e) => void tell(e)}>
              <Field
                label={p.why}
                value={why}
                maxLength={4000}
                autoFocus
                onChange={(e) => setWhy(e.target.value)}
              />
              <div className="w-row">
                <Button look="main" type="submit">
                  {p.tell}
                </Button>
                <Button look="quiet" onClick={() => setWhy(null)}>
                  {w.read.cancel}
                </Button>
              </div>
            </form>
          )}
        </>
      )}
      {bad && <Bad>{bad}</Bad>}
    </section>
  );
}
