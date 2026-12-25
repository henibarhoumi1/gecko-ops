import type { Month } from "../data/types";
import { useApp } from "../base/context";
import { Button } from "../base/pieces";
import { dinars } from "../offer/address";
import { calendarDay, useLang, useWords } from "../words";

/** What was agreed to be paid, and what has arrived. Marking it is all it takes: the shoot or the files open by themselves. */
export function MoneyPart({ month, may }: { month: Month; may?: boolean }) {
  const { store } = useApp();
  const w = useWords().money;
  const lang = useLang();
  if (!month.money?.length) return null;
  return (
    <section>
      <div className="side-h">
        <h2 className="h2">{w.title}</h2>
      </div>
      <ul className="list">
        {month.money.map((p) => (
          <li key={p.id} className="pe">
            <b>
              {w.label[p.label as "deposit"] ?? p.label}, {dinars(p.amount, lang)}
            </b>
            <span className="mt">
              {p.paid_on
                ? w.paid(calendarDay(p.paid_on, lang))
                : p.opens
                  ? w.opens[p.opens]
                  : w.waits}
            </span>
            {may && (
              <Button
                look={p.paid_on ? "quiet" : "plain"}
                onClick={() => store.press(p.paid_on ? "unpaid" : "paid", p.id)}
              >
                {p.paid_on ? w.notYet : w.arrived}
              </Button>
            )}
          </li>
        ))}
      </ul>
    </section>
  );
}
