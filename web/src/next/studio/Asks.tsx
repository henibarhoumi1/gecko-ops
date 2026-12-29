import { useState, type FormEvent } from "react";
import { useApp } from "../base/context";
import { Face } from "../base/Face";
import { Picture } from "../base/film";
import { Button, Said, Window } from "../base/pieces";
import type { Ask, Month } from "../data/types";
import { useWords } from "../words";
import { dropThing, putThing, useList, type Book, type Thing } from "./things";

/** On Gecko's side of a month: who and where the client was asked about, and what they said. */
export function AskPart({ month }: { month: Month }) {
  const { store } = useApp();
  const w = useWords().book;
  const [asking, setAsking] = useState<Ask | true | null>(null);
  const asks = month.asks ?? [];
  return (
    <section>
      <div className="side-h">
        <h2 className="h2">{w.who}</h2>
        <Button onClick={() => setAsking(true)}>{w.ask}</Button>
      </div>
      {!asks.length && <p className="mt">{w.whoNone}</p>}
      <ul className="sd-things">
        {asks.map((a) => (
          <li key={a.id} className="ask">
            <Face name={a.name} photo={a.photo} />
            <span>
              <Said>{a.name}</Said>
              <span className="mt">
                {!a.state ? w.waits : a.state === "yes" ? w.yes(a.by ?? "") : w.no(a.by ?? "")}
              </span>
              {a.answer && <Said>{a.answer}</Said>}
            </span>
            {a.state ? (
              <Button look="quiet" onClick={() => setAsking(a)}>
                {w.askAgain}
              </Button>
            ) : (
              <Button
                look="quiet"
                onClick={() => dropThing(store, a as unknown as Thing, a.name, "unasked")}
              >
                {w.takeBack}
              </Button>
            )}
          </li>
        ))}
      </ul>
      {asking && (
        <AskWindow
          month={month}
          ask={asking === true ? undefined : asking}
          onClose={() => setAsking(null)}
        />
      )}
    </section>
  );
}

function AskWindow({ month, ask, onClose }: { month: Month; ask?: Ask; onClose: () => void }) {
  const { store, list } = useList<Book>("book");
  const all = useWords();
  const w = all.book;
  const [who, setWho] = useState(ask?.who ?? "");
  const [words, setWords] = useState(ask?.words ?? "");
  const asked = new Set(month.asks?.map((a) => a.who));
  const choice = (list?.items ?? []).filter(
    (x) => x.kind !== "gear" && (x.id === ask?.who || !asked.has(x.id)),
  );
  const picked = choice.find((x) => x.id === who);
  const save = (e: FormEvent) => {
    e.preventDefault();
    if (!picked) return;
    const data = { who, words: words.trim(), month: month.id, brand: month.brand.id };
    putThing(store, { id: ask?.id, kind: "ask", data }, "asked", picked.name);
    onClose();
  };
  return (
    <Window title={w.ask} onClose={onClose}>
      <form className="sd-form" onSubmit={save}>
        <p className="mt">{list && !choice.length ? w.askEmpty : w.whoLead}</p>
        {choice.length > 0 && (
          <>
            <label className="field">
              <span>{w.askWho}</span>
              <select
                className="input"
                value={who}
                data-first
                disabled={!!ask}
                onChange={(e) => setWho(e.target.value)}
              >
                <option value="" />
                {(["person", "place"] as const).map((k) => (
                  <optgroup key={k} label={w.tabs[k]}>
                    {choice
                      .filter((x) => x.kind === k)
                      .map((x) => (
                        <option key={x.id} value={x.id}>
                          {x.name}
                        </option>
                      ))}
                  </optgroup>
                ))}
              </select>
            </label>
            {picked && (
              <p className="host">
                <Face name={picked.name} photo={picked.photo} big />
                <span>{picked.photo ? picked.role : w.noPhoto}</span>
              </p>
            )}
            <label className="field">
              <span>{w.askWords}</span>
              <textarea
                className="input"
                dir="auto"
                rows={3}
                maxLength={500}
                placeholder={w.askWordsHint}
                value={words}
                onChange={(e) => setWords(e.target.value)}
              />
            </label>
          </>
        )}
        <div className="win-end">
          <Button look="main" type="submit" disabled={!picked}>
            {w.askGo}
          </Button>
        </div>
      </form>
    </Window>
  );
}

/** On the client's page: a face or a room, a few words, and two buttons. */
export function AskCards({ month }: { month: Month }) {
  const w = useWords().book;
  const asks = month.asks ?? [];
  if (!asks.length) return null;
  return (
    <section className="cl-asks">
      <h2 className="h2">{w.clientTitle}</h2>
      {asks.some((a) => !a.state) && month.may && <p className="mt">{w.clientLead}</p>}
      <ul>
        {asks.map((a) => (
          <AskCard key={a.id} ask={a} may={month.may} />
        ))}
      </ul>
    </section>
  );
}
function AskCard({ ask, may }: { ask: Ask; may: boolean }) {
  const { store } = useApp();
  const w = useWords().book;
  const [no, setNo] = useState(false);
  const [again, setAgain] = useState(false);
  const [text, setText] = useState("");
  const say = (state: "yes" | "no") => {
    const { id } = store.press("ask_answer", ask.id, { state, answer: text.trim() || null });
    const back = { state: ask.state ?? null, answer: ask.answer ?? null };
    store.say("answered", undefined, () => {
      store.press("undo", id, { thing: ask.id, back });
    });
    setNo(false);
    setAgain(false);
  };
  const open = may && (!ask.state || again);
  return (
    <li>
      {ask.photos?.length ? (
        <span className="cl-ask-p">
          {ask.photos.slice(0, 4).map((p) => (
            <Picture key={p} file={`files/${p}`} name={ask.name} />
          ))}
        </span>
      ) : (
        <Face name={ask.name} photo={ask.photo} big />
      )}
      <h3>
        <Said>{ask.name}</Said>
        {ask.role && <Said className="mt">{ask.role}</Said>}
      </h3>
      {ask.words && (
        <p>
          <Said>{ask.words}</Said>
        </p>
      )}
      {ask.state && !again && (
        <p className="cl-said">
          <b>{ask.state === "yes" ? w.clientSaidYes : w.clientSaidNo}</b>
          {ask.answer && <Said>{ask.answer}</Said>}
          {may && (
            <Button look="quiet" onClick={() => setAgain(true)}>
              {w.clientChange}
            </Button>
          )}
        </p>
      )}
      {open && !no && (
        <span className="w-row">
          <Button look="main" onClick={() => say("yes")}>
            {w.clientYes}
          </Button>
          <Button onClick={() => setNo(true)}>{w.clientNo}</Button>
        </span>
      )}
      {open && no && (
        <form
          className="sd-form"
          onSubmit={(e) => {
            e.preventDefault();
            say("no");
          }}
        >
          <label className="field">
            <span>{w.clientWhy}</span>
            <textarea
              className="input"
              dir="auto"
              rows={3}
              maxLength={1000}
              autoFocus
              value={text}
              onChange={(e) => setText(e.target.value)}
            />
          </label>
          <Button look="main" type="submit">
            {w.clientSend}
          </Button>
        </form>
      )}
    </li>
  );
}
