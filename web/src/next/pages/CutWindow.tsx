import { useRef, useState, type DragEvent, type FormEvent } from "react";
import type { CutNote, FullReel } from "../data/types";
import { useApp } from "../base/context";
import { Bad, Button, Field, Said, Window } from "../base/pieces";
import { Film, clock, lengthOf, type FilmHandle } from "../base/film";
import { useLang, useWords, when } from "../words";
import { useNo } from "./no";
import { mayRun } from "./Team";
import { CutPlan } from "./CutPlan";
import { useAsked } from "../leads/leads";
import type { Board } from "../day/board";
import { Link } from "react-router-dom";

const MOST = 50 * 1024 * 1024;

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
  const film = useRef<FilmHandle>(null);
  const { cut } = reel;
  const { value: board, again } = useAsked<Board>("next_board");
  const card = board?.reels.find((r) => r.id === reel.id);
  const shown = card?.try?.content.file;
  const notes = reel.notes ?? [];
  const open = notes.filter((n) => n.state === "open" && n.v === cut?.v).length;
  const editing = reel.step === "edit";
  const say = !cut
    ? c.none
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
      <div className={`cut${cut || shown ? "" : " bare"}`}>
        {(shown || cut?.file) && (
          <Film key={shown ?? cut!.file} ref={film} file={(shown ?? cut!.file)!} />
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
                const { file, seconds, changed } = cut;
                store.press("send", reel.id, { content: { file, seconds, changed } });
              }}
            >
              {c.sendThis}
            </Button>
          )}
          <Notes
            notes={notes}
            film={film}
            act={
              reel.stand === "change" && editing
                ? (n, how) => store.press("handle", reel.id, { item: n.id, how })
                : undefined
            }
          />
          {editing && (may || (card?.mine && reel.stand !== "sent")) && (
            <NewCut reel={reel} may={may} onShown={() => void again()} />
          )}
          {may && editing && reel.stand === "sent" && !notes.some((n) => n.v === cut?.v) && (
            <Button look="quiet" onClick={() => store.press("take_back", reel.id)}>
              {w.write.takeBack}
            </Button>
          )}
          {may && reel.step === "ready" && <HandOver reel={reel} />}
          {link && (
            <Link className="btn quiet" to={`/months/${card?.month ?? ""}`}>
              {w.post.script}
            </Link>
          )}
          {may && cut && <Join video={reel} all={all} onDone={onClose} />}
        </div>
      </div>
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
    (r) => r.id !== video.id && r.step === "edit" && r.stand === "making" && !r.cut,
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
  film,
  act,
}: {
  notes: CutNote[];
  film: React.RefObject<FilmHandle | null>;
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
                  <Spot at={n.spot} film={film} />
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
export function Spot({
  at,
  film,
}: {
  at: number | null;
  film: React.RefObject<FilmHandle | null>;
}) {
  const w = useWords();
  if (at === null) return <span className="spot">{w.cut.whole}</span>;
  return (
    <button
      type="button"
      className="spot"
      aria-label={w.cut.goTo(clock(at))}
      onClick={() => film.current?.go(Number(at))}
    >
      {clock(at)}
    </button>
  );
}

/** The next version: a file, a word on what moved, and it is with the client. */
function NewCut({ reel, may, onShown }: { reel: FullReel; may: boolean; onShown: () => void }) {
  const { store } = useApp();
  const w = useWords();
  const c = w.cut;
  const no = useNo();
  const pick = useRef<HTMLInputElement>(null);
  const [file, setFile] = useState<File | null>(null);
  const [changed, setChanged] = useState("");
  const [bad, setBad] = useState("");
  const [busy, setBusy] = useState(false);
  const [over, setOver] = useState(false);
  const take = (f?: File) => {
    if (!f) return;
    if (!/^video\/(mp4|quicktime|webm)$/.test(f.type)) return setBad(c.onlyVideo);
    if (f.size > MOST) return setBad(c.tooBig(Math.ceil(f.size / 1048576)));
    setBad("");
    setFile(f);
  };
  const drop = (e: DragEvent) => {
    e.preventDefault();
    setOver(false);
    take(e.dataTransfer.files[0]);
  };
  async function send(what: "send" | "cut_try", e?: FormEvent) {
    e?.preventDefault();
    if (!file) return setBad(c.needsFile);
    setBusy(true);
    setBad("");
    try {
      const end = { "video/quicktime": "mov", "video/webm": "webm" }[file.type] ?? "mp4";
      const path = `${reel.id}/${crypto.randomUUID()}.${end}`;
      const seconds = await lengthOf(file);
      await store.wire.put("cuts", path, file);
      const content = { file: `cuts/${path}`, seconds, changed: changed.trim() };
      await store.press(what, reel.id, { content }).answer;
      if (what === "cut_try") {
        store.say("cut_shown");
        onShown();
      }
      setFile(null);
      setChanged("");
    } catch (error) {
      setBad(no(error));
    }
    setBusy(false);
  }
  return (
    <form
      className="cut-new"
      onSubmit={(e) => void send(may ? "send" : "cut_try", e)}
      onDragOver={(e) => (e.preventDefault(), setOver(true))}
      onDragLeave={() => setOver(false)}
      onDrop={drop}
    >
      <input
        ref={pick}
        type="file"
        accept="video/mp4,video/quicktime,video/webm"
        hidden
        aria-label={c.choose}
        onChange={(e) => take(e.target.files?.[0])}
      />
      <button
        type="button"
        className={`dropper${over ? " over" : ""}${file ? " full" : ""}`}
        onClick={() => pick.current?.click()}
      >
        <b>{file ? file.name : reel.cut ? c.dropNext : c.drop}</b>
        <span className="mt">{file ? w.offer.another : c.dropLead}</span>
      </button>
      {file && (
        <>
          {reel.cut && (
            <Field
              label={c.changed}
              value={changed}
              maxLength={500}
              onChange={(e) => setChanged(e.target.value)}
            />
          )}
          <Button look="main" type="submit" disabled={busy}>
            {busy
              ? c.sending(Math.max(1, Math.round(file.size / 1048576)))
              : may
                ? c.send
                : w.post.look}
          </Button>
          {may && reel.stand !== "sent" && (
            <Button disabled={busy} onClick={() => void send("cut_try")}>
              {w.post.look}
            </Button>
          )}
        </>
      )}
      {bad && <Bad>{bad}</Bad>}
    </form>
  );
}

/** They said yes. The clean files are a link, and the balance opens it for them. */
function HandOver({ reel }: { reel: FullReel }) {
  const { store } = useApp();
  const w = useWords();
  const c = w.cut;
  const [link, setLink] = useState(reel.final?.link ?? "");
  const [bad, setBad] = useState("");
  if (reel.final?.link)
    return (
      <div className="cut-new">
        <p className="mt">{c.handed}</p>
        <a className="btn" href={reel.final.link} target="_blank" rel="noreferrer">
          {c.openFiles}
        </a>
        <Button look="quiet" onClick={() => store.press("posted", reel.id)}>
          {c.online}
        </Button>
      </div>
    );
  return (
    <form
      className="cut-new"
      onSubmit={(e) => {
        e.preventDefault();
        if (!/^https:\/\/\S+\.\S+/.test(link.trim())) return setBad(c.badLink);
        store.press("deliver", reel.id, { content: { link: link.trim() } });
      }}
    >
      <Field
        label={c.files}
        placeholder={c.filesHint}
        value={link}
        inputMode="url"
        onChange={(e) => (setLink(e.target.value), setBad(""))}
      />
      {bad && <Bad>{bad}</Bad>}
      <Button look="main" type="submit">
        {c.handOver}
      </Button>
    </form>
  );
}
