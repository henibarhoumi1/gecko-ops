import { useState } from "react";
import type { FullReel, GivenLine, Item, Month } from "../data/types";
import { useApp } from "../base/context";
import { Button, Said, isArabic } from "../base/pieces";
import { useWords } from "../words";
import { Diff } from "../write/Diff";
import { timeline } from "../write/page";
import { ClientCut } from "./ClientCut";
import { GeckoRefs, YourRefs } from "./Refs";

/** One reel, as it was given to the client. They read it, change words on the line itself, and say yes. */
export function ClientReel({
  month,
  reel,
  next,
  onBack,
  onNext,
}: {
  month: Month;
  reel: FullReel;
  next: boolean;
  onBack: () => void;
  onNext: () => void;
}) {
  const { store } = useApp();
  const words = useWords();
  const w = words.read;
  const asks =
    reel.turn === "client" &&
    (reel.step === "idea" || reel.step === "script") &&
    reel.stand === "sent";
  const page = (asks ? reel.given : (reel.agreed ?? reel.given)) ?? [];
  const [edits, setEdits] = useState<Record<string, string>>({});
  const [notes, setNotes] = useState<Record<string, string>>({});
  const [picks, setPicks] = useState<string[]>([]);
  const [open, setOpen] = useState<{ id: string; how?: "words" | "note" } | null>(null);
  const [text, setText] = useState("");
  // After a yes, and before it is filmed, they may still want something else.
  const later =
    !asks &&
    !reel.cut &&
    month.may &&
    !!reel.agreed &&
    reel.stand === "making" &&
    (reel.step === "shoot" || (reel.step === "edit" && reel.kind === "carousel"));
  const [changing, setChanging] = useState(false);
  const again = later && changing;
  const may = (asks && month.may) || again;

  const title = page.find((l) => l.kind === "title")?.text ?? reel.title;
  const hooks = page.filter((l) => l.kind === "hook");
  const rest = page.filter((l) => !["title", "idea", "hook"].includes(l.kind));
  const choose =
    asks && reel.step === "script" && reel.kind === "reel" && hooks.length > month.hooks;
  const missing = choose ? month.hooks - picks.length : 0;
  const items: Omit<Item, "state">[] = [
    ...Object.entries(edits).map(([line, t]) => ({
      id: crypto.randomUUID(),
      line,
      kind: "words" as const,
      text: t,
    })),
    ...Object.entries(notes).map(([line, t]) => ({
      id: crypto.randomUUID(),
      line,
      kind: "note" as const,
      text: t,
    })),
  ];
  const n = items.length;
  const say = (what: "yes" | "answer" | "reopen", data: object) => {
    const seen = what === "reopen" ? undefined : String(reel.table);
    store.press(what, reel.id, data as Record<string, unknown>, seen);
    store.say("answered");
    onNext();
  };
  const begin = (l: GivenLine, how: "words" | "note") => {
    setText(how === "words" ? (edits[l.id] ?? l.text) : (notes[l.id] ?? ""));
    setOpen({ id: l.id, how });
  };
  const keep = (l: GivenLine) => {
    const t = text.trim();
    const set = open!.how === "words" ? setEdits : setNotes;
    set((all) => {
      const others = { ...all };
      delete others[l.id];
      return t && !(open!.how === "words" && t === l.text.trim())
        ? { ...others, [l.id]: t }
        : others;
    });
    setOpen(null);
  };
  const line = (l: GivenLine, slide?: number) => {
    const label = l.kind === "slide" ? `${w.kind.slide} ${slide}` : w.kind[l.kind as "screen"];
    const now = edits[l.id];
    const picked = picks.includes(l.id);
    return (
      <div className="cr-l" data-kind={l.kind} key={l.id}>
        {label && <span className="mt">{label}</span>}
        <div className="cr-x">
          <button
            type="button"
            dir="auto"
            className={isArabic(now ?? l.text) ? "ar" : undefined}
            disabled={!may}
            aria-expanded={open?.id === l.id}
            onClick={() => setOpen(open?.id === l.id ? null : { id: l.id })}
          >
            {now === undefined ? l.text : <Diff from={l.text} to={now} />}
          </button>
          {may && choose && l.kind === "hook" && (
            <Button
              aria-pressed={picked}
              look={picked ? "main" : "plain"}
              onClick={() =>
                setPicks(
                  picked ? picks.filter((x) => x !== l.id) : [...picks, l.id].slice(-month.hooks),
                )
              }
            >
              {picked ? w.picked : w.pickIt}
            </Button>
          )}
        </div>
        {notes[l.id] && !(open?.id === l.id && open.how) && (
          <p className="cr-n">
            <Said>{notes[l.id]!}</Said>
          </p>
        )}
        {open?.id === l.id &&
          (open.how ? (
            <form
              className="cr-e"
              onSubmit={(e) => {
                e.preventDefault();
                keep(l);
              }}
            >
              <textarea
                className="input"
                dir="auto"
                rows={3}
                autoFocus
                value={text}
                aria-label={open.how === "words" ? w.wordsFor : w.noteFor}
                onChange={(e) => setText(e.target.value)}
              />
              <Button look="main" type="submit">
                {w.ok}
              </Button>
              <Button look="quiet" onClick={() => setOpen(null)}>
                {w.cancel}
              </Button>
            </form>
          ) : (
            <div className="cr-e">
              <Button onClick={() => begin(l, "words")}>{w.change}</Button>
              <Button onClick={() => begin(l, "note")}>{w.note}</Button>
            </div>
          ))}
      </div>
    );
  };
  const total = Math.round(timeline(page.map((l) => ({ ...l, about: {} }))).total);
  let slide = 0;
  return (
    <article className="cr">
      <Button look="quiet" className="cr-b" onClick={onBack}>
        {w.back}
      </Button>
      {!asks && !reel.cut && (
        <p className="mt">
          {w.agreed}
          {reel.fixed > 0 && `. ${w.fixed}`}
        </p>
      )}
      <h1 className="h1 big">
        <Said>{title}</Said>
      </h1>
      {reel.cut && <ClientCut month={month} reel={reel} onNext={onNext} />}
      {reel.cut && page.length > 1 && <h2 className="h2">{words.cut.script}</h2>}
      {page.filter((l) => l.kind === "idea").map((l) => line(l))}
      {hooks.length > 0 && (
        <h2 className="h2">
          {may && choose ? w.pick(hooks.length, month.hooks) : w.hooks(hooks.length)}
        </h2>
      )}
      {hooks.map((l) => line(l))}
      {rest.length > 0 && (
        <h2 className="h2">
          {reel.kind === "carousel" ? w.carousel : w.reel(words.write.seconds(total))}
        </h2>
      )}
      {rest.map((l) => line(l, l.kind === "slide" ? ++slide : undefined))}
      <GeckoRefs month={month} reel={reel.id} />
      {may && open?.how ? null : may ? (
        <div className="cr-f">
          {n ? (
            <>
              <Button
                look="main"
                tall
                onClick={() => say(again ? "reopen" : "answer", { items, if_done: true })}
              >
                {w.yesWith(n)}
              </Button>
              <Button
                tall
                onClick={() => say(again ? "reopen" : "answer", { items, if_done: false })}
              >
                {w.again}
              </Button>
            </>
          ) : again ? (
            <Button tall onClick={() => setChanging(false)}>
              {w.keepYes}
            </Button>
          ) : (
            <Button
              look="main"
              tall
              disabled={missing > 0}
              onClick={() => say("yes", choose ? { picks } : {})}
            >
              {reel.kind !== "reel" ? w.yesOther : reel.step === "script" ? w.yesReel : w.yesIdea}
            </Button>
          )}
          <p className="mt">
            {!n && missing > 0 ? w.pickMore(missing) : again ? w.reopenLead : w.tap}
          </p>
        </div>
      ) : (
        asks && <p className="mt">{w.only}</p>
      )}
      {later && !changing && (
        <Button onClick={() => (setChanging(true), setOpen(null))}>{w.reopen}</Button>
      )}
      {!asks && !changing && next && (
        <Button look="main" onClick={onNext}>
          {w.next}
        </Button>
      )}
      <YourRefs month={month} reel={reel.id} />
    </article>
  );
}
