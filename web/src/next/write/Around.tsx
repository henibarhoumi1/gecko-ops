// Everything that stands around the words of a reel, and never inside them.
import { useState, type ReactNode } from "react";
import { createPortal } from "react-dom";
import type { Node } from "prosemirror-model";
import { TextSelection } from "prosemirror-state";
import type { FullReel, Item, Kind } from "../data/types";
import { Button, Ring, Said, isArabic, stageOf } from "../base/pieces";
import { useLang, useWords } from "../words";
import {
  cursorLine,
  pressWords,
  putBack,
  run,
  send,
  setReel,
  setWords,
  standing,
  useDesk,
} from "./desk";
import { double, setKind, step } from "./keys";
import { KINDS, hasScript, mmss, timeline, type Block, type PageLine, type Scope } from "./page";
import { formatsOf } from "./formats";
import { saveFile } from "../studio/money";
import { OwnFormat } from "./OwnFormat";
import { cuesOf, fileSafe, srt } from "./takeout";
import { Pop, Pick } from "./Pop";
import { Diff } from "./Diff";
import { findLine, findReel, lineAttrs, newId, pageOf, plain, reelAttrs, reelNode } from "./schema";
import type { LineSlots } from "./views";

export function Head({ node, reel, n }: { node: Node; reel?: FullReel; n: number }) {
  const { store, view, still, past, aloud, cut } = useDesk();
  const words = useWords();
  const w = words.write;
  const [keeping, setKeeping] = useState(false);
  const page = pageOf(node);
  const { id, kind } = reelAttrs(node);
  const step = reel?.step ?? "idea";
  const early = step === "idea" || step === "script";
  const stage = reel ? stageOf(reel) : "draft";
  const name = page[0]!.text.trim();
  const todo =
    reel?.step === "edit" && reel.stand === "change"
      ? (reel.notes ?? []).filter((n) => n.state === "open" && n.v === reel.table).length
      : 0;
  /** Filmed, or made: what came of it has a window of its own, for an editor too. */
  const film = !early && !!reel && step !== "shoot";
  const status = (() => {
    if (!reel || (early && reel.stand === "making"))
      return step === "script" ? w.status.idea : w.status.mine;
    if (reel.stand === "sent" && early) {
      const only = reel.scope === "idea" && hasScript(kind, page);
      return only ? w.status.sentIdea : w.status.sent;
    }
    if (reel.step === "edit" || reel.step === "ready" || reel.step === "live")
      return words.reel[stage === "agreed" ? reel.step : (stage as "sent" | "back")];
    if (reel.stand === "change") return standing(reel, page).open ? w.status.back : w.status.move;
    return reel.fixed ? w.status.fixed(reel.fixed) : w.status.agreed;
  })();
  const give = (scope: Scope) => {
    if (!pressWords(store, "send", id, page, scope)) store.say("needs_content");
  };
  const twin = () => {
    const f = findReel(view.state.doc, id)!;
    const kids: Node[] = [];
    f.node.forEach((l) => void kids.push(l.type.create({ ...l.attrs, id: newId() }, l.content)));
    const copy = reelNode({ ...reelAttrs(f.node), id: newId() }, kids[0]!, kids.slice(1));
    send(view, view.state.tr.insert(f.pos + f.node.nodeSize, copy));
  };
  const already = () => {
    const press = store.press("already", id);
    store.say("already", undefined, () => void store.press("undo", id));
    press.answer.then(
      () => cut(id),
      () => {}, // refused: the page has said why
    );
  };
  const aside = () => {
    const press = store.press("drop", id);
    store.say("aside", name || w.untitled, () => void store.press("restore", id));
    return press;
  };
  const cues = kind === "reel" ? cuesOf(page) : [];
  const subtitles = cues.length > 0 && (
    <Pick
      about={words.take.srtLead}
      onPick={() => saveFile(`${fileSafe(name || w.untitled)}.srt`, srt(cues), "text/plain")}
    >
      {words.take.srt}
    </Pick>
  );
  return (
    <>
      <span className="w-n">{n}</span>
      <span className="w-status">
        <Ring stage={stage} />
        {status}
      </span>
      {(!still || film || subtitles) && (
        <span className="w-acts">
          {film && (
            <Button look={todo ? "main" : "plain"} onClick={() => cut(id)}>
              {todo
                ? words.cut.toDo(todo)
                : !reel.cut
                  ? words.review.add[kind]
                  : reel.step === "ready" && !reel.final
                    ? words.cut.give
                    : words.review.open[kind]}
            </Button>
          )}
          {!still && reel?.step === "shoot" && (
            <Button
              onClick={() => {
                store.press("filmed", id);
                store.say("filmed", undefined, () => void store.press("undo", id));
              }}
            >
              {words.cut.film}
            </Button>
          )}
          {early && reel?.stand === "sent" && reel.turn === "client" && (
            <Button look="quiet" onClick={() => store.press("take_back", id)}>
              {w.takeBack}
            </Button>
          )}
          {early &&
            (reel?.stand ?? "making") === "making" &&
            (hasScript(kind, page) ? (
              <Pop label={w.send} button={w.send}>
                <Pick about={w.sendAllLead} onPick={() => give("all")}>
                  {w.sendAll}
                </Pick>
                <Pick about={w.sendIdeaLead} onPick={() => give("idea")}>
                  {w.sendIdea}
                </Pick>
              </Pop>
            ) : (
              <Button onClick={() => give("idea")}>{w.send}</Button>
            ))}
          {still && subtitles && (
            <Pop label={w.more} button={<Dots />} quiet>
              {subtitles}
            </Pop>
          )}
          {!still && (
            <Pop label={w.more} button={<Dots />} quiet>
              {reel && (early || step === "shoot") && (
                <Pick about={words.review.alreadyLead[kind]} onPick={already}>
                  {words.review.already[kind]}
                </Pick>
              )}
              <Pick about={w.pastLead} onPick={() => past(id)}>
                {w.past}
              </Pick>
              {kind === "reel" && (
                <Pick about={w.aloudLead} onPick={() => aloud(id)}>
                  {w.aloud}
                </Pick>
              )}
              <Pick onPick={twin}>{w.twin}</Pick>
              {subtitles}
              <Pick about={words.take.formatLead} onPick={() => setKeeping(true)}>
                {words.take.format}
              </Pick>
              <hr />
              <Pick about={w.asideLead} onPick={aside}>
                {w.aside}
              </Pick>
            </Pop>
          )}
        </span>
      )}
      {keeping && <OwnFormat reel={id} onClose={() => setKeeping(false)} />}
    </>
  );
}
const Dots = () => (
  <svg className="ic" viewBox="0 0 16 16" aria-hidden="true">
    {[3.5, 8, 12.5].map((x) => (
      <circle key={x} cx={x} cy="8" r="1.15" fill="currentColor" stroke="none" />
    ))}
  </svg>
);

const JOBS = ["sale", "booking", "visit", "follow", "launch"] as const;
/** The format, what it's for, its length, and the reel as time. */
export function Under({ node }: { node: Node }) {
  const { view, state, still } = useDesk();
  const words = useWords();
  const w = words.write;
  const a = reelAttrs(node);
  const page = pageOf(node);
  const { blocks, total } = timeline(page);
  const lang = useLang();
  const format = formatsOf(lang).find((f) => f.id === a.format);
  const long = a.seconds ?? 30;
  const here = cursorLine(state);
  const job = JOBS.find((j) => j === a.job);
  const slides = page.filter((l) => l.kind === "slide").length;
  return (
    <>
      <div className="w-facts">
        <span>{format?.name ?? words.reel.kind[a.kind]}</span>
        <Pop label={w.job.none} button={job ? w.job[job] : w.job.none} plain off={still}>
          {JOBS.map((j) => (
            <Pick key={j} on={j === a.job} onPick={() => setReel(view, a.id, { job: j })}>
              {w.job[j]}
            </Pick>
          ))}
        </Pop>
        {a.kind === "carousel" && <span>{w.number(w.kind.slide, slides)}</span>}
        {a.kind === "reel" && (
          <Pop
            label={w.length}
            button={
              <span className={total > long + 0.9 ? "over" : undefined}>
                {w.of(mmss(total), mmss(long))}
              </span>
            }
            plain
            off={still}
          >
            {[15, 20, 24, 30, 45, 60].map((x) => (
              <Pick key={x} on={x === long} onPick={() => setReel(view, a.id, { seconds: x })}>
                {w.seconds(x)}
              </Pick>
            ))}
          </Pop>
        )}
      </div>
      {a.kind === "reel" && blocks.length > 0 && (
        <div className="w-time">
          {blocks.map((b, i) => {
            const name = b.name || w.number(b.see ? w.kind.see : w.kind.say, i + 1);
            const says = `${name}, ${w.seconds(Math.round(b.sec * 10) / 10)}${b.short ? `. ${w.tooLong(b.short)}` : ""}`;
            return (
              <button
                key={b.id}
                type="button"
                className={`${here && b.lines.includes(here) ? "on" : ""}${b.short ? " short" : ""}`}
                style={{ flexGrow: b.sec }}
                aria-label={says}
                title={says}
                onClick={() => goTo(view, b.id)}
              >
                <span>{b.name || i + 1}</span>
              </button>
            );
          })}
          {long > total + 0.4 && <i style={{ flexGrow: long - total }} />}
        </div>
      )}
    </>
  );
}
function goTo(view: ReturnType<typeof useDesk>["view"], line: string) {
  const f = findLine(view.state.doc, line);
  if (!f) return;
  const at = f.pos + 1 + f.node.content.size;
  send(view, view.state.tr.setSelection(TextSelection.create(view.state.doc, at)).scrollIntoView());
}

/** What to do next, when the page and the other side don't say the same thing. */
export function Foot({ node, reel }: { node: Node; reel?: FullReel }) {
  const { store, view, still } = useDesk();
  const w = useWords().write;
  if (!reel || still) return null;
  const page = pageOf(node);
  const s = standing(reel, page);
  const early = reel.step === "idea" || reel.step === "script";
  const lines = [...s.touched].filter((x) => x !== "order").length || 1;
  const all: Scope = reel.kind === "photos" ? "idea" : "all";
  const lost = !early ? [] : reel.items.filter((i) => !page.some((l) => l.id === i.line));
  const press = (what: "send" | "ask_again" | "close" | "fix", scope: Scope, text?: string) => {
    if (!pressWords(store, what, reel.id, page, scope, text)) store.say("needs_content");
  };
  let body: ReactNode = null;
  if (early && reel.stand === "sent" && reel.turn === "client" && s.touched.size)
    body = (
      <>
        <p>{w.changed(lines)}</p>
        <Button look="main" onClick={() => press("send", reel.scope ?? "all")}>
          {w.sendNew}
        </Button>
        <Button look="quiet" onClick={() => putBack(view, reel.id, reel.given!)}>
          {w.mineBack}
        </Button>
      </>
    );
  else if (!early && reel.step !== "live" && s.touched.size)
    body = (
      <>
        <p>{w.after(lines)}</p>
        <Button look="main" onClick={() => press("fix", all)}>
          {w.fix}
        </Button>
        {(reel.step === "shoot" || reel.kind === "carousel") && reel.stand === "making" && (
          <Button onClick={() => press("ask_again", all)}>{w.ask}</Button>
        )}
        <Button look="quiet" onClick={() => putBack(view, reel.id, reel.agreed!)}>
          {w.mineBack}
        </Button>
      </>
    );
  else if (early && reel.stand === "change")
    body = (
      <>
        <p>
          {s.open
            ? w.todo(s.open, reel.if_done)
            : s.left
              ? w.leftSome
              : s.others
                ? w.others(s.others)
                : w.allIn}
        </p>
        {!s.open && (
          <Button
            look="main"
            onClick={() => press("send", reel.scope ?? "all", s.left ? w.kept : undefined)}
          >
            {w.sendBack}
          </Button>
        )}
        {!s.open && !s.left && reel.if_done && (
          <Button onClick={() => press("close", reel.scope ?? "all")}>{w.keepYes}</Button>
        )}
      </>
    );
  if (!body && !lost.length) return null;
  return (
    <div className="w-bar">
      {early &&
        lost.map((i) => (
          <Asked key={i.id} item={i} reel={reel} where={i.line ? w.gone : undefined} />
        ))}
      {body}
    </div>
  );
}

/** One thing the client asked for: their words beside ours, or a note. */
function Asked({
  item,
  reel,
  from,
  where,
}: {
  item: Item;
  reel: FullReel;
  from?: string;
  where?: string;
}) {
  const { store, still } = useDesk();
  const w = useWords().write;
  const theirs = item.kind === "words";
  const handle = (how: "taken" | "left") => store.press("handle", reel.id, { item: item.id, how });
  return (
    <div className={`w-asked ${item.state}`}>
      <span className="mt">{theirs ? w.theyWrite : w.theySay}</span>
      <p dir="auto" className={isArabic(item.text) ? "ar" : undefined}>
        {theirs && from !== undefined && item.state === "open" ? (
          <Diff from={from} to={item.text} />
        ) : (
          item.text
        )}
      </p>
      {where && <span className="mt">{where}</span>}
      {item.state !== "open" ? (
        <span className="mt">{item.state === "taken" ? w.taken : w.left}</span>
      ) : (
        !still && (
          <span className="w-row">
            <Button look="main" onClick={() => handle("taken")}>
              {theirs ? w.take : w.did}
            </Button>
            <Button look="quiet" onClick={() => handle("left")}>
              {theirs ? w.keep : w.notNow}
            </Button>
          </span>
        )
      )}
    </div>
  );
}
/** The three places around one line: its kind, what stands beside it, what hangs under it. */
export function LineAround({
  line,
  reel,
  page,
  n,
  spot,
  block,
  timed,
}: {
  line: Node;
  reel?: FullReel;
  page: PageLine[];
  n: number;
  spot: LineSlots;
  block?: Block;
  timed: boolean;
}) {
  const { store, view, state, still } = useDesk();
  const w = useWords().write;
  const { id, kind, about } = lineAttrs(line);
  const here = cursorLine(state) === id;
  const many = kind === "slide" ? n : String.fromCharCode(64 + n);
  const name = kind === "hook" || kind === "slide" ? w.number(w.kind[kind], many) : w.kind[kind];
  const text = plain(line);
  const early = reel?.step === "idea" || reel?.step === "script";
  const touched = !!reel && kind !== "note" && standing(reel, page).touched.has(id);
  const asked = early && reel?.stand === "change" ? reel.items.filter((i) => i.line === id) : [];
  const also = reel?.lines?.find((l) => l.id === id)?.also ?? [];
  const [over, setOver] = useState<number[]>([]);
  const looked = (x: number) => {
    setOver((all) => [...all, x]);
    store.wire.call("next_looked", { p_n: x }).catch((e: unknown) => store.report(e));
  };
  const shot = [
    about.size && w.size[about.size as "wide"],
    about.lens && w.mm(about.lens),
    about.cam && w.cam[about.cam as "locked"],
  ].filter(Boolean);
  const place = [about.where, about.light && w.light[about.light as "lamp"]].filter(Boolean);
  const others = [...(about.who ?? []), ...(about.bring ?? [])];
  return (
    <>
      {createPortal(
        <>
          {about.beat && kind === "see" && <span className="w-beat">{about.beat}</span>}
          {touched && <i className="w-touched" />}
          {timed && <span className="w-at">{block && mmss(block.start)}</span>}
          <Pop label={name} button={name} plain on={here} off={still} drag>
            {KINDS[reel?.kind ?? "reel"].map((k) => (
              <Pick
                key={k}
                on={k === kind}
                about={w.about[k]}
                onPick={() => run(view, setKind(id, k))}
              >
                {w.kind[k]}
              </Pick>
            ))}
            <hr />
            <Pick onPick={() => (goTo(view, id), run(view, step(-1)))}>{w.up}</Pick>
            <Pick onPick={() => (goTo(view, id), run(view, step(1)))}>{w.down}</Pick>
            <Pick onPick={() => (goTo(view, id), run(view, double))}>{w.twin}</Pick>
          </Pop>
        </>,
        spot.kind,
      )}
      {createPortal(
        <button type="button" tabIndex={-1} onClick={() => goTo(view, id)}>
          {kind === "see" && shot.length > 0 && <span>{shot.join(", ")}</span>}
          {place.length > 0 && <b>{place.join(", ")}</b>}
          {others.length > 0 && <span>{others.join(", ")}</span>}
          {!!about.alts?.length && <span>{w.count(about.alts.length + 1)}</span>}
          {about.nice && <span>{w.nice}</span>}
          {block && block.short > 0 && <b>{w.tooLong(block.short)}</b>}
          {kind === "see" && !shot.length && !place.length && !still && (
            <span className="w-offer">{w.designIt}</span>
          )}
        </button>,
        spot.beside,
      )}
      {createPortal(
        <>
          {!line.content.size && !about.dir && <span className="w-empty">{hint(w, kind)}</span>}
          {asked.map((i) => (
            <Asked key={i.id} item={i} reel={reel!} from={text} />
          ))}
          {also
            ?.filter((x) => !over.includes(x.n))
            .map((x) => (
              <div className="w-asked" key={x.n}>
                <span className="mt">{w.clash}</span>
                <p>
                  <Said>{x.text}</Said>
                </p>
                <span className="w-row">
                  <Button
                    onClick={() => {
                      setWords(view, id, x.text);
                      looked(x.n);
                    }}
                  >
                    {w.useThis}
                  </Button>
                  <Button look="quiet" onClick={() => looked(x.n)}>
                    {w.seen}
                  </Button>
                </span>
              </div>
            ))}
        </>,
        spot.below,
      )}
    </>
  );
}
const hint = (w: ReturnType<typeof useWords>["write"], kind: Kind) => w.about[kind];
