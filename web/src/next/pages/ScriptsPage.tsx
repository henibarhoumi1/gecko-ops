import { useEffect, useState } from "react";
import { Link, useParams } from "react-router-dom";
import type { FullReel, Month } from "../data/types";
import { useApp } from "../base/context";
import { Button, Logo, Said, Stateful, Tick } from "../base/pieces";
import { NoCopy, Saved } from "../base/Trouble";
import { printAs } from "../studio/PaperSheet";
import { monthName, useLang, useWords } from "../words";
import { mmss, timeline, type PageLine } from "../write/page";
import { useTitle } from "./title";

/** The scripts of a month on paper: one page a reel, the picture beside the voice. */
export function ScriptsPage() {
  const { id = "" } = useParams();
  const { store, state } = useApp();
  const all = useWords();
  const w = all.take;
  const lang = useLang();
  useEffect(() => store.look(id), [store, id]);
  const month = store.month(id);
  const [shots, setShots] = useState(true);
  const [off, setOff] = useState<Set<string>>(new Set());
  const title = month ? `${month.brand.name}, ${monthName(month.name, lang, true)}` : w.pdf;
  useTitle(w.pdf, month?.brand.name);
  const reels = month?.reels.filter((r) => r.lines?.some((l) => l.text.trim())) ?? [];
  const name = (r: FullReel) => r.title.trim() || all.month.untitled;
  return (
    <div className="mid">
      <header className="top">
        <span className="crumb">
          <Link to={`/months/${id}`}>{title}</Link>
          <b>{w.pdf}</b>
        </span>
        <Saved />
        <span className="sp" />
        {reels.length > 0 && (
          <Button look="main" onClick={() => printAs(title)}>
            {w.print}
          </Button>
        )}
      </header>
      <main className="page fi-page">
        {!month ? (
          <NoCopy copy={state.months[id]} />
        ) : !reels.length ? (
          <Stateful title={w.nothing}>{w.nothingLead}</Stateful>
        ) : (
          <div className="fi-desk">
            <div className="fi-form">
              <Tick label={w.shots} on={shots} onSet={setShots} />
              <fieldset className="field">
                <legend>{w.which}</legend>
                {reels.map((r) => (
                  <Tick
                    key={r.id}
                    label={name(r)}
                    on={!off.has(r.id)}
                    onSet={(on) => {
                      const next = new Set(off);
                      if (on) next.delete(r.id);
                      else next.add(r.id);
                      setOff(next);
                    }}
                  />
                ))}
              </fieldset>
            </div>
            <section className="a4-pile">
              {reels
                .filter((r) => !off.has(r.id))
                .map((r) => (
                  <Script key={r.id} reel={r} name={name(r)} month={month} shots={shots} />
                ))}
            </section>
          </div>
        )}
      </main>
    </div>
  );
}

function Script({
  reel,
  name,
  month,
  shots,
}: {
  reel: FullReel;
  name: string;
  month: Month;
  shots: boolean;
}) {
  const all = useWords();
  const w = all.write;
  const lang = useLang();
  const page = (reel.lines ?? []) as PageLine[];
  const { blocks, total } = timeline(page);
  const line = (id: string) => page.find((l) => l.id === id)!;
  const loose = page.filter((l) => l.kind === "slide" || l.kind === "caption");
  const idea = page.find((l) => l.kind === "idea")?.text.trim();
  const how = (l: PageLine) =>
    [
      l.about.size && w.size[l.about.size as "wide"],
      l.about.lens && w.mm(l.about.lens),
      l.about.cam && w.cam[l.about.cam as "locked"],
      l.about.light && w.light[l.about.light as "lamp"],
      ...[l.about.where, ...(l.about.who ?? []), ...(l.about.bring ?? [])],
    ]
      .filter(Boolean)
      .join(", ");
  return (
    <div className="a4-room">
      <article className="a4 a4-script" aria-label={name}>
        <header>
          <Logo />
          <span>
            <Said>{`${month.brand.name}, ${monthName(month.name, lang, true)}`}</Said>
          </span>
        </header>
        <h1>
          <Said>{name}</Said>
        </h1>
        {idea && (
          <p className="a4-lead">
            <Said className="a4-text">{idea}</Said>
          </p>
        )}
        {reel.kind === "reel" && blocks.length > 0 && (
          <table>
            <thead>
              <tr>
                <th scope="col">{mmss(total)}</th>
                <th scope="col">{all.take.picture}</th>
                <th scope="col">{all.take.voice}</th>
              </tr>
            </thead>
            <tbody>
              {blocks.map((b) => (
                <tr key={b.id}>
                  <td>{mmss(b.start)}</td>
                  <td>
                    {b.see && (
                      <>
                        <Said className="a4-text">{line(b.see).text}</Said>
                        {shots && <span className="a4-how">{how(line(b.see))}</span>}
                      </>
                    )}
                  </td>
                  <td>
                    {b.lines
                      .map(line)
                      .filter((l) => l.kind !== "see" && l.text.trim())
                      .map((l) => (
                        <p key={l.id}>
                          {l.kind !== "say" && <span className="a4-how">{w.kind[l.kind]}</span>}
                          <Said className="a4-text">{l.text}</Said>
                        </p>
                      ))}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
        {loose.length > 0 && (
          <dl className="a4-box">
            {loose
              .filter((l) => l.text.trim())
              .map((l, i) => (
                <div key={l.id}>
                  <dt>{l.kind === "slide" ? w.number(w.kind.slide, i + 1) : w.kind[l.kind]}</dt>
                  <dd>
                    <Said className="a4-text">{l.text}</Said>
                  </dd>
                </div>
              ))}
          </dl>
        )}
      </article>
    </div>
  );
}
