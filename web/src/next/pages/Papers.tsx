import { useCallback, useEffect, useState } from "react";
import { Link, useNavigate } from "react-router-dom";
import type { Month, Paper } from "../data/types";
import type { Wire } from "../data/wire";
import { useApp } from "../base/context";
import { Bad, Button, Icon, Said, Waiting } from "../base/pieces";
import { goesTo } from "../base/plays";
import { Text } from "../base/Text";
import { useLang, useWords, when, type Words } from "../words";
import { useNo } from "./no";

/** "Claude" for what Claude made, "PDF" for a file that says so, "Page" for one written here. */
export function kindOf(p: Paper, w: Words): string {
  if (p.kind === "link") {
    const at = goesTo(p.url);
    return /(^|\.)claude\.(ai|site)$/.test(at) ? w.shelf.kind.claude : at;
  }
  if (p.kind === "file")
    return /\.([a-z0-9]{2,5})$/i.exec(p.name)?.[1]?.toUpperCase() ?? w.shelf.kind.file;
  return w.shelf.kind[p.kind];
}

/** Opens a file in a tab of its own. The tab opens with the press, and gets its address after: a phone refuses it otherwise. */
export async function openFile(wire: Wire, p: Paper): Promise<void> {
  const tab = window.open("", "_blank");
  try {
    const url = await wire.watch(`papers/${p.file}`);
    if (!tab) return void location.assign(url);
    tab.opener = null;
    tab.location.href = url;
  } catch (e) {
    tab?.close();
    throw e;
  }
}

/** The name of a paper, and the way into it: a page here, a link in a new tab, a file from its shelf. */
export function PaperName({ paper: p, onRead }: { paper: Paper; onRead?: (id: string) => void }) {
  const { store } = useApp();
  const no = useNo();
  const [bad, setBad] = useState("");
  const name = <Said>{p.title}</Said>;
  return (
    <>
      {p.kind === "link" ? (
        <a className="pa-n" href={p.url} target="_blank" rel="noreferrer">
          {name}
        </a>
      ) : p.kind === "file" ? (
        <button
          type="button"
          className="pa-n"
          onClick={() => {
            setBad("");
            openFile(store.wire, p).catch((e: unknown) => setBad(no(e)));
          }}
        >
          {name}
        </button>
      ) : onRead ? (
        <button type="button" className="pa-n" onClick={() => onRead(p.id)}>
          {name}
        </button>
      ) : (
        <Link className="pa-n" to={`/docs/${p.id}`}>
          {name}
        </Link>
      )}
      {bad && <Bad>{bad}</Bad>}
    </>
  );
}

/** One paper with its words, asked each time: somebody may have written since. */
export function usePaper(id: string) {
  const { store } = useApp();
  const no = useNo();
  const [paper, setPaper] = useState<Paper>();
  const [bad, setBad] = useState("");
  const look = useCallback(async () => {
    setBad("");
    try {
      setPaper(await store.wire.call<Paper>("next_paper", { p_id: id }));
    } catch (e) {
      setBad(no(e));
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps -- `no` is new each time, and says the same
  }, [store, id]);
  useEffect(() => void look(), [look]);
  return { paper: paper?.id === id ? paper : undefined, setPaper, bad, look };
}

/** On a month: this brand's strategy, and what else is kept about it. */
export function MonthPapers({ month }: { month: Month }) {
  const { store } = useApp();
  const w = useWords();
  const s = w.shelf;
  const go = useNavigate();
  const no = useNo();
  const [bad, setBad] = useState("");
  const [busy, setBusy] = useState(false);
  const all = month.papers ?? [];
  const plan = all.find((p) => p.kind === "strategy");
  const rest = all.filter((p) => p !== plan);
  const at = `/docs?brand=${month.brand.id}`;
  async function write() {
    setBusy(true);
    setBad("");
    const p_id = crypto.randomUUID();
    const title = s.strategyTitle(month.brand.name).slice(0, 200);
    try {
      await store.wire.call("next_paper_save", {
        p_id,
        p_data: { kind: "strategy", brand: month.brand.id, title },
      });
      void store.refresh();
      void go(`/docs/${p_id}?write`);
    } catch (e) {
      setBad(no(e));
      setBusy(false);
    }
  }
  return (
    <>
      <section>
        <div className="side-h">
          <h2 className="h2">{s.strategy}</h2>
          {plan ? (
            <Link className="btn" to={`/docs/${plan.id}`}>
              {s.open}
            </Link>
          ) : (
            <Button disabled={busy} onClick={() => void write()}>
              {s.strategyGo}
            </Button>
          )}
        </div>
        <p className="mt">{plan ? <Said>{plan.title}</Said> : s.strategyNone}</p>
        {bad && <Bad>{bad}</Bad>}
      </section>
      <section>
        <div className="side-h">
          <h2 className="h2">{s.papers}</h2>
          <Link className="btn" to={at}>
            {rest.length ? s.seeAll : s.add}
          </Link>
        </div>
        {!rest.length && <p className="mt">{s.papersNone}</p>}
        <ul className="list">
          {rest.slice(0, 5).map((p) => (
            <li className="pa-s" key={p.id}>
              <PaperName paper={p} />
              <span className="mt">
                <bdi>{kindOf(p, w)}</bdi>
              </span>
            </li>
          ))}
        </ul>
      </section>
    </>
  );
}

/** What Gecko chose to show a client. */
export function YourPapers({ papers, onRead }: { papers: Paper[]; onRead: (id: string) => void }) {
  const w = useWords();
  if (!papers.length) return null;
  return (
    <section>
      <h2 className="h2">{w.shelf.shared}</h2>
      <ul className="list">
        {papers.map((p) => (
          <li className="pa-s" key={p.id}>
            <PaperName paper={p} onRead={onRead} />
            <span className="mt">
              <bdi>{kindOf(p, w)}</bdi>
            </span>
          </li>
        ))}
      </ul>
    </section>
  );
}

/** A page Gecko shows a client. They read it, and it stays Gecko's to write. */
export function PaperPage({ id, onBack }: { id: string; onBack: () => void }) {
  const w = useWords();
  const lang = useLang();
  const { paper, bad, look } = usePaper(id);
  return (
    <>
      <Button look="quiet" className="cl-back" onClick={onBack}>
        <Icon name="left" />
        {w.shelf.backMonth}
      </Button>
      {paper ? (
        <article>
          <h1 className="h1 big">
            <Said>{paper.title}</Said>
          </h1>
          <p className="mt">{w.shelf.changed(when(paper.changed_at, lang))}</p>
          <Text>{paper.body ?? ""}</Text>
        </article>
      ) : bad ? (
        <>
          <Bad>{bad}</Bad>
          <Button onClick={() => void look()}>{w.states.again}</Button>
        </>
      ) : (
        <Waiting />
      )}
    </>
  );
}
