import { Logo, Said } from "../base/pieces";
import { WHATSAPP } from "../base/studio";
import { WORDS, type Lang } from "../words";
import { linesTotal, totalOf, type Paper } from "./money";

const day = (at: string, lang: Lang) =>
  new Intl.DateTimeFormat(lang === "fr" ? "fr-FR" : "en-GB", {
    ...{ day: "numeric", month: "long", year: "numeric", timeZone: "UTC" },
  }).format(new Date(`${at}T12:00:00Z`));
/** 2 999, 1 499,500: no decimals when there are none, and all three when there are. */
const amount = (n: number, lang: Lang) =>
  new Intl.NumberFormat(lang === "fr" ? "fr-FR" : "en-GB", {
    minimumFractionDigits: Number.isInteger(n) ? 0 : 3,
    maximumFractionDigits: 3,
  }).format(n);
const phone = `+${WHATSAPP.replace(/^(\d{3})(\d{2})(\d{3})(\d{3})$/, "$1 $2 $3 $4")}`;

/** A quote or an invoice as it leaves the studio: one clean A4 page, in its own language, drawn at whatever width there is. */
export function PaperSheet({ paper: p, paid }: { paper: Paper; paid?: string | null }) {
  const w = WORDS[p.lang].paper;
  const n = (x: number) => amount(x, p.lang);
  const quote = p.type === "quote";
  const text = (x?: string) => (x ? <Said className="a4-text">{x}</Said> : null);
  const rows: [string, string | undefined][] = quote
    ? [
        [w.inside, p.inside],
        [w.outside, p.outside],
        [w.use, w.useIt],
        [w.pay.quote, p.terms],
      ]
    : [];
  const arrived = p.paid ?? paid;
  return (
    <div className="a4-room">
      <article className="a4" lang={p.lang} aria-label={p.number ?? w.draft}>
        <header>
          <Logo />
          <span>
            {w[p.type]}
            {!p.number && `, ${w.draft.toLowerCase()}`}
            {p.state === "void" && `, ${w.void.toLowerCase()}`}
          </span>
        </header>
        <h1>
          <Said>{p.title || w[p.type]}</Said>
          <i aria-hidden="true">***</i>
        </h1>
        <dl className="a4-meta">
          <div>
            <dt>{w.to[p.type]}</dt>
            <dd>
              <Said className="a4-text">
                {[p.to, p.address, p.contact].filter(Boolean).join("\n")}
              </Said>
            </dd>
          </div>
          <div>
            <dt>{w.from}</dt>
            <dd>{text(p.seller)}</dd>
          </div>
          <div>
            <dt>{w.number[p.type]}</dt>
            <dd>{p.number ?? w.draft}</dd>
          </div>
          <div>
            <dt>{w.date}</dt>
            <dd>{p.day && day(p.day, p.lang)}</dd>
            {p.until && (
              <>
                <dt>{w.until[p.type]}</dt>
                <dd>{day(p.until, p.lang)}</dd>
              </>
            )}
          </div>
        </dl>
        {p.intro && <p className="a4-lead">{text(p.intro)}</p>}
        <table>
          <thead>
            <tr>
              <th scope="col">{w.what}</th>
              <th scope="col">{w.qty}</th>
              <th scope="col">{w.price}</th>
              <th scope="col">{w.total}</th>
            </tr>
          </thead>
          <tbody>
            {(p.lines ?? []).map((l, i) => (
              <tr key={i}>
                <td>
                  <b>
                    <Said>{l.label}</Said>
                  </b>
                  {text(l.detail)}
                </td>
                <td>{n(l.qty)}</td>
                <td>{n(l.unit)}</td>
                <td>{n(Math.round(l.qty * l.unit * 1000) / 1000)}</td>
              </tr>
            ))}
          </tbody>
        </table>
        <dl className="a4-sum">
          {(!!p.less || !!p.more?.length) && (
            <div>
              <dt>{w.subtotal}</dt>
              <dd>{n(linesTotal(p))}</dd>
            </div>
          )}
          {!!p.less && (
            <div>
              <dt>{w.less}</dt>
              <dd>{n(-p.less)}</dd>
            </div>
          )}
          {p.more?.map((x, i) => (
            <div key={i}>
              <dt>
                <Said>{x.label}</Said>
              </dt>
              <dd>{n(x.amount)}</dd>
            </div>
          ))}
          <div className="a4-all">
            <dt>{w.all}</dt>
            <dd>{n(totalOf(p))} DT</dd>
          </div>
          {arrived && (
            <div>
              <dt>{w.paid(day(arrived, p.lang))}</dt>
            </div>
          )}
        </dl>
        {quote ? (
          <dl className="a4-box">
            {rows.map(
              ([name, said]) =>
                said && (
                  <div key={name}>
                    <dt>{name}</dt>
                    <dd>{text(said)}</dd>
                  </div>
                ),
            )}
          </dl>
        ) : (
          p.terms && (
            <dl className="a4-box">
              <div>
                <dt>{w.pay.invoice}</dt>
                <dd>{text(p.terms)}</dd>
              </div>
            </dl>
          )
        )}
        <footer>
          {quote && (
            <>
              <p className="a4-head">
                {w.agree} <em>{w.sign}</em>
              </p>
              <div className="a4-sign">
                <div>
                  <span>{w.agreed}</span>
                  <span>{w.who}</span>
                </div>
                <div>
                  <span>Gecko</span>
                  <span>{w.when}</span>
                </div>
              </div>
            </>
          )}
          <dl className="a4-us">
            <div>
              <dt>WhatsApp</dt>
              <dd>
                <bdi>{phone}</bdi>
              </dd>
            </div>
            <div>
              <dt>{w.email}</dt>
              <dd>contact@gecko-creative.com</dd>
            </div>
            <div>
              <dt>{w.site}</dt>
              <dd>gecko-creative.com</dd>
            </div>
          </dl>
        </footer>
      </article>
    </div>
  );
}

/** The browser's own way to a PDF. The page's name becomes the file's name. */
export function printPaper(p: Pick<Paper, "number" | "to" | "title">) {
  printAs([p.number, p.to || p.title].filter(Boolean).join(", "));
}
export function printAs(name: string) {
  const was = document.title;
  document.title = name;
  addEventListener("afterprint", () => (document.title = was), { once: true });
  window.print();
}
