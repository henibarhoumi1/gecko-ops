import { useMemo, useRef, useState } from "react";
import { useApp } from "../base/context";
import { Button, Icon, IconButton, Said } from "../base/pieces";
import { useWords } from "../words";
import { groupsOf, wrapAt, type Day, type Mark, type Shot } from "./day";
import { Reader } from "./Reader";
import { clock, dayPress, memo, minText, useHow, useNameOf } from "./use";
import { NoteWindow, ThingWindow, WrapWindow } from "./windows";

type Win = { what: "note"; shot: Shot } | { what: "shot" | "wrap" } | null;

/** The day itself, on a phone, with or without signal: what is next, what is done, and when we wrap. */
export function OnSet({ day }: { day: Day }) {
  const { store } = useApp();
  const all = useWords();
  const w = all.shoots;
  const how = useHow();
  const nameOf = useNameOf();
  const [late, setLate] = useState(() => memo.get(`gecko-late-${day.id}`) === "1");
  const [win, setWin] = useState<Win>(null);
  const [reading, setReading] = useState<string | null>(null);
  // What each shot was before the last press on this screen, so taking it back puts exactly that
  // there again, however long ago it was.
  const last = useRef(new Map<string, { at: string; state: Mark["state"]; takes: number }>());
  const home = store.home()!;
  const brand = (id?: string | null) => home.brands.find((b) => b.id === id)?.name ?? "";
  const marks = useMemo(() => new Map(day.marks.map((m) => [m.shot, m])), [day.marks]);
  const is = (s: Shot, state: "got" | "again") => marks.get(s.id)?.state === state;
  const everything = groupsOf(day);
  const nice = everything
    .flatMap((g) => g.sets.flatMap((s) => s.shots))
    .filter((s) => s.about.nice && !is(s, "got"));
  const groups = everything
    .map((g) => ({
      ...g,
      sets: g.sets
        .map((s) => ({ ...s, shots: s.shots.filter((x) => !late || !nice.includes(x)) }))
        .filter((s) => s.shots.length),
    }))
    .filter((g) => g.sets.length);
  const shots = groups.flatMap((g) => g.sets.flatMap((s) => s.shots));
  // Before the day, it is counted from when it starts.
  const starts = +new Date(`${day.day}T${day.at || "09:00"}:00`);
  const end = wrapAt(day, shots, day.began ? undefined : Math.max(starts, Date.now()));
  const now = shots.find((s) => !is(s, "got"));
  const over = (() => {
    if (!day.until || !end.left || day.state === "wrapped") return 0;
    const plan = new Date(`${day.day}T${day.until}:00`);
    if (day.at && day.until < day.at) plan.setDate(plan.getDate() + 1);
    // Looked at on another day, the clock says nothing about the shoot.
    if (Math.abs(end.at - +plan) > 864e5) return 0;
    return Math.max(0, (end.at - +plan) / 60_000);
  })();

  const mark = (s: Shot, state: Mark["state"], takes?: number) => {
    const had = marks.get(s.id);
    const data = {
      ...{ shot: s.id, state, at_time: new Date().toISOString() },
      ...(takes !== undefined && { takes }),
    };
    const back = {
      shot: s.id,
      state: had?.state ?? "",
      takes: had?.takes ?? 0,
      at_time: had?.at ?? data.at_time,
    };
    dayPress(store, day.id, "shot", data, { what: "shot", data: back });
    if (takes === undefined)
      last.current.set(s.id, { at: data.at_time, state: back.state, takes: back.takes });
    else last.current.delete(s.id);
  };
  const takeBack = (s: Shot) => {
    const m = marks.get(s.id)!;
    const had = last.current.get(s.id);
    // Somebody else's press since, or a page opened again: it is only not done any more.
    if (had && +new Date(had.at) === +new Date(m.at)) mark(s, had.state, had.takes);
    else mark(s, "", Math.max(0, m.takes - 1));
  };
  const press = (s: Shot, state: "got" | "again") =>
    state === "got" && is(s, "got") ? takeBack(s) : mark(s, state);
  const setState = (state: "on", toast: string) =>
    dayPress(
      store,
      day.id,
      "day_state",
      { state, at_time: new Date().toISOString() },
      {
        what: "day_state",
        data: { state: day.state, began: day.began, wrapped: day.wrapped },
      },
      toast,
    );
  const goLate = (on: boolean) => {
    setLate(on);
    memo.set(`gecko-late-${day.id}`, on ? "1" : "");
  };
  const missing = (reel: string) =>
    everything
      .flatMap((g) => g.sets.flatMap((s) => s.shots))
      .filter((s) => s.reel?.id === reel && !s.about.nice && !is(s, "got")).length;

  const row = (s: Shot) => {
    const m = marks.get(s.id);
    const got = m?.state === "got";
    const notes = day.notes.filter((n) => n.shot === s.id);
    return (
      <li
        key={s.id}
        className={`on-shot${got ? " got" : ""}${s === now ? " now" : ""}`}
        aria-current={s === now || undefined}
      >
        <button type="button" className="on-w" onClick={() => setReading(s.id)}>
          <span className="sr">{w.read}: </span>
          <b>
            <Said>{nameOf(s)}</Said>
          </b>
          {s.lines.map((l) => (
            <Said key={l.id} className="sd-say">
              {l.text}
            </Said>
          ))}
          <span className="mt">
            {[
              day.sort !== "script" &&
                (s.reel ? s.reel.title.trim() || all.month.untitled : brand(s.brand)),
              how(s),
              !!m?.takes && w.tries(m.takes),
            ]
              .filter(Boolean)
              .join(", ")}
          </span>
        </button>
        {notes.map((n) => (
          <p key={n.id} className="on-note">
            <Said>{n.text}</Said>
            <IconButton
              icon="x"
              label={w.noteGone}
              onClick={() =>
                dayPress(
                  store,
                  day.id,
                  "shot_note",
                  { id: n.id, shot: n.shot, gone: true },
                  { what: "shot_note", data: { ...n } },
                )
              }
            />
          </p>
        ))}
        <div className="on-do">
          <Button look={got ? "plain" : "main"} aria-pressed={got} onClick={() => press(s, "got")}>
            {got && <Icon name="check" />}
            {w.got}
          </Button>
          <Button onClick={() => press(s, "again")}>{w.again}</Button>
          <Button look="quiet" onClick={() => setWin({ what: "note", shot: s })}>
            {w.toEdit}
          </Button>
        </div>
      </li>
    );
  };
  return (
    <main className="page on">
      <div className="page-in">
        <div className="on-top">
          <div>
            <p className="h1 big">{w.progress(end.got, shots.length)}</p>
            {day.state === "wrapped" ? (
              <p className="mt">{day.wrapped && w.wrappedAt(clock(day.wrapped))}</p>
            ) : !shots.length ? null : end.left ? (
              <>
                <p>{w.wrap(clock(end.at))}</p>
                <p className="mt">
                  {over > 5 && `${w.after(minText(over))} `}
                  {end.from > 0 && w.wrapPace(end.from)}
                </p>
              </>
            ) : (
              <p>{w.allGot}</p>
            )}
          </div>
          <div className="on-acts">
            {day.state === "wrapped" ? (
              <Button onClick={() => setState("on", "opened")}>{w.open}</Button>
            ) : (
              <>
                {day.state === "plan" && (
                  <Button onClick={() => setState("on", "started")}>{w.start}</Button>
                )}
                {(nice.length > 0 || late) && (
                  <Button aria-pressed={late} onClick={() => goLate(!late)}>
                    {late ? w.lateOff : w.late}
                  </Button>
                )}
                <Button
                  look={end.left || !shots.length ? "plain" : "main"}
                  onClick={() => setWin({ what: "wrap" })}
                >
                  {w.wrapUp}
                </Button>
              </>
            )}
          </div>
        </div>
        {late && nice.length > 0 && (
          <p className="sd-warn" role="status">
            {w.lateOn(nice.length)}
          </p>
        )}
        {groups.map((g) => (
          <section key={g.key} className="sd-group">
            {g.key !== "own" && (
              <h3 className="h2">
                <Said>
                  {g.reel
                    ? g.reel.title.trim() || all.month.untitled
                    : g.extra
                      ? g.brand
                        ? w.extrasOf(brand(g.brand))
                        : w.extras
                      : g.where || day.place || all.write.day.noPlace}
                </Said>
                {g.reel && (
                  <span className="mt">
                    {" "}
                    <bdi>{brand(g.reel.brand)}</bdi>
                  </span>
                )}
              </h3>
            )}
            <ol className="on-list">{g.sets.flatMap((x) => x.shots).map(row)}</ol>
          </section>
        ))}
        {!shots.length && <p className="mt">{w.noReelsLead}</p>}
        <Button onClick={() => setWin({ what: "shot" })}>
          <Icon name="plus" />
          {w.addShot}
        </Button>
      </div>
      {win?.what === "note" && (
        <NoteWindow
          day={day.id}
          shot={win.shot.id}
          about={nameOf(win.shot)}
          onClose={() => setWin(null)}
        />
      )}
      {win?.what === "shot" && <ThingWindow day={day} kind="shot" onClose={() => setWin(null)} />}
      {win?.what === "wrap" && (
        <WrapWindow day={day} missing={missing} onClose={() => setWin(null)} />
      )}
      {reading && shots.some((s) => s.id === reading) && (
        <Reader
          shots={shots}
          at={reading}
          marks={marks}
          onAt={setReading}
          onMark={(s, state) => {
            const had = is(s, "got");
            press(s, state);
            // Got it: on to the next one that is still to film.
            const i = shots.indexOf(s);
            const to = [...shots.slice(i + 1), ...shots.slice(0, i)].find((x) => !is(x, "got"));
            if (state === "got" && !had && to) setReading(to.id);
          }}
          onClose={() => setReading(null)}
        />
      )}
    </main>
  );
}
