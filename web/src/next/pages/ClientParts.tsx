import { NavLink } from "react-router-dom";
import type { FullReel, Month } from "../data/types";
import { useApp } from "../base/context";
import { Face } from "../base/Face";
import { useOpen } from "../base/open";
import { Button, Icon, Said } from "../base/pieces";
import { here } from "../day/day";
import { printAs } from "../studio/PaperSheet";
import { ReportSheet } from "../studio/ReportSheet";
import { calendarDay, monthName, useLang, useWords } from "../words";
import { Handed } from "./HandOver";
import { MoneyPart, PaperRead } from "./MoneyPart";
import { PaperPage, YourPapers } from "./Papers";
import { YourRefs } from "./Refs";
import { TellCard, TellUs } from "./TellUs";

export const PARTS = ["shoot", "files", "payments", "results", "brand"] as const;
export type Part = (typeof PARTS)[number];
const ICONS = {
  shoot: "camera",
  files: "film",
  payments: "money",
  results: "chart",
  brand: "who",
} as const;
const handed = (m: Month) => m.reels.filter((r) => r.final);
/** A page is there once it has something to say. */
export function partsOf(m: Month): Part[] {
  return PARTS.filter(
    (p) =>
      p === "brand" ||
      (p === "shoot" && m.shoot) ||
      (p === "files" && handed(m).length) ||
      (p === "payments" && (m.money?.length || m.docs?.length)) ||
      (p === "results" && m.report),
  );
}
export function ClientNav({ month, part }: { month: Month; part?: Part }) {
  const w = useWords().yours;
  return (
    <nav className="cl-tabs" aria-label={w.nav}>
      <NavLink
        to={`/months/${month.id}`}
        end
        // The first page has no address of its own when somebody just arrived.
        className={part ? undefined : "active"}
        aria-current={part ? undefined : "page"}
      >
        <Icon name="sun" />
        <span>{w.home}</span>
      </NavLink>
      {partsOf(month).map((p) => (
        <NavLink key={p} to={`/months/${month.id}/${p}`}>
          <Icon name={ICONS[p]} />
          <span>{w[p]}</span>
        </NavLink>
      ))}
    </nav>
  );
}

export function ClientPart({ month, part }: { month: Month; part: Part }) {
  if (part === "shoot") return <ShootDay month={month} />;
  if (part === "files") return <Files month={month} />;
  if (part === "payments") return <Payments month={month} />;
  if (part === "results") return <Did month={month} />;
  return <Brand month={month} />;
}

/** When, where, who, and what to have ready. */
function ShootDay({ month }: { month: Month }) {
  const all = useWords();
  const w = all.yours;
  const lang = useLang();
  const { shoot } = month;
  const who = month.asks?.filter((a) => a.state === "yes") ?? [];
  if (!shoot)
    return (
      <>
        <h1 className="h1 big">{all.shoot.title}</h1>
        <p className="lead">{w.shootNone}</p>
      </>
    );
  return (
    <>
      <h1 className="h1 big">{all.shoot.when(calendarDay(shoot.day, lang), shoot.at ?? "")}</h1>
      {shoot.day < here() && <p className="lead">{w.past}</p>}
      {(shoot.place || shoot.address) && (
        <section>
          <h2 className="h2">{w.where}</h2>
          {shoot.place && (
            <p>
              <Said>{shoot.place}</Said>
            </p>
          )}
          {shoot.address && (
            <p className="mt">
              <Said>{shoot.address}</Said>
            </p>
          )}
          {shoot.map && (
            <a className="btn" href={shoot.map} target="_blank" rel="noreferrer">
              {w.map}
            </a>
          )}
        </section>
      )}
      {shoot.ready.length > 0 && (
        <section className="cl-shoot">
          <h2 className="h2">{all.shoot.forYou}</h2>
          <ul>
            {shoot.ready.map((x, i) => (
              <li key={i}>
                <Said>{x}</Said>
              </li>
            ))}
          </ul>
        </section>
      )}
      {who.length > 0 && (
        <section>
          <h2 className="h2">{w.who}</h2>
          <p className="mt">{w.whoLead}</p>
          <ul className="cl-who">
            {who.map((a) => (
              <li key={a.id}>
                <Face name={a.name} photo={a.photo} big />
                <span>
                  <Said>{a.name}</Said>
                  {a.role && (
                    <span className="mt">
                      <Said>{a.role}</Said>
                    </span>
                  )}
                </span>
              </li>
            ))}
          </ul>
        </section>
      )}
    </>
  );
}

function Files({ month }: { month: Month }) {
  const all = useWords();
  const w = all.yours;
  const reels = handed(month);
  const open = reels.filter((r) => !r.final!.locked);
  const name = (r: FullReel) => r.title.trim() || all.month.untitled;
  return (
    <>
      <h1 className="h1 big">{w.files}</h1>
      <p className="lead">
        {!reels.length ? w.filesNone : open.length ? w.filesLead(open.length) : w.locked}
      </p>
      {reels.map((r) => (
        <section key={r.id}>
          <h2 className="h2">
            <Said>{name(r)}</Said>
          </h2>
          {r.final!.locked ? <p className="mt">{w.locked}</p> : <Handed final={r.final!} />}
        </section>
      ))}
    </>
  );
}

function Payments({ month }: { month: Month }) {
  const all = useWords();
  const [reading, setReading] = useOpen("paper");
  if (reading && month.docs?.some((d) => d.id === reading))
    return <PaperRead month={month} id={reading} onBack={() => setReading(null)} />;
  return (
    <>
      <h1 className="h1 big">{all.yours.payments}</h1>
      <MoneyPart month={month} onRead={setReading} titled />
    </>
  );
}

function Did({ month }: { month: Month }) {
  const all = useWords();
  const lang = useLang();
  if (!month.report) return <p className="lead">{all.results.clientNone}</p>;
  return (
    <>
      <p className="cl-back">
        <Button
          onClick={() => printAs(`${month.brand.name}, ${monthName(month.name, lang, true)}`)}
        >
          {all.results.pdf}
        </Button>
      </p>
      <ReportSheet
        brand={month.brand.name}
        month={month.name}
        reels={month.reels.filter((r) => r.step === "live")}
        results={month.results ?? []}
        report={month.report}
        lang={lang}
      />
    </>
  );
}

/** Their brand as we know it, what they told us, their ideas, their papers, and who else can come in. */
function Brand({ month }: { month: Month }) {
  const { store } = useApp();
  const all = useWords();
  const w = all.yours;
  const [telling, tell] = useOpen("form");
  const [paper, setPaper] = useOpen("doc");
  const { brand } = month;
  const asks = month.may ? store.home()?.forms?.find((f) => f.month === month.id) : undefined;
  if (telling && asks) return <TellUs month={month} kind={asks.kind} onBack={() => tell(null)} />;
  if (paper && month.papers?.some((p) => p.id === paper))
    return <PaperPage id={paper} onBack={() => setPaper(null)} />;
  const say = (["voice", "dos", "donts"] as const).filter((k) => brand[k]);
  return (
    <>
      <div className="to-head">
        {brand.logo && <Face name={brand.name} photo={brand.logo} big />}
        <h1 className="h1 big">
          <Said>{brand.name}</Said>
        </h1>
      </div>
      {say.length > 0 && (
        <section>
          <p className="mt">{w.voiceLead}</p>
          <dl className="lp-facts">
            {say.map((k) => (
              <div key={k}>
                <dt className="mt">{w[k]}</dt>
                <dd>
                  <Said className="a4-text">{brand[k]!}</Said>
                </dd>
              </div>
            ))}
          </dl>
        </section>
      )}
      {asks && <TellCard asks={asks} brand={brand.name} onOpen={() => tell(month.id)} />}
      <YourRefs month={month} reel={null} />
      <YourPapers papers={month.papers ?? []} onRead={setPaper} />
      {!!month.with?.length && (
        <section>
          <h2 className="h2">{w.with}</h2>
          <ul className="to-week">
            {month.with.map((p) => (
              <li key={p.name + String(p.me)}>
                <span>
                  <bdi>{p.name}</bdi>
                  {p.me && `, ${w.you}`}
                </span>
                <span className="mt">
                  {[p.decides ? w.may.decides : w.may.reads, p.money && w.may.money]
                    .filter(Boolean)
                    .join(", ")}
                </span>
              </li>
            ))}
          </ul>
          <p className="mt">{w.gecko}</p>
        </section>
      )}
    </>
  );
}
