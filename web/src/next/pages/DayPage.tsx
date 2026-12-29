import { Link, useNavigate, useParams, useSearchParams } from "react-router-dom";
import { useApp } from "../base/context";
import { Button, Said } from "../base/pieces";
import { NoCopy, OldCopy, Saved } from "../base/Trouble";
import { here } from "../day/day";
import { CallSheet } from "../shoot/CallSheet";
import type { Day } from "../shoot/day";
import { OnSet } from "../shoot/OnSet";
import { Plan } from "../shoot/Plan";
import { dayPress, useDay } from "../shoot/use";
import { dayName, useLang, useWords } from "../words";
import { useTitle } from "./title";

const TABS = ["plan", "set", "sheet"] as const;

/** One shoot day: the plan, the set, and the call sheet. */
export function DayPage() {
  const { id = "" } = useParams();
  const { day, copy } = useDay(id);
  const w = useWords().shoots;
  const lang = useLang();
  const go = useNavigate();
  const { store } = useApp();
  const [at, setAt] = useSearchParams();
  const name = day && (day.title || dayName(`${day.day}T12:00:00`, lang));
  useTitle(name ?? w.title);
  const asked = at.get("see") as (typeof TABS)[number] | null;
  const start = (d: Day) =>
    d.state === "on" || (d.state === "plan" && d.day === here()) ? "set" : "plan";
  const tab = asked && TABS.includes(asked) ? asked : day ? start(day) : "plan";
  const aside = () => {
    dayPress(store, id, "day_drop", {}, { what: "day", data: { ...day } }, "dropped");
    void go("/shoots");
  };
  return (
    <div className="mid">
      <header className="top sd-top">
        <span className="crumb">
          <Link to="/shoots">{w.title}</Link>
          <em>/</em>
          <b>{name && <Said>{name}</Said>}</b>
        </span>
        <Saved />
        <span className="sp" />
        {day && (
          <div className="seg" role="group" aria-label={w.views}>
            {TABS.map((t) => (
              <button
                key={t}
                type="button"
                aria-pressed={t === tab}
                onClick={() => setAt({ see: t }, { replace: true })}
              >
                {w.tabs[t]}
              </button>
            ))}
          </div>
        )}
      </header>
      {!day ? (
        <main className="page">
          <NoCopy copy={copy} back={() => void go("/shoots")} />
        </main>
      ) : (
        <>
          {tab === "plan" && <Plan day={day} />}
          {tab === "set" && <OnSet day={day} />}
          {tab === "sheet" && (
            <main className="page">
              <div className="page-in">
                <OldCopy copy={copy} />
                <CallSheet
                  sheet={day}
                  office
                  brands={day.brands.map((b) => ({
                    id: b,
                    name: store.home()!.brands.find((x) => x.id === b)?.name ?? "",
                  }))}
                />
                <p className="cs-drop">
                  <Button look="quiet" onClick={aside}>
                    {w.drop}
                  </Button>
                </p>
              </div>
            </main>
          )}
        </>
      )}
    </div>
  );
}
