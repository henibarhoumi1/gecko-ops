import { useState, type FormEvent, type ReactNode } from "react";
import type { Month, Ref } from "../data/types";
import { useApp } from "../base/context";
import { Bad, Button, Field, Said, Tick } from "../base/pieces";
import { Player } from "../base/Player";
import { linkFrom, linksIn, plays } from "../base/plays";
import { useWords, when, useLang } from "../words";
import { cursorReel, useDesk } from "../write/desk";
import { findReel, pageOf } from "../write/schema";
import { mayRun } from "./Team";
import { useNo } from "./no";

/** Sends a change of a reference, and reads the month again. */
function useKeep(month: Month) {
  const { store } = useApp();
  const no = useNo();
  const [busy, setBusy] = useState(false);
  const [bad, setBad] = useState("");
  const keep = async (p_id: string, p_data: Record<string, unknown>) => {
    setBusy(true);
    setBad("");
    try {
      await store.wire.call("next_ref_save", { p_id, p_month: month.id, p_data });
      await store.refresh();
      return true;
    } catch (e) {
      setBad(no(e));
      return false;
    } finally {
      setBusy(false);
    }
  };
  return { keep, busy, bad, setBad };
}

/** One reference: the video when there is one, the words under it, whose it is. */
function One({
  of,
  month,
  open,
  named,
}: {
  of: Ref;
  month: Month;
  open?: boolean;
  /** Away from its reel: it says which one. */
  named?: boolean;
}) {
  const { store } = useApp();
  const w = useWords();
  const s = w.shelf;
  const lang = useLang();
  const { keep, busy, bad } = useKeep(month);
  const side = store.home()?.me?.side;
  const reel = month.reels.find((r) => r.id === of.reel);
  const mine = of.side === side && (side === "client" ? month.may : mayRun(store.home()?.me));
  return (
    <li className="rf">
      {named && reel && (
        <b>
          <Said>{reel.title.trim() || w.month.untitled}</Said>
        </b>
      )}
      {of.url && <Player url={of.url} open={open} />}
      {of.text && (
        <p className="rf-t">
          <Said>{of.text}</Said>
        </p>
      )}
      <p className="mt">
        {of.fresh && <b className="rf-n">{s.fresh}</b>}
        <Said>{of.who}</Said>
        {`, ${when(of.at, lang)}`}
        {side === "gecko" && of.side === "gecko" && `. ${of.shown ? s.seen : s.hidden}`}
      </p>
      {mine && (
        <span className="rf-a">
          {side === "gecko" && (
            <Button
              look="quiet"
              disabled={busy}
              onClick={() => void keep(of.id, { shown: !of.shown })}
            >
              {of.shown ? s.hide : s.show}
            </Button>
          )}
          <Button
            look="quiet"
            disabled={busy}
            onClick={async () => {
              if (await keep(of.id, { gone: true }))
                store.say("removed", undefined, () => void keep(of.id, { gone: false }));
            }}
          >
            {s.remove}
          </Button>
        </span>
      )}
      {bad && <Bad>{bad}</Bad>}
    </li>
  );
}

/** Adds a link, some words, or both. */
function Add({ month, reel }: { month: Month; reel: string | null }) {
  const { store } = useApp();
  const s = useWords().shelf;
  const client = store.home()?.me?.side === "client";
  const [url, setUrl] = useState("");
  const [text, setText] = useState("");
  const [shown, setShown] = useState(false);
  const { keep, busy, bad, setBad } = useKeep(month);
  // One number for one thing: a press whose answer got lost, pressed again, is still one.
  const [id, setId] = useState(() => crypto.randomUUID());
  async function add(e: FormEvent) {
    e.preventDefault();
    const link = url.trim() ? linkFrom(url) : "";
    if (link === null) return setBad(s.notLink);
    if (!link && !text.trim()) return setBad(s.empty);
    const data = client ? { url: link, text, reel } : { url: link, text, reel, shown };
    if (!(await keep(id, data))) return;
    setId(crypto.randomUUID());
    setUrl("");
    setText("");
    if (client) store.say("ideaSent");
  }
  const link = (
    <Field
      label={client ? s.yourLink : s.link}
      placeholder={s.linkHint}
      value={url}
      inputMode="url"
      autoComplete="off"
      maxLength={2000}
      onChange={(e) => (setUrl(e.target.value), setBad(""))}
    />
  );
  return (
    <form className="rf-f" onSubmit={(e) => void add(e)}>
      {!client && link}
      <label className="field">
        <span>{client ? s.idea : s.words}</span>
        <textarea
          className="input"
          dir="auto"
          rows={client ? 3 : 2}
          maxLength={4000}
          placeholder={client ? s.ideaHint : s.wordsHint}
          value={text}
          onChange={(e) => (setText(e.target.value), setBad(""))}
        />
      </label>
      {client && link}
      {!client && <Tick label={s.sees} on={shown} onSet={setShown} />}
      {bad && <Bad>{bad}</Bad>}
      <Button type="submit" disabled={busy}>
        {client ? s.send : s.add}
      </Button>
    </form>
  );
}

function List({
  of,
  month,
  first,
  before,
  named,
}: {
  of: Ref[];
  month: Month;
  /** Its first video is ready to press, without asking for it. */
  first?: boolean;
  before?: ReactNode;
  named?: boolean;
}) {
  const lead = first ? of.find((r) => plays(r.url)) : undefined;
  return (
    <ul className="rfs">
      {before}
      {of.map((r) => (
        <One key={r.id} of={r} month={month} open={r === lead} named={named} />
      ))}
    </ul>
  );
}

/** What the reel under the cursor should look like, and plays. */
function ReelRefs() {
  const { state, month } = useDesk();
  const s = useWords().shelf;
  const w = useWords().write;
  const id = cursorReel(state);
  const reel = findReel(state.doc, id);
  if (!reel || !id) return null;
  const page = pageOf(reel.node);
  const refs = month.refs?.filter((r) => r.reel === id) ?? [];
  // A link in a private line is a reference too, and nobody has to add it twice.
  const noted = [
    ...new Set(page.filter((l) => l.kind === "note").flatMap((l) => linksIn(l.text))),
  ].filter((url) => !refs.some((r) => r.url === url));
  const first = noted.find((url) => plays(url));
  return (
    <section key={id}>
      <h2 className="w-h">
        <Said>{page[0]!.text.trim() || w.untitled}</Said>
      </h2>
      {!refs.length && !noted.length && <p className="mt">{s.none}</p>}
      <List
        of={refs}
        month={month}
        first={!first}
        before={noted.map((url) => (
          <li className="rf" key={url}>
            <Player url={url} open={url === first} />
            <p className="mt">{s.fromNotes}</p>
          </li>
        ))}
      />
      {month.may && <Add key={id} month={month} reel={id} />}
    </section>
  );
}

/** The panel beside the page: the reel under the cursor, then the month. */
export function RefsTab() {
  const { state, month } = useDesk();
  return (
    <>
      <ReelRefs />
      <MonthRefs month={month} beside={cursorReel(state)} />
    </>
  );
}

/** The ones that belong to no reel, and the client's new ideas for a reel that isn't `beside`: nobody has to go and find them. */
export function MonthRefs({ month, beside }: { month: Month; beside?: string | null }) {
  const { store } = useApp();
  const s = useWords().shelf;
  const no = useNo();
  const [bad, setBad] = useState("");
  const all = month.refs ?? [];
  const fresh = all.some((r) => r.fresh);
  return (
    <section>
      <div className="side-h">
        <h2 className="h2">{s.forMonth}</h2>
        {fresh && mayRun(store.home()?.me) && (
          <Button
            onClick={() =>
              void store.wire.call("next_refs_seen", { p_month: month.id }).then(
                () => (setBad(""), store.refresh()),
                (e) => setBad(no(e)),
              )
            }
          >
            {s.got}
          </Button>
        )}
      </div>
      {bad && <Bad>{bad}</Bad>}
      <List of={all.filter((r) => !r.reel || (r.fresh && r.reel !== beside))} month={month} named />
      {month.may && <Add month={month} reel={null} />}
    </section>
  );
}

/** What Gecko shows a client, to see what is meant. */
export function GeckoRefs({ month, reel }: { month: Month; reel: string | null }) {
  const s = useWords().shelf;
  const refs = month.refs?.filter((r) => r.reel === reel && r.side === "gecko") ?? [];
  if (!refs.length) return null;
  return (
    <section>
      <h2 className="h2">{s.looks}</h2>
      <List of={refs} month={month} first />
    </section>
  );
}

/** What a client adds: on their month, or under one reel. */
export function YourRefs({ month, reel }: { month: Month; reel: string | null }) {
  const s = useWords().shelf;
  const refs = month.refs?.filter((r) => r.reel === reel && r.side === "client") ?? [];
  if (!refs.length && !month.may) return null;
  return (
    <section className={reel ? "cl-refs" : "cl-refs card"}>
      <h2 className="h2">{reel ? s.yoursReel : s.yours}</h2>
      <p className="mt">{s.yoursLead}</p>
      <List of={refs} month={month} />
      {month.may && <Add month={month} reel={reel} />}
    </section>
  );
}
