import { useEffect, useRef, useState } from "react";
import type { Note } from "../data/store";
import { useApp } from "./context";
import { IconButton } from "./pieces";
import { useWords } from "../words";

const STAY = 6500;

/** What just happened, in one line, with its undo. It waits while a hand is on it. */
export function Notes() {
  const { store } = useApp();
  const w = useWords();
  const [notes, setNotes] = useState<Note[]>([]);
  const held = useRef(false);

  useEffect(() => store.onNote((n) => setNotes((all) => [...all.slice(-1), n])), [store]);
  const first = notes[0]?.id;
  useEffect(() => {
    if (!first) return;
    const drop = () => setNotes((all) => all.filter((n) => n.id !== first));
    let timer = setTimeout(function look() {
      if (held.current) timer = setTimeout(look, 1000);
      else drop();
    }, STAY);
    return () => clearTimeout(timer);
  }, [first]);

  const words = (n: Note) => {
    if (n.kind === "refused") return w.no[n.what as keyof typeof w.no] ?? w.no.broken;
    if (n.what === "month") return w.done.month(n.name ?? "");
    if (n.what === "aside") return w.write.done.aside(n.name ?? "");
    if (n.what === "restored") return w.write.done.back;
    if (n.what === "needs_content") return w.no.needs_content;
    if (n.what === "shoot") return w.shoot.saved;
    if (n.what === "brought") return w.bring.brought(n.name ?? "");
    if (n.what === "lead_sent") return w.leads.sentToast(n.name ?? "");
    if (n.what === "lead_noted") return w.leads.noted(n.name ?? "");
    if (n.what === "lead_dropped") return w.leads.dropped(n.name ?? "");
    if (n.what === "claude_off") return w.claude.offNow;
    if (n.what === "team_out") return w.team.outNow(n.name ?? "");
    if (n.what === "date") return w.calendar.saved(n.name ?? "");
    if (n.what === "date_drop") return w.calendar.dropped(n.name ?? "");
    if (n.what === "photo") return w.face.saved;
    if (n.what === "cut_seat") return w.post.sees(n.name ?? "");
    if (n.what === "cut_told") return w.post.told;
    if (n.what === "cut_shown") return w.post.shown;
    if (n.what === "joined") return w.join.done;
    if (n.what === "already") return w.review.alreadyDone;
    if (n.what === "filmed") return w.cut.filmed;
    if (n.what.startsWith("shoots.")) return w.shoots[n.what.slice(7) as "saved"];
    if (n.what === "timeline") return w.take.timelineSaid;
    if (n.what === "cast.onShoot") return w.cast.onShoot(n.name ?? "");
    if (n.what.startsWith("studio.")) {
      const said = w.studio[n.what.slice(7) as "saved"];
      return typeof said === "function" ? said(n.name ?? "") : w.done.undone;
    }
    if (n.what === "delivery_paid") return w.delivery.arrivedNow;
    if (n.what === "delivery_unpaid") return w.delivery.shutAgain;
    if (n.what === "delivery_off") return w.delivery.takenOff;
    if (n.what === "removed") return w.shelf.removed;
    if (n.what === "ideaSent") return w.shelf.sent;
    if (n.what === "answered") return w.read.thanks;
    return w.done.undone;
  };
  const drop = (id: string) => setNotes((all) => all.filter((n) => n.id !== id));
  return (
    <div
      className="notes"
      aria-live="polite"
      onPointerEnter={() => (held.current = true)}
      onPointerLeave={() => (held.current = false)}
      onFocus={() => (held.current = true)}
      onBlur={() => (held.current = false)}
    >
      {notes.map((n) => (
        <div className="note" key={n.id}>
          <span>{words(n)}</span>
          {n.undo && (
            <button
              type="button"
              onClick={() => {
                n.undo?.();
                drop(n.id);
              }}
            >
              {w.done.undo}
            </button>
          )}
          <IconButton icon="x" label={w.done.close} onClick={() => drop(n.id)} />
        </div>
      ))}
    </div>
  );
}
