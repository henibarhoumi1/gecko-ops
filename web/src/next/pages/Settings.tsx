import { useState } from "react";
import { Link, Navigate } from "react-router-dom";
import { useApp } from "../base/context";
import { Bad, Button, Field, Said, Waiting } from "../base/pieces";
import { Saved } from "../base/Trouble";
import { useAsked } from "../leads/leads";
import { dayName, monthName, useLang, useWords } from "../words";
import { useNo } from "./no";
import { People } from "./People";
import { Problems } from "./Problems";
import { SpaceLeft } from "./SpaceLeft";
import { mayRun } from "./Team";
import { useTitle } from "./title";

/** What somebody set aside, whatever it was. */
interface Away {
  id: string;
  kind: string;
  name: string;
  brand: string | null;
  at: string | null;
}
/** Who works here, what the studio sets for itself, and everything that was set aside. */
export function Settings() {
  const { store } = useApp();
  const all = useWords();
  const w = all.set;
  const no = useNo();
  const home = store.home()!;
  const founder = home.me?.role === "founder";
  const [win, setWin] = useState<"team" | "broke" | null>(null);
  const [bad, setBad] = useState("");
  useTitle(w.title);
  if (!mayRun(home.me)) return <Navigate to="/" replace />;
  const set = (what: "patience" | "edit_days", days: string) => {
    if (!home.settings || days === String(home.settings[what])) return;
    setBad("");
    const press = store.press("settings", crypto.randomUUID(), { [what]: Number(days) });
    press.answer.then(
      () => {
        store.say("studio.saved", "", () => (store.press("undo", press.id), store.say("undone")));
        void store.refresh();
      },
      (e: unknown) => setBad(no(e)),
    );
  };
  const days = (what: "patience" | "edit_days", label: string) => (
    <label className="field">
      <span>{label}</span>
      <select
        className="input"
        style={{ width: "auto" }}
        value={home.settings?.[what] ?? ""}
        onChange={(e) => set(what, e.target.value)}
      >
        {[1, 2, 3, 4, 5, 7, 10, 14].map((n) => (
          <option key={n} value={n}>
            {w.days(n)}
          </option>
        ))}
      </select>
    </label>
  );
  return (
    <div className="mid">
      <header className="top">
        <span className="crumb">
          <b>{w.title}</b>
        </span>
        <Saved />
      </header>
      <main className="page">
        <div className="page-in settings">
          <section>
            <h2 className="h2">{w.team}</h2>
            <p className="mt">{w.teamLead}</p>
            <dl>
              {w.roles.map(([name, sees]) => (
                <div key={name}>
                  <dt>{name}</dt>
                  <dd>{sees}</dd>
                </div>
              ))}
            </dl>
            {founder && <Button onClick={() => setWin("team")}>{w.open}</Button>}
          </section>
          <section>
            <h2 className="h2">{w.prices}</h2>
            <p className="mt">{w.pricesLead}</p>
            <Link className="btn" to="/finance?see=prices">
              {w.pricesOpen}
            </Link>
          </section>
          {founder && (
            <section>
              <h2 className="h2">{w.dates}</h2>
              {days("patience", w.patience)}
              {days("edit_days", w.editDays)}
              {bad && <Bad>{bad}</Bad>}
            </section>
          )}
          {founder && (
            <section>
              <h2 className="h2">{w.moving}</h2>
              <p className="mt">{w.movingLead}</p>
              <Link className="btn" to="/moving">
                {w.movingOpen}
              </Link>
            </section>
          )}
          <section>
            <h2 className="h2">{w.space}</h2>
            <p>
              <SpaceLeft />
            </p>
          </section>
          {founder && (
            <section>
              <h2 className="h2">{w.broke}</h2>
              <p className="mt">{w.brokeLead}</p>
              <Button onClick={() => setWin("broke")}>
                {w.brokeOpen}
                {!!home.problems && <span className="count">{home.problems}</span>}
              </Button>
            </section>
          )}
          <Aside />
        </div>
      </main>
      {win === "team" && <People onClose={() => setWin(null)} />}
      {win === "broke" && <Problems onClose={() => setWin(null)} />}
    </div>
  );
}

function Aside() {
  const { store } = useApp();
  const w = useWords().set;
  const all = useWords();
  const lang = useLang();
  const no = useNo();
  const { value, again } = useAsked<Away[]>("next_aside");
  const [find, setFind] = useState("");
  const [bad, setBad] = useState("");
  const name = (x: Away) =>
    x.kind === "month" ? monthName(x.name, lang, true) : x.name || all.month.untitled;
  const kind = (x: Away) => w.kind[x.kind as keyof typeof w.kind] ?? "";
  const back = async (x: Away) => {
    setBad("");
    const press = store.press("aside_back", x.id, { kind: x.kind });
    try {
      await press.answer;
      store.say("studio.back", name(x), () => {
        void store.press("undo", press.id).answer.then(again, () => {});
        store.say("undone");
      });
    } catch (e) {
      setBad(no(e));
    }
    void again();
    void store.refresh();
  };
  const shown = value?.filter((x) =>
    `${name(x)} ${kind(x)} ${x.brand ?? ""}`.toLowerCase().includes(find.trim().toLowerCase()),
  );
  return (
    <section>
      <h2 className="h2">{w.aside}</h2>
      <p className="mt">{w.asideLead}</p>
      {!value && <Waiting />}
      {value?.length === 0 && <p>{w.asideNone}</p>}
      {!!value?.length && (
        <>
          {value.length > 6 && (
            <Field
              label={all.studio.search}
              type="search"
              value={find}
              onChange={(e) => setFind(e.target.value)}
            />
          )}
          {bad && <Bad>{bad}</Bad>}
          {shown?.length === 0 && <p className="mt">{w.asideNot}</p>}
          <ul className="set-away">
            {shown?.map((x) => (
              <li key={x.id}>
                <span>
                  <b>
                    <Said>{name(x)}</Said>
                  </b>
                  <span className="mt">
                    <Said>
                      {[kind(x), x.brand, x.at && dayName(x.at, lang)].filter(Boolean).join(", ")}
                    </Said>
                  </span>
                </span>
                <Button aria-label={w.backOf(name(x))} onClick={() => void back(x)}>
                  {w.back}
                </Button>
              </li>
            ))}
          </ul>
        </>
      )}
    </section>
  );
}
