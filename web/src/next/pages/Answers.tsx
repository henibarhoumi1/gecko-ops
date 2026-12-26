import { useState } from "react";
import type { Offer } from "../data/types";
import { Button, Said, Window } from "../base/pieces";
import { ASKED, GROUPS, answered, has, type Question } from "../offer/questions";
import { useLang, useWords, when } from "../words";

/** What a brand told Gecko about itself after its yes, to read and to take along. */
export function Answers({ offer, onClose }: { offer: Offer; onClose: () => void }) {
  const w = useWords();
  const f = w.form;
  const lang = useLang();
  const [copied, setCopied] = useState(false);
  const form = offer.form ?? {};
  const said = (q: Question) => {
    const a = form[q.id];
    return Array.isArray(a) ? a.map((k) => f.pick[q.id]?.[k] ?? k).join(", ") : (a ?? "").trim();
  };
  const label = (q: Question) => f.ask[q.id as keyof typeof f.ask];
  const groups = GROUPS.map((g) => ({
    name: f.group[g.id],
    asks: (g.asks as readonly Question[]).filter((q) => has(form[q.id])),
  })).filter((g) => g.asks.length);
  const copy = async () => {
    const all = groups.map(
      (g) => `${g.name}\n\n${g.asks.map((q) => `${label(q)}\n${said(q)}`).join("\n\n")}`,
    );
    await navigator.clipboard.writeText([offer.name, ...all].join("\n\n\n")).catch(() => {});
    setCopied(true);
  };
  return (
    <Window title={f.readOf(offer.name)} onClose={onClose} wide>
      <p className="mt">
        {!groups.length
          ? f.none
          : `${f.so(answered(form), ASKED.length)}. ${offer.form_done ? f.came(when(offer.form_done, lang)) : f.still}.`}
      </p>
      {groups.map((g) => (
        <section key={g.name} className="an">
          <h3 className="h2">{g.name}</h3>
          <dl>
            {g.asks.map((q) => (
              <div key={q.id}>
                <dt>{label(q)}</dt>
                <dd>
                  <Links>{said(q)}</Links>
                </dd>
              </div>
            ))}
          </dl>
        </section>
      ))}
      {groups.length > 0 && (
        <div className="win-end">
          <Button data-first onClick={() => void copy()}>
            {copied ? f.copied : f.copy}
          </Button>
        </div>
      )}
    </Window>
  );
}

/** Their words, with the addresses in them ready to press. */
function Links({ children }: { children: string }) {
  return children.split(/(https?:\/\/[^\s<>"]+)/).map((part, i) =>
    i % 2 ? (
      <a key={i} href={part} target="_blank" rel="noopener noreferrer">
        {part}
      </a>
    ) : (
      part && <Said key={i}>{part}</Said>
    ),
  );
}
