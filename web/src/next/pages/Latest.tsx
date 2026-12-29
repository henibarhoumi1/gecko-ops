import { useEffect, useState, type FormEvent } from "react";
import { useApp } from "../base/context";
import { Bad, Button, Said, Waiting, Window } from "../base/pieces";
import { guess, type Latest } from "../studio/moving";
import { useWords } from "../words";
import { useNo } from "./no";

/** The videos of a campaign that was copied before. The founder says which reel each one is, then presses. */
export function LatestWindow({
  month,
  name,
  onClose,
}: {
  month: string;
  name: string;
  onClose: () => void;
}) {
  const { store } = useApp();
  const all = useWords();
  const w = all.move;
  const no = useNo();
  const [got, setGot] = useState<Latest>();
  const [pairs, setPairs] = useState<Record<string, string>>({});
  const [bad, setBad] = useState("");
  const [busy, setBusy] = useState(false);
  useEffect(() => {
    let here = true;
    store.wire.call<Latest>("next_latest", { p_month: month }).then(
      (x) => here && (setGot(x), setPairs(guess(x))),
      (e: unknown) => here && setBad(no(e)),
    );
    return () => void (here = false);
    // eslint-disable-next-line react-hooks/exhaustive-deps -- asked once, when the window opens
  }, [store, month]);
  const title = (id: string) =>
    got?.reels.find((r) => r.id === id)?.title.trim() || all.month.untitled;
  const taken = new Set([
    ...Object.values(pairs),
    ...(got?.videos.flatMap((v) => v.reel ?? []) ?? []),
  ]);
  async function bring(e: FormEvent) {
    e.preventDefault();
    setBusy(true);
    setBad("");
    const press = store.press("latest", month, {
      pairs: Object.fromEntries(got!.videos.map((v) => [v.id, v.reel ?? pairs[v.id] ?? "new"])),
    });
    try {
      const x = (await press.answer) as {
        videos: number;
        versions: number;
        notes: number;
        left: string[];
      };
      await store.refresh();
      onClose();
      const text = [
        w.latestDone(x.videos, x.versions, x.notes),
        x.left.length && w.latestLeft(x.left.join(", ")),
      ];
      store.say("studio.latest", text.filter(Boolean).join(" "), () => {
        store.press("undo", press.id, { month });
        store.say("undone");
      });
    } catch (error) {
      setBad(no(error));
      setBusy(false);
    }
  }
  return (
    <Window title={w.latestTitle} onClose={onClose}>
      <p className="mt">
        <Said>{name}</Said>
      </p>
      {!got ? (
        !bad && <Waiting />
      ) : !got.videos.length ? (
        <p>{w.noNews}</p>
      ) : (
        <form className="win-in" style={{ padding: 0 }} onSubmit={(e) => void bring(e)}>
          <fieldset className="field">
            <legend>{w.pair}</legend>
            <div className="bring">
              {got.videos.map((v) => (
                <label key={v.id}>
                  <span>
                    <b dir="auto">{v.title}</b>
                    <span className="mt">
                      {`${w.about(v.versions, v.notes)}, ${w.state[v.status]}`}
                    </span>
                  </span>
                  {v.reel ? (
                    <span className="mt">
                      <Said>{w.fixed(title(v.reel))}</Said>
                    </span>
                  ) : (
                    <select
                      className="input"
                      value={pairs[v.id] ?? ""}
                      onChange={(e) => setPairs({ ...pairs, [v.id]: e.target.value })}
                    >
                      <option value="">{w.alone}</option>
                      {got.reels
                        .filter((r) => pairs[v.id] === r.id || (!r.own && !taken.has(r.id)))
                        .map((r) => (
                          <option key={r.id} value={r.id}>
                            {title(r.id)}
                          </option>
                        ))}
                    </select>
                  )}
                </label>
              ))}
            </div>
            <span className="mt">{w.pairLead}</span>
          </fieldset>
          <p className="mt">{all.bring.stays}</p>
          <div className="win-end">
            <Button type="submit" look="main" disabled={busy}>
              {busy ? w.going : w.latest}
            </Button>
          </div>
        </form>
      )}
      {bad && <Bad>{bad}</Bad>}
    </Window>
  );
}
