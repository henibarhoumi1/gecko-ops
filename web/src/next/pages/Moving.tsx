import { useState, type ReactNode } from "react";
import { Navigate } from "react-router-dom";
import { useApp } from "../base/context";
import { Bad, Button, Said, Stateful, Waiting } from "../base/pieces";
import { Saved } from "../base/Trouble";
import { useAsked } from "../leads/leads";
import { saveFile } from "../studio/money";
import { copyPhotos, pagesText, type Moved, type Moving, type OldPage } from "../studio/moving";
import { monthName, useLang, useWords } from "../words";
import { Bring } from "./Bring";
import { LatestWindow } from "./Latest";
import { useNo } from "./no";
import { useTitle } from "./title";

type What = "people" | "money" | "tasks";
/** What the old app holds, and a press for each kind of it. For the founder. */
export function MovingIn() {
  const { store } = useApp();
  const all = useWords();
  const w = all.move;
  const lang = useLang();
  const no = useNo();
  const home = store.home()!;
  const founder = home.me?.role === "founder";
  const { value, trouble, again } = useAsked<Moving>(founder ? "next_moving" : null);
  const { value: pages } = useAsked<OldPage[]>(founder ? "next_old_pages" : null);
  const [said, setSaid] = useState<Partial<Record<What, string>>>({});
  const [bad, setBad] = useState<Partial<Record<What, string>>>({});
  const [busy, setBusy] = useState<What | null>(null);
  const [win, setWin] = useState<"bring" | { month: string; name: string } | null>(null);
  useTitle(w.title);
  if (!founder) return <Navigate to="/" replace />;
  const tell = (what: What, text: string) => setSaid((s) => ({ ...s, [what]: text }));

  const photos = async (before = "") => {
    const now = await store.wire.call<Moving>("next_moving");
    // One that stands on another site was tried when it came. It is tried again when somebody asks.
    if (!now.photos.length) return tell("people", before);
    const { done, left } = await copyPhotos(store, now.photos, (n) =>
      tell("people", w.photos(n, now.photos.length)),
    );
    const about = [before, done && w.photosDone(done), left && w.photosLeft(left)];
    tell("people", about.filter(Boolean).join(" "));
  };
  const run = async (what: What, go: () => Promise<void>) => {
    setBusy(what);
    setBad({});
    try {
      await go();
    } catch (e) {
      setBad({ [what]: no(e) });
    }
    setBusy(null);
    void again();
    void store.refresh();
  };
  const move = (what: What) =>
    run(what, async () => {
      const press = store.press("move_in", crypto.randomUUID(), { what });
      const got = (await press.answer) as Moved;
      const text = [w.came(got.new, got.known), got.left.length && w.left(got.left.join(", "))]
        .filter(Boolean)
        .join(" ");
      tell(what, text);
      if (got.new)
        store.say("studio.moved", String(got.new), () => {
          store.press("undo", press.id);
          tell(what, "");
          store.say("undone");
          void again();
        });
      if (what === "people") await photos(text);
    });
  const part = (what: What, lead: string) => {
    const n = value![what];
    const over = n.there === 0 || n.here >= n.there;
    return (
      <Part title={w[what]} lead={lead} state={w.there(n.there, n.here)}>
        {!over && (
          <Button
            look="main"
            disabled={!!busy}
            aria-label={w.bringOf(w[what])}
            onClick={() => void move(what)}
          >
            {busy === what ? w.going : w.bring}
          </Button>
        )}
        {what === "people" && value!.photos.length > 0 && over && (
          <Button disabled={!!busy} onClick={() => void run(what, () => photos())}>
            {w.photosAgain}
          </Button>
        )}
        <span role="status">
          <Said>{said[what] ?? ""}</Said>
        </span>
        {bad[what] && <Bad>{bad[what]}</Bad>}
      </Part>
    );
  };
  return (
    <div className="mid">
      <header className="top">
        <span className="crumb">
          <b>{w.title}</b>
        </span>
        <Saved />
      </header>
      <main className="page">
        <div className="page-in">
          <p className="lead">{w.lead}</p>
          {!value ? (
            trouble ? (
              <Stateful
                title={trouble === "offline" ? all.states.offlineTitle : all.bring.cant}
                act={<Button onClick={() => void again()}>{all.states.again}</Button>}
              >
                {trouble === "offline" && all.states.offline}
              </Stateful>
            ) : (
              <Waiting />
            )
          ) : (
            <ol className="mv">
              <Part
                title={w.campaigns}
                lead={w.campaignsLead}
                state={value.campaigns ? w.campaignsLeft(value.campaigns) : w.campaignsNone}
              >
                {value.campaigns > 0 && (
                  <Button onClick={() => setWin("bring")}>{all.bring.open}</Button>
                )}
              </Part>
              {value.months.map((m) => {
                const month = home.months.find((x) => x.id === m.id);
                if (!month) return null;
                const brand = home.brands.find((b) => b.id === month.brand)?.name ?? "";
                const name = `${brand}, ${monthName(month.name, lang, true)}`;
                return (
                  <Part
                    key={m.id}
                    title={name}
                    lead={w.latestLead}
                    state={m.news ? w.news(m.news) : w.noNews}
                  >
                    <Button
                      look={m.news ? "main" : "plain"}
                      aria-label={w.latestOf(name)}
                      onClick={() => setWin({ month: m.id, name })}
                    >
                      {w.latest}
                    </Button>
                  </Part>
                );
              })}
              {part("people", w.peopleLead)}
              {part("money", w.moneyLead)}
              {part("tasks", w.tasksLead)}
              <Part
                title={w.pages}
                lead={w.pagesLead}
                state={!pages ? "" : pages.length ? w.pagesN(pages.length) : w.pagesNone}
              >
                {!!pages?.length && (
                  <Button
                    onClick={() => saveFile(`${w.pagesFile}.md`, pagesText(pages), "text/markdown")}
                  >
                    {w.pagesKeep}
                  </Button>
                )}
              </Part>
            </ol>
          )}
        </div>
      </main>
      {win === "bring" && <Bring onClose={() => setWin(null)} />}
      {win && win !== "bring" && (
        <LatestWindow
          month={win.month}
          name={win.name}
          onClose={() => (setWin(null), void again())}
        />
      )}
    </div>
  );
}

function Part({
  title,
  lead,
  state,
  children,
}: {
  title: string;
  lead: string;
  state: string;
  children?: ReactNode;
}) {
  return (
    <li>
      <div>
        <h2 className="h2">
          <Said>{title}</Said>
        </h2>
        <p className="mt">{lead}</p>
        <p>{state}</p>
      </div>
      <div className="mv-do">{children}</div>
    </li>
  );
}
