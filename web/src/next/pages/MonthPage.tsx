import { useCallback, useEffect, useRef, useState } from "react";
import { Link, useNavigate, useParams } from "react-router-dom";
import { TextSelection } from "prosemirror-state";
import type { Node } from "prosemirror-model";
import type { EditorView } from "prosemirror-view";
import type { LogLine, Month } from "../data/types";
import { useApp } from "../base/context";
import { Button, Icon, IconButton, Stateful } from "../base/pieces";
import { NoCopy, OldCopy, Saved } from "../base/Trouble";
import { monthName, useLang, useWords, whenBig } from "../words";
import { Desk, redo, undo } from "../write/Desk";
import { cursorReel } from "../write/desk";
import { Day, Design, Reels, type Tab } from "../write/Panel";
import { Aloud } from "../write/Aloud";
import { Past } from "../write/Past";
import { Find } from "../write/Find";
import { Pick, Pop } from "../write/Pop";
import { Start } from "../write/Start";
import { fileSafe, premiere } from "../write/takeout";
import { pageOf } from "../write/schema";
import { saveFile } from "../studio/money";
import { Sync } from "../write/sync";
import { findReel, schema } from "../write/schema";
import { answered } from "../offer/questions";
import { Answers } from "./Answers";
import { AskForm } from "./AskForm";
import { HelpPart } from "./Help";
import { MonthPapers } from "./Papers";
import { AskPart } from "../studio/Asks";
import { MonthRefs, RefsTab } from "./Refs";
import { ClientPeople } from "./ClientPeople";
import { mayRun } from "./Team";
import { CutWindow } from "./CutWindow";
import { MoneyDesk } from "./MoneyPart";
import { ShootPart } from "./ShootPart";
import { useTitle } from "./title";
import { linksIn } from "../base/plays";

const TWO = "gecko-next-two";
/** One month of one brand, as Gecko sees it: the page everybody writes on, and what surrounds it. */
export function MonthPage() {
  const { id = "" } = useParams();
  const { store, state } = useApp();
  const w = useWords();
  const lang = useLang();
  const go = useNavigate();
  useEffect(() => store.look(id), [store, id]);
  const [view, setView] = useState<EditorView | null>(null);
  const [two, setTwo] = useState(() => localStorage.getItem(TWO) === "1");
  const [tab, setTab] = useState<Tab | null>(() => {
    const q = new URLSearchParams(location.search);
    return q.has("answers") ? "month" : q.has("ideas") ? "refs" : null;
  });
  const [starting, setStarting] = useState<{ still: boolean } | null>(null);
  const [past, setPast] = useState<string | null>(null);
  const [aloud, setAloud] = useState<string | null>(null);
  const [reading, setReading] = useState(false);
  const [cut, setCut] = useState<string | null>(null);
  const [finding, setFinding] = useState(false);
  // The page is found in by the page, not by the browser: a browser can't write in it.
  useEffect(() => {
    if (!view) return;
    const key = (e: KeyboardEvent) => {
      if (e.key.toLowerCase() !== "f" || !(e.metaKey || e.ctrlKey) || e.altKey || e.shiftKey)
        return;
      if (document.querySelector("dialog[open]")) return;
      e.preventDefault();
      setFinding(true);
    };
    document.addEventListener("keydown", key);
    return () => document.removeEventListener("keydown", key);
  }, [view]);
  const timeline = () => {
    const reels: { name: string; page: ReturnType<typeof pageOf> }[] = [];
    view!.state.doc.forEach((r) => {
      const page = pageOf(r);
      if (r.attrs.kind === "reel")
        reels.push({ name: page[0]!.text.trim() || w.write.untitled, page });
    });
    saveFile(`${fileSafe(`${brand}, ${title}`)}.xml`, premiere(reels), "application/xml");
    store.say("timeline");
  };

  const month = store.month(id);
  const row = store.home()?.months.find((m) => m.id === id);
  const name = month?.name ?? row?.name;
  const brand =
    month?.brand.name ?? store.home()?.brands.find((b) => b.id === row?.brand)?.name ?? "";
  const of = row?.brand;
  const title = name ? monthName(name, lang) : "";
  useTitle(title, brand);
  // What this brand said about itself after its yes, the newest first.
  const told = store
    .home()
    ?.offers?.find((o) => o.brand === row?.brand && answered(o.form ?? {}) > 0);
  const some = !!month?.reels.length;
  const film = month?.reels.find((r) => r.id === cut);
  // A month that has something to look at opens on it: the video stands beside the script.
  const looks =
    !!month?.refs?.length ||
    !!month?.reels.some((r) => r.lines?.some((l) => l.kind === "note" && linksIn(l.text).length));
  const now = tab ?? (!some ? "month" : looks ? "refs" : "design");
  const side = (to: boolean) => {
    setTwo(to);
    localStorage.setItem(TWO, to ? "1" : "0");
  };

  // The first reel of a month opens the page itself. The cursor waits for it, and lands in its name.
  const first = useRef(false);
  useEffect(() => {
    if (!view || !first.current) return;
    first.current = false;
    const end = 2 + view.state.doc.child(0).child(0).content.size;
    view.dispatch(view.state.tr.setSelection(TextSelection.create(view.state.doc, end)));
    setTimeout(() => view.focus());
  }, [view]);
  const start = useCallback(
    (reel: Node) => {
      setStarting(null);
      setTab("design");
      if (view) {
        const at = findReel(view.state.doc, cursorReel(view.state));
        const pos = at ? at.pos + at.node.nodeSize : view.state.doc.content.size;
        const tr = view.state.tr.insert(pos, reel);
        const end = pos + 2 + reel.child(0).content.size;
        view.dispatch(tr.setSelection(TextSelection.create(tr.doc, end)).scrollIntoView());
        // The window gives the cursor back to where it was, and then it comes here.
        setTimeout(() => view.focus());
        return;
      }
      const sync = new Sync(id, {
        type: (op) => store.typist.type(op),
        drop: () => {},
        restore: () => {},
      });
      first.current = true;
      sync.push(schema.nodes.doc.create(null, reel));
      store.typist.flush();
    },
    [view, store, id],
  );
  const add = (
    <Button onClick={(e) => setStarting({ still: e.detail === 0 })}>
      <Icon name="plus" />
      {w.months.add}
    </Button>
  );

  return (
    <div className="mid">
      <header className="top wr-top">
        <span className="crumb">
          {title ? (
            <>
              <Link to={mayRun(store.home()?.me) && of ? `/brands/${of}` : "/months"}>
                <bdi>{brand}</bdi>
              </Link>
              <em>/</em>
              <b data-of={brand}>{title}</b>
            </>
          ) : (
            <Link to="/months">{w.months.title}</Link>
          )}
        </span>
        <Saved />
        <span className="sp" />
        {told && (
          <Button look="quiet" onClick={() => setReading(true)}>
            {w.form.read}
          </Button>
        )}
        {some && view && (
          <>
            <span className="w-two" role="group" aria-label={w.write.toolbar}>
              <button
                type="button"
                aria-pressed={!two}
                aria-label={w.write.asPage}
                title={w.write.asPage}
                onClick={() => side(false)}
              >
                <Icon name="page" />
              </button>
              <button
                type="button"
                aria-pressed={two}
                aria-label={w.write.asTwo}
                title={w.write.asTwo}
                onClick={() => side(true)}
              >
                <Icon name="two" />
              </button>
            </span>
            {month.may && (
              <>
                <IconButton
                  icon="undo"
                  label={w.write.undo}
                  onClick={() => (undo(view.state, view.dispatch), view.focus())}
                />
                <IconButton
                  icon="redo"
                  label={w.write.redo}
                  onClick={() => (redo(view.state, view.dispatch), view.focus())}
                />
              </>
            )}
          </>
        )}
        {some && view && (
          <>
            <IconButton icon="search" label={w.take.find} onClick={() => setFinding(true)} />
            <Pop label={w.take.menu} button={w.take.menu} quiet>
              <Pick about={w.take.pdfLead} onPick={() => void go(`/months/${id}/scripts`)}>
                {w.take.pdf}
              </Pick>
              <Pick about={w.take.timelineLead} onPick={timeline}>
                {w.take.timeline}
              </Pick>
            </Pop>
          </>
        )}
        {month?.may && add}
      </header>
      {reading && told && <Answers of={told} onClose={() => setReading(false)} />}
      {!month ? (
        <main className="page">
          <div className="page-in">
            <NoCopy copy={state.months[id]} back={() => void go("/months")} />
          </div>
        </main>
      ) : (
        <div className="split">
          {some ? (
            <Desk
              key={id}
              month={month}
              two={two}
              onReady={setView}
              before={
                <>
                  {finding && view && (
                    <Find view={view} may={month.may} onClose={() => setFinding(false)} />
                  )}
                  <OldCopy copy={state.months[id]} />
                </>
              }
              past={setPast}
              aloud={setAloud}
              cut={setCut}
              after={
                <>
                  {past && <Past reel={past} onClose={() => setPast(null)} />}
                  {film && (
                    <CutWindow
                      reel={film}
                      all={month.reels}
                      may={month.may}
                      onClose={() => setCut(null)}
                    />
                  )}
                  {aloud && <Aloud reel={aloud} onClose={() => setAloud(null)} />}
                </>
              }
              panel={
                <aside className="side" aria-label={w.month.details}>
                  <Tabs now={now} set={setTab} />
                  {now === "design" && <Design />}
                  {now === "refs" && <RefsTab />}
                  {now === "day" && <Day />}
                  {now === "month" && (
                    <>
                      <Reels />
                      <About month={month} />
                    </>
                  )}
                </aside>
              }
            />
          ) : (
            <>
              <main className="page">
                <div className="page-in">
                  <OldCopy copy={state.months[id]} />
                  <Stateful
                    title={w.month.emptyTitle(monthName(month.name, lang, true))}
                    act={month.may && add}
                  >
                    {w.month.empty}
                  </Stateful>
                </div>
              </main>
              <aside className="side" aria-label={w.month.details}>
                <MonthRefs month={month} />
                <About month={month} />
              </aside>
            </>
          )}
        </div>
      )}
      {starting && (
        <Start still={starting.still} onClose={() => setStarting(null)} onStart={start} />
      )}
    </div>
  );
}

function Tabs({ now, set }: { now: Tab; set: (t: Tab) => void }) {
  const all = useWords();
  const w = { ...all.write.tabs, refs: all.shelf.tab };
  return (
    <div className="w-tabs" role="tablist">
      {(["design", "refs", "day", "month"] as const).map((t) => (
        <button
          key={t}
          type="button"
          role="tab"
          aria-selected={t === now}
          onMouseDown={(e) => e.preventDefault()}
          onClick={() => set(t)}
        >
          {w[t]}
        </button>
      ))}
    </div>
  );
}

function About({ month }: { month: Month }) {
  const { store } = useApp();
  const w = useWords();
  return (
    <>
      {mayRun(store.home()?.me) && <MonthPapers month={month} />}
      <ShootPart month={month} may={mayRun(store.home()?.me)} />
      {mayRun(store.home()?.me) && <MoneyDesk month={month} />}
      {mayRun(store.home()?.me) && month.people && (
        <ClientPeople month={month} people={month.people} />
      )}
      {mayRun(store.home()?.me) && <AskPart month={month} />}
      {mayRun(store.home()?.me) && <AskForm month={month} />}
      {mayRun(store.home()?.me) && <HelpPart month={month} />}
      <section>
        <div className="side-h">
          <h2 className="h2">{w.month.log}</h2>
        </div>
        {month.log?.length ? (
          <ul>
            {month.log.map((l) => (
              <Line key={l.id} line={l} />
            ))}
          </ul>
        ) : (
          <p className="mt">{w.month.logEmpty}</p>
        )}
      </section>
    </>
  );
}

function Line({ line }: { line: LogLine }) {
  const w = useWords();
  const lang = useLang();
  const who = line.me ? w.log.you : line.who;
  const name = line.name ?? "";
  const said = w.log[line.what as "month"] as ((who: string, name: string) => string) | undefined;
  const text = (said ?? w.log.other)(who, name);
  return (
    <li className={`ev${line.undone ? " off" : ""}`}>
      <span dir="auto">{text}</span>
      <span className="mt">
        {whenBig(line.at, lang)}
        {line.undone && `, ${w.log.undone}`}
      </span>
    </li>
  );
}
