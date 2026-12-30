import { useEffect, useMemo, useState } from "react";
import { Navigate, useSearchParams } from "react-router-dom";
import { useApp } from "../base/context";
import { useNarrow } from "../base/narrow";
import { Button, Icon, Said, Stateful, Waiting } from "../base/pieces";
import { Saved } from "../base/Trouble";
import {
  STAGES,
  useAsked,
  type LeadRow,
  type Leads as List,
  type Stage,
  type Web,
} from "../leads/leads";
import { calendarDay, dayName, useLang, useWords } from "../words";
import { ClaudeKey } from "./ClaudeKey";
import { EditLead } from "./EditLead";
import { LeadPage } from "./LeadPage";
import { LoadLeads } from "./LoadLeads";
import { mayRun } from "./Team";
import { useTitle } from "./title";

/** Somebody who wrote to us by themselves, and hasn't heard back. */
const first = (x: LeadRow) => Number(x.source === "website" && x.stage === "answered");
const OPEN = new Set<Stage>(["answered", "meeting", "proposal"]);

/** From a name on a list to a client. Today says who is next, and the lead beside it says with which words. */
export function Leads() {
  const { store } = useApp();
  const w = useWords();
  const l = w.leads;
  const lang = useLang();
  const { value, trouble, again } = useAsked<List>("next_leads");
  // What the website kept since comes in now, and the list hears of it.
  const { value: web } = useAsked<Web>(mayRun(store.home()?.me) ? "next_web" : null);
  // Somebody wrote since: the list was read a moment too early, and it is read again.
  const came = web?.came;
  useEffect(() => {
    if (came) void again();
  }, [came, again]);
  const [params, setParams] = useSearchParams();
  const narrow = useNarrow();
  const [tab, setTab] = useState<"today" | "all">("today");
  const [find, setFind] = useState("");
  const [niche, setNiche] = useState("");
  const [stage, setStage] = useState<Stage | "">("");
  const [win, setWin] = useState<{ what: "add" | "load" | "claude"; file?: File } | null>(null);
  useTitle(l.title);
  const all = useMemo(() => value?.leads ?? [], [value]);
  const due = useMemo(
    () =>
      all
        .filter((x) => x.due && x.due <= value!.today && x.stage !== "won" && x.stage !== "lost")
        // Whoever answered comes before anybody new.
        .sort(
          (a, b) => Number(OPEN.has(b.stage)) - Number(OPEN.has(a.stage)) || first(b) - first(a),
        ),
    [all, value],
  );
  const me = store.home()?.me;
  if (!mayRun(me)) return <Navigate to="/" replace />;

  const words = find.trim().toLowerCase();
  const inNiche = all.filter(
    (x) =>
      (!niche || x.niche === niche) &&
      (!words ||
        [x.name, x.niche, x.area, x.phone, x.offer].join(" ").toLowerCase().includes(words)),
  );
  const shown = tab === "today" ? due : inNiche.filter((x) => !stage || x.stage === stage);
  const picked = params.get("l");
  const here = picked ?? shown[0]?.id;
  // On a phone it is the list or the lead, and the phone's own way back works.
  const open = (id: string | null) =>
    setParams(id ? { l: id } : {}, { replace: !narrow || !!picked });
  const one = narrow && !!picked;
  // Once somebody is done with, the next one is there.
  const next = () => {
    const i = shown.findIndex((x) => x.id === here);
    open(shown[i + 1]?.id ?? shown[i - 1]?.id ?? null);
    void again();
  };
  const row = (x: LeadRow) => {
    const late = x.due && x.due < value!.today;
    return (
      <li key={x.id}>
        <button
          type="button"
          className="le"
          aria-current={x.id === here || undefined}
          onClick={() => open(x.id)}
        >
          <b>
            <Said>{x.name}</Said>
          </b>
          <span className={`where${OPEN.has(x.stage) ? " now" : ""}`}>{l.stage[x.stage]}</span>
          <span className="mt">
            {[
              x.source === "website" && w.web.source,
              x.kind === "partner" ? l.partner : x.niche,
              x.area,
            ]
              .filter(Boolean)
              .join(", ")}
          </span>
          {x.due && x.stage !== "won" && (
            <span className="mt">
              {tab === "today" ? late && l.late(dayName(x.due, lang)) : dayName(x.due, lang)}
            </span>
          )}
        </button>
      </li>
    );
  };
  return (
    <div className="mid">
      <header className="top">
        <span className="crumb">
          <b>{l.title}</b>
        </span>
        <Saved />
        <span className="sp" />
        {me?.role === "founder" && value && (
          <Button look="quiet" onClick={() => setWin({ what: "claude" })}>
            {w.claude.open}
          </Button>
        )}
        {all.length > 0 && (
          <>
            <Button look="quiet" onClick={() => setWin({ what: "load" })}>
              {l.load}
            </Button>
            <Button
              {...(narrow && { "aria-label": l.add })}
              onClick={() => setWin({ what: "add" })}
            >
              <Icon name="plus" />
              {narrow ? w.studio.add : l.add}
            </Button>
          </>
        )}
      </header>
      {!value ? (
        <main className="page">
          <div className="page-in">
            {trouble ? (
              <Stateful
                title={trouble === "offline" ? w.states.offlineTitle : w.states.brokeTitle}
                act={<Button onClick={() => void again()}>{w.states.again}</Button>}
              >
                {w.no[trouble as "offline"] ?? w.no.broken}
              </Stateful>
            ) : (
              <Waiting />
            )}
          </div>
        </main>
      ) : !all.length ? (
        <main
          className="page"
          onDragOver={(e) => e.preventDefault()}
          onDrop={(e) => {
            e.preventDefault();
            setWin({ what: "load", file: e.dataTransfer.files[0] });
          }}
        >
          <div className="page-in">
            <Stateful
              title={l.emptyTitle}
              act={
                <span className="w-row">
                  <Button look="main" onClick={() => setWin({ what: "load" })}>
                    {l.load}
                  </Button>
                  <Button onClick={() => setWin({ what: "add" })}>{l.add}</Button>
                </span>
              }
            >
              {l.empty}
            </Stateful>
          </div>
        </main>
      ) : (
        <div className="leads">
          <aside aria-label={l.title} hidden={one}>
            <div className="w-tabs" role="tablist">
              {(["today", "all"] as const).map((t) => (
                <button
                  key={t}
                  type="button"
                  role="tab"
                  aria-selected={t === tab}
                  onClick={() => (setTab(t), open(null))}
                >
                  {l[t]} <span className="mt">{t === "today" ? due.length : all.length}</span>
                </button>
              ))}
            </div>
            {tab === "today" ? (
              <p className="mt le-lead">
                {calendarDay(value.today, lang)}. {l.dueNow(due.length)}.
                {!!web?.week && ` ${w.web.line(web.today, web.week)}.`}
              </p>
            ) : (
              <div className="le-find">
                <input
                  className="input"
                  type="search"
                  aria-label={l.search}
                  placeholder={l.search}
                  value={find}
                  onChange={(e) => setFind(e.target.value)}
                />
                <select
                  className="input"
                  aria-label={l.niche}
                  value={niche}
                  onChange={(e) => setNiche(e.target.value)}
                >
                  <option value="">{l.anyNiche}</option>
                  {[...new Set(all.map((x) => x.niche).filter(Boolean))].sort().map((n) => (
                    <option key={n}>{n}</option>
                  ))}
                </select>
                <div className="seg">
                  {STAGES.map((x) => {
                    const n = inNiche.filter((y) => y.stage === x).length;
                    return (
                      (n > 0 || x === stage) && (
                        <button
                          key={x}
                          type="button"
                          aria-pressed={x === stage}
                          onClick={() => setStage(x === stage ? "" : x)}
                        >
                          {l.stage[x]} {n}
                        </button>
                      )
                    );
                  })}
                </div>
              </div>
            )}
            {shown.length ? (
              <ul>{shown.map(row)}</ul>
            ) : (
              tab === "all" && <p className="mt le-lead">{l.none}</p>
            )}
          </aside>
          <main hidden={narrow && !one && shown.length > 0}>
            {one && (
              <Button look="quiet" onClick={() => open(null)}>
                <Icon name="left" />
                {l.list}
              </Button>
            )}
            {here ? (
              <LeadPage
                key={here}
                id={here}
                today={value.today}
                onNext={next}
                onHold={() => picked || narrow || open(here)}
                moved={again}
              />
            ) : (
              tab === "today" && <Stateful title={l.doneTitle}>{l.done}</Stateful>
            )}
          </main>
        </div>
      )}
      {win?.what === "add" && (
        <EditLead
          onClose={() => setWin(null)}
          onSaved={(id) => (setTab("all"), open(id), void again())}
        />
      )}
      {win?.what === "load" && (
        <LoadLeads file={win.file} onClose={() => setWin(null)} onLoaded={() => void again()} />
      )}
      {win?.what === "claude" && (
        <ClaudeKey now={value?.claude ?? null} onClose={() => setWin(null)} onChange={again} />
      )}
    </div>
  );
}
