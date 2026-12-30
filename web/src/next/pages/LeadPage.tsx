import { useState, type FormEvent } from "react";
import { useApp } from "../base/context";
import { Bad, Button, Field, Said, Stateful, Waiting, isArabic } from "../base/pieces";
import { digits, instagram, isMobile, useAsked, type Lead, type Message } from "../leads/leads";
import { calendarDay, useLang, useWords, whenBig } from "../words";
import { Nudges } from "../studio/Nudges";
import { EditLead } from "./EditLead";
import { NewOffer } from "./NewOffer";
import { useNo } from "./no";

type How = "answered" | "meeting" | "back" | "no" | "note" | "again";
type Tongue = "tn" | "fr" | "en";
const TONGUE = "gecko-next-tongue";
const tongues = (m: Message) => (["tn", "fr", "en"] as const).filter((t) => m[t]?.trim());

/** One lead: the words to send now, what to press once it's done, and everything we know. */
export function LeadPage({
  id,
  today,
  onNext,
  onHold,
  moved,
}: {
  id: string;
  today: string;
  onNext: () => void;
  /** Somebody works on this lead: it stays, even when the list of today lets go of it. */
  onHold: () => void;
  moved: () => void;
}) {
  const { store } = useApp();
  const w = useWords();
  const l = w.leads;
  const lang = useLang();
  const no = useNo();
  const { value: lead, trouble, again } = useAsked<Lead>("next_lead", { p_lead: id });
  const [win, setWin] = useState<"edit" | "offer" | null>(null);
  const [how, setHow] = useState<How | null>(null);
  const [bad, setBad] = useState("");
  if (!lead)
    return trouble ? (
      <Stateful title={w.states.goneTitle}>{w.no[trouble as "broken"] ?? w.no.broken}</Stateful>
    ) : (
      <Waiting />
    );

  const propose = () => {
    onHold();
    setWin("offer");
  };
  /** Pressed, and once the server has it, the lead moves on. */
  const did = async (what: How | "sent", more: Record<string, unknown> = {}) => {
    setBad("");
    const press = store.press("lead_did", id, { how: what, ...more });
    const done = what === "sent" || what === "back" || what === "no";
    try {
      await press.answer;
    } catch (e) {
      return setBad(no(e));
    }
    setHow(null);
    store.say(what === "sent" ? "lead_sent" : "lead_noted", lead.name, () => {
      void store.press("undo", press.id).answer.then(moved, () => {});
    });
    if (done) onNext();
    else moved();
    void again();
  };
  const message = lead.words[lead.step];
  const talks = lead.stage === "found" || lead.stage === "ready" || lead.stage === "waiting";
  const facts = [
    [l.care, lead.care],
    [l.offer, lead.offer],
    [l.idea, lead.idea],
    [l.why, lead.why],
    [l.who, lead.who],
  ].filter(([, text]) => text);
  return (
    <article className="lp">
      <header>
        <div>
          <h1 className="h1 big">
            <Said>{lead.name}</Said>
          </h1>
          <p className="mt">
            {[
              l.stage[lead.stage],
              lead.source === "website" && w.web.source,
              lead.kind === "partner" ? l.partner : lead.niche,
              lead.area,
              lead.rank && `${lead.rank}${lead.fit ? ` ${lead.fit}/5` : ""}`,
            ]
              .filter(Boolean)
              .join(", ")}
          </p>
        </div>
        <Button look="quiet" onClick={() => (onHold(), setWin("edit"))}>
          {l.edit}
        </Button>
      </header>

      {talks &&
        (message ? (
          <Now
            key={`${lead.id} ${lead.step} ${lead.rev}`}
            lead={lead}
            message={message}
            onSent={() => void did("sent")}
            onSaved={again}
          />
        ) : (
          <p className="lead">{lead.words.length ? l.allSent : l.noWords}</p>
        ))}

      {lead.offers.map((o) => (
        <p key={o.id} className="lp-offer">
          <a href={`/for/${o.code}`} target="_blank" rel="noreferrer">
            {o.title}
          </a>
          <span className="mt">{o.yes_at ? w.leads.logOf.agreed : l.opened(o.seen)}</span>
        </p>
      ))}

      <Nudges only={(x) => lead.offers.some((o) => o.id === x.offer)} />

      <section aria-label={l.what} className="lp-what">
        {!talks && lead.stage !== "won" && lead.stage !== "lost" && (
          <Button look="main" onClick={propose}>
            {l.propose}
          </Button>
        )}
        {(lead.stage === "won"
          ? (["note"] as const)
          : lead.stage === "lost"
            ? (["again", "note"] as const)
            : (["answered", "meeting", "back", "no", "note"] as const)
        )
          .filter((h) => !(h === "answered" && !talks))
          .map((h) => (
            <Button
              key={h}
              aria-expanded={how === h}
              onClick={() => (h === "again" ? void did(h) : setHow(how === h ? null : h))}
            >
              {l.how[h]}
            </Button>
          ))}
        {talks && (
          <Button look="quiet" onClick={propose}>
            {l.propose}
          </Button>
        )}
      </section>
      {how && <Happened key={how} how={how} today={today} onKeep={(more) => void did(how, more)} />}
      {bad && <Bad>{bad}</Bad>}

      <dl className="lp-facts">
        {facts.map(([what, text]) => (
          <div key={what}>
            <dt className="mt">{what}</dt>
            <dd>
              <Said>{text!}</Said>
            </dd>
          </div>
        ))}
        {lead.facts.map((f, i) => (
          <div key={i}>
            <dt className="mt">{f.what}</dt>
            <dd>
              {f.link ? (
                <a href={f.link} target="_blank" rel="noreferrer">
                  <Said>{f.text || f.link.replace(/^https?:\/\/(www\.)?/, "").slice(0, 60)}</Said>
                </a>
              ) : (
                <Said>{f.text ?? ""}</Said>
              )}
            </dd>
          </div>
        ))}
      </dl>

      {lead.more.length > 0 && (
        <section className="lp-more">
          <h2 className="h2">{l.others}</h2>
          {lead.more.map((m, i) => (
            <details key={i}>
              <summary>
                {m.title}
                {m.off && <span className="mt">, {l.off}</span>}
              </summary>
              {m.words.map((x, j) => (
                <p key={j} className={isArabic(x.tn ?? "") ? "ar" : undefined} dir="auto">
                  {x[tongues(x)[0] ?? "fr"]}
                </p>
              ))}
              {!m.off && talks && (
                <Button
                  onClick={() => {
                    const kept = lead.words.length
                      ? [{ title: lead.offer || l.others, words: lead.words }]
                      : [];
                    const more = [...lead.more.filter((_, k) => k !== i), ...kept];
                    void store
                      .press("lead_save", id, { words: m.words, more, step: 0, offer: m.title })
                      .answer.then(
                        () => (moved(), again()),
                        (e: unknown) => setBad(no(e)),
                      );
                  }}
                >
                  {l.useThese}
                </Button>
              )}
            </details>
          ))}
        </section>
      )}
      {lead.log.length > 0 && (
        <section>
          <h2 className="h2">{l.log}</h2>
          <ul>
            {lead.log.map((x) => (
              <li key={x.id} className={`ev${x.undone ? " off" : ""}`}>
                <span>
                  <bdi>{x.what === "web" ? w.web.source : x.who}</bdi>
                  {lang === "fr" && "\u00a0"}: {l.logOf[x.what] ?? x.what}
                  {x.text && (
                    <>
                      {". "}
                      <Said>{x.text}</Said>
                    </>
                  )}
                </span>
                <span className="mt">{whenBig(x.at, lang)}</span>
              </li>
            ))}
          </ul>
        </section>
      )}
      {win === "edit" && (
        <EditLead
          lead={lead}
          onClose={() => setWin(null)}
          onSaved={() => (moved(), void again())}
          onDropped={onNext}
        />
      )}
      {win === "offer" && (
        <NewOffer lead={lead} onClose={() => (setWin(null), moved(), void again())} />
      )}
    </article>
  );
}

/** The next message. It can be changed right here, and goes out from the person's own WhatsApp. */
function Now({
  lead,
  message,
  onSent,
  onSaved,
}: {
  lead: Lead;
  message: Message;
  onSent: () => void;
  onSaved: () => void;
}) {
  const { store } = useApp();
  const w = useWords();
  const l = w.leads;
  const lang = useLang();
  const can = tongues(message);
  const [tongue, setTongue] = useState<Tongue>(() => {
    const kept = localStorage.getItem(TONGUE) as Tongue | null;
    return kept && can.includes(kept) ? kept : (can[0] ?? "fr");
  });
  const [text, setText] = useState(message[tongue] ?? "");
  const [copied, setCopied] = useState(false);
  const changed = text !== (message[tongue] ?? "");
  const wa = lead.phone && isMobile(lead.phone);
  const enc = encodeURIComponent(text);
  const pick = (t: Tongue) => {
    localStorage.setItem(TONGUE, t);
    setTongue(t);
    setText(message[t] ?? "");
    setCopied(false);
  };
  return (
    <section className="lp-now">
      <div className="lp-top">
        <h2 className="h2">{l.message(lead.step + 1, lead.words.length)}</h2>
        {lead.due && <span className="mt">{calendarDay(lead.due, lang)}</span>}
        <span className="sp" />
        {can.length > 1 && (
          <div className="langs" role="group" aria-label={l.language}>
            {can.map((t) => (
              <button key={t} type="button" aria-pressed={t === tongue} onClick={() => pick(t)}>
                {l.langs[t]}
              </button>
            ))}
          </div>
        )}
      </div>
      <textarea
        className={`input${isArabic(text) ? " ar" : ""}`}
        dir="auto"
        aria-label={l.message(lead.step + 1, lead.words.length)}
        value={text}
        onChange={(e) => (setText(e.target.value), setCopied(false))}
      />
      {(message.attach || message.note) && (
        <p className="mt">
          {message.attach && <b>{l.attach(message.attach)}. </b>}
          {message.note}
        </p>
      )}
      <div className="lp-go">
        {wa ? (
          <a
            className="btn"
            href={`https://wa.me/${digits(lead.phone)}?text=${enc}`}
            target="_blank"
            rel="noreferrer"
          >
            {l.whatsapp}
          </a>
        ) : (
          lead.phone && (
            <a className="btn" href={`tel:+${digits(lead.phone)}`}>
              {l.call} <bdi>{lead.phone}</bdi>
            </a>
          )
        )}
        {lead.email && !wa && (
          <a
            className="btn"
            href={`mailto:${lead.email}?subject=${encodeURIComponent(message.subject ?? "Gecko")}&body=${enc}`}
          >
            {l.mail}
          </a>
        )}
        {lead.ig && !wa && (
          <a className="btn" href={instagram(lead.ig)} target="_blank" rel="noreferrer">
            {l.instagram}
          </a>
        )}
        <Button
          onClick={() =>
            void navigator.clipboard.writeText(text).then(
              () => setCopied(true),
              () => {},
            )
          }
        >
          {copied ? w.invite.copied : l.copy}
        </Button>
        {changed && (
          <Button
            onClick={() => {
              const words = lead.words.map((x, i) =>
                i === lead.step ? { ...x, [tongue]: text } : x,
              );
              void store.press("lead_save", lead.id, { words }).answer.then(onSaved, () => {});
            }}
          >
            {l.saveWords}
          </Button>
        )}
        <span className="sp" />
        <Button look="main" onClick={onSent}>
          {l.sent}
        </Button>
      </div>
    </section>
  );
}

function Happened({
  how,
  today,
  onKeep,
}: {
  how: How;
  today: string;
  onKeep: (more: { text: string; due?: string }) => void;
}) {
  const l = useWords().leads;
  const [text, setText] = useState("");
  const [due, setDue] = useState("");
  const [bad, setBad] = useState("");
  const dated = how === "meeting" || how === "back";
  const keep = (e: FormEvent) => {
    e.preventDefault();
    if (dated && !due) return setBad(l.needsDay);
    if (how === "note" && !text.trim()) return setBad(l.needsText);
    onKeep({ text: text.trim(), ...(due && { due }) });
  };
  return (
    <form className="lp-happened" onSubmit={keep}>
      {dated && (
        <Field
          label={l.day}
          type="date"
          min={today}
          value={due}
          autoFocus
          onChange={(e) => (setDue(e.target.value), setBad(""))}
        />
      )}
      <Field
        label={l.words}
        value={text}
        maxLength={4000}
        autoFocus={!dated}
        onChange={(e) => (setText(e.target.value), setBad(""))}
      />
      <Button look="main" type="submit">
        {l.keep}
      </Button>
      {bad && <Bad>{bad}</Bad>}
    </form>
  );
}
