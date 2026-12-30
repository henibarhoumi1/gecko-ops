import { useState } from "react";
import { lookPath } from "../data/look";
import type { Month, Person } from "../data/types";
import { useApp } from "../base/context";
import { Button } from "../base/pieces";
import { dayName, useLang, useWords } from "../words";
import { Invite } from "./Invite";

/** Who can open this project, what their link lets them do, and the page as they see it. */
export function ClientPeople({ month, people }: { month: Month; people: Person[] }) {
  const w = useWords();
  const [win, setWin] = useState<{ person?: Person; still: boolean } | null>(null);
  return (
    <section>
      <div className="side-h">
        <h2 className="h2">{w.month.people}</h2>
        <Button onClick={(e) => setWin({ still: e.detail === 0 })}>{w.invite.go}</Button>
      </div>
      {people.length === 0 && <p className="mt">{w.month.nobody}</p>}
      <ul className="list">
        {people.map((p) => (
          <PersonRow
            key={p.id}
            month={month.id}
            person={p}
            onLink={(still) => setWin({ person: p, still })}
          />
        ))}
      </ul>
      {win && (
        <Invite
          brand={month.brand}
          person={win.person}
          still={win.still}
          onClose={() => setWin(null)}
        />
      )}
    </section>
  );
}

/** What stands under a client's name about their link. */
function PersonRow({
  month,
  person: p,
  onLink,
}: {
  month: string;
  person: Person;
  onLink: (still: boolean) => void;
}) {
  const { state } = useApp();
  const w = useWords();
  const lang = useLang();
  const live = p.link && (!p.link.until || new Date(p.link.until) > new Date());
  const link = !live
    ? p.in
      ? w.person.in
      : w.person.noLink
    : p.link!.until
      ? w.person.link(dayName(p.link!.until, lang))
      : state.silent
        ? w.person.waiting
        : w.saved.saving;
  const limits = [!p.decides && w.person.reads, !p.money && w.person.noMoney].filter(Boolean);
  return (
    <li className="pe">
      <b dir="auto">{p.name}</b>
      <span className="mt">
        {link}
        {limits.length > 0 && (
          <>
            <br />
            {limits.join(", ")}
          </>
        )}
      </span>
      <Button aria-label={w.person.newLinkFor(p.name)} onClick={(e) => onLink(e.detail === 0)}>
        {w.person.newLink}
      </Button>
      {p.link?.until !== undefined || p.in ? (
        <a
          className="pe-see"
          href={lookPath(p.id, month)}
          target="_blank"
          rel="noreferrer"
          aria-label={w.look.openFor(p.name)}
        >
          {w.look.open}
        </a>
      ) : null}
    </li>
  );
}
