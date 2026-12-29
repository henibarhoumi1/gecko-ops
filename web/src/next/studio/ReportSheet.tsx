import { Logo, Said } from "../base/pieces";
import { WORDS, monthName, type Lang } from "../words";
import { NUMBERS, latest, total, winner, type Report, type Result } from "./results";

const n = (x: number, lang: Lang) => x.toLocaleString(lang === "fr" ? "fr-FR" : "en-GB");
/** What a client reads about their month: the numbers, how many reels they come from, and what Gecko makes of them. */
export function ReportSheet({
  brand,
  month,
  reels,
  results,
  report,
  lang,
}: {
  brand: string;
  month: string;
  /** The reels that are online. */
  reels: { id: string; title: string }[];
  results: readonly Result[];
  report: Report;
  lang: Lang;
}) {
  const all = WORDS[lang];
  const w = all.results;
  const t = w.sheet;
  const sum = total(
    results,
    reels.map((r) => r.id),
  );
  const rows = reels
    .flatMap((r) => {
      const did = latest(results, r.id);
      return did ? [{ ...r, did }] : [];
    })
    .sort((a, b) => (b.did.views ?? 0) - (a.did.views ?? 0));
  const shown = NUMBERS.filter((k) => sum[k] !== undefined);
  // A page of paper holds four columns of numbers, and no more.
  const cols = shown.filter((k) => k !== "reach" && k !== "follows").slice(0, 5);
  const wins = rows.flatMap((r) => {
    const won = winner(results, r.id);
    return won ? [{ ...r, won }] : [];
  });
  const name = (r: { title: string }) => r.title.trim() || all.month.untitled;
  return (
    <div className="a4-room">
      <article className="a4 a4-report" lang={lang} aria-label={t.title}>
        <header>
          <Logo />
          <span>{t.kind}</span>
        </header>
        <h1>{t.title}</h1>
        <dl className="a4-meta">
          <div>
            <dt>{t.brand}</dt>
            <dd>
              <Said>{brand}</Said>
            </dd>
          </div>
          <div>
            <dt>{t.month}</dt>
            <dd>{monthName(month, lang)}</dd>
          </div>
          <div>
            <dt>{t.counted}</dt>
            <dd>{t.reels(sum.n, reels.length)}</dd>
          </div>
        </dl>
        {shown.length > 0 && (
          <dl className="a4-big">
            {shown.slice(0, 4).map((k) => (
              <div key={k}>
                <dd>{n(sum[k]!, lang)}</dd>
                <dt>{w.metric[k]}</dt>
              </div>
            ))}
          </dl>
        )}
        {report.words && (
          <p className="a4-lead">
            <Said className="a4-text">{report.words}</Said>
          </p>
        )}
        {rows.length > 0 && (
          <table>
            <thead>
              <tr>
                <th scope="col">{t.reel}</th>
                {cols.map((k) => (
                  <th scope="col" key={k}>
                    {w.metric[k]}
                  </th>
                ))}
                <th scope="col">{t.age}</th>
              </tr>
            </thead>
            <tbody>
              {rows.map((r) => (
                <tr key={r.id}>
                  <td>
                    <b>
                      <Said>{name(r)}</Said>
                    </b>
                  </td>
                  {cols.map((k) => (
                    <td key={k}>{r.did[k] !== undefined && n(r.did[k], lang)}</td>
                  ))}
                  <td>{r.did.at === "30" ? t.d30 : t.d7}</td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
        {(wins.length > 0 || report.next) && (
          <dl className="a4-box">
            {wins.length > 0 && (
              <div>
                <dt>{t.hooks}</dt>
                <dd>
                  {wins.map((r) => (
                    <span key={r.id} className="a4-text">
                      <Said>
                        {`${name(r)}${lang === "fr" ? " :" : ":"} ${w.won(
                          w.whichBig[r.won.hook],
                          n(Math.max(r.won.a, r.won.b), lang),
                          n(Math.min(r.won.a, r.won.b), lang),
                        )}\n`}
                      </Said>
                    </span>
                  ))}
                </dd>
              </div>
            )}
            {report.next && (
              <div>
                <dt>{w.next}</dt>
                <dd>
                  <Said className="a4-text">{report.next}</Said>
                </dd>
              </div>
            )}
          </dl>
        )}
        <footer>
          <dl className="a4-us">
            <div>
              <dt>{all.paper.site}</dt>
              <dd>gecko-creative.com</dd>
            </div>
          </dl>
        </footer>
      </article>
    </div>
  );
}
