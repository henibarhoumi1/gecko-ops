import { useEffect, useRef, useState, type FormEvent } from "react";
import { Link, Navigate, useNavigate, useParams, useSearchParams } from "react-router-dom";
import type { Paper } from "../data/types";
import { Refused } from "../data/wire";
import { useApp } from "../base/context";
import { Bad, Button, Choice, Field, Icon, Said, Stateful, Waiting, Window } from "../base/pieces";
import { linkFrom } from "../base/plays";
import { Text } from "../base/Text";
import { useAsked } from "../leads/leads";
import { useLang, useWords, when } from "../words";
import { PaperName, kindOf, usePaper } from "./Papers";
import { mayRun } from "./Team";
import { useNo } from "./no";
import { useTitle } from "./title";

const MOST = 50 * 1024 * 1024;
const STUDIO = "studio";
type Who = NonNullable<Paper["who"]>;

/** The archive: every document of every brand, and of the studio itself. */
export function Docs() {
  const { store } = useApp();
  const w = useWords();
  const s = w.shelf;
  const lang = useLang();
  const [params, setParams] = useSearchParams();
  const [win, setWin] = useState<{ still: boolean; file?: File } | null>(null);
  const [edit, setEdit] = useState<Paper | null>(null);
  const [find, setFind] = useState("");
  const { value, trouble, again } = useAsked<Paper[]>("next_papers");
  const home = store.home()!;
  useTitle(s.title);
  if (!mayRun(home.me)) return <Navigate to="/" replace />;
  const at = params.get("brand") ?? "";
  const brand = (id: string | null) => home.brands.find((b) => b.id === id)?.name ?? s.studio;
  const all = value ?? [];
  const word = find.trim().toLowerCase();
  const list = all.filter(
    (p) =>
      (!at || (at === STUDIO ? !p.brand : p.brand === at)) &&
      (!word || `${p.title} ${p.name} ${brand(p.brand)}`.toLowerCase().includes(word)),
  );
  const add = (look: "main" | "plain") => (
    <Button look={look} onClick={(e) => setWin({ still: e.detail === 0 })}>
      <Icon name="plus" />
      {s.new}
    </Button>
  );
  const pick = (id: string) => setParams(id ? { brand: id } : {}, { replace: true });
  return (
    <div className="mid">
      <header className="top">
        <span className="crumb">
          <b>{s.title}</b>
        </span>
        <span className="sp" />
      </header>
      <main
        className="page"
        onDragOver={(e) => e.preventDefault()}
        onDrop={(e) => {
          e.preventDefault();
          const file = e.dataTransfer.files[0];
          if (file && !win) setWin({ still: false, file });
        }}
      >
        <div className="page-in">
          <div className="head">
            <div>
              <h1 className="h1">{s.title}</h1>
              <p className="mt">{s.lead}</p>
            </div>
            {all.length > 0 && add("plain")}
          </div>
          {(all.length > 0 || at) && (
            <div className="pa-top">
              <div className="seg" role="group" aria-label={s.brand}>
                {[
                  { id: "", name: s.all },
                  ...home.brands,
                  ...(all.some((p) => !p.brand) || at === STUDIO
                    ? [{ id: STUDIO, name: s.studio }]
                    : []),
                ].map((b) => (
                  <button
                    key={b.id}
                    type="button"
                    aria-pressed={b.id === at}
                    onClick={() => pick(b.id)}
                  >
                    <bdi>{b.name}</bdi>
                  </button>
                ))}
              </div>
              <input
                className="input"
                type="search"
                dir="auto"
                aria-label={s.search}
                placeholder={s.search}
                value={find}
                onChange={(e) => setFind(e.target.value)}
              />
            </div>
          )}
          {!value ? (
            trouble ? (
              <Stateful
                title={trouble === "offline" ? w.no.offline : w.no.broken}
                act={<Button onClick={() => void again()}>{w.states.again}</Button>}
              >
                {s.lead}
              </Stateful>
            ) : (
              <Waiting />
            )
          ) : !list.length ? (
            word ? (
              <p className="lead">{s.notFound}</p>
            ) : (
              <Stateful title={s.emptyTitle} act={add("main")}>
                {s.emptyLead}
              </Stateful>
            )
          ) : (
            <ul className="list">
              {list.map((p) => (
                <li className="pa" key={p.id}>
                  <div>
                    <PaperName paper={p} />
                    <span className="mt">
                      {!at && (
                        <>
                          <bdi>{brand(p.brand)}</bdi>
                          {", "}
                        </>
                      )}
                      {s.changed(when(p.changed_at, lang)).toLowerCase()}
                    </span>
                  </div>
                  <span className="pa-k">
                    <bdi>{kindOf(p, w)}</bdi>
                  </span>
                  <span className={`pa-w${p.who === "client" ? " now" : ""}`}>
                    {s.may[p.who ?? "gecko"]}
                  </span>
                  <Button
                    look="quiet"
                    aria-label={`${s.settings}, ${p.title}`}
                    onClick={() => setEdit(p)}
                  >
                    {s.edit}
                  </Button>
                </li>
              ))}
            </ul>
          )}
        </div>
      </main>
      {win && (
        <NewPaper
          still={win.still}
          dropped={win.file}
          brand={at === STUDIO ? "" : at || undefined}
          has={all}
          onClose={() => setWin(null)}
          onMade={again}
        />
      )}
      {edit && <Settings paper={edit} onClose={() => setEdit(null)} onSaved={again} />}
    </div>
  );
}

function Brand({ value, onPick }: { value: string; onPick: (id: string) => void }) {
  const { store } = useApp();
  const s = useWords().shelf;
  return (
    <Choice
      label={s.brand}
      value={value}
      onPick={onPick}
      options={[
        ...(store.home()?.brands ?? []).map((b) => ({ value: b.id, label: b.name })),
        { value: "", label: s.studio },
      ]}
    />
  );
}
function Access({
  value,
  onPick,
  brand,
  me = true,
}: {
  value: Who;
  onPick: (w: Who) => void;
  brand: string;
  /** Only its author can keep it for themselves. */
  me?: boolean;
}) {
  const s = useWords().shelf;
  const all: Who[] = [
    ...(me ? (["me"] as const) : []),
    "gecko",
    ...(brand ? (["client"] as const) : []),
  ];
  return (
    <>
      <Choice
        label={s.who}
        value={value}
        onPick={onPick}
        options={all.map((x) => ({ value: x, label: s.may[x] }))}
      />
      <p className="mt" style={{ marginTop: -10 }}>
        {s.mayNote}
      </p>
    </>
  );
}

type What = "strategy" | "text" | "link" | "file";
function NewPaper({
  onClose,
  onMade,
  still,
  dropped,
  brand: first,
  has,
}: {
  onClose: () => void;
  onMade: () => Promise<void>;
  still?: boolean;
  dropped?: File;
  brand?: string;
  has: Paper[];
}) {
  const { store } = useApp();
  const w = useWords();
  const s = w.shelf;
  const no = useNo();
  const go = useNavigate();
  const [id] = useState(() => crypto.randomUUID());
  const [what, setWhat] = useState<What>(dropped ? "file" : "link");
  const [brand, setBrand] = useState(first ?? "");
  const [who, setWho] = useState<Who>("gecko");
  const [title, setTitle] = useState("");
  const [url, setUrl] = useState("");
  const [body, setBody] = useState("");
  const [file, setFile] = useState<File | null>(null);
  const [bad, setBad] = useState("");
  const [busy, setBusy] = useState(false);
  const [over, setOver] = useState(false);
  const pick = useRef<HTMLInputElement>(null);
  const take = (f?: File) => {
    if (!f) return;
    setBad("");
    if (f.size > MOST) return setBad(s.tooBig);
    setFile(f);
    setTitle((t) => t || f.name.replace(/\.[a-z0-9]{1,5}$/i, "").replace(/[_-]+/g, " "));
  };
  useEffect(() => take(dropped), []); // eslint-disable-line react-hooks/exhaustive-deps -- once, as the window opens
  // One strategy for each brand. Where there is one, the way to change it is to open it.
  const mayPlan = !!brand && !has.some((p) => p.kind === "strategy" && p.brand === brand);
  const kind = what === "strategy" && !mayPlan ? "text" : what;
  const name =
    title.trim() ||
    (kind === "strategy"
      ? s.strategyTitle(store.home()?.brands.find((b) => b.id === brand)?.name ?? "")
      : "");

  async function make(e: FormEvent) {
    e.preventDefault();
    setBad("");
    const link = kind === "link" ? linkFrom(url) : "";
    if (link === null) return setBad(s.notLink);
    if (kind === "file" && !file) return setBad(s.needsFile);
    if (!name) return setBad(s.needsName);
    const p_data: Record<string, unknown> = {
      ...{ kind, brand: brand || null, title: name.slice(0, 200) },
      who: who === "client" && !brand ? "gecko" : who,
    };
    setBusy(true);
    try {
      if (kind === "link") p_data.url = link;
      else if (kind !== "file") p_data.body = body;
      else if (/\.(md|markdown|txt)$/i.test(file!.name) && file!.size < 190_000) {
        // Words are better read here than downloaded.
        p_data.kind = "text";
        p_data.body = await file!.text();
      } else {
        // Its own name may hold letters a shelf refuses: it is kept beside, and the file lies under a plain one.
        const end = /\.([a-z0-9]{1,8})$/i.exec(file!.name)?.[1]?.toLowerCase();
        const path = `${id}/file${end ? `.${end}` : ""}`;
        await store.wire.put("papers", path, file!);
        Object.assign(p_data, { file: path, name: file!.name.slice(0, 300), size: file!.size });
      }
      await store.wire.call("next_paper_save", { p_id: id, p_data });
      void store.refresh();
      await onMade();
      onClose();
      if (p_data.kind === "text" || p_data.kind === "strategy") void go(`/docs/${id}`);
    } catch (error) {
      setBad(no(error));
      setBusy(false);
    }
  }
  return (
    <Window title={s.new} onClose={onClose} still={still}>
      <form
        className="win-in"
        style={{ padding: 0 }}
        onSubmit={(e) => void make(e)}
        onDragOver={(e) => (e.preventDefault(), setOver(true))}
        onDragLeave={() => setOver(false)}
        onDrop={(e) => {
          e.preventDefault();
          setOver(false);
          if (e.dataTransfer.files[0]) setWhat("file");
          take(e.dataTransfer.files[0]);
        }}
      >
        <Brand value={brand} onPick={setBrand} />
        <Choice<What>
          label={s.what}
          value={kind}
          onPick={(x) => (setWhat(x), setBad(""))}
          options={(
            ["link", "file", "text", ...(mayPlan ? (["strategy"] as const) : [])] as const
          ).map((x) => ({ value: x, label: s.kind[x] }))}
        />
        {kind === "link" && (
          <Field
            label={s.address}
            placeholder={s.addressHint}
            value={url}
            inputMode="url"
            autoComplete="off"
            maxLength={2000}
            onChange={(e) => (setUrl(e.target.value), setBad(""))}
          />
        )}
        {kind === "file" && (
          <>
            <input
              ref={pick}
              type="file"
              hidden
              aria-label={s.drop}
              onChange={(e) => take(e.target.files?.[0])}
            />
            <button
              type="button"
              className={`dropper${over ? " over" : ""}${file ? " full" : ""}`}
              onClick={() => pick.current?.click()}
            >
              <b>{file ? file.name : s.drop}</b>
              <span className="mt">{file ? s.another : s.dropLead}</span>
            </button>
          </>
        )}
        <Field
          label={s.name}
          value={title}
          placeholder={kind === "strategy" ? name : undefined}
          maxLength={200}
          autoComplete="off"
          onChange={(e) => (setTitle(e.target.value), setBad(""))}
        />
        {(kind === "text" || kind === "strategy") && (
          <label className="field">
            <span>{s.body}</span>
            <textarea
              className="input"
              dir="auto"
              rows={8}
              maxLength={200000}
              placeholder={s.bodyHint}
              value={body}
              onChange={(e) => setBody(e.target.value)}
            />
          </label>
        )}
        <Access value={who === "client" && !brand ? "gecko" : who} onPick={setWho} brand={brand} />
        {bad && <Bad>{bad}</Bad>}
        <div className="win-end">
          {busy && (
            <span className="mt" role="status">
              {w.saved.saving}
            </span>
          )}
          <Button type="submit" look="main" disabled={busy}>
            {s.keep}
          </Button>
        </div>
      </form>
    </Window>
  );
}

/** Its name, its brand, its link, who opens it, and the way out. */
function Settings({
  paper: p,
  onClose,
  onSaved,
  onGone,
}: {
  paper: Paper;
  onClose: () => void;
  onSaved: () => Promise<unknown>;
  onGone?: () => void;
}) {
  const { store } = useApp();
  const w = useWords();
  const s = w.shelf;
  const no = useNo();
  const [title, setTitle] = useState(p.title);
  const [brand, setBrand] = useState(p.brand ?? "");
  const [who, setWho] = useState<Who>(p.who ?? "gecko");
  const [url, setUrl] = useState(p.url);
  const [bad, setBad] = useState("");
  const [busy, setBusy] = useState(false);
  const access = who === "client" && !brand ? "gecko" : who;
  const keep = async (p_data: Record<string, unknown>) => {
    setBusy(true);
    setBad("");
    try {
      await store.wire.call("next_paper_save", { p_id: p.id, p_data });
      void store.refresh();
      return true;
    } catch (e) {
      setBad(no(e));
      setBusy(false);
      return false;
    }
  };
  async function save(e: FormEvent) {
    e.preventDefault();
    const link = p.kind === "link" ? linkFrom(url) : p.url;
    if (link === null) return setBad(s.notLink);
    if (!title.trim()) return setBad(s.needsName);
    const data = {
      ...{ title: title.trim(), who: access, url: link },
      ...(p.kind === "strategy" ? {} : { brand: brand || null }),
    };
    if (!(await keep(data))) return;
    await onSaved();
    onClose();
  }
  return (
    <Window title={s.settings} onClose={onClose}>
      <form className="win-in" style={{ padding: 0 }} onSubmit={(e) => void save(e)}>
        <Field
          label={s.name}
          value={title}
          maxLength={200}
          data-first
          onChange={(e) => setTitle(e.target.value)}
        />
        {p.kind === "link" && (
          <Field
            label={s.address}
            value={url}
            maxLength={2000}
            onChange={(e) => setUrl(e.target.value)}
          />
        )}
        {p.kind !== "strategy" && <Brand value={brand} onPick={setBrand} />}
        <Access value={access} onPick={setWho} brand={brand} me={p.mine} />
        {bad && <Bad>{bad}</Bad>}
        <div className="win-end">
          <Button
            look="quiet"
            disabled={busy}
            onClick={async () => {
              if (!(await keep({ gone: true }))) return;
              store.say("removed", undefined, () => {
                void store.wire
                  .call("next_paper_save", { p_id: p.id, p_data: { gone: false } })
                  .then(() => (void store.refresh(), onSaved()))
                  .catch((e: unknown) => store.report(e));
              });
              onClose();
              if (onGone) onGone();
              else await onSaved();
            }}
          >
            {s.remove}
          </Button>
          <span className="sp" />
          <Button type="submit" look="main" disabled={busy}>
            {s.save}
          </Button>
        </div>
      </form>
    </Window>
  );
}

const draftAt = (id: string) => `gecko-next-doc-${id}`;
interface Draft {
  body: string;
  seen: string;
}
function draftOf(id: string): Draft | null {
  try {
    return JSON.parse(localStorage.getItem(draftAt(id)) ?? "null") as Draft | null;
  } catch {
    return null;
  }
}
function keepDraft(id: string, draft: Draft | null) {
  try {
    if (draft) localStorage.setItem(draftAt(id), JSON.stringify(draft));
    else localStorage.removeItem(draftAt(id));
  } catch {
    // No room on this device: the words are still on the screen.
  }
}

/** One page: read it, or write it. What isn't saved yet is kept on this device. */
export function DocPage() {
  const { id = "" } = useParams();
  const { store } = useApp();
  const w = useWords();
  const s = w.shelf;
  const lang = useLang();
  const no = useNo();
  const go = useNavigate();
  const [params, setParams] = useSearchParams();
  const { paper, setPaper, bad: lost, look } = usePaper(id);
  const [body, setBody] = useState<{ of: string; text: string; seen: string } | null>(null);
  const [bad, setBad] = useState("");
  const [busy, setBusy] = useState(false);
  const [settings, setSettings] = useState(false);
  const home = store.home()!;
  useTitle(paper?.title, s.title);
  const asked = params.has("write");
  if (paper && asked && body?.of !== id) {
    const draft = draftOf(id);
    setBody({
      of: id,
      text: draft?.body ?? paper.body ?? "",
      seen: draft?.seen ?? paper.changed_at,
    });
  }
  // Closed: the next time starts from the page as it is then.
  if (!asked && body) setBody(null);
  if (!mayRun(home.me)) return <Navigate to="/" replace />;
  const brand = home.brands.find((b) => b.id === paper?.brand);
  const writing = asked && body?.of === id ? body : null;
  const stop = () => {
    setBad("");
    setParams({}, { replace: true });
  };
  async function save() {
    if (!writing) return;
    setBusy(true);
    setBad("");
    try {
      setPaper(
        await store.wire.call<Paper>("next_paper_save", {
          p_id: id,
          p_data: { body: writing.text, seen: writing.seen },
        }),
      );
      keepDraft(id, null);
      void store.refresh();
      stop();
    } catch (e) {
      setBad(e instanceof Refused && e.code === "changed_since" ? s.clash : no(e));
    }
    setBusy(false);
  }
  return (
    <div className="mid">
      <header className="top">
        <span className="crumb">
          <Link to={brand ? `/docs?brand=${brand.id}` : "/docs"}>
            <bdi>{brand?.name ?? s.title}</bdi>
          </Link>
          {paper && (
            <>
              <em>/</em>
              <b>
                <bdi>{paper.title}</bdi>
              </b>
            </>
          )}
        </span>
        <span className="sp" />
        {paper && !writing && (
          <>
            <Button look="quiet" onClick={() => setSettings(true)}>
              {s.settings}
            </Button>
            <Button onClick={() => setParams({ write: "" }, { replace: true })}>{s.edit}</Button>
          </>
        )}
        {writing && (
          <>
            <Button
              look="quiet"
              disabled={busy}
              onClick={() => {
                keepDraft(id, null);
                stop();
                void look();
              }}
            >
              {s.cancel}
            </Button>
            <Button look="main" disabled={busy} onClick={() => void save()}>
              {s.save}
            </Button>
          </>
        )}
      </header>
      <main className="page">
        <div className="page-in doc">
          {!paper ? (
            lost ? (
              <Stateful
                title={lost}
                act={<Button onClick={() => void go("/docs")}>{s.back}</Button>}
              >
                {s.lead}
              </Stateful>
            ) : (
              <Waiting />
            )
          ) : (
            <>
              <p className="mt">
                {s.changed(when(paper.changed_at, lang))}
                {paper.by && (
                  <>
                    {". "}
                    <Said>{s.by(paper.by)}</Said>
                  </>
                )}
                {`. ${s.who}: `}
                {s.may[paper.who ?? "gecko"]}
              </p>
              {bad && <Bad>{bad}</Bad>}
              {writing ? (
                <>
                  {writing.text !== (paper.body ?? "") && draftOf(id) && (
                    <p className="mt">{s.draft}</p>
                  )}
                  <textarea
                    className="input doc-w"
                    dir="auto"
                    autoFocus
                    aria-label={s.body}
                    placeholder={s.bodyHint}
                    maxLength={200000}
                    value={writing.text}
                    onChange={(e) => {
                      const text = e.target.value;
                      setBody({ ...writing, text });
                      keepDraft(id, { body: text, seen: writing.seen });
                    }}
                  />
                </>
              ) : (
                <Text>{paper.body ?? ""}</Text>
              )}
            </>
          )}
        </div>
      </main>
      {settings && paper && (
        <Settings
          paper={paper}
          onClose={() => setSettings(false)}
          onSaved={look}
          onGone={() => void go("/docs", { replace: true })}
        />
      )}
    </div>
  );
}
