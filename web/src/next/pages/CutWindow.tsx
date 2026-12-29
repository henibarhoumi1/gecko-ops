import { useRef, useState } from "react";
import type { Cut, CutNote, FullReel } from "../data/types";
import { useApp } from "../base/context";
import { Bad, Button, Said, Window } from "../base/pieces";
import { useLang, useWords, when } from "../words";
import { useNo } from "./no";
import { mayRun } from "./Team";
import { CutPlan } from "./CutPlan";
import { HandOver } from "./HandOver";
import { Beside } from "./Beside";
import { Look, noteName, type LookHandle } from "./LookAt";
import { NewCut } from "./NewCut";
import { useAsked } from "../leads/leads";
import type { Board } from "../day/board";
import { Link } from "react-router-dom";

/** The video of a reel, on Gecko's side: what the client sees, what they said on which second, the next version, the clean files. */
export function CutWindow({
  reel,
  all,
  may,
  link,
  onClose,
}: {
  reel: FullReel;
  all: FullReel[];
  may: boolean;
  /** It was opened away from its month: say the way there. */
  link?: boolean;
  onClose: () => void;
}) {
  const { store } = useApp();
  const w = useWords();
  const c = w.cut;
  const lang = useLang();
  const film = useRef<LookHandle>(null);
  const [beside, setBeside] = useState(false);
  const { cut } = reel;
  const { value: board, again } = useAsked<Board>("next_board");
  const card = board?.reels.find((r) => r.id === reel.id);
  const shown = card?.try?.content;
  const cuts = reel.cuts ?? (cut ? [cut] : []);
  const notes = reel.notes ?? [];
  const open = notes.filter((n) => n.state === "open" && n.v === cut?.v).length;
  const editing = reel.step === "edit";
  const say = !cut
    ? w.review.none[reel.kind]
    : !cut.given
      ? c.private
      : reel.step === "live"
        ? w.reel.live
        : reel.step === "ready"
          ? c.agreed
          : reel.stand === "change"
            ? open
              ? c.asked(open)
              : c.allDone
            : c.sent(when(cut.at, lang));
  return (
    <Window title={reel.title.trim() || w.month.untitled} onClose={onClose} wide>
      {cuts.length + (shown ? 1 : 0) > 1 && (
        <Button look="quiet" className="beside-go" onClick={() => setBeside(!beside)}>
          {beside ? w.review.one : w.review.beside}
        </Button>
      )}
      {beside ? (
        <Beside reel={reel} tried={shown && { n: card!.try!.n, shown }} />
      ) : (
        <div className={`cut${cut || shown ? "" : " bare"}`}>
          {(shown || cut) && (
            <Look
              key={shown ? card!.try!.id : cut!.v}
              ref={film}
              shown={shown ?? cut!}
              kind={reel.kind}
            />
          )}
          <div className="cut-side">
            {!(shown && !cut) && (
              <p className="lead" role="status">
                {say}
              </p>
            )}
            {card && (
              <CutPlan
                key={card.try?.id}
                card={card}
                board={board!}
                may={may}
                onChange={() => void again()}
                onSent={onClose}
              />
            )}
            {!!reel.set?.length && (
              <section className="cut-notes" aria-labelledby="from-set">
                <h3 className="mt" id="from-set">
                  {w.shoots.fromSet}
                </h3>
                <ul>
                  {reel.set.map((n) => (
                    <li key={n.id} className="set-note">
                      <div>
                        <Said>{n.text}</Said>
                        {n.about && <Said className="mt">{n.about}</Said>}
                      </div>
                    </li>
                  ))}
                </ul>
              </section>
            )}
            {cut && (
              <p className="mt">
                {c.version(cut.v)}
                {cut.changed && (
                  <>
                    {": "}
                    <Said>{cut.changed}</Said>
                  </>
                )}
              </p>
            )}
            {may && editing && cut && !cut.given && reel.stand === "making" && (
              <Button
                look="main"
                onClick={() => {
                  const { file, seconds, changed, b, files } = cut;
                  const content = files
                    ? { files, changed }
                    : { file, seconds, changed, ...(b && { b }) };
                  store.press("send", reel.id, { content });
                }}
              >
                {c.sendThis}
              </Button>
            )}
            <Notes
              notes={notes}
              cuts={cuts}
              kind={reel.kind}
              film={film}
              act={
                reel.stand === "change" && editing
                  ? (n, how) => store.press("handle", reel.id, { item: n.id, how })
                  : undefined
              }
            />
            {editing && (may || (card?.mine && reel.stand !== "sent")) && (
              <NewCut
                // A new version, or a new try, is where the next one starts from.
                key={`${card?.try?.id} ${cut?.v}`}
                reel={reel}
                before={shown ?? cut ?? undefined}
                may={may}
                onShown={() => void again()}
              />
            )}
            {may && editing && reel.stand === "sent" && !notes.some((n) => n.v === cut?.v) && (
              <Button look="quiet" onClick={() => store.press("take_back", reel.id)}>
                {w.write.takeBack}
              </Button>
            )}
            {may && reel.step === "ready" && (
              <HandOver
                reel={reel}
                brand={store.home()?.brands.find((b) => b.id === card?.brand)?.name ?? ""}
              />
            )}
            {link && (
              <Link className="btn quiet" to={`/months/${card?.month ?? ""}`}>
                {w.post.script}
              </Link>
            )}
            {may && cut && <Join video={reel} all={all} onDone={onClose} />}
          </div>
        </div>
      )}
    </Window>
  );
}

/** A video that came by itself, without its script. It goes to one that was filmed and has no video yet. */
function Join({ video, all, onDone }: { video: FullReel; all: FullReel[]; onDone: () => void }) {
  const { store } = useApp();
  const w = useWords();
  const no = useNo();
  const [to, setTo] = useState("");
  const [bad, setBad] = useState("");
  const alone = !video.lines?.some((l) => l.kind !== "title" && l.kind !== "note" && l.text.trim());
  const free = all.filter(
    (r) =>
      r.id !== video.id &&
      r.kind === video.kind &&
      r.step === "edit" &&
      r.stand === "making" &&
      !r.cut,
  );
  if (!alone || !free.length || !mayRun(store.home()?.me)) return null;
  const join = async () => {
    const press = store.press("join", to, { video: video.id });
    try {
      await press.answer;
    } catch (e) {
      return setBad(no(e));
    }
    onDone();
    void store.refresh();
    store.say("joined", undefined, () => {
      void store.press("undo", press.id).answer.then(
        () => store.refresh(),
        () => {},
      );
    });
  };
  return (
    <div className="join">
      <label className="field">
        <span>{w.join.which}</span>
        <select className="input" value={to} onChange={(e) => setTo(e.target.value)}>
          <option value="">{w.join.none}</option>
          {free.map((r) => (
            <option key={r.id} value={r.id}>
              {r.title.trim() || w.month.untitled}
            </option>
          ))}
        </select>
      </label>
      {to && <Button onClick={() => void join()}>{w.join.go}</Button>}
      {bad && <Bad>{bad}</Bad>}
    </div>
  );
}

/** What was said, newest version first. A press on a second goes to it. */
export function Notes({
  notes,
  cuts,
  kind,
  film,
  act,
}: {
  notes: CutNote[];
  cuts: readonly Cut[];
  kind: FullReel["kind"];
  film: React.RefObject<LookHandle | null>;
  act?: (n: CutNote, how: "taken" | "left") => void;
}) {
  const w = useWords();
  if (!notes.length) return null;
  const versions = [...new Set(notes.map((n) => n.v))];
  return (
    <div className="cut-notes">
      {versions.map((v) => (
        <section key={v}>
          <h3 className="mt">{w.cut.saidOn(v)}</h3>
          <ul>
            {notes
              .filter((n) => n.v === v)
              .map((n) => (
                <li key={n.id} className={n.state}>
                  <Spot
                    name={noteName(n, cuts, kind, w)}
                    onGo={() => film.current?.go({ on: n.on ?? null, spot: n.spot })}
                  />
                  <div>
                    <Said>{n.text}</Said>
                    <span className="mt">
                      {n.mine ? w.log.you : <bdi>{n.who}</bdi>}
                      {n.state === "taken" && `, ${w.cut.done}`}
                      {n.state === "left" && `, ${w.cut.left}`}
                    </span>
                    {act && n.state === "open" && (
                      <span className="w-row">
                        <Button onClick={() => act(n, "taken")}>{w.write.did}</Button>
                        <Button look="quiet" onClick={() => act(n, "left")}>
                          {w.write.notNow}
                        </Button>
                      </span>
                    )}
                  </div>
                </li>
              ))}
          </ul>
        </section>
      ))}
    </div>
  );
}
export function Spot({ name, onGo }: { name: string; onGo: () => void }) {
  const w = useWords();
  if (!name) return <span className="spot">{w.cut.whole}</span>;
  return (
    <button type="button" className="spot" aria-label={w.cut.goTo(name)} onClick={onGo}>
      {name}
    </button>
  );
}
